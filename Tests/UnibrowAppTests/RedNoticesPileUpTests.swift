import Darwin
import Foundation
import Testing
@testable import UnibrowApp
import UnibrowCore
import UnibrowNotchUI

/// The bug of 2026-12-18: red (Failed) notices never piled up. Three subagents of one session failed, and the notch
/// showed one red row at most, which the next sign of life in the session wiped at once.
///
/// Through the real socket and `NotchInbox`, as `NotchInboxTests` does. The inbox records the alert itself, at once,
/// so nothing of `AppModel` is needed.
@MainActor
@Suite("Red notices pile up", .serialized)
struct RedNoticesPileUpTests {
    typealias Rig = NotchInboxTests.Rig
    typealias FakeMirror = NotchMirrorTests.FakeMirror

    private static func rig() throws -> (Rig, FakeMirror) {
        let rig = try Rig()
        let mirror = FakeMirror()
        rig.inbox.connect(mirror)
        return (rig, mirror)
    }

    /// A hook message of session `s1`; `agent` set when it fires inside a subagent.
    private static func event(_ event: HookEvent, agent: String? = nil, _ more: [String: JSONValue] = [:]) -> HookMessage {
        var extra = more
        if let agent {
            extra["agent_id"] = .string(agent)
            extra["agent_type"] = .string("general-purpose")
        }
        return NotchInboxTests.event(event, session: "s1", extra: extra)
    }

    /// `StopFailure` with a rate limit, from subagent `agent` (`nil`: the main agent).
    private static func failure(agent: String?) -> HookMessage {
        event(.stopFailure, agent: agent, ["error": .string("rate_limit"), "error_details": .string("429")])
    }

    /// A Bash permission request of subagent `agent`.
    private static func request(agent: String) -> HookMessage {
        event(
            .permissionRequest, agent: agent,
            ["tool_name": .string("Bash"), "tool_input": .object(["command": .string("touch x")])])
    }

    /// Posts a message that waits for no answer.
    private static func deliver(_ message: HookMessage, to rig: Rig) async throws {
        try await rig.post(message)
    }

    private static func red(_ rig: Rig) -> [SessionAlert] { rig.inbox.alerts.items.filter(\.isFailure) }

    @Test("Three subagents that fail leave three red notices")
    func threeFailuresPileUp() async throws {
        let (rig, mirror) = try Self.rig()
        defer { rig.tearDown() }
        for agent in ["a", "b", "c"] { try await Self.deliver(Self.failure(agent: agent), to: rig) }

        let redCount = Self.red(rig).count
        #expect(redCount == 3)
        let redAgents = Set(Self.red(rig).compactMap(\.agentID))
        #expect(redAgents == ["a", "b", "c"])
        // The mirror hears of each, and holds all three: one notice per session is its own business.
        #expect(mirror.alerts.count == 3)
        #expect(Set(mirror.current("s1").compactMap(\.agentID)) == ["a", "b", "c"])
    }

    @Test("The main agent's Stop keeps its subagents' red notices")
    func mainStopKeepsSubagentFailures() async throws {
        let (rig, mirror) = try Self.rig()
        defer { rig.tearDown() }
        for agent in ["a", "b", "c"] { try await Self.deliver(Self.failure(agent: agent), to: rig) }
        try await Self.deliver(Self.event(.stop), to: rig)

        let redAfterStop = Self.red(rig).count
        #expect(redAfterStop == 3)
        let phoneToldToRetireRed = mirror.retired.contains { $0.0 == "s1" && $0.1.contains(.turnFailed) }
        #expect(phoneToldToRetireRed == false)
    }

    @Test("A background subagent's failure survives the turn Claude Code starts when that agent ends")
    func backgroundWakeKeepsFailure() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        try await Self.deliver(Self.event(.subagentStart, agent: "a"), to: rig)
        try await Self.deliver(Self.failure(agent: "a"), to: rig)
        try await Self.deliver(Self.event(.subagentStop, agent: "a"), to: rig)
        // ApprovalQueue.swift:233-240: Claude Code starts a turn by itself each time a background subagent ends.
        try await Self.deliver(Self.event(.userPromptSubmit), to: rig)
        try await Self.deliver(Self.event(.stop), to: rig)

        let redAfterWake = Self.red(rig).count
        #expect(redAfterWake == 1)
    }

    @Test("Another subagent's permission request does not wipe a subagent's red notice")
    func otherAgentsRequestKeepsFailure() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        try await Self.deliver(Self.failure(agent: "a"), to: rig)
        let (hook, _) = try await rig.request(Self.request(agent: "b"))
        defer { close(hook) }

        let redAfterRequest = Self.red(rig).count
        #expect(redAfterRequest == 1)
    }

    @Test("A subagent that fails while another agent's request is open still shows red")
    func failureDuringOpenRequest() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        let (hook, _) = try await rig.request(Self.request(agent: "b"))
        defer { close(hook) }
        try await Self.deliver(Self.failure(agent: "c"), to: rig)

        let redWhileRequestOpen = Self.red(rig).count
        #expect(redWhileRequestOpen == 1)
    }

    @Test("A waiting-agent notice does not replace a red one")
    func waitingNoticeKeepsFailure() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        try await Self.deliver(Self.failure(agent: "a"), to: rig)
        try await Self.deliver(
            Self.event(
                .notification,
                ["notification_type": .string("agent_needs_input"), "message": .string("waiting")]),
            to: rig)

        let redAfterWaiting = Self.red(rig).count
        let allAlerts = rig.inbox.alerts.count
        #expect(redAfterWaiting == 1)
        #expect(allAlerts == 2)
    }

    @Test("A subagent's failure leaves the session's update notice alone")
    func subagentFailureKeepsUpdate() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        rig.inbox.record(FinishedSession(sessionID: "s1", cwd: "/tmp/repo", kind: .update(BackgroundWork(agents: 3))))
        try await Self.deliver(Self.failure(agent: "a"), to: rig)

        let updatesLeft = rig.inbox.finished.updateItems.count
        #expect(updatesLeft == 1)
    }

    // MARK: Guards: behaviour that is right today and must stay

    @Test("Guard: the main agent's own failure still ends with its next prompt")
    func mainFailureEndsWithNextPrompt() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        try await Self.deliver(Self.failure(agent: nil), to: rig)
        #expect(Self.red(rig).count == 1)
        try await Self.deliver(Self.event(.userPromptSubmit), to: rig)
        #expect(Self.red(rig).isEmpty)
    }

    @Test("Guard: the session's end takes every red notice of it")
    func sessionEndTakesAll() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        try await Self.deliver(Self.failure(agent: "a"), to: rig)
        try await Self.deliver(Self.event(.sessionEnd), to: rig)
        #expect(Self.red(rig).isEmpty)
    }

    // MARK: Each red ends on its own, and the mirror hears what is left

    @Test("Dismissing one agent's red leaves the others, on the notch and in the mirror")
    func dismissOne() async throws {
        let (rig, mirror) = try Self.rig()
        defer { rig.tearDown() }
        for agent in ["a", "b"] { try await Self.deliver(Self.failure(agent: agent), to: rig) }
        let a = try #require(Self.red(rig).first { $0.agentID == "a" })
        rig.inbox.dismiss(a)
        #expect(Self.red(rig).compactMap(\.agentID) == ["b"])
        #expect(mirror.current("s1").compactMap(\.agentID) == ["b"])
        #expect(!mirror.retired.contains { $0.1.contains(.turnFailed) })
        rig.inbox.dismiss(Self.red(rig))
        #expect(Self.red(rig).isEmpty && mirror.alertChanges.last?.alerts.isEmpty == true)
    }

    @Test("A dismissal in the mirror takes the reds it saw; a newer one stays and the mirror hears of it")
    func dismissedInMirror() async throws {
        let (rig, mirror) = try Self.rig()
        defer { rig.tearDown() }
        let old = Date.now.addingTimeInterval(-60)
        for agent in ["a", "b"] {
            var alert = SessionAlert(sessionID: "s1", cwd: "/tmp/repo", kind: .stopFailure(.rateLimit, details: nil), receivedAt: old)
            alert.agentID = agent
            rig.inbox.record(alert)
        }
        try await Self.deliver(Self.failure(agent: "c"), to: rig)
        try #require(mirror.notch).dismissed(sessionID: "s1", generation: NoticeKind.generation(of: old))
        #expect(Self.red(rig).compactMap(\.agentID) == ["c"])
        #expect(mirror.current("s1").compactMap(\.agentID) == ["c"])
    }

    @Test("A red expires after 30 minutes, and the mirror hears it")
    func expiry() async throws {
        let (rig, mirror) = try Self.rig()
        defer { rig.tearDown() }
        try await Self.deliver(Self.failure(agent: "a"), to: rig)
        rig.inbox.sweep(now: .now.addingTimeInterval(SessionAlerts.maxAge - 60))
        #expect(Self.red(rig).count == 1)
        rig.inbox.sweep(now: .now.addingTimeInterval(SessionAlerts.maxAge + 60))
        #expect(Self.red(rig).isEmpty && mirror.current("s1").isEmpty)
    }

    @Test("While paused nothing is recorded")
    func paused() async throws {
        let (rig, mirror) = try Self.rig()
        defer { rig.tearDown() }
        rig.accepting = false
        try await Self.deliver(Self.failure(agent: "a"), to: rig)
        #expect(rig.inbox.alerts.isEmpty && mirror.alertChanges.isEmpty)
        #expect(rig.arrivals.last?.alert == nil)
    }

    @Test("The arrival names the alert it recorded, and its host app is added to it later")
    func arrivalAndHostApp() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        try await Self.deliver(Self.failure(agent: "a"), to: rig)
        let alert = try #require(rig.arrivals.last?.alert)
        #expect(rig.arrivals.last?.showsAlert == true)
        rig.inbox.setHostPID(42, ofAlert: alert.key)
        #expect(Self.red(rig).first?.hostPID == 42)
    }

    @Test("The main agent's next prompt still tells the mirror its red is over, when no red is left")
    func mainPromptRetiresInMirror() async throws {
        let (rig, mirror) = try Self.rig()
        defer { rig.tearDown() }
        try await Self.deliver(Self.event(.userPromptSubmit), to: rig)
        #expect(mirror.retired.contains { $0.0 == "s1" && $0.1.contains(.turnFailed) })
    }

    @Test("A subagent's failure closes only its own requests; the main agent's card stays")
    func subagentFailureKeepsMainRequest() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        let (main, mainRequest) = try await rig.request(NotchInboxTests.bash())
        defer { close(main) }
        let (sub, subRequest) = try await rig.request(Self.request(agent: "a"))
        defer { close(sub) }
        try await Self.deliver(Self.failure(agent: "a"), to: rig)
        #expect(rig.inbox.queue.requests.map(\.id) == [mainRequest.id])
        #expect(rig.closed == [subRequest.id])
    }
}


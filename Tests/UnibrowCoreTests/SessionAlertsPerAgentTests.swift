import Foundation
import Testing
@testable import UnibrowCore

/// The bug of 2026-12-18 at the data structure: `SessionAlerts` held one alert per session, so subagents' failures
/// replaced each other, and the main agent's `Stop` wiped them.
@Suite("Session alerts per agent")
struct SessionAlertsPerAgentTests {
    /// A `StopFailure` payload of session `s1`, from subagent `agent` (`nil`: the main agent).
    private static func failure(agent: String?) throws -> SessionAlert {
        let agentFields = agent.map { #","agent_id":"\#($0)","agent_type":"general-purpose""# } ?? ""
        let payload = Fixtures.payload(
            #"{"session_id":"s1","cwd":"/p/shop","hook_event_name":"StopFailure","error":"rate_limit""#
                + agentFields + "}")
        return try #require(SessionAlert(event: .stopFailure, payload: payload))
    }

    @Test("Failures of three subagents of one session are three alerts")
    func threeSubagents() throws {
        var alerts = SessionAlerts()
        for agent in ["a", "b", "c"] { alerts.record(try Self.failure(agent: agent)) }
        let kept = alerts.items.compactMap(\.agentID)
        #expect(alerts.count == 3)
        #expect(Set(kept) == ["a", "b", "c"])
    }

    @Test("Alerts of different agents have different identities")
    func identityIsPerAgent() throws {
        let a = try Self.failure(agent: "a"), b = try Self.failure(agent: "b")
        #expect(a.id != b.id)
    }

    @Test("The main agent's Stop leaves subagents' failures")
    func mainStopKeepsThem() throws {
        var alerts = SessionAlerts()
        for agent in ["a", "b", "c"] { alerts.record(try Self.failure(agent: agent)) }
        alerts.handle(.stop, sessionID: "s1", agentID: nil)
        #expect(alerts.count == 3)
    }

    private static func alert(agent: String?, session: String = "s1", failure: Bool = true, at date: Date = .now)
        -> SessionAlert
    {
        var alert = SessionAlert(
            sessionID: session, cwd: "/p",
            kind: failure ? .stopFailure(.rateLimit, details: nil) : .needsInput(title: nil, message: "m"),
            receivedAt: date)
        alert.agentID = agent
        return alert
    }

    @Test(
        "Nothing the session does takes a subagent's failure, only its end",
        arguments: HookEvent.allCases.filter { $0 != .sessionEnd })
    func subagentFailureStays(event: HookEvent) {
        for agent in [nil, "a", "b"] {
            var alerts = SessionAlerts(items: [Self.alert(agent: "a")])
            #expect(alerts.handle(event, sessionID: "s1", agentID: agent).isEmpty, "\(event) of \(agent ?? "main")")
        }
        var alerts = SessionAlerts(items: [Self.alert(agent: "a"), Self.alert(agent: "b")])
        #expect(alerts.handle(.sessionEnd, sessionID: "s1", agentID: nil).count == 2)
        #expect(alerts.isEmpty)
    }

    @Test(
        "The main agent's failure ends with its own next step, never with another agent's",
        arguments: [HookEvent.userPromptSubmit, .stop, .permissionRequest, .elicitation])
    func mainFailureEndsWithItsOwnEvents(event: HookEvent) {
        var alerts = SessionAlerts(items: [Self.alert(agent: nil)])
        #expect(alerts.handle(event, sessionID: "s1", agentID: "a").isEmpty)
        #expect(alerts.handle(event, sessionID: "s2", agentID: nil).isEmpty)
        #expect(alerts.handle(event, sessionID: "s1", agentID: nil).count == 1)
    }

    @Test("Tool activity of any agent still takes a waiting agent's alert, and only that")
    func waitingGoesAsBefore() {
        var alerts = SessionAlerts(items: [Self.alert(agent: "a", failure: false), Self.alert(agent: "b")])
        let removed = alerts.handle(.postToolUse, sessionID: "s1", agentID: "c")
        #expect(removed.map(\.isFailure) == [false])
        #expect(alerts.items.map(\.agentID) == ["b"])
    }

    @Test("The same agent failing again replaces its alert; a session keeps at most a few")
    func replaceAndCap() {
        var alerts = SessionAlerts()
        let old = Date(timeIntervalSince1970: 1_000)
        alerts.record(Self.alert(agent: "a", at: old))
        alerts.record(Self.alert(agent: "a"))
        #expect(alerts.count == 1 && alerts.items[0].receivedAt != old)
        for index in 0..<(SessionAlerts.maxPerSession + 3) { alerts.record(Self.alert(agent: "x\(index)")) }
        alerts.record(Self.alert(agent: "z", session: "s2"))
        #expect(alerts.items(sessionID: "s1").count == SessionAlerts.maxPerSession)
        #expect(alerts.items(sessionID: "s1").first?.agentID == "x\(SessionAlerts.maxPerSession + 2)")
        #expect(alerts.items(sessionID: "s2").count == 1)
    }

    @Test("Removing one alert by its key leaves the session's others")
    func removeOne() {
        var alerts = SessionAlerts(items: [Self.alert(agent: "a"), Self.alert(agent: "b"), Self.alert(agent: nil)])
        #expect(alerts.remove(Self.alert(agent: "b").key)?.agentID == "b")
        #expect(alerts.items.map(\.agentID) == ["a", nil])
    }

    @Test("A subagent's failure says the agent stopped, the main agent's that the session did")
    func headlines() {
        #expect(Self.alert(agent: nil).headline == "Session stopped: Rate limit reached")
        #expect(Self.alert(agent: "a").headline == "Agent stopped: Rate limit reached")
        #expect(SessionAlerts.failedHeadline(count: 3) == "3 agents failed")
    }

    @Test("The notch's rows: a session's failures together at its newest one's place, each waiting agent alone")
    func rows() {
        let alerts = SessionAlerts(items: [
            Self.alert(agent: "c"),
            Self.alert(agent: "w", failure: false),
            Self.alert(agent: "x", session: "s2"),
            Self.alert(agent: "b"),
            Self.alert(agent: nil),
        ])
        let rows = alerts.rows
        #expect(rows.map(\.alerts.count) == [3, 1, 1])
        #expect(rows[0].alerts.map(\.agentID) == ["c", "b", nil])
        #expect(rows[1] == .waiting(alerts.items[1]))
        #expect(rows[2].newest.sessionID == "s2")
        #expect(Set(rows.map(\.id)).count == rows.count)
    }
}

import AppKit
import Foundation
import SwiftUI
import Testing
import UnibrowCore
@testable import UnibrowNotchUI

@MainActor
@Suite("Card text")
struct CardTextTests {
    @Test("Ages read now, seconds, minutes, hours")
    func age() {
        let start = Date(timeIntervalSince1970: 1_000)
        func age(_ seconds: TimeInterval) -> String { CardHeader.age(from: start, to: start + seconds) }
        #expect(age(-5) == "now")
        #expect(age(2) == "now")
        #expect(age(3) == "3s")
        #expect(age(59) == "59s")
        #expect(age(60) == "1m")
        #expect(age(3599) == "59m")
        #expect(age(7200) == "2h")
    }

    @Test("Long chip text keeps its start and end")
    func shortened() {
        #expect(Chip.shortened("main") == "main")
        #expect(Chip.shortened("feature/payment-retries") == "feature/p…nt-retries")
        #expect(Chip.shortened("feature/payment-retries").count == 20)
        #expect(Chip.shortened("abcdefghij", limit: 5) == "ab…ij")
    }

    @Test("A subagent's chip says subagent, its type and its number; only a long type is shortened")
    func subagentChip() {
        #expect(Chip.subagent(.init(type: "general-purpose")) == "subagent: general-purpose")
        #expect(Chip.subagent(.init(type: "reviewer", number: 2)) == "subagent: reviewer #2")
        #expect(
            Chip.subagent(.init(type: "my-plugin:security-reviewer", number: 12)) == "subagent: my-plugin…y-reviewer #12")
    }

    @Test("A subagent whose task is known shows the task; the type and number move to the help")
    func subagentChipWithTask() {
        let label = RunningSubagents.Label(type: "designer", number: 2, description: "Site 2.0 designer, round 4")
        #expect(Chip.subagent(label) == "Site 2.0 designer, round 4")
        #expect(Chip.subagentHelp(label) == "Asked by the subagent “Site 2.0 designer, round 4” (designer #2)")
        #expect(Chip.subagentHelp(.init(type: "designer")) == "Asked by the subagent designer")
        let long = RunningSubagents.Label(type: "x", description: "Rewrite the whole onboarding flow for the new pricing")
        #expect(Chip.subagent(long).count == 26)
    }

    @Test("A request card always names the asking subagent by its type, generic types too; the task is on hover")
    func subagentAttribution() {
        #expect(SubagentAttribution.text(.init(type: "video-producer", description: "Video eval E3 title card"))
            == "video-producer")
        #expect(SubagentAttribution.text(.init(type: "reviewer", number: 2)) == "reviewer #2")
        #expect(SubagentAttribution.text(.init(type: "general-purpose", description: "Site 2.0 designer, round 4"))
            == "general-purpose")
        #expect(SubagentAttribution.text(.init(type: "general-purpose", number: 2)) == "general-purpose #2")
        #expect(SubagentAttribution.text(.init(type: "my-plugin:security-reviewer", number: 12))
            == "my-plugin…y-reviewer #12")
        let generic = RunningSubagents.Label(type: "claude", description: "Rewrite the whole onboarding flow for the new pricing")
        #expect(SubagentAttribution.text(generic) == "claude")
        #expect(SubagentAttribution.task(generic) == "Subagent claude: Rewrite the whole onboarding flow for the new pricing")
    }

    @Test("Hover labels name the whole branch, session and project")
    func hoverLabels() {
        #expect(Chip.branchLabel("feature/payment-retries") == "Git branch: feature/payment-retries")
        #expect(Chip.sessionLabel("1e21d38f").hasPrefix("Claude Code session 1e21d38f."))
        #expect(SessionPlaceRow.projectLabel(name: "notes", root: nil) == "Project notes")
        #expect(SessionPlaceRow.projectLabel(name: "app", root: "/tmp/app") == "Project app in /tmp/app")
        #expect(NotchArtwork.Slot.request(Requests.bash).hoverText == "Claude Code is waiting for your answer")
    }

    /// The red row's drawing says whose failure it is: the session's own, one agent's, or several agents'.
    @Test("A red row's drawing names the session, an agent or several agents")
    func failureHoverLabels() {
        func failure(agent: String?) -> SessionAlert {
            var alert = SessionAlert(sessionID: "s1", cwd: "/p/shop", kind: .stopFailure(.rateLimit, details: nil))
            alert.agentID = agent
            return alert
        }
        let main = failure(agent: nil)
        let first = failure(agent: "a")
        let second = failure(agent: "b")
        let agent = "An agent of this session stopped on an error"
        typealias Slot = NotchArtwork.Slot
        #expect(Slot(main).hoverText == "This session stopped on an error")
        #expect(Slot(first).hoverText == agent)
        #expect(Slot.hoverText(failures: [first]) == agent)
        #expect(Slot.hoverText(failures: [second, first]) == "2 agents of this session stopped on errors")
        #expect(Slot.hoverText(failures: [second, first, main]) == "3 agents of this session stopped on errors")
    }

    @Test("Hovering a subagent's name shows its whole task with type and number")
    func subagentTask() {
        #expect(SubagentAttribution.task(.init(type: "Explore", number: 2, description: "Notch test subagent 2"))
            == "Subagent Explore #2: Notch test subagent 2")
        #expect(SubagentAttribution.task(.init(type: "designer")) == "Subagent designer: task unknown (started before the app)")
    }

    /// With `UNIBROW_DIALOG_SHOTS` set to a folder, request card headers are drawn there to be looked at.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] != nil))
    func drawSubagentChips() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] ?? "")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var request = Requests.bash
        request.branch = "fix/subagent-requests"
        let labels: [RunningSubagents.Label?] = [
            nil, .init(type: "general-purpose"), .init(type: "general-purpose", number: 2),
            .init(type: "my-plugin:security-reviewer", number: 12),
            .init(type: "designer", description: "Site 2.0 designer, round 4"),
            .init(type: "general-purpose", number: 2, description: "New promo video"),
            .init(type: "general-purpose", description: "Rewrite the whole onboarding flow for the new pricing"),
            .init(type: "video-producer", description: "Video eval E3 title card"),
        ]
        let view = VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(labels.enumerated()), id: \.offset) { _, label in
                CardHeader(
                    context: RequestContext(request: request, agent: label, bringToFront: {}),
                    symbol: "terminal", title: "shop"
                )
                .modifier(CardBackground())
            }
            // A hovered card: the bubble lies over its chip row, as wide as the card allows.
            CardHeader(
                context: RequestContext(
                    request: request,
                    agent: .init(type: "Explore", number: 2, description: "Hover check: full task text should appear in a bubble"),
                    bringToFront: {}),
                symbol: "terminal", title: "Bash"
            )
            .modifier(CardBackground())
            .environment(\.hoverLabelShown, "Subagent Explore #2: Hover check: full task text should appear in a bubble")
            // Another card hovered on its session chip, its bubble near the bottom edge.
            CardHeader(
                context: RequestContext(request: request, agent: nil, bringToFront: {}),
                symbol: "terminal", title: "Bash"
            )
            .modifier(CardBackground())
            .environment(\.hoverLabelShown, Chip.sessionLabel(request.sessionID))
        }
        .frame(width: 420)
        .padding(16)
        .hoverLabelHost()
        .background(Color.black)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let tiff = try #require(renderer.nsImage?.tiffRepresentation)
        let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: folder.appending(path: "45-subagent-chips.png"))
    }

    /// With `UNIBROW_DIALOG_SHOTS` set to a folder, the rows of finished, update and failed sessions are drawn
    /// there: a GitHub project and a plain folder, with and without subagents.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] != nil))
    func drawSessionRows() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] ?? "")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Two project folders: one whose origin is on GitHub, one outside git.
        let hosted = folder.appending(path: "rows-fixture/unibrow")
        try FileManager.default.createDirectory(at: hosted.appending(path: ".git"), withIntermediateDirectories: true)
        try Data("[remote \"origin\"]\n\turl = git@github.com:example/unibrow.git\n".utf8)
            .write(to: hosted.appending(path: ".git/config"))
        let plain = folder.appending(path: "rows-fixture/notes")
        try FileManager.default.createDirectory(at: plain, withIntermediateDirectories: true)

        let host = RecordingHost()
        func feed(_ event: HookEvent, _ json: String) { host.subagents.handle(event, payload: Requests.payload(json)) }
        feed(.subagentStart, #"{"session_id":"u1aa","agent_id":"slow","agent_type":"general-purpose"}"#)
        feed(.postToolUse, #"{"session_id":"u1aa","tool_name":"Agent","tool_response":{"agentId":"slow","description":"New promo video"}}"#)
        feed(.subagentStart, #"{"session_id":"u1aa","agent_id":"site","agent_type":"designer"}"#)
        feed(.postToolUse, #"{"session_id":"u1aa","tool_name":"Agent","tool_response":{"agentId":"site","description":"Site 2.0 designer, round 4"}}"#)
        feed(.postToolUse, #"{"session_id":"u1aa","agent_id":"site","agent_type":"designer","tool_name":"Bash","tool_response":{"backgroundTaskId":"b9"}}"#)
        let shell = #"{"id":"b9","type":"shell","status":"running"}"#
        feed(.subagentStop, #"{"session_id":"u1aa","agent_id":"site","agent_type":"designer","background_tasks":[\#(shell)]}"#)
        feed(.subagentStart, #"{"session_id":"e1cc","agent_id":"vid","agent_type":"video-creator"}"#)
        feed(.postToolUse, #"{"session_id":"e1cc","tool_name":"Agent","tool_response":{"agentId":"vid","description":"New promo video"}}"#)

        let stop = Requests.payload(
            #"{"session_id":"u1aa","cwd":"\#(hosted.path)","hook_event_name":"Stop","last_assistant_message":"Both agents are on it.","background_tasks":[{"id":"slow","type":"subagent","status":"running","description":"New promo video"},\#(shell),{"id":"b1","type":"shell","status":"running"}]}"#)
        var update = try #require(FinishedSession(stopPayload: stop, subagents: host.subagents))
        update.branch = "site-v2"
        update.projectRoot = hosted.path
        var done = FinishedSession(sessionID: "f2bb0000", cwd: hosted.path, summary: "Merged the notch fix; all tests pass.")
        done.branch = "main"
        done.projectRoot = hosted.path
        let folderDone = FinishedSession(sessionID: "9d3e0000", cwd: plain.path, summary: "Sorted the notes by date.")
        for notice in [update, done, folderDone] { host.finished.record(notice) }

        var failed = SessionAlert(sessionID: "c4dd0000", cwd: hosted.path, kind: .stopFailure(.rateLimit, details: nil))
        failed.branch = "main"
        failed.projectRoot = hosted.path
        var needsInput = try #require(SessionAlert(
            event: .notification,
            payload: Requests.payload(
                #"{"session_id":"e1cc","cwd":"\#(plain.path)","notification_type":"agent_needs_input","message":"Which clip opens the video?","agent_id":"vid","agent_type":"video-creator"}"#)))
        needsInput.projectRoot = nil
        host.alerts.record(failed)
        host.alerts.record(needsInput)

        let view = VStack(alignment: .leading, spacing: 14) {
            AlertSection(model: host)
            NoticeSection(model: host, kind: .update)
            NoticeSection(model: host, kind: .finished, showsClear: false)
        }
        .frame(width: 440)
            .padding(16)
            .background(Color.black)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let tiff = try #require(renderer.nsImage?.tiffRepresentation)
        let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: folder.appending(path: "46-session-rows.png"))
    }

    /// With `UNIBROW_DIALOG_SHOTS` set to a folder, a session whose three agents failed is drawn there: its one row,
    /// folded and unfolded, under a waiting agent of another session.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] != nil))
    func drawFailedAgents() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] ?? "")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let host = RecordingHost()
        for (id, description) in [("a", "Audit the notch"), ("b", "Write release notes")] {
            host.subagents.handle(.subagentStart, payload: Requests.payload(
                #"{"session_id":"c4dd0000","agent_id":"\#(id)","agent_type":"general-purpose"}"#))
            host.subagents.handle(.postToolUse, payload: Requests.payload(
                #"{"session_id":"c4dd0000","tool_name":"Agent","tool_response":{"agentId":"\#(id)","description":"\#(description)"}}"#))
        }
        let failures: [(String?, StopFailureKind)] = [(nil, .overloaded), ("b", .rateLimit), ("a", .rateLimit)]
        for (agent, kind) in failures {
            var alert = SessionAlert(sessionID: "c4dd0000", cwd: "/p/unibrow", kind: .stopFailure(kind, details: nil))
            alert.agentID = agent
            alert.agentType = agent.map { _ in "general-purpose" }
            alert.branch = "main"
            host.alerts.record(alert)
        }
        host.alerts.record(SessionAlert(sessionID: "e1cc0000", cwd: "/p/notes", kind: .needsInput(title: nil, message: "Which clip?")))
        let failed = host.alerts.items(sessionID: "c4dd0000")
        let label = { (alert: SessionAlert) in
            host.subagents.label(sessionID: alert.sessionID, agentID: alert.agentID, agentType: alert.agentType)
        }
        let view = VStack(alignment: .leading, spacing: 14) {
            AlertSection(model: host)
            FailedAgentsRow(alerts: failed, agents: nil, label: label, expanded: true, onOpen: { _ in }, onDismiss: { _ in })
        }
        .frame(width: 440)
        .padding(16)
        .background(Color.black)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let tiff = try #require(renderer.nsImage?.tiffRepresentation)
        let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: folder.appending(path: "47-failed-agents.png"))
    }

    @Test("Show full … names what the tool would change")
    func noun() {
        #expect(RequestCard.noun(for: "Bash") == "command")
        #expect(RequestCard.noun(for: "MultiEdit") == "change")
        #expect(RequestCard.noun(for: "NotebookEdit") == "content")
        #expect(RequestCard.noun(for: "ExitPlanMode") == "plan")
        #expect(RequestCard.noun(for: "mcp__x__y") == "input")
    }

    @Test("Form placeholders describe the expected value")
    func placeholders() throws {
        let request = PendingRequest(elicitationPayload: Requests.payload("""
        {"session_id":"s1","cwd":"/p","hook_event_name":"Elicitation","mcp_server_name":"m","message":"","mode":"form",
         "requested_schema":{"type":"object","properties":{
           "mail":{"type":"string","format":"email"},
           "note":{"type":"string"},
           "id":{"type":"string"},
           "n":{"type":"integer","minimum":1,"maximum":5},
           "r":{"type":"number","minimum":0.5},
           "k":{"type":"number"}
         },"required":["id"]}}
        """), propertyOrder: ["mail", "note", "id", "n", "r", "k"])
        guard case .form(let form)? = request?.elicitation?.content else {
            Issue.record("Expected a form")
            return
        }
        #expect(form.fields.map { ElicitationCard.placeholder(for: $0) } == [
            "name@example.com", "Optional", "Required", "Whole number, 1–5", "Number, at least 0.5", "Number",
        ])
    }
}

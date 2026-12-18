import Foundation
import Testing
@testable import UnibrowCore

@Suite("Finished sessions")
struct FinishedSessionsTests {
    @Test("A Stop payload becomes a notice with a clean summary")
    func fromStop() throws {
        let payload = Fixtures.payload("""
        {"session_id":"s1","cwd":"/p/shop","hook_event_name":"Stop","stop_hook_active":false,
         "last_assistant_message":"## Done\\n\\n**Fixed** the `login` bug and added tests."}
        """)
        let notice = try #require(FinishedSession(stopPayload: payload))
        #expect(notice.projectName == "shop")
        #expect(notice.summary == "Done")
    }

    @Test("Summaries skip code fences and rules and strip Markdown", arguments: [
        ("```swift\nlet x = 1\n```\nAll green.", "let x = 1"),
        ("---\n- **Updated** the README", "Updated the README"),
        ("> Note: `make install` again", "Note: make install again"),
        ("", nil),
    ] as [(String, String?)])
    func summary(message: String, expected: String?) {
        #expect(FinishedSession.summarize(message) == expected)
    }

    @Test("Long summaries are cut")
    func longSummary() throws {
        let summary = try #require(FinishedSession.summarize(String(repeating: "a", count: 500)))
        #expect(summary.count == 140)
        #expect(summary.hasSuffix("…"))
    }

    @Test("A Stop while another stop hook keeps Claude going is not a finish")
    func stopHookActive() {
        let payload = Fixtures.payload(#"{"session_id":"s1","stop_hook_active":true}"#)
        #expect(FinishedSession(stopPayload: payload) == nil)
    }

    @Test("One notice per session, newest first")
    func recordReplaces() {
        var feed = FinishedSessions()
        feed.record(FinishedSession(sessionID: "a", cwd: "/p/a", summary: "first"))
        feed.record(FinishedSession(sessionID: "b", cwd: "/p/b"))
        feed.record(FinishedSession(sessionID: "a", cwd: "/p/a", summary: "second"))
        #expect(feed.items.map(\.sessionID) == ["a", "b"])
        #expect(feed.items.first?.summary == "second")
    }

    @Test("Activity in the session clears its notice", arguments: [HookEvent.userPromptSubmit, .permissionRequest, .elicitation, .stopFailure, .sessionEnd])
    func activityClears(event: HookEvent) {
        var feed = FinishedSessions(items: [FinishedSession(sessionID: "a", cwd: "/p")])
        feed.handle(event, sessionID: "a", agentID: nil)
        #expect(feed.isEmpty)
    }

    @Test("A subagent's failure leaves the session's notice: only the main agent's ends it")
    func subagentFailureKeeps() {
        let update = FinishedSession(sessionID: "a", cwd: "/p", kind: .update(BackgroundWork(agents: 2)))
        var feed = FinishedSessions(items: [update])
        feed.handle(.stopFailure, sessionID: "a", agentID: "agent-1")
        #expect(feed.items == [update])
        feed.handle(.stopFailure, sessionID: "a", agentID: nil)
        #expect(feed.isEmpty)
    }

    @Test("Tool events do not clear a notice")
    func toolEventsKeep() {
        var feed = FinishedSessions(items: [FinishedSession(sessionID: "a", cwd: "/p")])
        feed.handle(.postToolUse, sessionID: "a", agentID: nil)
        #expect(feed.count == 1)
    }

    @Test("Old notices expire and the list is capped")
    func expiryAndCap() {
        let now = Date()
        var feed = FinishedSessions(items: [
            FinishedSession(sessionID: "old", cwd: "/p", finishedAt: now.addingTimeInterval(-FinishedSessions.maxAge - 1)),
            FinishedSession(sessionID: "new", cwd: "/p", finishedAt: now),
        ])
        feed.removeExpired(now: now)
        #expect(feed.items.map(\.sessionID) == ["new"])

        for index in 0..<(FinishedSessions.maxItems + 10) {
            feed.record(FinishedSession(sessionID: "s\(index)", cwd: "/p"))
        }
        #expect(feed.count == FinishedSessions.maxItems)
    }

    // Stop payloads in the shape of Claude Code's hooks reference: the
    // session's in-flight tasks in `background_tasks`.
    static func stop(tasks: String?) -> HookPayload {
        let field = tasks.map { #","background_tasks":\#($0)"# } ?? ""
        return Fixtures.payload("""
        {"session_id":"s1","cwd":"/p/shop","hook_event_name":"Stop","stop_hook_active":false,
         "last_assistant_message":"Started the review."\(field)}
        """)
    }

    static let backgroundAgent = #"{"id":"a1","type":"subagent","status":"running","description":"Review the diff","agent_type":"Explore"}"#
    static let backgroundShell = #"{"id":"b1","type":"shell","status":"running","description":"tail logs","command":"tail -f /var/log/syslog"}"#
    static let endedShell = #"{"id":"b2","type":"shell","status":"completed","description":"make test","command":"make test"}"#

    static let listedAgent = BackgroundWork.ListedAgent(id: "a1", type: "Explore", description: "Review the diff")
    static let listedShell = BackgroundWork.ListedTask(
        id: "b1", type: "shell", description: "tail logs", command: "tail -f /var/log/syslog")

    @Test("A turn that ends while background agents run is an update, not a finish")
    func updateWithAgents() throws {
        let notice = try #require(FinishedSession(stopPayload: Self.stop(tasks: "[\(Self.backgroundAgent),\(Self.backgroundAgent)]")))
        #expect(notice.kind == .update(BackgroundWork(
            agents: 2, agentNames: ["Review the diff", "Review the diff"], listedAgents: [Self.listedAgent, Self.listedAgent])))
        #expect(notice.updateLine == "Claude Code replied · 2 agents still working")
        #expect(notice.backgroundWork?.namedPhrase == "2 agents still working: Review the diff · Review the diff")
        #expect(notice.summary == "Started the review.")
    }

    @Test("A background shell makes an update too")
    func updateWithShell() throws {
        let notice = try #require(FinishedSession(stopPayload: Self.stop(tasks: "[\(Self.backgroundShell)]")))
        #expect(notice.kind == .update(BackgroundWork(tasks: 1, listedTasks: [Self.listedShell])))
        #expect(notice.updateLine == "Claude Code replied · 1 background task still running")
    }

    // The owner's case (Claude Code 2.1.337): one agent works, another ended its turn and waits on the shell it
    // started. The payload lists the first agent and both shells; nothing in it ties a shell to an agent.
    @Test("An agent waiting on its own shell counts as an agent, and its shell is not a background task")
    func waitingAgentCounts() throws {
        var subagents = RunningSubagents()
        func feed(_ event: HookEvent, _ json: String) { subagents.handle(event, payload: Fixtures.payload(json)) }
        feed(.subagentStart, #"{"session_id":"s1","agent_id":"site","agent_type":"designer"}"#)
        feed(.postToolUse, #"{"session_id":"s1","tool_name":"Agent","tool_input":{"description":"Site 2.0 designer, round 4"},"tool_response":{"agentId":"site","description":"Site 2.0 designer, round 4"}}"#)
        feed(.postToolUse, #"{"session_id":"s1","agent_id":"site","agent_type":"designer","tool_name":"Bash","tool_response":{"backgroundTaskId":"b9"}}"#)
        feed(.subagentStop, #"{"session_id":"s1","agent_id":"site","agent_type":"designer","background_tasks":[{"id":"b9","type":"shell","status":"running"}]}"#)

        let tasks = #"[\#(Self.backgroundAgent),\#(Self.backgroundShell),{"id":"b9","type":"shell","status":"running","description":"sleep 400"}]"#
        let alone = try #require(FinishedSession(stopPayload: Self.stop(tasks: tasks)))
        #expect(alone.updateLine == "Claude Code replied · 1 agent and 2 background tasks still working")

        let notice = try #require(FinishedSession(stopPayload: Self.stop(tasks: tasks), subagents: subagents))
        #expect(notice.updateLine == "Claude Code replied · 2 agents and 1 background task still working")
        #expect(
            notice.backgroundWork?.namedPhrase
                == "2 agents and 1 background task still working: Review the diff · Site 2.0 designer, round 4 (waiting on 1 shell)")
        // The waiting agent's shell is its work, on its own row: never a task row too.
        #expect(notice.backgroundWork?.listedTasks == [Self.listedShell])
        #expect(subagents.rows(for: notice).map(\.name) == ["designer", "Explore", "Bash"])
        #expect(subagents.rows(for: notice).map(\.kind) == [.agent, .agent, .task])

        // Its shell is not listed any more: it does not count.
        let over = try #require(FinishedSession(stopPayload: Self.stop(tasks: "[\(Self.backgroundShell)]"), subagents: subagents))
        #expect(over.kind == .update(BackgroundWork(tasks: 1, listedTasks: [Self.listedShell])))
    }

    @Test("An agent without a task goes by its type; one without either only counts")
    func namedPhrase() throws {
        let tasks = #"[{"id":"a","type":"subagent","agent_type":"Explore"},{"id":"t","type":"teammate"}]"#
        let work = try #require(BackgroundWork(stopPayload: Self.stop(tasks: tasks)))
        #expect(work.namedPhrase == "2 agents still working: Explore · +1 more")
        #expect(BackgroundWork(agents: 2).namedPhrase == "2 agents still working")
        #expect(BackgroundWork().namedPhrase == nil)
    }

    @Test("Agents and other tasks together, in plain words")
    func mixedPhrase() {
        #expect(BackgroundWork(agents: 1, tasks: 2).phrase == "1 agent and 2 background tasks still working")
        #expect(BackgroundWork(agents: 1).phrase == "1 agent still working")
        #expect(BackgroundWork().phrase == nil)
    }

    @Test("An ending agent leaves the work: by its listed ID, else one listed without an ID, else one counted unnamed")
    func endingAgent() {
        let work = BackgroundWork(
            agents: 4, tasks: 1, agentNames: ["Review the diff", "Explore"],
            listedAgents: [Self.listedAgent, .init(id: nil, type: "Explore", description: nil)])
        let byID = work.endingAgent("a1")
        #expect(byID == BackgroundWork(agents: 3, tasks: 1, agentNames: ["Explore"], listedAgents: [.init(id: nil, type: "Explore", description: nil)]))
        let withoutID = byID?.endingAgent("zz")
        #expect(withoutID == BackgroundWork(agents: 2, tasks: 1))
        let unnamed = withoutID?.endingAgent(nil)
        #expect(unnamed == BackgroundWork(agents: 1, tasks: 1))
        #expect(BackgroundWork(agents: 1, listedAgents: [Self.listedAgent]).endingAgent("other") == nil)
        #expect(BackgroundWork(tasks: 2).endingAgent(nil) == nil)
    }

    @Test("The last agent's end turns the update into a finish, without the reply written while agents ran")
    func allAgentsDone() {
        var sessions = FinishedSessions()
        var update = FinishedSession(
            sessionID: "u", cwd: "/p/sub", finishedAt: Date(timeIntervalSince1970: 0),
            kind: .update(BackgroundWork(agents: 2, tasks: 0, listedAgents: [Self.listedAgent])),
            summary: "Three agents are on it.", branch: "main")
        update.startFolder = "/p"
        sessions.record(update)
        sessions.record(FinishedSession(sessionID: "d", cwd: "/p"))
        let first = sessions.agentEnded(sessionID: "u", agentID: "a1")
        #expect(first?.isUpdate == true && first?.updateLine == "Claude Code replied · 1 agent still working")
        let now = Date(timeIntervalSince1970: 100)
        let last = sessions.agentEnded(sessionID: "u", agentID: nil, now: now)
        #expect(last?.kind == .finished)
        #expect(last?.summary == FinishedSessions.allAgentsDone)
        #expect(last?.finishedAt == now && last?.branch == "main" && last?.projectName == "p")
        #expect(sessions.finishedItems.count == 2 && sessions.updateItems.isEmpty)
        let again = sessions.agentEnded(sessionID: "u", agentID: "a1")
        let finished = sessions.agentEnded(sessionID: "d", agentID: "a1")
        #expect(again == nil && finished == nil)
        #expect(sessions.items.first { $0.sessionID == "d" }?.kind == .finished)
    }

    // As Claude Code 2.1.346 sends it (captured from a real session): a shell and an agent.
    static let realStop = #"[{"id":"bzmcf3fg9","type":"shell","status":"running","description":"Wait two minutes for the probe","command":"sleep 120"},{"id":"a6f0","type":"subagent","status":"running","description":"Probe helper","agent_type":"general-purpose"}]"#

    @Test("Every running background task is listed for its own row: what it is for, its command")
    func listedTasks() throws {
        let work = try #require(BackgroundWork(stopPayload: Self.stop(tasks: Self.realStop)))
        #expect(work.agents == 1 && work.tasks == 1)
        #expect(work.listedTasks == [
            .init(id: "bzmcf3fg9", type: "shell", description: "Wait two minutes for the probe", command: "sleep 120"),
        ])
        // A description keeps its first line; a command stays whole, made inert, bounded.
        let long = String(repeating: "x", count: 500)
        let messy = try #require(BackgroundWork(stopPayload: Self.stop(
            tasks: #"[{"id":"b","type":"shell","status":"running","command":"make test\nmake lint \#(long)"}]"#)))
        let command = try #require(messy.listedTasks.first?.command)
        // The whole command for the hover (the row shows its first line), cut at the limit.
        #expect(command.hasPrefix("make test\nmake lint xxx") && command.hasSuffix("…"))
        #expect(messy.listedTasks.first?.description == nil)
        let wide = try #require(BackgroundWork(stopPayload: Self.stop(
            tasks: #"[{"id":"b","type":"shell","status":"running","command":"\#(long)"}]"#)))
        #expect((wide.listedTasks.first?.command?.count ?? 0) <= BackgroundWork.maxTaskTextLength + 1)
    }

    @Test("Nothing running, only ended tasks, or no background_tasks at all: finished", arguments: ["[]", "[\(endedShell)]", nil] as [String?])
    func finishedWhenNothingRuns(tasks: String?) throws {
        let notice = try #require(FinishedSession(stopPayload: Self.stop(tasks: tasks)))
        #expect(notice.kind == .finished)
        #expect(notice.updateLine == nil)
    }

    @Test("A teammate counts as an agent; an unknown task type as a background task")
    func taskTypes() throws {
        let tasks = #"[{"id":"t","type":"teammate","status":"running"},{"id":"m","type":"MCP task"},{"id":"w","type":"workflow","status":"pending"}]"#
        let work = try #require(BackgroundWork(stopPayload: Self.stop(tasks: tasks)))
        #expect(work == BackgroundWork(
            agents: 1, tasks: 2, listedAgents: [.init(id: "t", type: nil, description: nil)],
            listedTasks: [
                .init(id: "m", type: "MCP task", description: nil, command: nil),
                .init(id: "w", type: "workflow", description: nil, command: nil),
            ]))
    }

    // Claude Code's watch on an artifact the session published, as the Stop
    // payload lists it (type "monitor", lives as long as the session).
    static let artifactWatch = #"{"id":"w1","type":"monitor","status":"running","description":"live updates for artifact https://claude.ai/artifact/abc"}"#

    @Test("Claude Code's own artifact watch is not work: the turn is finished")
    func artifactWatchIsNotWork() throws {
        let notice = try #require(FinishedSession(stopPayload: Self.stop(tasks: "[\(Self.artifactWatch)]")))
        #expect(notice.kind == .finished)
        #expect(notice.updateLine == nil)
    }

    @Test("Real work beside the artifact watch still makes an update, counting only the work")
    func artifactWatchBesideWork() throws {
        let ambient = #"{"id":"x","type":"monitor","status":"running","description":"ci","ambient":true}"#
        let monitor = #"{"id":"m","type":"monitor","status":"running","description":"watch the deploy log"}"#
        let tasks = "[\(Self.artifactWatch),\(ambient),\(monitor),\(Self.backgroundAgent)]"
        let work = try #require(BackgroundWork(stopPayload: Self.stop(tasks: tasks)))
        #expect(work == BackgroundWork(
            agents: 1, tasks: 1, agentNames: ["Review the diff"], listedAgents: [Self.listedAgent],
            listedTasks: [.init(id: "m", type: "monitor", description: "watch the deploy log", command: nil)]))
    }

    @Test("The real finish replaces the session's update: one notice per session")
    func finishReplacesUpdate() throws {
        var feed = FinishedSessions()
        feed.record(try #require(FinishedSession(stopPayload: Self.stop(tasks: "[\(Self.backgroundAgent)]"))))
        feed.record(FinishedSession(sessionID: "other", cwd: "/p/other"))
        #expect(feed.updateItems.map(\.sessionID) == ["s1"])
        #expect(feed.finishedItems.map(\.sessionID) == ["other"])

        feed.record(try #require(FinishedSession(stopPayload: Self.stop(tasks: "[]"))))
        #expect(feed.count == 2)
        #expect(feed.updateItems.isEmpty)
        #expect(feed.finishedItems.map(\.sessionID) == ["s1", "other"])
    }

    @Test("A new prompt clears an update like a finished notice")
    func promptClearsUpdate() throws {
        var feed = FinishedSessions()
        feed.record(try #require(FinishedSession(stopPayload: Self.stop(tasks: "[\(Self.backgroundShell)]"))))
        feed.handle(.userPromptSubmit, sessionID: "s1", agentID: nil)
        #expect(feed.isEmpty)
    }
}

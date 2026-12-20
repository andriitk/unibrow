import Foundation
import Testing
@testable import UnibrowCore

@Suite("Running subagents")
struct RunningSubagentsTests {
    private static func payload(session: String = "s1", agent: String? = nil, type: String? = nil, extra: [String: JSONValue] = [:]) -> HookPayload {
        var object: [String: JSONValue] = ["session_id": .string(session)]
        if let agent { object["agent_id"] = .string(agent) }
        if let type { object["agent_type"] = .string(type) }
        object.merge(extra) { $1 }
        return HookPayload(raw: .object(object))
    }

    private static func started(_ ids: [String], session: String = "s1", type: String = "Explore", at date: Date = .now) -> RunningSubagents {
        var agents = RunningSubagents()
        for id in ids {
            agents.handle(.subagentStart, payload: payload(session: session, agent: id, type: type), now: date)
        }
        return agents
    }

    private static func request(agent: String?, type: String?, session: String = "s1") -> PendingRequest {
        var request = PendingRequest(sessionID: session, cwd: "/p", toolName: "Bash", toolInput: .object([:]))
        request.agentID = agent
        request.agentType = type
        return request
    }

    @Test("An update lists every working agent as a row: type with its number, task, start, running or waiting on a shell")
    func rowsPerAgent() {
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var agents = RunningSubagents()
        agents.handle(.subagentStart, payload: Self.payload(agent: "a", type: "general-purpose"), now: start)
        agents.handle(.subagentStart, payload: Self.payload(agent: "b", type: "general-purpose"), now: start + 5)
        agents.handle(.subagentStart, payload: Self.payload(agent: "v", type: "video-producer"), now: start + 9)
        agents.handle(.postToolUse, payload: Self.payload(extra: [
            "tool_name": .string("Agent"),
            "tool_response": .object(["agentId": .string("v"), "description": .string("Promo video")]),
        ]))
        agents.handle(.postToolUse, payload: Self.payload(agent: "b", type: "general-purpose", extra: [
            "tool_name": .string("Bash"),
            "tool_response": .object(["backgroundTaskId": .string("sh1")]),
        ]))
        agents.handle(.subagentStop, payload: Self.payload(agent: "b", type: "general-purpose", extra: [
            "background_tasks": .array([.object(["id": .string("sh1"), "type": .string("shell"), "status": .string("running")])]),
        ]))

        let rows = agents.rows(sessionID: "s1")
        #expect(rows.map(\.id) == ["a", "b", "v"])
        #expect(rows.map(\.name) == ["general-purpose #1", "general-purpose #2", "video-producer"])
        #expect(rows.map(\.description) == [nil, nil, "Promo video"])
        #expect(rows.map(\.startedAt) == [start, start + 5, start + 9] as [Date?])
        #expect(rows.map(\.isRunning) == [true, false, true])
        #expect(rows[1].waitingNote == "waiting on 1 shell")
        #expect(agents.rows(sessionID: "other").isEmpty)
    }

    @Test("An update names the agents this app never saw start: as listed, else one 'agent' row per agent counted")
    func rowsForUpdateStartedBeforeTheApp() throws {
        var agents = RunningSubagents()
        agents.handle(.subagentStart, payload: Self.payload(agent: "seen", type: "designer"))
        func update(_ tasks: String) throws -> FinishedSession {
            let stop = try HookPayload(data: Data("""
            {"session_id":"s1","cwd":"/p","hook_event_name":"Stop","background_tasks":\(tasks)}
            """.utf8))
            return try #require(FinishedSession(stopPayload: stop, subagents: agents))
        }

        // The app restarted after the parent started its agent: only the Stop knows it.
        let listed = try update(#"[{"id":"seen","type":"subagent","status":"running"},{"id":"late","type":"subagent","status":"running","description":"Notch hover strip"}]"#)
        let rows = agents.rows(for: listed)
        #expect(rows.map(\.id) == ["seen", "late"])
        #expect(rows.map(\.name) == ["designer", "agent"])
        #expect(rows.map(\.description) == [nil, "Notch hover strip"])
        #expect(rows[1].startedAt == nil)
        #expect(rows[1].isRunning)

        // Counted but unnamed: still one row each.
        var other = RunningSubagents()
        let stop = try HookPayload(data: Data(#"{"session_id":"s2","cwd":"/p","hook_event_name":"Stop","background_tasks":[{"type":"subagent","status":"running"},{"type":"subagent","status":"running","agent_type":"Explore"}]}"#.utf8))
        let notice = try #require(FinishedSession(stopPayload: stop, subagents: other))
        #expect(other.rows(for: notice).map(\.name) == ["agent", "Explore"])
        other.removeAll()

        // A finished session lists only the agents seen.
        #expect(agents.rows(for: FinishedSession(sessionID: "s1", cwd: "/p")).map(\.id) == ["seen"])
    }

    @Test("An update's rows: agents first, then each background task as Bash with what it is for, timed from its start")
    func taskRows() throws {
        let start = Date(timeIntervalSinceReferenceDate: 5_000)
        var agents = RunningSubagents()
        agents.handle(.subagentStart, payload: Self.payload(agent: "a1", type: "designer"), now: start)
        agents.handle(.postToolUse, payload: Self.payload(extra: [
            "tool_name": .string("Bash"),
            "tool_response": .object(["backgroundTaskId": .string("b1")]),
        ]), now: start + 3)
        let stop = try HookPayload(data: Data(#"""
        {"session_id":"s1","cwd":"/p","hook_event_name":"Stop","background_tasks":[
         {"id":"b1","type":"shell","status":"running","description":"Wait two minutes","command":"sleep 120"},
         {"id":"b2","type":"shell","status":"running","command":"tail -f log"},
         {"id":"m1","type":"monitor","status":"running","description":"watch the deploy"},
         {"id":"a1","type":"subagent","status":"running","agent_type":"designer"}]}
        """#.utf8))
        let notice = try #require(FinishedSession(stopPayload: stop, subagents: agents))
        let rows = agents.rows(for: notice)
        #expect(rows.map(\.kind) == [.agent, .task, .task, .task])
        #expect(rows.map(\.name) == ["designer", "Bash", "Bash", "monitor"])
        #expect(rows.map(\.description) == [nil, "Wait two minutes", "tail -f log", "watch the deploy"])
        #expect(rows[1].command == "sleep 120")
        // Without a description the row shows the command; its purpose stays unknown.
        #expect(rows.map(\.purpose) == [nil, "Wait two minutes", nil, "watch the deploy"])
        #expect(rows[1].startedAt == start + 3)
        #expect(rows[2].startedAt == nil)
        let allRunning = rows.allSatisfy { $0.isRunning }
        #expect(allRunning)
        #expect(notice.backgroundWork?.total == rows.count)
    }

    @Test("A task's purpose is never its command, also not the first line of it", arguments: [
        (#""description":"make test","command":"make test""#, nil),
        (#""description":"export TOKEN=x\nmake test","command":"export TOKEN=x\nmake test""#, nil),
        (#""command":"make test""#, nil),
        (#""description":"Run the tests","command":"make test""#, "Run the tests"),
        (#""description":"Run the tests""#, "Run the tests"),
    ] as [(String, String?)])
    func taskPurpose(fields: String, purpose: String?) throws {
        let stop = try HookPayload(data: Data(
            #"{"session_id":"s1","cwd":"/p","hook_event_name":"Stop","background_tasks":[{"id":"b1","type":"shell",\#(fields)}]}"#.utf8))
        let rows = RunningSubagents().rows(for: try #require(FinishedSession(stopPayload: stop)))
        #expect(rows.map(\.purpose) == [purpose])
    }

    @Test("A card names the subagent's type; a number appears once a second of that type starts")
    func labelNumbersByStartOrder() {
        var agents = Self.started(["a"], type: "general-purpose")
        #expect(agents.label(for: Self.request(agent: "a", type: "general-purpose")) == .init(type: "general-purpose"))
        #expect(agents.label(for: Self.request(agent: "a", type: "general-purpose"))?.name == "general-purpose")

        agents.handle(.subagentStart, payload: Self.payload(agent: "x", type: "Explore"))
        agents.handle(.subagentStart, payload: Self.payload(agent: "b", type: "general-purpose"))
        agents.handle(.subagentStart, payload: Self.payload(agent: "c", type: "general-purpose"))

        #expect(agents.label(for: Self.request(agent: "a", type: "general-purpose"))?.number == 1)
        #expect(agents.label(for: Self.request(agent: "b", type: "general-purpose"))?.name == "general-purpose #2")
        #expect(agents.label(for: Self.request(agent: "c", type: "general-purpose"))?.number == 3)
        // The only one of its type, and another session's agents, carry no number.
        #expect(agents.label(for: Self.request(agent: "x", type: "Explore")) == .init(type: "Explore"))
        agents.handle(.subagentStart, payload: Self.payload(session: "s2", agent: "z", type: "general-purpose"))
        #expect(agents.label(for: Self.request(agent: "z", type: "general-purpose", session: "s2"))?.number == nil)
    }

    @Test("A number is for the life of the session: stops, resumes and turn ends do not renumber")
    func labelNumbersAreStable() {
        var agents = Self.started(["a", "b", "c"], type: "general-purpose")
        agents.handle(.subagentStop, payload: Self.payload(agent: "a"))
        agents.handle(.subagentStart, payload: Self.payload(agent: "b", type: "general-purpose"))
        agents.handle(.stop, payload: Self.payload(extra: ["background_tasks": .array([])]))
        agents.removeExpired(now: .now.addingTimeInterval(RunningSubagents.maxAge + 1))
        #expect(agents.count(sessionID: "s1") == 0)

        #expect(agents.label(for: Self.request(agent: "a", type: "general-purpose"))?.number == 1)
        #expect(agents.label(for: Self.request(agent: "b", type: "general-purpose"))?.number == 2)
        #expect(agents.label(for: Self.request(agent: "c", type: "general-purpose"))?.number == 3)
        agents.handle(.subagentStart, payload: Self.payload(agent: "d", type: "general-purpose"))
        #expect(agents.label(for: Self.request(agent: "d", type: "general-purpose"))?.number == 4)

        agents.handle(.sessionEnd, payload: Self.payload())
        #expect(agents.label(for: Self.request(agent: "b", type: "general-purpose")) == .init(type: "general-purpose"))
    }

    @Test("The main agent has no label; an unknown subagent gets its type alone; the type is made inert")
    func labelWithoutAStart() {
        let agents = Self.started(["a", "b"], type: "general-purpose")
        #expect(agents.label(for: Self.request(agent: nil, type: nil)) == nil)
        #expect(agents.label(for: Self.request(agent: "a", type: nil)) == nil)
        #expect(agents.label(for: Self.request(agent: "a", type: "")) == nil)
        #expect(agents.label(for: Self.request(agent: "never-started", type: "general-purpose")) == .init(type: "general-purpose"))
        #expect(agents.label(for: Self.request(agent: nil, type: "general-purpose")) == .init(type: "general-purpose"))
        // Started as one type, asking as another: no number that belongs to a different count.
        #expect(agents.label(for: Self.request(agent: "a", type: "Explore")) == .init(type: "Explore"))

        let hostile = "review\u{1B}[31m\nsecond line"
        var odd = RunningSubagents()
        odd.handle(.subagentStart, payload: Self.payload(agent: "h1", type: hostile))
        odd.handle(.subagentStart, payload: Self.payload(agent: "h2", type: hostile))
        let label = odd.label(for: Self.request(agent: "h2", type: hostile))
        // One line, the escape character shown as text.
        #expect(label?.type == #"review\u{1B}[31m …"#)
        #expect(label?.number == 2)
    }

    @Test("Numbers are bounded: the oldest subagents lose theirs, the others keep them")
    func labelNumbersAreBounded() {
        var agents = RunningSubagents()
        let total = RunningSubagents.maxNumberedPerSession + 2
        for index in 1...total {
            agents.handle(.subagentStart, payload: Self.payload(agent: "a\(index)", type: "general-purpose"))
        }
        #expect(agents.label(for: Self.request(agent: "a1", type: "general-purpose"))?.number == nil)
        #expect(agents.label(for: Self.request(agent: "a3", type: "general-purpose"))?.number == 3)
        #expect(agents.label(for: Self.request(agent: "a\(total)", type: "general-purpose"))?.number == total)

        // More types than are counted: the extra ones get no number.
        var types = RunningSubagents()
        for index in 0..<RunningSubagents.maxNumberedTypes {
            types.handle(.subagentStart, payload: Self.payload(agent: "t\(index)", type: "type\(index)"))
        }
        types.handle(.subagentStart, payload: Self.payload(agent: "e1", type: "extra"))
        types.handle(.subagentStart, payload: Self.payload(agent: "e2", type: "extra"))
        #expect(types.label(for: Self.request(agent: "e2", type: "extra")) == .init(type: "extra"))

        // More sessions than are kept: the least recently used one is forgotten.
        var sessions = RunningSubagents()
        for index in 0...RunningSubagents.maxSessions {
            for agent in ["a", "b"] {
                sessions.handle(.subagentStart, payload: Self.payload(session: "s\(index)", agent: agent, type: "Plan"))
            }
        }
        #expect(sessions.label(for: Self.request(agent: "b", type: "Plan", session: "s0"))?.number == nil)
        #expect(sessions.label(for: Self.request(agent: "b", type: "Plan", session: "s1"))?.number == 2)
    }

    @Test("Start and stop by agent_id, per session")
    func startStop() {
        var agents = Self.started(["a", "b"])
        agents.handle(.subagentStart, payload: Self.payload(session: "s2", agent: "c", type: "Plan"))
        #expect(agents.count(sessionID: "s1") == 2)
        #expect(agents.count(sessionID: "s2") == 1)

        let stoppedA = agents.handle(.subagentStop, payload: Self.payload(agent: "a"))
        #expect(stoppedA)
        #expect(agents.agents(sessionID: "s1").map(\.id) == ["b"])
        // The same agent_id in another session is a different agent.
        let stoppedOtherSession = agents.handle(.subagentStop, payload: Self.payload(agent: "c"))
        #expect(!stoppedOtherSession)
        #expect(agents.count(sessionID: "s2") == 1)
    }

    @Test("A duplicate start is one agent; a stop without a start changes nothing")
    func duplicatesAndStrays() {
        var agents = Self.started(["a", "a"])
        #expect(agents.count(sessionID: "s1") == 1)
        let strayStop = agents.handle(.subagentStop, payload: Self.payload(agent: "zzz"))
        #expect(!strayStop)
        let stopWithoutID = agents.handle(.subagentStop, payload: Self.payload())
        #expect(!stopWithoutID)
        let emptyStart = agents.handle(.subagentStart, payload: Self.payload(agent: ""))
        #expect(!emptyStart)
        let startWithoutSession = agents.handle(.subagentStart, payload: HookPayload(raw: .object(["agent_id": .string("x")])))
        #expect(!startWithoutSession)
        #expect(agents.count(sessionID: "s1") == 1)
    }

    @Test("Each session is capped, oldest dropped first; so is the number of sessions")
    func caps() {
        let ids = (0..<(RunningSubagents.maxPerSession + 5)).map { "a\($0)" }
        let agents = Self.started(ids)
        #expect(agents.count(sessionID: "s1") == RunningSubagents.maxPerSession)
        #expect(agents.agents(sessionID: "s1").first?.id == "a5")

        var many = RunningSubagents()
        let start = Date()
        for index in 0..<(RunningSubagents.maxSessions + 10) {
            many.handle(.subagentStart, payload: Self.payload(session: "s\(index)", agent: "a"), now: start.addingTimeInterval(Double(index)))
        }
        #expect(many.sessions.count == RunningSubagents.maxSessions)
        // The quietest sessions went first.
        #expect(many.count(sessionID: "s0") == 0)
        #expect(many.count(sessionID: "s\(RunningSubagents.maxSessions + 9)") == 1)
    }

    @Test("Agents not heard from for maxAge expire; activity keeps them")
    func expiry() {
        let start = Date()
        var agents = Self.started(["old", "busy"], at: start)
        let later = start.addingTimeInterval(RunningSubagents.maxAge - 60)
        // A tool call from inside "busy" refreshes it.
        agents.handle(.postToolUse, payload: Self.payload(agent: "busy"), now: later)
        agents.removeExpired(now: start.addingTimeInterval(RunningSubagents.maxAge + 1))
        #expect(agents.agents(sessionID: "s1").map(\.id) == ["busy"])
        agents.removeExpired(now: later.addingTimeInterval(RunningSubagents.maxAge + 1))
        #expect(agents.sessions.isEmpty)
    }

    @Test("SessionEnd clears the session")
    func sessionEnd() {
        var agents = Self.started(["a", "b"])
        agents.handle(.subagentStart, payload: Self.payload(session: "s2", agent: "c"))
        let ended = agents.handle(.sessionEnd, payload: Self.payload())
        #expect(ended)
        #expect(agents.count(sessionID: "s1") == 0)
        #expect(agents.count(sessionID: "s2") == 1)
    }

    @Test("Background agents outlive a turn: a new prompt or a plain Stop keeps them", arguments: [
        HookEvent.userPromptSubmit, .stop, .stopFailure, .permissionRequest, .notification,
    ])
    func turnEventsKeep(event: HookEvent) {
        var agents = Self.started(["a", "b"])
        agents.handle(event, payload: Self.payload())
        #expect(agents.count(sessionID: "s1") == 2)
    }

    @Test("Stop with background_tasks drops agents it no longer lists", arguments: [HookEvent.stop, .stopFailure])
    func stopReconciles(event: HookEvent) {
        let shell: JSONValue = .object(["id": .string("t1"), "type": .string("shell"), "status": .string("running")])
        let subagent: JSONValue = .object(["id": .string("t2"), "type": .string("subagent"), "status": .string("running")])

        var agents = Self.started(["a", "b", "c"])
        agents.handle(event, payload: Self.payload(extra: ["background_tasks": .array([shell, subagent])]))
        // One subagent still running: the newest is kept.
        #expect(agents.agents(sessionID: "s1").map(\.id) == ["c"])

        agents.handle(event, payload: Self.payload(extra: ["background_tasks": .array([shell])]))
        #expect(agents.count(sessionID: "s1") == 0)
    }

    @Test("The badge names agents by type until their task is known, escaped; the help has every agent")
    func badge() throws {
        var agents = RunningSubagents()
        #expect(agents.badge(sessionID: "s1") == nil)
        agents.handle(.subagentStart, payload: Self.payload(agent: "a", type: "Explore"))
        #expect(agents.badge(sessionID: "s1") == RunningSubagents.Badge(count: "1 agent", names: "Explore", help: "1 subagent working: Explore"))
        agents.handle(.subagentStart, payload: Self.payload(agent: "b", type: "Explore"))
        agents.handle(.subagentStart, payload: Self.payload(agent: "c", type: "evil\u{202E}name"))
        agents.handle(.subagentStart, payload: Self.payload(agent: "d"))
        let badge = try #require(agents.badge(sessionID: "s1"))
        #expect(badge.text == "4 agents · Explore #1 · Explore #2 · evil\\u{202E}name · agent")
        #expect(badge.help == "4 subagents working: Explore #1; Explore #2; evil\\u{202E}name; agent")
    }

    // MARK: - Tasks and waiting agents (payload shapes captured from Claude Code 2.1.337)

    private static func agentCall(agent: String, description: String, session: String = "s1") -> HookPayload {
        payload(session: session, extra: [
            "tool_name": .string("Agent"),
            "tool_input": .object(["description": .string(description), "subagent_type": .string("designer")]),
            "tool_response": .object([
                "isAsync": .bool(true), "status": .string("async_launched"), "agentId": .string(agent),
                "description": .string(description),
            ]),
        ])
    }

    private static func shellStarted(_ shell: String, by agent: String, type: String = "designer") -> HookPayload {
        payload(agent: agent, type: type, extra: [
            "tool_name": .string("Bash"),
            "tool_input": .object(["command": .string("sleep 400"), "run_in_background": .bool(true)]),
            "tool_response": .object(["stdout": .string(""), "backgroundTaskId": .string(shell)]),
        ])
    }

    private static func task(_ id: String, _ type: String, description: String? = nil, status: String = "running") -> JSONValue {
        var object: [String: JSONValue] = ["id": .string(id), "type": .string(type), "status": .string(status)]
        if let description { object["description"] = .string(description) }
        return .object(object)
    }

    private static func tasks(_ list: JSONValue...) -> [String: JSONValue] { ["background_tasks": .array(list)] }

    @Test("An agent is named by the Agent call that started it, whichever of the two hooks arrives first")
    func describedByTheAgentCall() throws {
        var agents = RunningSubagents()
        // The call's PostToolUse first, then the start.
        let changed1 = agents.handle(.postToolUse, payload: Self.agentCall(agent: "a1", description: "Site 2.0 designer, round 4"))
        #expect(changed1)
        agents.handle(.subagentStart, payload: Self.payload(agent: "a1", type: "designer"))
        // The start first, then the call's PostToolUse.
        agents.handle(.subagentStart, payload: Self.payload(agent: "a2", type: "general-purpose"))
        #expect(agents.agents(sessionID: "s1").map(\.description) == ["Site 2.0 designer, round 4", nil])
        let changed2 = agents.handle(.postToolUse, payload: Self.agentCall(agent: "a2", description: "New promo video"))
        #expect(changed2)
        // The same task again changes nothing.
        let changed3 = agents.handle(.postToolUse, payload: Self.agentCall(agent: "a2", description: "New promo video"))
        #expect(!changed3)

        let badge = try #require(agents.badge(sessionID: "s1"))
        #expect(badge.text == "2 agents · Site 2.0 designer, round 4 · New promo video")
        #expect(badge.help == "2 subagents working: Site 2.0 designer, round 4 (designer); New promo video (general-purpose)")
        #expect(agents.description(sessionID: "s1", agentID: "a1") == "Site 2.0 designer, round 4")
        #expect(agents.description(sessionID: "s2", agentID: "a1") == nil)
    }

    @Test("background_tasks names the agents it lists by id, on any event that carries it")
    func describedByBackgroundTasks() {
        var agents = Self.started(["a1", "a2"])
        let listed = Self.tasks(Self.task("a1", "subagent", description: "Review the diff"), Self.task("a2", "subagent"))
        let changed4 = agents.handle(.subagentStop, payload: Self.payload(agent: "zz", type: "", extra: listed))
        #expect(changed4)
        #expect(agents.agents(sessionID: "s1").map(\.description) == ["Review the diff", nil])
    }

    @Test("A task is one escaped line of at most maxDescriptionLength characters; an empty one is no task")
    func descriptionIsMadeInert() {
        var agents = Self.started(["a1"])
        agents.handle(.postToolUse, payload: Self.agentCall(agent: "a1", description: "  "))
        #expect(agents.agents(sessionID: "s1").first?.description == nil)
        agents.handle(.postToolUse, payload: Self.agentCall(agent: "a1", description: "evil\u{202E}name\nsecond line"))
        #expect(agents.agents(sessionID: "s1").first?.description == "evil\\u{202E}name …")
        agents.handle(.postToolUse, payload: Self.agentCall(agent: "a1", description: String(repeating: "x", count: 500)))
        #expect(agents.agents(sessionID: "s1").first?.description?.count == RunningSubagents.maxDescriptionLength + 1)
    }

    @Test("A request card leads with the task; the type and number stay; the request's own task is the fallback")
    func labelCarriesTheTask() {
        var agents = Self.started(["a", "b"], type: "general-purpose")
        agents.handle(.postToolUse, payload: Self.agentCall(agent: "b", description: "New promo video"))
        let label = agents.label(for: Self.request(agent: "b", type: "general-purpose"))
        #expect(label == .init(type: "general-purpose", number: 2, description: "New promo video"))
        #expect(label?.title == "New promo video")
        #expect(label?.name == "general-purpose #2")
        #expect(agents.label(for: Self.request(agent: "a", type: "general-purpose"))?.title == "general-purpose #1")

        var carried = Self.request(agent: "never-seen", type: "designer")
        carried.agentDescription = "Site designer"
        #expect(RunningSubagents().label(for: carried) == .init(type: "designer", description: "Site designer"))
    }

    @Test("Descriptions are bounded per session: the oldest go first")
    func descriptionsAreBounded() {
        var agents = RunningSubagents()
        for index in 0...RunningSubagents.maxNumberedPerSession {
            agents.handle(.postToolUse, payload: Self.agentCall(agent: "a\(index)", description: "task \(index)"))
        }
        #expect(agents.description(sessionID: "s1", agentID: "a0") == nil)
        #expect(agents.description(sessionID: "s1", agentID: "a1") == "task 1")
        agents.handle(.sessionEnd, payload: Self.payload())
        #expect(agents.description(sessionID: "s1", agentID: "a1") == nil)
    }

    // The owner's case, as Claude Code 2.1.337 sent it: two background agents; one starts a background shell and
    // ends its turn ("waiting on 1 shell" in Claude Code), the other keeps working.
    @Test("An agent that ended its turn while its own background shell runs is waiting, and still counts")
    func waitingOnItsShell() throws {
        var agents = RunningSubagents()
        agents.handle(.postToolUse, payload: Self.agentCall(agent: "slow", description: "Slow counter"))
        agents.handle(.subagentStart, payload: Self.payload(agent: "slow", type: "general-purpose"))
        agents.handle(.postToolUse, payload: Self.agentCall(agent: "site", description: "Site 2.0 designer, round 4"))
        agents.handle(.subagentStart, payload: Self.payload(agent: "site", type: "designer"))
        let both = [Self.task("slow", "subagent", description: "Slow counter"), Self.task("site", "subagent", description: "Site 2.0 designer, round 4")]
        agents.handle(.stop, payload: Self.payload(extra: ["background_tasks": .array(both)]))
        #expect(agents.count(sessionID: "s1") == 2)

        // The shell's PostToolUse ties it to the agent; the agent's own stop still lists itself and the shell.
        agents.handle(.postToolUse, payload: Self.shellStarted("b29", by: "site"))
        let shell = Self.task("b29", "shell", description: "sleep 400")
        let changed5 = agents.handle(.subagentStop, payload: Self.payload(agent: "site", type: "designer", extra: ["background_tasks": .array(both + [shell])]))
        #expect(changed5)
        #expect(agents.count(sessionID: "s1") == 2)
        #expect(agents.waiting(sessionID: "s1").map(\.id) == ["site"])
        var badge = try #require(agents.badge(sessionID: "s1"))
        #expect(badge.text == "2 agents · Slow counter · Site 2.0 designer, round 4 (waiting on 1 shell)")
        #expect(badge.help == "2 subagents working: Slow counter (general-purpose); Site 2.0 designer, round 4 (designer, waiting on 1 shell)")

        // The next turn end lists the other agent and the shell, not the waiting agent: both stay.
        agents.handle(.stop, payload: Self.payload(extra: Self.tasks(Self.task("slow", "subagent"), shell)))
        #expect(agents.agents(sessionID: "s1").map(\.id) == ["slow", "site"])
        // The other agent ends; a turn end that lists only the shell keeps the waiting one.
        agents.handle(.subagentStop, payload: Self.payload(agent: "slow", type: "general-purpose", extra: Self.tasks(Self.task("slow", "subagent"), shell)))
        agents.handle(.stop, payload: Self.payload(extra: Self.tasks(shell)))
        badge = try #require(agents.badge(sessionID: "s1"))
        #expect(badge.text == "1 agent · Site 2.0 designer, round 4 (waiting on 1 shell)")

        // The shell ends: Claude Code starts the same agent again, and it runs.
        agents.handle(.subagentStart, payload: Self.payload(agent: "site", type: "designer"))
        #expect(agents.waiting(sessionID: "s1").isEmpty)
        #expect(agents.count(sessionID: "s1") == 1)
        // Its last stop lists itself and no shell of its own: gone.
        agents.handle(.subagentStop, payload: Self.payload(agent: "site", type: "designer", extra: Self.tasks(Self.task("site", "subagent"))))
        #expect(agents.count(sessionID: "s1") == 0)
    }

    @Test("A waiting agent goes when background_tasks no longer lists its shell, or lists it as ended")
    func waitingEndsWithTheShell() {
        func waiting() -> RunningSubagents {
            var agents = Self.started(["site"], type: "designer")
            agents.handle(.postToolUse, payload: Self.shellStarted("b29", by: "site"))
            agents.handle(.subagentStop, payload: Self.payload(agent: "site", type: "designer", extra: Self.tasks(Self.task("b29", "shell"))))
            return agents
        }
        var agents = waiting()
        #expect(agents.count(sessionID: "s1") == 1)
        // A payload without background_tasks says nothing.
        agents.handle(.stop, payload: Self.payload())
        #expect(agents.count(sessionID: "s1") == 1)
        let changed6 = agents.handle(.stop, payload: Self.payload(extra: Self.tasks(Self.task("other", "shell"))))
        #expect(changed6)
        #expect(agents.count(sessionID: "s1") == 0)

        agents = waiting()
        agents.handle(.subagentStop, payload: Self.payload(agent: "zz", type: "", extra: Self.tasks(Self.task("b29", "shell", status: "completed"))))
        #expect(agents.count(sessionID: "s1") == 0)
    }

    @Test("Without a listed shell of its own a stopped agent is gone, as before")
    func stopWithoutAShell() {
        // A shell it started that already ended.
        var agents = Self.started(["site"], type: "designer")
        agents.handle(.postToolUse, payload: Self.shellStarted("b29", by: "site"))
        agents.handle(.subagentStop, payload: Self.payload(agent: "site", type: "designer", extra: Self.tasks(Self.task("site", "subagent"))))
        #expect(agents.count(sessionID: "s1") == 0)
        // Someone else's shell (the payload names no owner, so only the agent's own PostToolUse counts).
        agents = Self.started(["site"], type: "designer")
        agents.handle(.subagentStop, payload: Self.payload(agent: "site", type: "designer", extra: Self.tasks(Self.task("b29", "shell"))))
        #expect(agents.count(sessionID: "s1") == 0)
        // An older Claude Code: a shell was started, but the stop carries no background_tasks.
        agents = Self.started(["site"], type: "designer")
        agents.handle(.postToolUse, payload: Self.shellStarted("b29", by: "site"))
        agents.handle(.subagentStop, payload: Self.payload(agent: "site", type: "designer"))
        #expect(agents.count(sessionID: "s1") == 0)
    }

    @Test("A turn end keeps the agents background_tasks lists by id, not just the newest")
    func stopKeepsListedAgents() {
        var agents = Self.started(["a", "b", "c"])
        agents.handle(.stop, payload: Self.payload(extra: Self.tasks(Self.task("a", "subagent"))))
        #expect(agents.agents(sessionID: "s1").map(\.id) == ["a"])
    }

    @Test("A long list of names ends in +N more; the first name always shows")
    func namesList() {
        #expect(RunningSubagents.list(["One", "Two"]) == "One · Two")
        #expect(RunningSubagents.list(["One", "Two", "Three"], limit: 12) == "One · Two · +1 more")
        #expect(RunningSubagents.list([String(repeating: "x", count: 40), "Two"], limit: 12) == String(repeating: "x", count: 40) + " · +1 more")
        #expect(RunningSubagents.list(["One"], unnamed: 2) == "One · +2 more")
    }
}

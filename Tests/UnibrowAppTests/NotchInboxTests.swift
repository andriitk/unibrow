import Darwin
import Foundation
@testable import UnibrowApp
import Testing
import UnibrowCore
import UnibrowNotchUI

/// Every way a request or notice leaves the notch, through the real socket and a fake hook client.
@MainActor
@Suite("Notch inbox", .serialized)
struct NotchInboxTests {
    /// A real server on a temp socket, its events fed to an inbox the way `NotchModel` feeds them.
    @MainActor
    final class Rig {
        let path = "/tmp/ubi-\(getpid())-\(UInt32.random(in: 0...UInt32.max))/s.sock"
        let server: ApprovalServer
        let inbox: NotchInbox
        var accepting = true
        var closed: [UUID] = []
        var arrivals: [NotchInbox.Arrival] = []
        private var pump: Task<Void, Never>?

        init(
            arrivalTime: @escaping () -> Date = Date.init, taskOutputs: URL = URL(filePath: "/nonexistent")
        ) throws {
            server = ApprovalServer(path: path)
            inbox = NotchInbox(server: server, arrivalTime: arrivalTime, taskOutputs: taskOutputs)
            try server.start()
            inbox.onRequestClosed = { [weak self] in self?.closed.append($0.id) }
            pump = Task { [weak self, events = server.events] in
                for await event in events {
                    guard let self else { return }
                    if let arrival = self.inbox.receive(event, accepting: self.accepting) {
                        self.arrivals.append(arrival)
                    }
                }
            }
        }

        func tearDown() {
            pump?.cancel()
            server.stop()
            unlink(path)
            rmdir((path as NSString).deletingLastPathComponent)
        }

        /// Connects like a hook and sends `message`.
        func send(_ message: HookMessage) throws -> Int32 {
            let client = try UnixSocket.connect(path: path)
            try UnixSocket.writeAll(try WireProtocol.frame(message), to: client)
            return client
        }

        /// Sends an event that waits for no answer.
        func post(_ message: HookMessage) async throws {
            let before = arrivals.count
            close(try send(message))
            #expect(await NotchInboxTests.eventually { self.arrivals.count == before + 1 })
        }

        /// Sends a decision request and waits until it is on the list.
        func request(_ message: HookMessage) async throws -> (hook: Int32, request: PendingRequest) {
            let count = inbox.queue.count
            let hook = try send(message)
            #expect(await NotchInboxTests.eventually { self.inbox.queue.count == count + 1 })
            return (hook, try #require(inbox.queue.requests.last))
        }
    }

    @Test("A task or an agent that started before the app has its age from Claude Code's files")
    func ageFromFiles() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ubi-tasks-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let outputs = folder.appending(path: "tmp"), transcript = folder.appending(path: "-p/s1.jsonl")
        let tasks = outputs.appending(path: "-p/s1/tasks"), agents = folder.appending(path: "-p/s1/subagents")
        for path in [tasks, agents] { try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true) }
        let hourAgo = Date(timeIntervalSince1970: (Date.now.timeIntervalSince1970 - 3600).rounded())
        func file(_ url: URL, _ date: Date) throws {
            try Data("{}".utf8).write(to: url)
            try FileManager.default.setAttributes([.creationDate: date, .modificationDate: date], ofItemAtPath: url.path)
        }
        try file(tasks.appending(path: "old.output"), hourAgo)
        try file(tasks.appending(path: "seen.output"), hourAgo)
        try file(agents.appending(path: "agent-a1.meta.json"), hourAgo)

        let rig = try Rig(taskOutputs: outputs)
        defer { rig.tearDown() }
        func message(_ event: HookEvent, _ more: [String: JSONValue]) -> HookMessage {
            let common: [String: JSONValue] = [
                "session_id": .string("s1"), "cwd": .string("/tmp/repo"), "transcript_path": .string(transcript.path),
            ]
            return HookMessage(event: event, payload: .object(common.merging(more) { $1 }))
        }
        try await rig.post(message(.postToolUse, [
            "tool_name": .string("Bash"), "tool_response": .object(["backgroundTaskId": .string("seen")]),
        ]))
        func task(_ id: String, _ type: String) -> JSONValue {
            .object(["id": .string(id), "type": .string(type), "status": .string("running")])
        }
        let stop = message(.stop, ["background_tasks": .array([
            task("a1", "subagent"), task("old", "shell"), task("seen", "shell"), task("none", "shell"),
            task("../old", "shell"),
        ])])
        try await rig.post(stop)
        let notice = try #require(
            FinishedSession(stopPayload: HookPayload(raw: stop.payload), subagents: rig.inbox.subagents))
        let rows = Dictionary(uniqueKeysWithValues: rig.inbox.subagents.rows(for: notice).map { ($0.id, $0.startedAt) })
        #expect(rows["a1"] == hourAgo && rows["old"] == hourAgo)
        #expect(try #require(rows["seen"] ?? nil) > hourAgo.addingTimeInterval(3000), "what the app saw itself stays")
        #expect(rows["none"] == .some(nil) && rows["../old"] == .some(nil))
    }

    static func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<500 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }

    struct NoReply: Error {}

    /// The hook's answer; `nil` when its connection was closed without one. Throws if neither happens in 5 s, so a
    /// broken inbox fails the test instead of hanging it.
    static func reply(_ hook: Int32) async throws -> Decision? {
        try await Task.detached {
            var ready = pollfd(fd: hook, events: Int16(POLLIN), revents: 0)
            guard poll(&ready, 1, 5_000) > 0 else { throw NoReply() }
            guard let line = try UnixSocket.readLine(from: hook) else { return nil as Decision? }
            return try WireProtocol.unframe(DecisionMessage.self, from: line).decision
        }.value
    }

    static func bash(_ session: String = "s1", command: String = "touch x") -> HookMessage {
        HookMessage(
            event: .permissionRequest,
            payload: .object([
                "session_id": .string(session), "tool_name": .string("Bash"), "cwd": .string("/tmp/repo"),
                "tool_input": .object(["command": .string(command)]),
            ]))
    }

    static let elicitation = HookMessage(
        event: .elicitation,
        payload: .object([
            "session_id": .string("s1"), "cwd": .string("/tmp/repo"), "mcp_server_name": .string("github"),
            "message": .string("Sign in"), "mode": .string("url"), "url": .string("https://example.com/auth"),
        ]))

    /// An MCP server's form: a required title of at most 10 characters and an optional switch.
    static func form(_ session: String = "s1") -> HookMessage {
        HookMessage(
            event: .elicitation,
            payload: .object([
                "session_id": .string(session), "cwd": .string("/tmp/repo"), "mcp_server_name": .string("linear"),
                "message": .string("Create the issue?"), "mode": .string("form"),
                "requested_schema": .object([
                    "type": .string("object"),
                    "properties": .object([
                        "title": .object([
                            "type": .string("string"), "title": .string("Title"), "maxLength": .number(10),
                        ]),
                        "notify": .object(["type": .string("boolean")]),
                    ]),
                    "required": .array([.string("title")]),
                ]),
            ]), propertyOrder: ["title", "notify"])
    }

    static func event(_ event: HookEvent, session: String = "s1", extra: [String: JSONValue] = [:]) -> HookMessage {
        HookMessage(
            event: event,
            payload: .object(
                ["session_id": .string(session), "cwd": .string("/tmp/repo")].merging(extra) { a, _ in a }))
    }

    static let toolEnded = event(
        .postToolUse,
        extra: ["tool_name": .string("Bash"), "tool_input": .object(["command": .string("touch x")])])

    @Test("A button sends its decision and only the first answer counts")
    func firstAnswerWins() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let (hook, request) = try await rig.request(Self.bash())
        defer { close(hook) }
        rig.inbox.decide(request, .deny)
        rig.inbox.decide(request, .allow)
        #expect(!rig.inbox.sendToTerminal(request))
        #expect(rig.inbox.queue.isEmpty)
        #expect(rig.closed == [request.id])
        #expect(try await Self.reply(hook) == .deny(message: "Denied from Unibrow.", interrupt: true))
        #expect(try await Self.reply(hook) == nil)
    }

    @Test("A question's answers go back as the tool's input")
    func question() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let (hook, request) = try await rig.request(Self.bash())
        defer { close(hook) }
        rig.inbox.answer(request, with: ["Which?": ["A", "B"]])
        #expect(rig.closed == [request.id])
        let input = UserQuestion.answeredInput(request.toolInput, answers: ["Which?": ["A", "B"]])
        #expect(try await Self.reply(hook) == .allowWithInput(updatedInput: input))
    }

    @Test("An elicitation answer needs an elicitation card")
    func elicitationAnswer() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let plain = try await rig.request(Self.bash())
        defer { close(plain.hook) }
        rig.inbox.answerElicitation(plain.request, .decline)
        #expect(rig.inbox.queue.count == 1 && rig.closed.isEmpty)

        let form = try await rig.request(Self.elicitation)
        defer { close(form.hook) }
        rig.inbox.answerElicitation(form.request, .decline)
        #expect(rig.closed == [form.request.id])
        #expect(try await Self.reply(form.hook) == .answerElicitation(.decline))
    }

    @Test("Send to Terminal hands the request back")
    func sendToTerminal() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let (hook, request) = try await rig.request(Self.bash())
        defer { close(hook) }
        #expect(rig.inbox.sendToTerminal(request))
        #expect(rig.closed == [request.id])
        #expect(try await Self.reply(hook) == .passthrough)
    }

    @Test("A hook that goes away takes its card with it")
    func hookGone() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let (hook, request) = try await rig.request(Self.bash())
        close(hook)
        #expect(await Self.eventually { rig.inbox.queue.isEmpty })
        #expect(rig.closed == [request.id])
    }

    @Test("A tool that ended closes its request's hook unanswered")
    func toolEnded() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let (hook, request) = try await rig.request(Self.bash())
        defer { close(hook) }
        try await rig.post(Self.toolEnded)
        #expect(rig.inbox.queue.isEmpty)
        #expect(rig.closed == [request.id])
        #expect(try await Self.reply(hook) == nil)
    }

    @Test("Stepping aside sends every request to the terminal and clears the notices")
    func stepAside() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let first = try await rig.request(Self.bash("s1"))
        defer { close(first.hook) }
        let second = try await rig.request(Self.bash("s2"))
        defer { close(second.hook) }
        rig.inbox.record(try Self.finished("s3"))
        rig.inbox.record(try #require(Self.alert("s4")))
        rig.inbox.stepAside()
        #expect(rig.inbox.queue.isEmpty && rig.inbox.finished.items.isEmpty && rig.inbox.alerts.items.isEmpty)
        #expect(Set(rig.closed) == [first.request.id, second.request.id])
        #expect(try await Self.reply(first.hook) == .passthrough)
        #expect(try await Self.reply(second.hook) == .passthrough)
    }

    @Test("While not accepting, a request goes straight to the terminal")
    func notAccepting() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        rig.accepting = false
        let hook = try rig.send(Self.bash())
        defer { close(hook) }
        #expect(try await Self.reply(hook) == .passthrough)
        #expect(rig.inbox.queue.isEmpty && rig.arrivals.first?.request == nil && rig.closed.isEmpty)
    }

    @Test("Beyond the cap a request goes to the terminal")
    func cap() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        var hooks: [Int32] = []
        defer { for hook in hooks { close(hook) } }
        for index in 0..<NotchInbox.maxPendingRequests {
            hooks.append(try await rig.request(Self.bash("s\(index)", command: "c\(index)")).hook)
        }
        let over = try rig.send(Self.bash("over"))
        defer { close(over) }
        #expect(try await Self.reply(over) == .passthrough)
        #expect(rig.inbox.queue.count == NotchInbox.maxPendingRequests)
    }

    @Test("A sweep drops requests past their age, hook unanswered")
    func sweep() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let (hook, request) = try await rig.request(Self.bash())
        defer { close(hook) }
        rig.inbox.sweep(now: request.receivedAt.addingTimeInterval(NotchInbox.maxRequestAge - 1))
        #expect(rig.inbox.queue.count == 1 && rig.closed.isEmpty)
        rig.inbox.sweep(now: request.receivedAt.addingTimeInterval(NotchInbox.maxRequestAge + 1))
        #expect(rig.inbox.queue.isEmpty)
        #expect(rig.closed == [request.id])
        #expect(try await Self.reply(hook) == nil)
    }

    @Test("A card past its answer deadline is dropped if the relay did not close it")
    func answerDeadline() async throws {
        let rig = try Rig(arrivalTime: { Date.now.addingTimeInterval(-3600) })
        defer { rig.tearDown() }
        let (hook, request) = try await rig.request(Self.elicitation)
        defer { close(hook) }
        #expect(await Self.eventually { rig.inbox.queue.isEmpty })
        #expect(rig.closed == [request.id])
        #expect(try await Self.reply(hook) == nil)
    }

    private static func alert(_ session: String) -> SessionAlert? {
        SessionAlert(event: .stopFailure, payload: HookPayload(raw: event(.stopFailure, session: session).payload))
    }

    private static func finished(_ session: String = "s1") throws -> FinishedSession {
        try #require(FinishedSession(stopPayload: HookPayload(raw: event(.stop, session: session).payload)))
    }

    @Test("Activity in a session retires its notices and says which")
    func activityRetiresNotices() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let notice = try Self.finished()
        rig.inbox.record(notice)
        rig.inbox.record(try #require(Self.alert("s1")))

        try await rig.post(Self.event(.subagentStart))
        #expect(rig.inbox.finished.items.count == 1 && rig.inbox.alerts.items.count == 1)
        #expect(rig.arrivals.last?.retiredFinished == nil && rig.arrivals.last?.retiredAlerts.isEmpty == true)

        try await rig.post(Self.event(.userPromptSubmit))
        #expect(rig.inbox.finished.items.isEmpty && rig.inbox.alerts.items.isEmpty)
        #expect(rig.arrivals.last?.retiredFinished == notice)
        #expect(rig.arrivals.last?.retiredAlerts.map(\.sessionID) == ["s1"])
    }

    @Test("A subagent's request arrives with the task the inbox learned from the Agent call")
    func requestCarriesTheSubagentsTask() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        try await rig.post(
            Self.event(
                .postToolUse,
                extra: [
                    "tool_name": .string("Agent"),
                    "tool_response": .object([
                        "agentId": .string("a1"), "description": .string("Site 2.0 designer, round 4"),
                    ]),
                ]))
        try await rig.post(
            Self.event(.subagentStart, extra: ["agent_id": .string("a1"), "agent_type": .string("designer")]))
        #expect(rig.inbox.subagents.badge(sessionID: "s1")?.text == "1 agent · Site 2.0 designer, round 4")

        let asked = try await rig.request(
            Self.event(
                .permissionRequest,
                extra: [
                    "tool_name": .string("Bash"), "tool_input": .object(["command": .string("touch x")]),
                    "agent_id": .string("a1"), "agent_type": .string("designer"),
                ]))
        defer { close(asked.hook) }
        #expect(asked.request.agentDescription == "Site 2.0 designer, round 4")
        #expect(rig.inbox.subagents.label(for: asked.request)?.title == "Site 2.0 designer, round 4")

        let main = try await rig.request(
            Self.event(
                .permissionRequest,
                extra: ["tool_name": .string("Bash"), "tool_input": .object(["command": .string("touch y")])]))
        defer { close(main.hook) }
        #expect(main.request.agentDescription == nil)
    }

    @Test("A subagent that ends leaves its session's update at once; the last one makes it a finish")
    func subagentStopShrinksTheUpdate() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        for (id, type) in [("a1", "designer"), ("a2", "Explore")] {
            try await rig.post(Self.event(.subagentStart, extra: ["agent_id": .string(id), "agent_type": .string(type)]))
        }
        let listed: JSONValue = .array(["a1", "a2", "late"].map {
            .object(["id": .string($0), "type": .string("subagent"), "status": .string("running")])
        })
        let stop = HookPayload(raw: .object([
            "session_id": .string("s1"), "cwd": .string("/tmp/repo"), "background_tasks": listed,
        ]))
        rig.inbox.record(try #require(FinishedSession(stopPayload: stop, subagents: rig.inbox.subagents)))
        func notice() -> FinishedSession? { rig.inbox.finished.items.first }
        #expect(notice()?.updateLine == "Claude Code replied · 3 agents still working")
        #expect(rig.inbox.subagents.rows(for: try #require(notice())).map(\.name) == ["designer", "Explore", "agent"])

        try await rig.post(Self.event(.subagentStop, extra: ["agent_id": .string("a1"), "agent_type": .string("designer")]))
        #expect(notice()?.updateLine == "Claude Code replied · 2 agents still working")
        #expect(rig.inbox.subagents.rows(for: try #require(notice())).map(\.name) == ["Explore", "agent"])

        // One the app never saw start, known only from the Stop's list: matched by its ID.
        try await rig.post(Self.event(.subagentStop, extra: ["agent_id": .string("late")]))
        #expect(rig.inbox.subagents.rows(for: try #require(notice())).map(\.name) == ["Explore"])

        // An agent the update never counted (a subagent's own subagent) changes nothing.
        try await rig.post(Self.event(.subagentStop, extra: ["agent_id": .string("nested")]))
        #expect(notice()?.updateLine == "Claude Code replied · 1 agent still working")

        try await rig.post(Self.event(.subagentStop, extra: ["agent_id": .string("a2"), "agent_type": .string("Explore")]))
        #expect(notice()?.kind == .finished)
        #expect(notice()?.summary == "Claude Code replied · all agents done")
        #expect(rig.inbox.finished.updateItems.isEmpty)
    }

    @Test("A subagent the app never saw start is named by Claude Code's record of it, read once")
    func taskFromClaudeCodesRecord() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let folder = FileManager.default.temporaryDirectory.appending(path: "ubi-meta-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let transcript = folder.appending(path: "s1.jsonl")
        try FileManager.default.createDirectory(at: folder.appending(path: "s1/subagents"), withIntermediateDirectories: true)
        try Data(#"{"agentType":"general-purpose","description":"Notch 1.0.1 hover strip + agent rows","toolUseId":"t"}"#.utf8)
            .write(to: folder.appending(path: "s1/subagents/agent-aafc01.meta.json"))

        let asked = try await rig.request(HookMessage(
            event: .permissionRequest,
            payload: .object([
                "session_id": .string("s1"), "cwd": .string("/tmp/repo"), "transcript_path": .string(transcript.path),
                "tool_name": .string("Bash"), "tool_input": .object(["command": .string("ls")]),
                "agent_id": .string("aafc01"), "agent_type": .string("general-purpose"),
            ])))
        defer { close(asked.hook) }
        #expect(asked.request.agentDescription == "Notch 1.0.1 hover strip + agent rows")
        #expect(rig.inbox.subagents.label(for: asked.request)?.description == "Notch 1.0.1 hover strip + agent rows")

        // A Stop that lists it by ID alone: its row has the type and task from the record.
        let stop = HookPayload(raw: .object([
            "session_id": .string("s1"), "cwd": .string("/tmp/repo"),
            "background_tasks": .array([.object(["id": .string("aafc01"), "type": .string("subagent"), "status": .string("running")])]),
        ]))
        let notice = try #require(FinishedSession(stopPayload: stop, subagents: rig.inbox.subagents))
        let row = try #require(rig.inbox.subagents.rows(for: notice).first)
        #expect(row.name == "general-purpose")
        #expect(row.description == "Notch 1.0.1 hover strip + agent rows")
    }

    @Test("A subagent that stops while its own shell runs still counts as working")
    func waitingSubagentStillCounts() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        try await rig.post(Self.event(.subagentStart, extra: ["agent_id": .string("a1"), "agent_type": .string("designer")]))
        try await rig.post(Self.event(.postToolUse, extra: [
            "agent_id": .string("a1"), "tool_name": .string("Bash"),
            "tool_response": .object(["backgroundTaskId": .string("sh1")]),
        ]))
        let stop = HookPayload(raw: .object([
            "session_id": .string("s1"), "cwd": .string("/tmp/repo"),
            "background_tasks": .array([.object(["id": .string("a1"), "type": .string("subagent"), "status": .string("running")])]),
        ]))
        rig.inbox.record(try #require(FinishedSession(stopPayload: stop, subagents: rig.inbox.subagents)))
        try await rig.post(Self.event(.subagentStop, extra: [
            "agent_id": .string("a1"), "agent_type": .string("designer"),
            "background_tasks": .array([.object(["id": .string("sh1"), "type": .string("shell"), "status": .string("running")])]),
        ]))
        #expect(rig.inbox.finished.items.first?.updateLine == "Claude Code replied · 1 agent still working")
    }

    @Test("A card names the project the session started in, not the folder it moved to")
    func projectIsTheStartFolder() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        try await rig.post(HookMessage(
            event: .userPromptSubmit,
            payload: .object(["session_id": .string("s9"), "cwd": .string("/tmp/Jarvis"), "prompt": .string("hi")])))
        let asked = try await rig.request(HookMessage(
            event: .permissionRequest,
            payload: .object([
                "session_id": .string("s9"), "cwd": .string("/tmp/Jarvis/memory"), "tool_name": .string("Bash"),
                "tool_input": .object(["command": .string("ls")]),
            ])))
        defer { close(asked.hook) }
        #expect(asked.request.projectName == "Jarvis")
        #expect(asked.request.cwd == "/tmp/Jarvis/memory")
        #expect(rig.inbox.origins.folder(sessionID: "s9") == "/tmp/Jarvis")
    }

    @Test("A background shell gets its own row after the agents, timed from its start; it outlives the agents' end")
    func backgroundTaskRows() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        try await rig.post(Self.event(.subagentStart, extra: ["agent_id": .string("a1"), "agent_type": .string("video-producer")]))
        try await rig.post(Self.event(.postToolUse, extra: [
            "tool_name": .string("Bash"),
            "tool_input": .object(["command": .string("sleep 120"), "run_in_background": .bool(true)]),
            "tool_response": .object(["backgroundTaskId": .string("bz1")]),
        ]))
        let stop = HookPayload(raw: .object([
            "session_id": .string("s1"), "cwd": .string("/tmp/repo"),
            "background_tasks": .array([
                .object([
                    "id": .string("bz1"), "type": .string("shell"), "status": .string("running"),
                    "description": .string("Wait two minutes for the probe"), "command": .string("sleep 120"),
                ]),
                .object(["id": .string("a1"), "type": .string("subagent"), "status": .string("running"), "agent_type": .string("video-producer")]),
            ]),
        ]))
        rig.inbox.record(try #require(FinishedSession(stopPayload: stop, subagents: rig.inbox.subagents)))
        func notice() throws -> FinishedSession { try #require(rig.inbox.finished.items.first) }
        #expect(try notice().updateLine == "Claude Code replied · 1 agent and 1 background task still working")
        let rows = rig.inbox.subagents.rows(for: try notice())
        #expect(rows.map(\.name) == ["video-producer", "Bash"])
        #expect(rows.last?.description == "Wait two minutes for the probe")
        #expect(rows.last?.startedAt != nil)

        // The agent ends: its row goes; the shell still runs, so the update stays, with the shell's row.
        try await rig.post(Self.event(.subagentStop, extra: ["agent_id": .string("a1"), "agent_type": .string("video-producer")]))
        #expect(try notice().updateLine == "Claude Code replied · 1 background task still running")
        #expect(rig.inbox.subagents.rows(for: try notice()).map(\.kind) == [.task])
    }

    @Test("Notices go away when dismissed, cleared or expired")
    func noticesEnd() throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let notice = try Self.finished()
        let alert = try #require(Self.alert("s1"))
        rig.inbox.record(notice)
        rig.inbox.record(alert)
        rig.inbox.dismiss(notice)
        rig.inbox.dismiss(alert)
        #expect(rig.inbox.finished.items.isEmpty && rig.inbox.alerts.items.isEmpty)

        rig.inbox.record(notice)
        rig.inbox.clearFinished()
        #expect(rig.inbox.finished.items.isEmpty)

        rig.inbox.record(notice)
        rig.inbox.record(alert)
        rig.inbox.sweep(now: .now.addingTimeInterval(FinishedSessions.maxAge - 60))
        #expect(rig.inbox.finished.items.count == 1 && rig.inbox.alerts.items.count == 1)
        rig.inbox.sweep(now: .now.addingTimeInterval(FinishedSessions.maxAge + 60))
        #expect(rig.inbox.finished.items.isEmpty && rig.inbox.alerts.items.isEmpty)
    }

    @Test("The session's app is recorded on its request")
    func hostPID() async throws {
        let rig = try Rig()
        defer { rig.tearDown() }
        let (hook, request) = try await rig.request(Self.bash())
        defer { close(hook) }
        rig.inbox.setHostPID(42, of: request.id)
        #expect(rig.inbox.queue.request(id: request.id)?.hostPID == 42)
    }
}

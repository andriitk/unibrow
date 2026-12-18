public import Foundation

/// Background work still running in a session when its turn ended, from the
/// `Stop` payload's `background_tasks` (the session's in-flight tasks, per
/// Claude Code's hooks reference).
public struct BackgroundWork: Sendable, Hashable {
    /// Subagents and teammates (`type` `subagent` or `teammate`), and the
    /// subagents that wait on a background shell they started.
    public let agents: Int
    /// Everything else: background shells, monitors, workflows, MCP tasks…
    /// Not the shells a waiting subagent waits on: those are its work.
    public let tasks: Int
    /// The agents by task (`description`), else by type, escaped for
    /// display; a waiting one reads `Site designer (waiting on 1 shell)`.
    /// At most `maxNames`; `agents` is the whole number.
    public let agentNames: [String]
    /// The running agents `background_tasks` listed, as listed: what an
    /// update can still name when this app never saw them start (it was
    /// started later). At most `maxNames`.
    public let listedAgents: [ListedAgent]

    /// The running background tasks `background_tasks` listed (shells,
    /// monitors, …), not the shells a waiting subagent waits on: one per
    /// task in `tasks`. At most `maxNames`.
    public let listedTasks: [ListedTask]

    /// A background task as `background_tasks` lists it, escaped for display:
    /// `{"id":"b1","type":"shell","description":"Wait two minutes","command":"sleep 120"}`.
    public struct ListedTask: Sendable, Hashable {
        /// The task's `id`, the shell's `backgroundTaskId`.
        public let id: String?
        /// `shell`, `monitor`, …
        public let type: String?
        /// What it is for, as Claude Code described it.
        public let description: String?
        /// The command a shell runs.
        public let command: String?

        public init(id: String?, type: String?, description: String?, command: String?) {
            self.id = id
            self.type = type
            self.description = description
            self.command = command
        }

        /// Untrusted task text for display, at most `limit` characters, with
        /// line breaks and control characters shown escaped (one line); a
        /// description keeps its first line only.
        static func line(_ text: String?, limit: Int, firstLineOnly: Bool = false) -> String? {
            guard let text else { return nil }
            let shown = ElicitationRequest.display(firstLineOnly ? ToolSummary.firstLine(of: text) : text, limit: limit).text
            return shown.isEmpty ? nil : shown
        }
    }

    /// An agent as `background_tasks` lists it, escaped for display.
    public struct ListedAgent: Sendable, Hashable {
        /// The task's `id`, which is the subagent's `agent_id`.
        public let id: String?
        /// `agent_type`, when the entry has one.
        public let type: String?
        /// The task it was started with (`description`), when the entry has one.
        public let description: String?

        public init(id: String?, type: String?, description: String?) {
            self.id = id
            self.type = type
            self.description = description
        }
    }

    public static let maxNames = 16

    public init(
        agents: Int = 0, tasks: Int = 0, agentNames: [String] = [], listedAgents: [ListedAgent] = [],
        listedTasks: [ListedTask] = []
    ) {
        self.agents = max(0, agents)
        self.tasks = max(0, tasks)
        self.agentNames = Array(agentNames.prefix(Self.maxNames))
        self.listedAgents = Array(listedAgents.prefix(Self.maxNames))
        self.listedTasks = Array(listedTasks.prefix(Self.maxNames))
    }

    /// The longest task command or description kept; the row shows one line of it.
    public static let maxTaskTextLength = 240

    public var isEmpty: Bool { agents == 0 && tasks == 0 }
    public var total: Int { agents + tasks }

    /// Task statuses that mean the task is over. Anything else, or no status,
    /// counts as still running: the list holds in-flight tasks.
    static let endedStatuses: Set<String> = ["completed", "failed", "killed", "stopped", "cancelled", "canceled", "error"]

    /// From a `Stop` payload; `nil` when the payload has no `background_tasks`
    /// (an older Claude Code, or its task registry was unreachable), so the
    /// caller can tell "nothing runs" from "unknown".
    ///
    /// `waiting` are the session's subagents that ended their turn while a
    /// shell they started still runs (`RunningSubagents.waiting`). The
    /// payload no longer lists them, only their shells, with no owner: each
    /// one whose shell is listed counts as an agent, and its shells do not
    /// count as background tasks.
    public init?(stopPayload payload: HookPayload, waiting: [RunningSubagents.Agent] = []) {
        guard let list = payload.raw["background_tasks"]?.arrayValue else { return nil }
        var agents = 0
        var names: [String] = []
        var listed: [ListedAgent] = []
        var listedAgents: Set<String> = []
        var others: [ListedTask] = []
        for task in list {
            if let status = task["status"]?.stringValue?.lowercased(), Self.endedStatuses.contains(status) { continue }
            if Self.isAmbient(task) { continue }
            switch task["type"]?.stringValue {
            case "subagent", "teammate":
                agents += 1
                if let id = task["id"]?.stringValue { listedAgents.insert(id) }
                let description = task["description"]?.stringValue.flatMap(RunningSubagents.displayDescription)
                let type = task["agent_type"]?.stringValue.map(ElicitationRequest.label).flatMap { $0.isEmpty ? nil : $0 }
                if let name = description ?? type { names.append(name) }
                listed.append(ListedAgent(id: task["id"]?.stringValue, type: type, description: description))
            default:
                others.append(ListedTask(
                    id: task["id"]?.stringValue,
                    type: task["type"]?.stringValue.map(ElicitationRequest.label).flatMap { $0.isEmpty ? nil : $0 },
                    description: ListedTask.line(
                        task["description"]?.stringValue, limit: Self.maxTaskTextLength, firstLineOnly: true),
                    command: ListedTask.line(task["command"]?.stringValue, limit: Self.maxTaskTextLength)))
            }
        }
        var owned: Set<String> = []
        for agent in waiting where !listedAgents.contains(agent.id) {
            let shells = agent.shells.filter { shell in !owned.contains(shell) && others.contains { $0.id == shell } }
            guard !shells.isEmpty else { continue }
            owned.formUnion(shells)
            agents += 1
            let note = shells.count == 1 ? "waiting on 1 shell" : "waiting on \(shells.count) shells"
            names.append(RunningSubagents.name(agent.description ?? agent.type ?? "agent", waiting: note))
        }
        // A waiting agent's shells are its work, shown on its row: not tasks of their own.
        let tasks = others.filter { $0.id.map { !owned.contains($0) } ?? true }
        self.init(agents: agents, tasks: tasks.count, agentNames: names, listedAgents: listed, listedTasks: tasks)
    }

    /// Claude Code's own session plumbing, not work the turn waits for: the
    /// watch it keeps on an artifact the session published ("live updates
    /// for artifact <url>", a `monitor` that lives as long as the session
    /// and never wakes a follow-up turn). Claude Code marks it `ambient` in
    /// its stream events but not in the `Stop` payload, so the description is
    /// the only sign there; `ambient: true` is honoured too should the payload
    /// gain it. A changed wording only brings back the old "update" notice.
    static let artifactWatchPrefix = "live updates for artifact "

    static func isAmbient(_ task: JSONValue) -> Bool {
        if task["ambient"]?.boolValue == true { return true }
        return task["type"]?.stringValue == "monitor"
            && task["description"]?.stringValue?.hasPrefix(artifactWatchPrefix) == true
    }

    /// The same work after one of its agents ended for good: the listed
    /// entry with `agentID` goes, else one listed without an ID, else one of
    /// the agents counted but not listed. `nil` when the work has no such
    /// agent (one it never counted, such as an agent's own subagent).
    public func endingAgent(_ agentID: String?) -> BackgroundWork? {
        var listed = listedAgents
        let index = agentID.flatMap { id in listed.firstIndex { $0.id == id } }
            ?? listed.firstIndex { $0.id == nil }
        var names = agentNames
        if let index {
            // Names were taken from the listed entries first, in order, for each one that had a name.
            let entry = listed.remove(at: index)
            if entry.description ?? entry.type != nil {
                let nameIndex = listedAgents[..<index].filter { $0.description ?? $0.type != nil }.count
                if nameIndex < names.count { names.remove(at: nameIndex) }
            }
        } else if agents <= listedAgents.count {
            return nil
        }
        return BackgroundWork(
            agents: agents - 1, tasks: tasks, agentNames: names, listedAgents: listed, listedTasks: listedTasks)
    }

    /// "2 agents still working", "1 background task still running",
    /// "1 agent and 2 background tasks still working"; `nil` when empty.
    public var phrase: String? {
        let agentText = agents == 1 ? "1 agent" : "\(agents) agents"
        let taskText = tasks == 1 ? "1 background task" : "\(tasks) background tasks"
        switch (agents, tasks) {
        case (0, 0): return nil
        case (_, 0): return "\(agentText) still working"
        case (0, _): return "\(taskText) still running"
        default: return "\(agentText) and \(taskText) still working"
        }
    }

    /// `phrase` with the agents named: "2 agents still working: Site
    /// designer · Promo video (waiting on 1 shell)". The line for a place
    /// with no room for a list of its own.
    public var namedPhrase: String? {
        guard let phrase else { return nil }
        guard !agentNames.isEmpty else { return phrase }
        return "\(phrase): \(RunningSubagents.list(agentNames, unnamed: agents - agentNames.count))"
    }
}

/// A Claude Code session that ended its turn: an FYI, not a request.
/// Nothing waits for the user; the notch says "done", or "update" while
/// background work goes on.
public struct FinishedSession: Sendable, Identifiable, Hashable {
    /// Whether the session is done or only replied while work goes on.
    public enum Kind: Sendable, Hashable {
        /// The turn ended and nothing runs in the background.
        case finished
        /// The turn ended while background agents or tasks still run: Claude
        /// replied, but the session is not done. A later `Stop` with nothing
        /// running replaces it with `finished`.
        case update(BackgroundWork)
    }

    public let sessionID: String
    public let cwd: String
    public let finishedAt: Date
    /// `update` until the session's next `Stop`; its work shrinks as agents end.
    public internal(set) var kind: Kind
    /// First line of Claude's last message, shortened.
    public let summary: String?
    public var branch: String?
    /// The folder the session started in (`SessionOrigins`), which names
    /// the project; `nil` when unknown, and `cwd` names it.
    public var startFolder: String?
    public var projectRoot: String?
    public var hostPID: Int32?

    public var id: String { sessionID }

    public init(
        sessionID: String,
        cwd: String,
        finishedAt: Date = .now,
        kind: Kind = .finished,
        summary: String? = nil,
        branch: String? = nil,
        projectRoot: String? = nil,
        hostPID: Int32? = nil
    ) {
        self.sessionID = sessionID
        self.cwd = cwd
        self.finishedAt = finishedAt
        self.kind = kind
        self.summary = summary
        self.branch = branch
        self.projectRoot = projectRoot
        self.hostPID = hostPID
    }

    /// Builds a notice from a `Stop` hook payload. Returns `nil` when the
    /// payload is incomplete, or when Claude is continuing because another
    /// Stop hook asked it to (`stop_hook_active`): the turn is not over.
    ///
    /// An `update` when the payload lists background work still running,
    /// else `finished` (also when the payload has no `background_tasks`, as
    /// before). Decided from the payload alone: no file is read, so it adds
    /// no delay.
    ///
    /// `subagents` is what the app knows of the session's subagents: the
    /// ones waiting on their own shell are background work too.
    public init?(stopPayload payload: HookPayload, finishedAt: Date = .now, subagents: RunningSubagents = RunningSubagents()) {
        guard let sessionID = payload.sessionID,
              payload.raw["stop_hook_active"]?.boolValue != true
        else { return nil }
        let work = BackgroundWork(stopPayload: payload, waiting: subagents.waiting(sessionID: sessionID))
        self.init(
            sessionID: sessionID,
            cwd: payload.cwd ?? "",
            finishedAt: finishedAt,
            kind: work.map { $0.isEmpty ? .finished : .update($0) } ?? .finished,
            summary: payload.raw["last_assistant_message"]?.stringValue.flatMap { Self.summarize($0) }
        )
    }

    public var projectName: String {
        let name = URL(filePath: startFolder ?? cwd).lastPathComponent
        return name.isEmpty || name == "/" ? "Claude Code" : name
    }

    public var sessionTag: String { String(sessionID.prefix(4)) }

    /// Replied while work goes on. An update whose work is all over is
    /// not one: nothing anywhere shows blue or "still working" for it.
    public var isUpdate: Bool {
        if case .update(let work) = kind { !work.isEmpty } else { false }
    }

    /// The background work an update waits on; `nil` for a finished session.
    public var backgroundWork: BackgroundWork? {
        if case .update(let work) = kind { work } else { nil }
    }

    /// The update's plain line, "Claude Code replied · 2 agents still
    /// working"; `nil` for a finished session, or work that is all over.
    public var updateLine: String? {
        guard let phrase = backgroundWork?.phrase else { return nil }
        return "Claude Code replied · \(phrase)"
    }

    /// The first meaningful line of a Markdown message, without Markdown
    /// syntax, at most `limit` characters.
    static func summarize(_ message: String, limit: Int = 140) -> String? {
        let line = message
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.hasPrefix("```") && !$0.allSatisfy { "-*_=|".contains($0) } }
        guard var text = line else { return nil }
        // Leading list markers, quotes and headings.
        while let first = text.first, "#>-*• ".contains(first) {
            text.removeFirst()
        }
        for token in ["**", "__", "`"] {
            text = text.replacingOccurrences(of: token, with: "")
        }
        text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return text.count > limit ? String(text.prefix(limit - 1)) + "…" : text
    }
}

/// The "finished" and "update" notices: one per session, newest first,
/// short-lived. A session's newer notice replaces its older one in place, so
/// a real finish replaces the session's update.
///
/// A notice disappears when the user starts the next turn in that session,
/// when the session asks for something again or ends, or after `maxAge`.
public struct FinishedSessions: Sendable, Equatable {
    public private(set) var items: [FinishedSession] = []

    /// Notices are an FYI; an old one is just noise.
    public static let maxAge: TimeInterval = 30 * 60
    public static let maxItems = 50

    public init(items: [FinishedSession] = []) {
        self.items = items
    }

    public var isEmpty: Bool { items.isEmpty }
    public var count: Int { items.count }

    /// Sessions that are done.
    public var finishedItems: [FinishedSession] { items.filter { !$0.isUpdate } }
    /// Sessions that replied while background work goes on.
    public var updateItems: [FinishedSession] { items.filter(\.isUpdate) }

    /// Adds a notice, replacing an older one from the same session.
    public mutating func record(_ session: FinishedSession) {
        items.removeAll { $0.sessionID == session.sessionID }
        items.insert(session, at: 0)
        if items.count > Self.maxItems {
            items.removeLast(items.count - Self.maxItems)
        }
    }

    @discardableResult
    public mutating func remove(sessionID: String) -> FinishedSession? {
        guard let index = items.firstIndex(where: { $0.sessionID == sessionID }) else { return nil }
        return items.remove(at: index)
    }

    public mutating func update(sessionID: String, _ change: (inout FinishedSession) -> Void) {
        guard let index = items.firstIndex(where: { $0.sessionID == sessionID }) else { return }
        change(&items[index])
    }

    /// What an update says once the last agent it waited on ended.
    public static let allAgentsDone = "Claude Code replied · all agents done"

    /// A subagent of the session ended for good (`SubagentStop`, and it
    /// waits on no shell): the session's update stops counting it. When
    /// nothing is left running the update becomes a finished notice at
    /// once ("all agents done"; the parent's reply, written while the agents
    /// still ran, is dropped), until the session's next `Stop` replaces it.
    /// Returns the changed notice; `nil` when nothing changed.
    @discardableResult
    public mutating func agentEnded(sessionID: String, agentID: String?, now: Date = .now) -> FinishedSession? {
        guard let index = items.firstIndex(where: { $0.sessionID == sessionID }),
              let work = items[index].backgroundWork?.endingAgent(agentID)
        else { return nil }
        guard work.isEmpty else {
            items[index].kind = .update(work)
            return items[index]
        }
        let update = items[index]
        var finished = FinishedSession(
            sessionID: update.sessionID, cwd: update.cwd, finishedAt: now, summary: Self.allAgentsDone,
            branch: update.branch, projectRoot: update.projectRoot, hostPID: update.hostPID)
        finished.startFolder = update.startFolder
        items[index] = finished
        return finished
    }

    /// Clears a session's notice when it becomes active again. `agentID` is
    /// the agent that fired `event`; `nil` for the main agent.
    public mutating func handle(_ event: HookEvent, sessionID: String, agentID: String?) {
        switch event {
        case .userPromptSubmit, .permissionRequest, .elicitation, .sessionEnd:
            remove(sessionID: sessionID)
        case .stopFailure:
            // The main agent's turn failed: what it said it finished is over.
            // A subagent's failure leaves the session's notice alone: the
            // update still counts the agents that work, and that one leaves
            // it with its `SubagentStop`.
            if agentID == nil { remove(sessionID: sessionID) }
        case .postToolUse, .postToolUseFailure, .permissionDenied, .postToolBatch, .stop, .notification,
             .subagentStart, .subagentStop:
            break
        }
    }

    public mutating func removeExpired(now: Date, maxAge: TimeInterval = Self.maxAge) {
        items.removeAll { now.timeIntervalSince($0.finishedAt) > maxAge }
    }

    public mutating func removeAll() {
        items.removeAll()
    }
}

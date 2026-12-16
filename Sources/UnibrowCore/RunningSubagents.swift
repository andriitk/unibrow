public import Foundation

/// Subagents working in each session, from `SubagentStart` and `SubagentStop`.
///
/// An agent is named by the task it was given: the `description` of the
/// `Agent` call that started it. It comes from that call's `PostToolUse`
/// (`tool_response.agentId` says which agent) and from any payload's
/// `background_tasks`, whose `id` is the `agent_id`. Until one arrives the
/// agent goes by its type.
///
/// An agent that ended its turn while a background shell it started still
/// runs is waiting, not gone: Claude Code wakes it when the shell ends
/// (another `SubagentStart` with the same `agent_id`). The shell is tied to
/// the agent by the `PostToolUse` of the call that started it (`agent_id` and
/// `tool_response.backgroundTaskId`, which is the shell's `id` in
/// `background_tasks`); `background_tasks` itself names no owner and stops
/// listing the agent once its turn ended.
///
/// When entries go away:
/// - `SubagentStop` with the same `agent_id`, unless its `background_tasks`
///   still lists a shell the agent started: it then stays as waiting;
/// - a waiting agent: when a later `background_tasks` lists none of its
///   shells;
/// - `SessionEnd`: the session is gone;
/// - `Stop` or `StopFailure` whose `background_tasks` lists fewer subagents
///   than run here: the ones it lists by `id` stay, then the newest, up to
///   that number (none listed: none stay). Without `background_tasks` nothing
///   changes;
/// - after `maxAge` without any event from that agent, for a stop that never
///   arrived.
///
/// Not on `UserPromptSubmit` or a plain `Stop`: Claude Code starts subagents
/// in the background by default, and they keep running while the main
/// conversation ends its turn or takes the next prompt.
///
/// Bounded: at most `maxPerSession` agents per session (the oldest go first)
/// and `maxSessions` sessions (the least recently active go first).
///
/// It also remembers the order subagents started in, per session and type,
/// so a request card can say which one asks (``label(for:)``). A number is
/// given once, at the first `SubagentStart`, and kept after the subagent
/// stops; only `SessionEnd` forgets it. Bounded too: `maxNumberedPerSession`
/// agents (the oldest lose their number, the others keep theirs),
/// `maxNumberedTypes` types and `maxSessions` sessions. Descriptions are kept
/// the same way (`maxNumberedPerSession` per session, `maxDescriptionLength`
/// characters each), and an agent's shells are capped at `maxShellsPerAgent`.
public struct RunningSubagents: Sendable, Equatable {
    public struct Agent: Sendable, Hashable {
        public let id: String
        /// `agent_type`, e.g. `Explore`; escaped for display.
        public let type: String?
        public let startedAt: Date
        /// The last hook event from this agent, or the last
        /// `background_tasks` that listed a shell it waits on.
        public var lastSeen: Date
        /// The task it was started with (the `Agent` call's `description`),
        /// escaped for display; `nil` until a hook tells it.
        public var description: String?
        /// Background shells this agent started, by task ID.
        public var shells: [String] = []
        /// Its turn ended while `shells` still run.
        public var isWaiting = false

        /// `waiting on 1 shell`, or nothing while it runs.
        public var waitingNote: String? {
            guard isWaiting else { return nil }
            return shells.count == 1 ? "waiting on 1 shell" : "waiting on \(shells.count) shells"
        }
    }

    /// What a session's row shows: how many agents work in it, and which,
    /// with every agent's task, type and number as help text.
    public struct Badge: Sendable, Equatable {
        /// `2 agents`: the chip in the session's first line.
        public let count: String
        /// `Site designer · Promo video (waiting on 1 shell) · +3 more`:
        /// the line under it.
        public let names: String
        public let help: String

        /// `2 agents · Site designer · Promo video`.
        public var text: String { "\(count) · \(names)" }
    }

    /// Who asks, for a request card: the subagent's task when known, its type
    /// and, when more than one subagent of that type has started in the
    /// session, which of them.
    public struct Label: Sendable, Equatable {
        /// `agent_type`, escaped for display.
        public let type: String
        /// The subagent's place in start order among those of its type, from 1.
        public let number: Int?
        /// The task it was started with, escaped for display.
        public let description: String?

        public init(type: String, number: Int? = nil, description: String? = nil) {
            self.type = type
            self.number = number
            self.description = description
        }

        /// `#2`, or nothing for the only one of its type.
        public var numberSuffix: String { number.map { " #\($0)" } ?? "" }
        /// `general-purpose #2`.
        public var name: String { type + numberSuffix }
        /// What leads on a card: the task, else `name`.
        public var title: String { description ?? name }
    }

    /// One working agent as a line of its own, for a session's update:
    /// its type (with its number when several of that type started), its
    /// task when known, since when it works, and whether it waits on a shell.
    public struct Row: Sendable, Equatable, Identifiable {
        /// An agent's row, or a background task's (a shell, a monitor, …).
        public enum Kind: Sendable, Equatable { case agent, task }

        public let kind: Kind
        /// `agent_id`, or the task's `id`.
        public let id: String
        /// `general-purpose #2`, `agent` when the type is unknown; `Bash` for a shell, else the task's type.
        public let name: String
        /// The agent's task, or what the background task is for (else its
        /// command); `nil` until a hook tells it.
        public let description: String?
        /// A shell's command, for its hover label.
        public let command: String?
        /// When this app saw it start, else what Claude Code's files say (`learnStart`); `nil` when neither knows.
        public let startedAt: Date?
        /// `waiting on 1 shell`, or `nil` while it runs.
        public let waitingNote: String?

        public init(
            kind: Kind = .agent, id: String, name: String, description: String?, command: String? = nil,
            startedAt: Date?, waitingNote: String?
        ) {
            self.kind = kind
            self.id = id
            self.name = name
            self.description = description
            self.command = command
            self.startedAt = startedAt
            self.waitingNote = waitingNote
        }

        /// What Claude Code says the work is for; `nil` when all it says is the command (or its first line). For a
        /// place that must not show what a task runs.
        public var purpose: String? {
            guard let description, let command else { return description }
            // A command of several lines is cut after its first one: `make clean …`.
            let said = description.hasSuffix("…")
                ? description.dropLast().trimmingCharacters(in: .whitespaces) : description
            return command.hasPrefix(said) ? nil : description
        }

        /// Running now, not waiting on a shell it started.
        public var isRunning: Bool { waitingNote == nil }
    }

    /// The session's working agents, one row each, oldest first.
    public func rows(sessionID: String) -> [Row] {
        agents(sessionID: sessionID).map { agent in
            Row(
                id: agent.id, name: typeName(of: agent, sessionID: sessionID), description: agent.description,
                startedAt: agent.startedAt, waitingNote: agent.waitingNote)
        }
    }

    /// The rows of an update, agents first, then background tasks: every agent this app saw start in the
    /// session, then those the update's `background_tasks` listed that it
    /// never saw (the app started later), by type and task as listed, then
    /// one `agent` row for each agent the update counts but nobody named. So
    /// an update that says "2 agents still working" has two rows. A finished
    /// session's rows are only the agents seen.
    public func rows(for notice: FinishedSession) -> [Row] {
        var rows = rows(sessionID: notice.sessionID)
        guard let work = notice.backgroundWork else { return rows }
        let seen = Set(rows.map(\.id))
        for (index, agent) in work.listedAgents.enumerated() where agent.id.map({ !seen.contains($0) }) ?? true {
            // What the app learned of it since (its type and task, `learn`) fills what the list left out.
            let type = agent.type ?? agent.id.flatMap { started[notice.sessionID]?.entries[$0]?.type }
            let name = type.map { label(sessionID: notice.sessionID, agentID: agent.id, agentType: $0)?.name ?? $0 }
            rows.append(Row(
                id: agent.id ?? "listed-\(index)", name: name ?? "agent",
                description: agent.description ?? description(sessionID: notice.sessionID, agentID: agent.id),
                startedAt: taskStart(sessionID: notice.sessionID, taskID: agent.id), waitingNote: nil))
        }
        let unnamed = min(work.agents, BackgroundWork.maxNames) - rows.count
        if unnamed > 0 {
            for index in 0..<unnamed {
                rows.append(Row(id: "unnamed-\(index)", name: "agent", description: nil, startedAt: nil, waitingNote: nil))
            }
        }
        // Then the background tasks, after every agent: `Bash  Wait two minutes`.
        for (index, task) in work.listedTasks.enumerated() {
            rows.append(Row(
                kind: .task, id: task.id ?? "task-\(index)", name: task.type == "shell" ? "Bash" : task.type ?? "task",
                description: task.description ?? task.command, command: task.command,
                startedAt: taskStart(sessionID: notice.sessionID, taskID: task.id), waitingNote: nil))
        }
        return rows
    }

    /// Agents per session, oldest first.
    public private(set) var sessions: [String: [Agent]] = [:]

    /// Start order of one session's subagents.
    private struct Started: Sendable, Equatable {
        struct Entry: Sendable, Equatable {
            let type: String
            let number: Int
        }
        var entries: [String: Entry] = [:]
        /// Agent IDs in `entries`, oldest first.
        var order: [String] = []
        /// How many subagents of each type have started.
        var perType: [String: Int] = [:]
        /// Agent ID → its task, escaped for display. It may arrive before
        /// the agent's `SubagentStart`, so it is not kept in `entries`.
        var descriptions: [String: String] = [:]
        /// Agent IDs in `descriptions`, oldest first.
        var described: [String] = []
        /// Background task ID → when its `PostToolUse` arrived (it started then); also of tasks and agents the app
        /// never saw start, from Claude Code's files.
        var shellStarts: [String: Date] = [:]
        /// Task IDs in `shellStarts`, oldest first.
        var shellOrder: [String] = []
    }

    private var started: [String: Started] = [:]
    /// Session IDs in `started`, least recently used first.
    private var startedSessions: [String] = []

    public static let maxPerSession = 64
    public static let maxNumberedPerSession = 256
    public static let maxNumberedTypes = 64
    public static let maxSessions = 100
    public static let maxDescriptionLength = 60
    public static let maxShellsPerAgent = 16
    /// Background task start times kept per session.
    public static let maxShellsPerSession = 64
    /// How much of a badge's text the names may take before `+N more`.
    public static let maxBadgeNamesLength = 72
    /// How many agents a badge's help lists before `+N more`.
    public static let maxHelpNames = 12
    /// Longer than any real subagent run; only a net for a missed stop.
    public static let maxAge: TimeInterval = 6 * 60 * 60

    public init() {}

    public func count(sessionID: String) -> Int { sessions[sessionID]?.count ?? 0 }

    public func agents(sessionID: String) -> [Agent] { sessions[sessionID] ?? [] }

    /// The agents that ended their turn and wait on a shell they started.
    public func waiting(sessionID: String) -> [Agent] { agents(sessionID: sessionID).filter(\.isWaiting) }

    /// The task the subagent was started with, escaped for display.
    public func description(sessionID: String, agentID: String?) -> String? {
        agentID.flatMap { started[sessionID]?.descriptions[$0] }
    }

    /// `nil` when nothing runs in the session.
    public func badge(sessionID: String) -> Badge? {
        let agents = agents(sessionID: sessionID)
        guard !agents.isEmpty else { return nil }
        let names = agents.map { agent in
            Self.name(agent.description ?? typeName(of: agent, sessionID: sessionID), waiting: agent.waitingNote)
        }
        let help = agents.prefix(Self.maxHelpNames).map { agent -> String in
            let type = typeName(of: agent, sessionID: sessionID)
            guard let description = agent.description else { return Self.name(type, waiting: agent.waitingNote) }
            return "\(description) (\([type, agent.waitingNote].compactMap { $0 }.joined(separator: ", ")))"
        }
        let more = agents.count > Self.maxHelpNames ? "; +\(agents.count - Self.maxHelpNames) more" : ""
        let noun = agents.count == 1 ? "subagent" : "subagents"
        return Badge(
            count: agents.count == 1 ? "1 agent" : "\(agents.count) agents",
            names: Self.list(names),
            help: "\(agents.count) \(noun) working: \(help.joined(separator: "; "))\(more)"
        )
    }

    /// `Site designer · Promo video · +3 more`: the first name always, then
    /// the next ones while they fit in `limit` characters. Names are joined
    /// with a dot because a task's own text often has a comma. `unnamed`
    /// more agents have no name here; they count in `+N more`.
    public static func list(_ names: [String], limit: Int = maxBadgeNamesLength, unnamed: Int = 0) -> String {
        var shown: [String] = []
        var length = 0
        for name in names {
            if !shown.isEmpty, length + name.count + 3 > limit { break }
            shown.append(name)
            length += name.count + 3
        }
        let more = names.count - shown.count + max(0, unnamed)
        if more > 0 { shown.append("+\(more) more") }
        return shown.joined(separator: " · ")
    }

    /// `Site designer (waiting on 1 shell)`.
    static func name(_ name: String, waiting: String?) -> String {
        waiting.map { "\(name) (\($0))" } ?? name
    }

    /// `general-purpose #2`; `agent` when the type is unknown.
    private func typeName(of agent: Agent, sessionID: String) -> String {
        label(sessionID: sessionID, agentID: agent.id, agentType: agent.type)?.name ?? "agent"
    }

    /// The label of the subagent that sent `request`; `nil` when the main
    /// agent asks. A subagent this value never saw start (the app started
    /// later, or the entry was dropped) gets its type alone, and the task the
    /// request itself carries, if any.
    public func label(for request: PendingRequest) -> Label? {
        guard let label = label(sessionID: request.sessionID, agentID: request.agentID, agentType: request.agentType)
        else { return nil }
        guard label.description == nil, let carried = request.agentDescription.flatMap(Self.displayDescription)
        else { return label }
        return Label(type: label.type, number: label.number, description: carried)
    }

    public func label(sessionID: String, agentID: String?, agentType: String?) -> Label? {
        guard let type = Self.displayType(agentType) else { return nil }
        let description = description(sessionID: sessionID, agentID: agentID)
        guard let agentID, let session = started[sessionID], let entry = session.entries[agentID],
              entry.type == type, session.perType[type, default: 0] > 1
        else { return Label(type: type, description: description) }
        return Label(type: type, number: entry.number, description: description)
    }

    /// `agent_type` as shown: one line, control characters made visible; `nil` when there is nothing to show.
    private static func displayType(_ type: String?) -> String? {
        type.map(ElicitationRequest.label).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// A task description as shown: one line, control characters made
    /// visible, at most `maxDescriptionLength` characters; `nil` when there
    /// is nothing to show.
    public static func displayDescription(_ text: String) -> String? {
        let shown = ElicitationRequest.display(ToolSummary.firstLine(of: text), limit: maxDescriptionLength).text
        return shown.isEmpty ? nil : shown
    }

    /// Applies a hook event. Returns whether anything changed.
    @discardableResult
    public mutating func handle(_ event: HookEvent, payload: HookPayload, now: Date = .now) -> Bool {
        guard let sessionID = payload.sessionID else { return false }
        var changed = false
        switch event {
        case .subagentStart:
            guard let id = payload.agentID, !id.isEmpty else { return false }
            start(id: id, type: payload.agentType, sessionID: sessionID, now: now)
            changed = true
        case .subagentStop:
            changed = stop(payload, sessionID: sessionID, now: now)
        case .sessionEnd:
            started[sessionID] = nil
            startedSessions.removeAll { $0 == sessionID }
            return sessions.removeValue(forKey: sessionID) != nil
        default:
            if event == .postToolUse { changed = noteToolResult(payload, sessionID: sessionID, now: now) }
            // Any other event from inside a subagent shows it is alive.
            if let id = payload.agentID, var agents = sessions[sessionID],
               let index = agents.firstIndex(where: { $0.id == id })
            {
                agents[index].lastSeen = now
                sessions[sessionID] = agents
            }
        }
        if let tasks = payload.raw["background_tasks"]?.arrayValue {
            let trims = event == .stop || event == .stopFailure
            changed = reconcile(tasks, sessionID: sessionID, trims: trims, now: now) || changed
        }
        return changed
    }

    /// When a background task started, or an agent the app never saw start; `nil` when nothing told it.
    public func taskStart(sessionID: String, taskID: String?) -> Date? {
        taskID.flatMap { started[sessionID]?.shellStarts[$0] }
    }

    private mutating func noteShellStart(_ id: String, sessionID: String, now: Date) {
        remember(sessionID) { session in
            guard session.shellStarts[id] == nil else { return }
            session.shellStarts[id] = now
            session.shellOrder.append(id)
            if session.shellOrder.count > Self.maxShellsPerSession {
                for dropped in session.shellOrder.prefix(session.shellOrder.count - Self.maxShellsPerSession) {
                    session.shellStarts[dropped] = nil
                }
                session.shellOrder.removeFirst(session.shellOrder.count - Self.maxShellsPerSession)
            }
        }
    }

    /// Claude Code's files say when a task or an agent started that the app never saw start. Changes nothing it knows.
    public mutating func learnStart(sessionID: String, id: String, at date: Date) {
        noteShellStart(id, sessionID: sessionID, now: date)
    }

    /// What a `PostToolUse` says about subagents: the task of the agent an
    /// `Agent` call started, and the background shell a subagent's call
    /// started.
    private mutating func noteToolResult(_ payload: HookPayload, sessionID: String, now: Date) -> Bool {
        guard let response = payload.raw["tool_response"] else { return false }
        var changed = false
        if payload.toolName == "Agent" || payload.toolName == "Task",
           let agentID = response["agentId"]?.stringValue,
           let text = response["description"]?.stringValue ?? payload.toolInput?["description"]?.stringValue
        {
            changed = describe(agentID, as: text, sessionID: sessionID)
        }
        if let shell = response["backgroundTaskId"]?.stringValue, !shell.isEmpty {
            noteShellStart(shell, sessionID: sessionID, now: now)
        }
        if let owner = payload.agentID, let shell = response["backgroundTaskId"]?.stringValue, !shell.isEmpty,
           var agents = sessions[sessionID], let index = agents.firstIndex(where: { $0.id == owner }),
           !agents[index].shells.contains(shell)
        {
            agents[index].shells.append(shell)
            if agents[index].shells.count > Self.maxShellsPerAgent {
                agents[index].shells.removeFirst(agents[index].shells.count - Self.maxShellsPerAgent)
            }
            sessions[sessionID] = agents
            // Nothing shows a running agent's shells; they count when it stops.
        }
        return changed
    }

    /// The agent's turn ended: it goes, or stays as waiting while the
    /// payload's `background_tasks` lists a shell it started.
    private mutating func stop(_ payload: HookPayload, sessionID: String, now: Date) -> Bool {
        guard let id = payload.agentID, var agents = sessions[sessionID],
              let index = agents.firstIndex(where: { $0.id == id })
        else { return false }
        let live = payload.raw["background_tasks"]?.arrayValue.map(Self.inFlight)?.other ?? []
        agents[index].shells.removeAll { !live.contains($0) }
        if agents[index].shells.isEmpty {
            agents.remove(at: index)
        } else {
            agents[index].isWaiting = true
            agents[index].lastSeen = now
        }
        sessions[sessionID] = agents.isEmpty ? nil : agents
        return true
    }

    /// The tasks of a `background_tasks` list that are not over: subagents
    /// and teammates (how many, their IDs and tasks), and the IDs of
    /// everything else.
    private static func inFlight(
        _ tasks: [JSONValue]
    ) -> (agentCount: Int, agents: [String: String?], other: Set<String>) {
        var agentCount = 0
        var agents: [String: String?] = [:]
        var other: Set<String> = []
        for task in tasks {
            if let status = task["status"]?.stringValue?.lowercased(), BackgroundWork.endedStatuses.contains(status) {
                continue
            }
            let id = task["id"]?.stringValue
            switch task["type"]?.stringValue {
            case "subagent", "teammate":
                agentCount += 1
                if let id { agents[id] = .some(task["description"]?.stringValue) }
            default:
                if let id { other.insert(id) }
            }
        }
        return (agentCount, agents, other)
    }

    /// Brings a session in line with a payload's `background_tasks`: names
    /// the agents it lists, lets go of waiting agents whose shells are over,
    /// and, at a turn's end (`trims`), of running agents it no longer lists.
    private mutating func reconcile(_ tasks: [JSONValue], sessionID: String, trims: Bool, now: Date) -> Bool {
        let listed = Self.inFlight(tasks)
        var changed = false
        for (id, text) in listed.agents {
            if let text, describe(id, as: text, sessionID: sessionID) { changed = true }
        }
        guard var agents = sessions[sessionID] else { return changed }
        let before = agents
        for index in agents.indices where agents[index].isWaiting {
            agents[index].shells.removeAll { !listed.other.contains($0) }
            if !agents[index].shells.isEmpty { agents[index].lastSeen = now }
        }
        agents.removeAll { $0.isWaiting && $0.shells.isEmpty }
        let running = agents.filter { !$0.isWaiting }
        if trims, running.count > listed.agentCount {
            var kept = Set(running.filter { listed.agents[$0.id] != nil }.map(\.id))
            for agent in running.reversed() where kept.count < listed.agentCount { kept.insert(agent.id) }
            agents.removeAll { !$0.isWaiting && !kept.contains($0.id) }
        }
        guard agents != before else { return changed }
        sessions[sessionID] = agents.isEmpty ? nil : agents
        return true
    }

    /// Remembers an agent's task. Returns whether it is new.
    private mutating func describe(_ id: String, as text: String, sessionID: String) -> Bool {
        guard !id.isEmpty, let description = Self.displayDescription(text) else { return false }
        var changed = false
        remember(sessionID) { session in
            guard session.descriptions[id] != description else { return }
            changed = true
            if session.descriptions[id] == nil { session.described.append(id) }
            session.descriptions[id] = description
            if session.described.count > Self.maxNumberedPerSession {
                for dropped in session.described.prefix(session.described.count - Self.maxNumberedPerSession) {
                    session.descriptions[dropped] = nil
                }
                session.described.removeFirst(session.described.count - Self.maxNumberedPerSession)
            }
        }
        guard changed, var agents = sessions[sessionID], let index = agents.firstIndex(where: { $0.id == id })
        else { return changed }
        agents[index].description = description
        sessions[sessionID] = agents
        return true
    }

    /// What Claude Code's own record says of an agent this value never saw
    /// start (`SubagentMeta`): its type and task. Changes nothing it knows.
    @discardableResult
    public mutating func learn(sessionID: String, agentID: String, type: String?, description: String?) -> Bool {
        guard !agentID.isEmpty else { return false }
        let known = started[sessionID]?.entries[agentID] != nil
        if !known { number(id: agentID, type: Self.displayType(type), sessionID: sessionID) }
        let described = description.map { describe(agentID, as: $0, sessionID: sessionID) } ?? false
        return described || (!known && started[sessionID]?.entries[agentID] != nil)
    }

    /// Drops agents not heard from for `maxAge`.
    public mutating func removeExpired(now: Date, maxAge: TimeInterval = Self.maxAge) {
        for (sessionID, agents) in sessions {
            let kept = agents.filter { now.timeIntervalSince($0.lastSeen) <= maxAge }
            if kept.count != agents.count { sessions[sessionID] = kept.isEmpty ? nil : kept }
        }
    }

    public mutating func removeAll() {
        sessions.removeAll()
        started.removeAll()
        startedSessions.removeAll()
    }

    /// Changes what is remembered about a session's subagents, and marks
    /// the session as the most recently used.
    private mutating func remember(_ sessionID: String, _ change: (inout Started) -> Void) {
        startedSessions.removeAll { $0 == sessionID }
        startedSessions.append(sessionID)
        if startedSessions.count > Self.maxSessions {
            for dropped in startedSessions.prefix(startedSessions.count - Self.maxSessions) { started[dropped] = nil }
            startedSessions.removeFirst(startedSessions.count - Self.maxSessions)
        }
        var session = started[sessionID] ?? Started()
        change(&session)
        started[sessionID] = session
    }

    /// Gives a subagent its number, once.
    private mutating func number(id: String, type: String?, sessionID: String) {
        remember(sessionID) { session in
            guard let type, session.entries[id] == nil,
                  session.perType[type] != nil || session.perType.count < Self.maxNumberedTypes
            else { return }
            let number = session.perType[type, default: 0] + 1
            session.perType[type] = number
            session.entries[id] = Started.Entry(type: type, number: number)
            session.order.append(id)
            if session.order.count > Self.maxNumberedPerSession {
                for dropped in session.order.prefix(session.order.count - Self.maxNumberedPerSession) {
                    session.entries[dropped] = nil
                }
                session.order.removeFirst(session.order.count - Self.maxNumberedPerSession)
            }
        }
    }

    private mutating func start(id: String, type: String?, sessionID: String, now: Date) {
        number(id: id, type: Self.displayType(type), sessionID: sessionID)
        var agents = sessions[sessionID] ?? []
        if let index = agents.firstIndex(where: { $0.id == id }) {
            // Resumed (a shell it waited on ended), or a teammate taking
            // its next message: same agent, running again.
            agents[index].lastSeen = now
            agents[index].isWaiting = false
        } else {
            agents.append(Agent(
                id: id, type: Self.displayType(type), startedAt: now, lastSeen: now,
                description: description(sessionID: sessionID, agentID: id)))
            if agents.count > Self.maxPerSession { agents.removeFirst(agents.count - Self.maxPerSession) }
        }
        sessions[sessionID] = agents
        if sessions.count > Self.maxSessions {
            let quietest = sessions
                .filter { $0.key != sessionID }
                .min { ($0.value.map(\.lastSeen).max() ?? .distantPast) < ($1.value.map(\.lastSeen).max() ?? .distantPast) }
            if let quietest { sessions[quietest.key] = nil }
        }
    }
}

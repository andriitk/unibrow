public import Foundation

/// Why Claude Code stopped a turn early (`StopFailure`'s `error`).
public enum StopFailureKind: Sendable, Hashable {
    case rateLimit, overloaded, authenticationFailed, organizationNotAllowed, accountOnHold
    case billing, invalidRequest, modelNotFound, serverError, maxOutputTokens, cloudCredentials
    /// `unknown`, or a value a newer Claude Code adds (kept for display, escaped).
    case other(String)

    public init(_ error: String?) {
        switch error {
        case "rate_limit": self = .rateLimit
        case "overloaded": self = .overloaded
        case "authentication_failed": self = .authenticationFailed
        case "oauth_org_not_allowed": self = .organizationNotAllowed
        case "account_on_hold": self = .accountOnHold
        case "billing_error": self = .billing
        case "invalid_request": self = .invalidRequest
        case "model_not_found": self = .modelNotFound
        case "server_error": self = .serverError
        case "max_output_tokens": self = .maxOutputTokens
        case "cloud_credential_error": self = .cloudCredentials
        default: self = .other(error ?? "unknown")
        }
    }

    /// Short, human-readable reason for the card's title.
    public var title: String {
        switch self {
        case .rateLimit: "Rate limit reached"
        case .overloaded: "The API is overloaded"
        case .authenticationFailed: "Authentication failed"
        case .organizationNotAllowed: "Organization not allowed"
        case .accountOnHold: "Account on hold"
        case .billing: "Billing problem"
        case .invalidRequest: "Invalid request"
        case .modelNotFound: "Model not found"
        case .serverError: "API server error"
        case .maxOutputTokens: "Output token limit reached"
        case .cloudCredentials: "Cloud credentials could not be loaded"
        case .other(let raw) where raw == "unknown" || raw.isEmpty: "API error"
        case .other(let raw): "API error (\(ElicitationRequest.label(raw)))"
        }
    }

    /// What usually helps.
    public var hint: String? {
        switch self {
        case .rateLimit: "Wait for the limit to reset, then continue."
        case .overloaded, .serverError: "Try again in a moment."
        case .authenticationFailed: "Sign in again with /login."
        case .organizationNotAllowed, .accountOnHold, .billing: "Check your account."
        case .modelNotFound: "Pick another model with /model."
        case .maxOutputTokens: "Ask Claude to continue."
        case .cloudCredentials: "Refresh your cloud provider credentials."
        case .invalidRequest, .other: nil
        }
    }
}

/// Something about a session that needs the user, without a request to
/// answer: the turn failed, or a background agent waits for input.
public struct SessionAlert: Sendable, Identifiable, Hashable {
    public enum Kind: Sendable, Hashable {
        /// `StopFailure`: the turn ended on an API error. `details` is
        /// escaped and capped.
        case stopFailure(StopFailureKind, details: String?)
        /// `Notification` / `agent_needs_input` (escaped).
        case needsInput(title: String?, message: String)
    }

    /// Which place of its session an alert fills. Every agent of a session has
    /// one for a failure and one for waiting, so three subagents that fail are
    /// three alerts, and a waiting agent never takes a failure's place.
    public struct Key: Sendable, Hashable {
        public let sessionID: String
        /// `agent_id`; `nil` for the main agent.
        public let agentID: String?
        public let isFailure: Bool

        public init(sessionID: String, agentID: String?, isFailure: Bool) {
            self.sessionID = sessionID
            self.agentID = agentID
            self.isFailure = isFailure
        }
    }

    public let sessionID: String
    public let cwd: String
    public let kind: Kind
    public let receivedAt: Date
    public var branch: String?
    /// The folder the session started in (`SessionOrigins`), which names
    /// the project; `nil` when unknown, and `cwd` names it.
    public var startFolder: String?
    public var projectRoot: String?
    public var hostPID: Int32?
    /// Set when the hook fired inside a subagent: which one (`agent_id`) and
    /// its kind (`agent_type`). `nil` for the main agent.
    public var agentID: String?
    public var agentType: String?

    public var key: Key { Key(sessionID: sessionID, agentID: agentID, isFailure: isFailure) }

    public var id: Key { key }

    public init(sessionID: String, cwd: String, kind: Kind, receivedAt: Date = .now) {
        self.sessionID = sessionID
        self.cwd = cwd
        self.kind = kind
        self.receivedAt = receivedAt
    }

    static let maxDetailLength = 2_000

    /// From a `StopFailure` or an `agent_needs_input` notification; `nil` for
    /// anything else.
    public init?(event: HookEvent, payload: HookPayload, receivedAt: Date = .now) {
        guard let sessionID = payload.sessionID else { return nil }
        let kind: Kind
        switch event {
        case .stopFailure:
            let parts = [payload.raw["error_details"]?.stringValue, payload.raw["last_assistant_message"]?.stringValue]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            var unique: [String] = []
            for part in parts where !unique.contains(part) { unique.append(part) }
            let details = unique.isEmpty ? nil : ElicitationRequest.display(unique.joined(separator: "\n"), limit: Self.maxDetailLength).text
            kind = .stopFailure(StopFailureKind(payload.raw["error"]?.stringValue), details: details)
        case .notification where payload.notificationType == "agent_needs_input":
            let message = ElicitationRequest.display(payload.raw["message"]?.stringValue ?? "", limit: 500).text
            let title = payload.raw["title"]?.stringValue.map(ElicitationRequest.label).flatMap { $0.isEmpty ? nil : $0 }
            kind = .needsInput(title: title, message: message)
        default:
            return nil
        }
        self.init(sessionID: sessionID, cwd: payload.cwd ?? "", kind: kind, receivedAt: receivedAt)
        agentID = payload.agentID
        agentType = payload.agentType
    }

    public var isFailure: Bool {
        if case .stopFailure = kind { true } else { false }
    }

    public var projectName: String {
        let name = URL(filePath: startFolder ?? cwd).lastPathComponent
        return name.isEmpty || name == "/" ? "Claude Code" : name
    }

    public var sessionTag: String { String(sessionID.prefix(4)) }

    /// "Session stopped: Rate limit reached", "Agent stopped: Rate limit
    /// reached" for a subagent (its session goes on), or "Background agent
    /// needs input".
    public var headline: String {
        switch kind {
        case .stopFailure(let error, _): "\(agentID == nil ? "Session" : "Agent") stopped: \(error.title)"
        case .needsInput: "Background agent needs input"
        }
    }

    /// The failure's reason, `Rate limit reached`; `nil` for a waiting agent.
    public var failureTitle: String? {
        if case .stopFailure(let error, _) = kind { error.title } else { nil }
    }
}

/// Alerts, newest first, one per agent and kind in each session
/// (``SessionAlert/Key``).
///
/// A failure of the **main agent** goes away when the user opens or dismisses
/// it, when the main agent itself moves on (its next prompt, a finished turn,
/// a request of its own), at the session's end, or after `maxAge`.
///
/// A failure of a **subagent** goes away only when the user opens or dismisses
/// it, at the session's end, or after `maxAge`. Nothing else in the session
/// says the user saw it: the main agent's turns go on without the subagent
/// (Claude Code even starts one by itself when a background subagent ends),
/// and other agents' events are about them.
///
/// A **waiting** agent's alert goes as before: when the session moves on in
/// any way, including tool activity.
public struct SessionAlerts: Sendable, Equatable {
    public private(set) var items: [SessionAlert] = []

    public static let maxAge: TimeInterval = 30 * 60
    public static let maxItems = 50
    /// Most alerts kept per session; the oldest of the session goes first.
    public static let maxPerSession = 8

    public init(items: [SessionAlert] = []) {
        self.items = items
    }

    public var isEmpty: Bool { items.isEmpty }
    public var count: Int { items.count }

    /// The session's alerts, newest first.
    public func items(sessionID: String) -> [SessionAlert] {
        items.filter { $0.sessionID == sessionID }
    }

    /// Adds an alert, replacing an older one with the same key.
    public mutating func record(_ alert: SessionAlert) {
        items.removeAll { $0.key == alert.key }
        items.insert(alert, at: 0)
        let ofSession = items.indices.filter { items[$0].sessionID == alert.sessionID }
        if ofSession.count > Self.maxPerSession {
            for index in ofSession.dropFirst(Self.maxPerSession).reversed() { items.remove(at: index) }
        }
        if items.count > Self.maxItems { items.removeLast(items.count - Self.maxItems) }
    }

    @discardableResult
    public mutating func remove(_ key: SessionAlert.Key) -> SessionAlert? {
        guard let index = items.firstIndex(where: { $0.key == key }) else { return nil }
        return items.remove(at: index)
    }

    /// Removes every alert of the session. Returns them.
    @discardableResult
    public mutating func remove(sessionID: String) -> [SessionAlert] {
        removeAll { $0.sessionID == sessionID }
    }

    public mutating func update(_ key: SessionAlert.Key, _ change: (inout SessionAlert) -> Void) {
        guard let index = items.firstIndex(where: { $0.key == key }) else { return }
        change(&items[index])
    }

    /// Removes the session's alerts that `event`, fired by `agentID` (`nil`:
    /// the main agent), shows the user no longer needs. Returns them.
    @discardableResult
    public mutating func handle(_ event: HookEvent, sessionID: String, agentID: String?) -> [SessionAlert] {
        switch event {
        case .sessionEnd:
            return remove(sessionID: sessionID)
        case .userPromptSubmit, .stop, .permissionRequest, .elicitation:
            // The main agent moved on: its own failure is stale. A
            // subagent's stays, and so does the main agent's when another
            // agent asks. A waiting agent got its input either way.
            return removeAll { alert in
                alert.sessionID == sessionID && (!alert.isFailure || (alert.agentID == nil && agentID == nil))
            }
        case .postToolUse, .postToolUseFailure, .permissionDenied, .postToolBatch:
            // Work goes on, so the agent got its input; a failure stays
            // until the user sees it.
            return removeAll { $0.sessionID == sessionID && !$0.isFailure }
        case .stopFailure, .notification:
            // A new alert takes its own place through `record`.
            return []
        case .subagentStart, .subagentStop:
            // Subagents come and go inside a turn; they say nothing about
            // whether the user saw the alert. A subagent's `SubagentStop`
            // may follow its own failure at once.
            return []
        }
    }

    /// Removes what is older than `maxAge` at `now`. Returns it.
    @discardableResult
    public mutating func removeExpired(now: Date, maxAge: TimeInterval = Self.maxAge) -> [SessionAlert] {
        removeAll { now.timeIntervalSince($0.receivedAt) > maxAge }
    }

    public mutating func removeAll() {
        items.removeAll()
    }

    private mutating func removeAll(where shouldRemove: (SessionAlert) -> Bool) -> [SessionAlert] {
        let removed = items.filter(shouldRemove)
        if !removed.isEmpty { items.removeAll(where: shouldRemove) }
        return removed
    }
}

extension SessionAlerts {
    /// A line of the notch's alert list: a session's failures together, or
    /// one waiting agent.
    public enum Row: Sendable, Hashable, Identifiable {
        /// Every failure of one session, newest first; never empty.
        case failures([SessionAlert])
        case waiting(SessionAlert)

        public enum ID: Sendable, Hashable {
            case failures(sessionID: String)
            case waiting(SessionAlert.Key)
        }

        public var id: ID {
            switch self {
            case .failures(let alerts): .failures(sessionID: alerts.first?.sessionID ?? "")
            case .waiting(let alert): .waiting(alert.key)
            }
        }

        /// The row's newest alert: what its mark, place and age show.
        public var newest: SessionAlert {
            switch self {
            case .failures(let alerts): alerts[0]
            case .waiting(let alert): alert
            }
        }

        /// Every alert the row stands for, newest first.
        public var alerts: [SessionAlert] {
            switch self {
            case .failures(let alerts): alerts
            case .waiting(let alert): [alert]
            }
        }
    }

    /// The notch's lines, newest first: one per session for its failures,
    /// at the place of its newest one, and one per waiting agent.
    public var rows: [Row] {
        var rows: [Row] = []
        var failureRow: [String: Int] = [:]
        for alert in items {
            guard alert.isFailure else {
                rows.append(.waiting(alert))
                continue
            }
            if let index = failureRow[alert.sessionID], case .failures(let alerts) = rows[index] {
                rows[index] = .failures(alerts + [alert])
            } else {
                failureRow[alert.sessionID] = rows.count
                rows.append(.failures([alert]))
            }
        }
        return rows
    }

    /// `3 agents failed`: the line of a session whose agents failed.
    public static func failedHeadline(count: Int) -> String {
        count == 1 ? "1 agent failed" : "\(count) agents failed"
    }
}

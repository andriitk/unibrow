/// The agent tool an event in the notch comes from, named on every card's
/// source chip. Today every event arrives through Claude Code's hooks, so
/// every request, alert and notice says Claude Code; a value, not a string in
/// the views, so another source only has to set its own.
public struct EventSource: Sendable, Hashable {
    /// What the chip says: `Claude Code`.
    public let name: String

    public init(name: String) {
        self.name = name
    }

    /// Claude Code, the source of every hook event.
    public static let claudeCode = EventSource(name: "Claude Code")
}

extension PendingRequest {
    /// Where the request comes from; every request arrives through Claude Code's hooks.
    public var source: EventSource { .claudeCode }
}

extension SessionAlert {
    /// Where the alert comes from; every alert arrives through Claude Code's hooks.
    public var source: EventSource { .claudeCode }
}

extension FinishedSession {
    /// Where the notice comes from; every notice arrives through Claude Code's hooks.
    public var source: EventSource { .claudeCode }
}

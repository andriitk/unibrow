import Foundation

/// Which kinds of notices the notch on this host shows. Never empty, by construction: a filter comes from ``all``,
/// from what is stored (``init(hidden:showsFinishedSessions:)``, which repairs an impossible value) or from
/// ``toggling(_:)``, which answers `nil` instead of an empty one.
///
/// Requests, questions and MCP forms are no notices: Claude waits for them, so nothing here can hide one.
struct NoticeFilter: Equatable, Sendable {
    /// The kinds that show; never empty.
    let kinds: Set<NoticeKind>

    /// Every kind: the default.
    static let all = NoticeFilter(kinds: Set(NoticeKind.allCases))

    /// What the "Show Finished Sessions" switch, which this filter replaced, left on the notch while it was off.
    static let withoutFinishedSessions = NoticeFilter(kinds: [.turnFailed, .needsInput])

    private init(kinds: Set<NoticeKind>) { self.kinds = kinds }

    func contains(_ kind: NoticeKind) -> Bool { kinds.contains(kind) }

    /// The filter with `kind` turned the other way; `nil` when `kind` is the last one that shows.
    func toggling(_ kind: NoticeKind) -> NoticeFilter? {
        let next = kinds.symmetricDifference([kind])
        return next.isEmpty ? nil : NoticeFilter(kinds: next)
    }
}

// MARK: - Stored

extension NoticeFilter {
    /// The kinds that do not show, by name. What is hidden is stored, not what shows: a kind that a later version adds
    /// then shows until someone turns it off.
    static let hiddenKey = "hiddenNotices"

    /// The switch this filter replaced, for green and blue together. Still written, so that an older version of the
    /// app, put back, follows the choice as far as it can.
    static let showsFinishedSessionsKey = "showsFinishedSessions"

    /// What the old switch says for this filter. It knows only both or none, so one of the two is enough to show
    /// both: an older version shows a notice too many, never one too few.
    var showsFinishedSessions: Bool { contains(.finished) || contains(.update) }

    /// Reads the stored choice; `nil` is a key that is not there.
    ///
    /// Only the old switch: it was off, so green and blue stay off; or on. Both, and the old one does not say what
    /// this filter would have written: an older version ran in between and its switch was clicked, so that click
    /// counts. Names this version does not know are ignored, and a list that hides everything hides nothing.
    init(hidden: [String]?, showsFinishedSessions old: Bool?) {
        let fromOldSwitch: NoticeFilter = old == false ? .withoutFinishedSessions : .all
        guard let hidden else {
            self = fromOldSwitch
            return
        }
        let shown = NoticeKind.allCases.filter { !hidden.contains($0.storedName) }
        let stored: NoticeFilter = shown.isEmpty ? .all : NoticeFilter(kinds: Set(shown))
        self = old == nil || old == stored.showsFinishedSessions ? stored : fromOldSwitch
    }

    /// Reading writes nothing, so it gives the same answer every time.
    init(defaults: UserDefaults) {
        self.init(
            hidden: defaults.stringArray(forKey: Self.hiddenKey),
            showsFinishedSessions: defaults.object(forKey: Self.showsFinishedSessionsKey) as? Bool)
    }

    func save(to defaults: UserDefaults) {
        defaults.set(NoticeKind.allCases.filter { !contains($0) }.map(\.storedName), forKey: Self.hiddenKey)
        defaults.set(showsFinishedSessions, forKey: Self.showsFinishedSessionsKey)
    }
}

extension NoticeKind {
    /// The kind's name in the stored list. Never change one: it would show again for whoever had it off.
    fileprivate var storedName: String {
        switch self {
        case .finished: "finished"
        case .update: "update"
        case .turnFailed: "turnFailed"
        case .needsInput: "needsInput"
        }
    }
}

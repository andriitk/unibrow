import Darwin
import Foundation
import Testing
@testable import UnibrowApp
import UnibrowCore
import UnibrowNotchUI

/// Which kinds of notices the notch shows: the choice itself and how it is stored.
@MainActor
@Suite("Notice filter")
struct NoticeFilterTests {
    /// All fifteen filters there can be, reached by clicks alone.
    static let every: [NoticeFilter] = {
        var found = [NoticeFilter.all]
        var index = 0
        while index < found.count {
            for kind in NoticeKind.allCases {
                if let next = found[index].toggling(kind), !found.contains(next) { found.append(next) }
            }
            index += 1
        }
        return found
    }()

    @Test("Clicks reach every choice but the empty one; the last kind that is on stays on")
    func lastOneStays() {
        #expect(Self.every.count == 15)
        #expect(Self.every.allSatisfy { !$0.kinds.isEmpty })
        for filter in Self.every {
            for kind in NoticeKind.allCases {
                let next = filter.toggling(kind)
                if filter.kinds == [kind] {
                    #expect(next == nil)
                } else {
                    #expect(next?.contains(kind) == !filter.contains(kind))
                    #expect(next?.toggling(kind) == filter)
                }
            }
        }
    }

    struct Stored: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let hidden: [String]?
        let old: Bool?
        let kinds: Set<NoticeKind>

        init(_ name: String, hidden: [String]?, old: Bool?, _ kinds: Set<NoticeKind>) {
            testDescription = name
            self.hidden = hidden
            self.old = old
            self.kinds = kinds
        }
    }

    nonisolated static let everyKind = Set(NoticeKind.allCases)

    @Test("What is stored, by this version or the one before, gives this choice", arguments: [
        Stored("a new install", hidden: nil, old: nil, everyKind),
        Stored("the old switch was on", hidden: nil, old: true, everyKind),
        Stored("the old switch was off", hidden: nil, old: false, [.turnFailed, .needsInput]),
        Stored("nothing hidden", hidden: [], old: true, everyKind),
        Stored("one of green and blue hidden", hidden: ["update"], old: true, [.finished, .turnFailed, .needsInput]),
        Stored("both hidden", hidden: ["finished", "update"], old: false, [.turnFailed, .needsInput]),
        Stored("only blue left", hidden: ["finished", "turnFailed", "needsInput"], old: true, [.update]),
        Stored("without the old switch", hidden: ["turnFailed"], old: nil, [.finished, .update, .needsInput]),
        // An older version ran in between and its switch was clicked: the later click counts.
        Stored("turned off in an older version", hidden: ["turnFailed"], old: false, [.turnFailed, .needsInput]),
        Stored("turned on in an older version", hidden: ["finished", "update"], old: true, everyKind),
        Stored("turned off there with only green left", hidden: ["update", "turnFailed", "needsInput"], old: false, [.turnFailed, .needsInput]),
        // Not from this version's menu.
        Stored("everything hidden", hidden: ["finished", "update", "turnFailed", "needsInput"], old: nil, everyKind),
        Stored("a kind of a later version", hidden: ["someday", "finished"], old: true, [.update, .turnFailed, .needsInput]),
    ])
    func reading(_ stored: Stored) {
        #expect(NoticeFilter(hidden: stored.hidden, showsFinishedSessions: stored.old).kinds == stored.kinds)
    }

    /// The app's settings in a folder of their own, never the real ones.
    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ubf-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let domain = folder.appending(path: "settings").path(percentEncoded: false)
        let defaults = try #require(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        try body(defaults)
    }

    @Test("Every choice is read back as it was saved, however often")
    func roundTrip() throws {
        try withDefaults { defaults in
            #expect(NoticeFilter(defaults: defaults) == .all)
            for filter in Self.every {
                filter.save(to: defaults)
                #expect(NoticeFilter(defaults: defaults) == filter)
                #expect(NoticeFilter(defaults: defaults) == filter)
            }
        }
    }

    @Test("The old switch off carries over, and reading it changes nothing stored")
    func migration() throws {
        try withDefaults { defaults in
            defaults.set(false, forKey: "showsFinishedSessions")
            for _ in 0..<2 { #expect(NoticeFilter(defaults: defaults).kinds == [.turnFailed, .needsInput]) }
            #expect(defaults.object(forKey: NoticeFilter.hiddenKey) == nil)
            #expect(defaults.bool(forKey: "showsFinishedSessions") == false)
        }
    }

    @Test("An older version put back reads its own switch: off only when green and blue are both off")
    func downgrade() throws {
        try withDefaults { defaults in
            for filter in Self.every {
                filter.save(to: defaults)
                let old = defaults.object(forKey: "showsFinishedSessions") as? Bool
                #expect(old == (filter.contains(.finished) || filter.contains(.update)))
            }
        }
    }

    @Test("The menu has the choice under the notch's settings and no switch for finished sessions")
    func menu() throws {
        var state = MenuStates.plain
        let filter = try #require(NoticeFilter.all.toggling(.update))
        state.notices = filter
        let items = StatusMenu.items(for: state)
        #expect(items.filter { if case .notices = $0 { true } else { false } } == [.notices(filter, .notch)])
        // Off and on give two menus, or an open one would not follow a click.
        #expect(items != StatusMenu.items(for: MenuStates.plain))
    }

    @Test("The menu calls the place what it is on this screen", arguments: [
        (ScreenCutout.island, "Island"), (.notch, "Notch"), (.none, "Notch"),
    ])
    func place(cutout: ScreenCutout, name: String) {
        var state = MenuStates.plain
        state.cutout = cutout
        let items = StatusMenu.items(for: state)
        #expect(items.first == .header(name))
        #expect(items.contains(.notices(.all, cutout)))
        #expect(NoticeFilterRow.title(cutout) == "Show in the \(name)")
    }

    @Test("The menu names the kinds in the notch's order and colours")
    func words() {
        #expect(NoticeKind.menuOrder == [.needsInput, .turnFailed, .update, .finished])
        #expect(NoticeKind.menuOrder.map(\.menuTitle) == ["Needs input", "Failed", "Updates", "Finished"])
        #expect(Set(NoticeKind.allCases.map(\.status)).count == 4)
    }
}

/// What the choice does to the notch, and that the mirror never notices it. Through the real socket.
@MainActor
@Suite("Notices the notch shows", .serialized)
struct ShownNoticesTests {
    typealias Rig = NotchInboxTests.Rig
    typealias Mirror = NotchMirrorTests.FakeMirror

    private static func rig(_ filter: NoticeFilter = .all) throws -> (Rig, Mirror) {
        let rig = try Rig()
        let mirror = Mirror()
        rig.inbox.connect(mirror)
        rig.inbox.filter = filter
        return (rig, mirror)
    }

    private static func without(_ kinds: NoticeKind...) throws -> NoticeFilter {
        try kinds.reduce(.all) { try #require($0.toggling($1)) }
    }

    private static func finished(_ session: String) -> FinishedSession {
        FinishedSession(sessionID: session, cwd: "/tmp/repo")
    }

    /// An update that waits on the subagent `a1`.
    private static func update(_ session: String) throws -> FinishedSession {
        let stop = HookPayload(raw: .object([
            "session_id": .string(session), "cwd": .string("/tmp/repo"),
            "background_tasks": .array([
                .object(["id": .string("a1"), "type": .string("subagent"), "status": .string("running")])
            ]),
        ]))
        let notice = try #require(FinishedSession(stopPayload: stop))
        #expect(notice.isUpdate)
        return notice
    }

    private static func failed(_ session: String) -> SessionAlert {
        SessionAlert(sessionID: session, cwd: "/tmp/repo", kind: .stopFailure(.rateLimit, details: nil))
    }

    private static func waiting(_ session: String) -> SessionAlert {
        SessionAlert(sessionID: session, cwd: "/tmp/repo", kind: .needsInput(title: nil, message: "Which one?"))
    }

    private static let agentEnded = NotchInboxTests.event(.subagentStop, extra: ["agent_id": .string("a1")])

    /// One notice of each kind, each from its own session; what `record` answered per kind.
    @discardableResult
    private static func recordAll(_ inbox: NotchInbox) throws -> [NoticeKind: Bool] {
        [
            .finished: inbox.record(finished("s-finished")),
            .update: inbox.record(try update("s-update")),
            .turnFailed: inbox.record(failed("s-failed")),
            .needsInput: inbox.record(waiting("s-waiting")),
        ]
    }

    private static func shown(_ inbox: NotchInbox) -> Set<NoticeKind> {
        Set(inbox.shownFinished.items.map(NoticeKind.init) + inbox.shownAlerts.items.map(NoticeKind.init))
    }

    @Test("The notch shows the kinds that are on and nothing else, and says so for its peek and sound")
    func shows() throws {
        for filter in NoticeFilterTests.every {
            let (rig, mirror) = try Self.rig(filter)
            defer { rig.tearDown() }
            let answers = try Self.recordAll(rig.inbox)
            #expect(Set(answers.filter(\.value).keys) == filter.kinds)
            #expect(Self.shown(rig.inbox) == filter.kinds)
            // The mirror hears of all four whatever the filter says, and is asked to keep hearing.
            #expect(mirror.notices.map(\.sessionID) == ["s-finished", "s-update"])
            #expect(mirror.alerts.map(\.sessionID) == ["s-failed", "s-waiting"])
            #expect(try #require(mirror.notch).showsFinished)
        }
    }

    @Test("Turning a kind off takes its notices off at once, without a word to the mirror; on brings them back")
    func turningOffAndOn() throws {
        for kind in NoticeKind.allCases {
            let (rig, mirror) = try Self.rig()
            defer { rig.tearDown() }
            try Self.recordAll(rig.inbox)
            rig.inbox.filter = try Self.without(kind)
            #expect(Self.shown(rig.inbox) == Set(NoticeKind.allCases).subtracting([kind]))
            #expect(mirror.retired.isEmpty && mirror.retiredAllCount == 0)
            rig.inbox.filter = .all
            #expect(Self.shown(rig.inbox) == Set(NoticeKind.allCases))
            #expect(mirror.notices.count == 2 && mirror.alerts.count == 2)
        }
    }

    /// What a mirror is told, in order enough to compare two runs.
    private struct Told: Equatable {
        var notices: [String]
        var alerts: [String]
        var retired: [String]
        var retiredAll: Int

        @MainActor init(_ mirror: Mirror) {
            notices = mirror.notices.map { "\($0.sessionID) \(NoticeKind($0))" }
            alerts = mirror.alerts.map { "\($0.sessionID) \(NoticeKind($0))" }
            retired = mirror.retired.map { "\($0.0) \($0.1.map { "\($0)" }.sorted())" }
            retiredAll = mirror.retiredAllCount
        }
    }

    @Test("Over a whole life of notices the mirror hears the same with every filter")
    func mirrorHearsTheSame() async throws {
        var expected: Told?
        for filter in NoticeFilterTests.every {
            let (rig, mirror) = try Self.rig(filter)
            defer { rig.tearDown() }
            try Self.recordAll(rig.inbox)
            // The update's last agent ends; the failed session goes on; the waiting agent got its input.
            try await rig.post(NotchInboxTests.event(.subagentStop, session: "s-update", extra: ["agent_id": .string("a1")]))
            try await rig.post(NotchInboxTests.event(.userPromptSubmit, session: "s-failed"))
            try await rig.post(NotchInboxTests.event(.postToolUse, session: "s-waiting"))
            rig.inbox.record(Self.finished("s-waiting"))
            rig.inbox.sweep(now: .now.addingTimeInterval(FinishedSessions.maxAge + 60))
            #expect(rig.inbox.finished.isEmpty && rig.inbox.alerts.isEmpty)
            rig.inbox.stepAside()
            let told = Told(mirror)
            #expect(told.notices == ["s-finished finished", "s-update update", "s-update finished", "s-waiting finished"])
            if let expected { #expect(told == expected, "\(filter.kinds)") } else { expected = told }
        }
    }

    @Test("Updates off, finished on: the update nobody saw becomes a finished notice on the notch")
    func hiddenUpdateFinishes() async throws {
        let (rig, mirror) = try Self.rig(Self.without(.update))
        defer { rig.tearDown() }
        #expect(!rig.inbox.record(try Self.update("s1")))
        #expect(rig.inbox.shownFinished.isEmpty)
        try await rig.post(Self.agentEnded)
        #expect(rig.inbox.shownFinished.items.map(NoticeKind.init) == [.finished])
        #expect(rig.arrivals.last?.retiredFinished == nil)
        #expect(mirror.notices.map(NoticeKind.init) == [.update, .finished])
    }

    @Test("Finished off, updates on: the update leaves the notch when its work ends, its peek too")
    func shownUpdateFinishesUnseen() async throws {
        let (rig, mirror) = try Self.rig(Self.without(.finished))
        defer { rig.tearDown() }
        #expect(rig.inbox.record(try Self.update("s1")))
        #expect(rig.inbox.shownFinished.items.map(NoticeKind.init) == [.update])
        try await rig.post(Self.agentEnded)
        #expect(rig.inbox.shownFinished.isEmpty)
        // What the model takes the peek down by.
        #expect(rig.arrivals.last?.retiredFinished?.sessionID == "s1")
        #expect(mirror.notices.map(NoticeKind.init) == [.update, .finished])

        // The same by the session's next Stop: the finished notice replaces the update and does not show.
        rig.inbox.record(try Self.update("s1"))
        #expect(!rig.inbox.record(Self.finished("s1")))
        #expect(rig.inbox.shownFinished.isEmpty)
    }

    @Test("With both on, the end of the work keeps the notice on the notch, now a finished one")
    func updateFinishesInPlace() async throws {
        let (rig, _) = try Self.rig()
        defer { rig.tearDown() }
        rig.inbox.record(try Self.update("s1"))
        try await rig.post(Self.agentEnded)
        #expect(rig.inbox.shownFinished.items.map(NoticeKind.init) == [.finished])
        #expect(rig.arrivals.last?.retiredFinished == nil)
    }

    @Test("Clear dismisses what the notch shows; a notice it does not show stays, in the mirror too")
    func clear() throws {
        let (rig, mirror) = try Self.rig(Self.without(.update))
        defer { rig.tearDown() }
        try Self.recordAll(rig.inbox)
        rig.inbox.clearFinished()
        #expect(mirror.retired.map(\.0) == ["s-finished"] && mirror.retired.map(\.1) == [[.finished]])
        #expect(rig.inbox.finished.items.map(\.sessionID) == ["s-update"])
        rig.inbox.filter = .all
        rig.inbox.clearFinished()
        #expect(mirror.retired.map(\.0) == ["s-finished", "s-update"])
        #expect(rig.inbox.finished.isEmpty && Self.shown(rig.inbox) == [.turnFailed, .needsInput])
    }

    @Test("A notice dismissed in the mirror while its kind is off does not come back with the kind")
    func dismissedElsewhereWhileOff() throws {
        let (rig, mirror) = try Self.rig(Self.without(.finished, .turnFailed))
        defer { rig.tearDown() }
        let notice = Self.finished("s1")
        let alert = Self.failed("s2")
        rig.inbox.record(notice)
        rig.inbox.record(alert)
        let notch = try #require(mirror.notch)
        notch.dismissed(sessionID: "s1", generation: NoticeKind.generation(of: notice.finishedAt))
        notch.dismissed(sessionID: "s2", generation: NoticeKind.generation(of: alert.receivedAt))
        rig.inbox.filter = .all
        #expect(Self.shown(rig.inbox).isEmpty)
    }

    @Test("Pause ends the notices that do not show as well")
    func pause() throws {
        let (rig, mirror) = try Self.rig(Self.without(.update, .needsInput))
        defer { rig.tearDown() }
        try Self.recordAll(rig.inbox)
        rig.inbox.stepAside()
        rig.inbox.filter = .all
        #expect(Self.shown(rig.inbox).isEmpty)
        #expect(mirror.retiredAllCount == 1)
    }

    @Test("A request shows whatever the filter says")
    func requestsAlwaysShow() async throws {
        for filter in NoticeFilterTests.every where filter.kinds.count == 1 {
            let (rig, mirror) = try Self.rig(filter)
            defer { rig.tearDown() }
            let permission = try await rig.request(NotchInboxTests.bash("s1"))
            let form = try await rig.request(NotchInboxTests.form("s2"))
            #expect(rig.inbox.queue.count == 2 && mirror.opened.count == 2)
            close(permission.hook)
            close(form.hook)
        }
    }
}

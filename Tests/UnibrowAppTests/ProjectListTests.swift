import AppKit
import Testing
import UnibrowCore
@testable import UnibrowApp

@MainActor
@Suite("Projects in the menu")
struct ProjectListTests {
    /// A made-up home folder with two projects, and everything the list reaches outside the process replaced.
    @MainActor
    private final class World {
        let home: URL
        let scripts: URL
        let suite = "unibrow-projects-\(UUID().uuidString)"
        let defaults: UserDefaults
        var surfaces: [RecordingSurface] = []
        var opened: [URL] = []
        var openProblem: String?
        lazy var dialogs = UnibrowDialogs { [unowned self] choose in
            let surface = RecordingSurface(choose: choose)
            self.surfaces.append(surface)
            return surface
        }

        init() throws {
            // The real path: guarded folders are compared after following links, and /var is one.
            let root = try #require(realpath(FileManager.default.temporaryDirectory.path(percentEncoded: false), nil))
            defer { free(root) }
            home = URL(filePath: String(cString: root)).appending(path: suite)
            scripts = home.appending(path: "support/terminal")
            defaults = try #require(MemoryDefaults(suiteName: suite))
            for name in ["shop/.git", "notes", ".claude"] {
                try FileManager.default.createDirectory(at: home.appending(path: name), withIntermediateDirectories: true)
            }
            try write(["shop": 2000, "notes": 1000], to: ".claude.json")
        }

        func path(_ name: String) -> String { home.path(percentEncoded: false) + "/" + name }

        func write(_ projects: [String: Int], to name: String) throws {
            let entries = projects.map { (path($0.key), ["lastStartTime": $0.value]) }
            try JSONSerialization.data(withJSONObject: ["projects": Dictionary(uniqueKeysWithValues: entries)])
                .write(to: home.appending(path: name))
        }

        func list() -> ProjectList {
            ProjectList(
                home: home, settingsFile: home.appending(path: ".claude/settings.json"), scripts: scripts,
                defaults: defaults, dialogs: dialogs,
                places: ProjectPlaces(home: home.path(percentEncoded: false), temporary: [], mounts: { [] }),
                shell: "/bin/zsh"
            ) { [unowned self] in
                opened.append($0)
                return openProblem
            }
        }

        var leftScripts: [String] {
            (try? FileManager.default.contentsOfDirectory(atPath: scripts.path(percentEncoded: false))) ?? []
        }

        func clean() { try? FileManager.default.removeItem(at: home) }
    }

    private func loaded(_ world: World) async -> ProjectList {
        let list = world.list()
        list.refresh()
        await list.settled()
        return list
    }

    @Test("Projects sits under the connection, and only when there is one")
    func place() throws {
        var state = MenuStates.plain
        #expect(!StatusMenu.items(for: state).contains(.projects))
        state.hasProjects = true
        state.claude = .connectedByApp
        let items = StatusMenu.items(for: state)
        let index = try #require(items.firstIndex(of: .projects))
        #expect(items[index - 1] == .button(.disconnectClaude, title: "Disconnect from Claude Code"))
        #expect(items[index + 1] == .toggle(.pause, title: "Pause (ask in Terminal)", isOn: false))
    }

    @Test("A fresh start fills the submenu: GitHub's mark for a repository, a folder for the rest")
    func submenu() async throws {
        let world = try World()
        defer { world.clean() }
        let menu = ProjectsMenu(list: await loaded(world))
        let submenu = try #require(menu.item.submenu)
        menu.menuNeedsUpdate(submenu)
        let view = try #require(submenu.items.first?.view as? ProjectRowsView)
        #expect(submenu.items.count == 1)
        #expect(view.rootView.rows.map(\.title) == ["shop", "notes"])
        #expect(view.rootView.rows.map(\.mark) == [.gitHub, .folder])
        #expect(view.rootView.rows.map(\.help) == ["~/shop", "~/notes"])
        #expect(GitHubMark.image.isTemplate && GitHubMark.image.representations.count == 1)
    }

    private func rows(_ count: Int) -> [ProjectsMenu.Row] {
        ProjectsMenu.rows(
            for: (0..<count).map { .init(path: "/Users/me/app\($0)", kind: .repository) }, home: "/Users/me")
    }

    @Test("A short list is as tall as its rows; a long one stops in the middle of a row and scrolls")
    func height() {
        #expect(ProjectRowsView(rows: rows(3)) { _ in }.frame.height == 72)
        #expect(ProjectRowsView(rows: rows(10)) { _ in }.frame.height == 240)
        #expect(ProjectRowsView(rows: rows(48)) { _ in }.frame.height == 252)
    }

    @Test("The arrow keys walk the list and stop at its ends; Return opens the row they are on")
    func keys() throws {
        var opened: [String] = []
        let view = ProjectRowsView(rows: rows(3)) { opened.append($0.path) }
        func press(_ key: NSEvent.SpecialKey) throws {
            let text = String(key.unicodeScalar)
            view.keyDown(
                with: try #require(
                    NSEvent.keyEvent(
                        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                        characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: 0)))
        }
        try press(.carriageReturn)
        #expect(opened.isEmpty, "nothing is chosen yet")
        for _ in 0..<5 { try press(.downArrow) }
        #expect(view.selection.index == 2)
        try press(.upArrow)
        try press(.carriageReturn)
        #expect(opened == ["/Users/me/app1"])
    }

    @Test("After one click in Documents the list looks there by itself, also after a restart")
    func openedPlace() async throws {
        let world = try World()
        defer { world.clean() }
        for name in ["Documents/site/.git", "Documents/api/.git"] {
            try FileManager.default.createDirectory(at: world.home.appending(path: name), withIntermediateDirectories: true)
        }
        try world.write(
            ["Documents/site": 3000, "Documents/api": 2000, "Documents/missing": 1000], to: ".claude.json")
        let list = await loaded(world)
        #expect(list.projects.map(\.kind) == [.folder, .folder, .folder], "not looked at yet")
        await list.open(try #require(list.projects.first))
        for list in [list, world.list()] {
            list.refresh()
            await list.settled()
            #expect(list.projects.map(\.path) == ["Documents/site", "Documents/api"].map(world.path))
            #expect(list.projects.map(\.kind) == [.repository, .repository])
        }
    }

    @Test("A click hands one private script to the terminal app")
    func opens() async throws {
        let world = try World()
        defer { world.clean() }
        let list = await loaded(world)
        await list.open(try #require(list.projects.first))
        let script = try #require(world.opened.first)
        #expect(world.opened.count == 1 && script.pathExtension == "command")
        #expect(try String(contentsOf: script, encoding: .utf8).contains("folder='\(world.path("shop"))'"))
        #expect(world.surfaces.isEmpty)
    }

    @Test("A folder that is gone by the click is said so, no terminal opens, and it leaves the list until used again")
    func gone() async throws {
        let world = try World()
        defer { world.clean() }
        let list = await loaded(world)
        let shop = try #require(list.projects.first)
        try FileManager.default.removeItem(atPath: shop.path)
        await list.open(shop)
        #expect(world.opened.isEmpty && world.leftScripts.isEmpty)
        #expect(world.surfaces.first?.current == AppDialogs.projectGone(path: "~/shop"))
        #expect(list.projects.map(\.path) == [world.path("notes")])
        // Back, but not used since: still out. Used again: in.
        try FileManager.default.createDirectory(atPath: shop.path, withIntermediateDirectories: true)
        list.refresh()
        await list.settled()
        #expect(list.projects.count == 1)
        #expect(await loaded(world).projects.count == 1, "a restart does not bring it back")
        try world.write(["shop": Int(Date().timeIntervalSince1970 * 1000) + 60_000, "notes": 1000], to: ".claude.json")
        list.refresh()
        await list.settled()
        #expect(list.projects.count == 2)
    }

    @Test("When no app takes the script, the reason is shown and the script is removed")
    func noTerminal() async throws {
        let world = try World()
        defer { world.clean() }
        world.openProblem = "No app."
        let list = await loaded(world)
        await list.open(try #require(list.projects.first))
        #expect(world.surfaces.first?.current == AppDialogs.couldNotOpenTerminal("No app."))
        #expect(world.leftScripts.isEmpty)
    }

    @Test("A config folder seen in a hook adds its projects, also after a restart")
    func secondConfig() async throws {
        let world = try World()
        defer { world.clean() }
        try FileManager.default.createDirectory(
            at: world.home.appending(path: ".claude-other"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: world.home.appending(path: "website"), withIntermediateDirectories: true)
        try world.write(["website": 9000], to: ".claude-other/.claude.json")
        let list = world.list()
        list.note(transcript: world.path(".claude/projects/-x/s.jsonl"))
        #expect(list.configs.count == 1, "the app's own folder is no news")
        list.note(transcript: world.path(".claude-other/projects/-x/s.jsonl"))
        list.note(transcript: world.path(".claude-other/projects/-x/s.jsonl"))
        #expect(list.configs.count == 2)
        let restarted = await loaded(world)
        #expect(restarted.projects.map(\.path) == ["website", "shop", "notes"].map(world.path))
        for index in 0..<20 { list.note(transcript: "/c\(index)/projects/-x/s.jsonl") }
        #expect(list.configs.count == ProjectList.maxConfigs)
    }
}

/// Settings kept in memory: a real suite leaves a file in ~/Library/Preferences.
private final class MemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    override func set(_ value: Any?, forKey key: String) { values[key] = value }
    override func dictionary(forKey key: String) -> [String: Any]? { values[key] as? [String: Any] }
    override func stringArray(forKey key: String) -> [String]? { values[key] as? [String] }
}

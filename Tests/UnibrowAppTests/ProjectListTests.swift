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
        var opened: [(item: URL, app: String)] = []
        var apps = [ProjectListTests.terminal, ProjectListTests.editor]
        /// What the user picks in the panel.
        var picked: ProjectApp?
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
            try write(["shop": 2000, "notes": 1000])
        }

        func path(_ name: String) -> String { home.path(percentEncoded: false) + "/" + name }

        /// One session per project, with the time it last wrote.
        func write(_ sessions: [String: TimeInterval], config: String = ".claude") throws {
            for (name, time) in sessions {
                let file = home.appending(path: "\(config)/projects/-\(name.replacing("/", with: "-"))/s.jsonl")
                try FileManager.default.createDirectory(
                    at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try (JSONSerialization.data(withJSONObject: ["cwd": path(name)]) + Data("\n".utf8)).write(to: file)
                try FileManager.default.setAttributes(
                    [.modificationDate: Date(timeIntervalSince1970: time)], ofItemAtPath: file.path(percentEncoded: false))
            }
        }

        func list() -> ProjectList {
            ProjectList(
                home: home, settingsFile: home.appending(path: ".claude/settings.json"), scripts: scripts,
                defaults: defaults, dialogs: dialogs,
                places: ProjectPlaces(home: home.path(percentEncoded: false), temporary: [], mounts: { [] }),
                shell: "/bin/zsh", 
                installedApps: { [unowned self] ids in
                    apps + [picked].compactMap(\.self).filter { ids.contains($0.id) }
                },
                pickApp: { [unowned self] in picked },
                openItem: { [unowned self] in
                    opened.append(($0, $1.id))
                    return openProblem
                })
        }

        var leftScripts: [String] {
            (try? FileManager.default.contentsOfDirectory(atPath: scripts.path(percentEncoded: false))) ?? []
        }

        func clean() { try? FileManager.default.removeItem(at: home) }
    }

    nonisolated static let terminal = ProjectApp(
        id: "com.apple.Terminal", name: "Terminal", url: URL(filePath: "/System/Applications/Utilities/Terminal.app"),
        kind: .terminal)
    nonisolated static let editor = ProjectApp(
        id: "example.editor", name: "Editor", url: URL(filePath: "/Applications/Editor.app"), kind: .editor)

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
        #expect(items[index + 1] == .settings)
    }

    @Test("A fresh start fills the submenu: GitHub's mark for a repository, a folder for the rest")
    func submenu() async throws {
        let world = try World()
        defer { world.clean() }
        let menu = ProjectsMenu(list: await loaded(world))
        let submenu = try #require(menu.item.submenu)
        menu.menuNeedsUpdate(submenu)
        let view = try #require(submenu.items.first?.view as? ProjectRowsView)
        #expect(menu.item.title == "Claude Code Projects")
        #expect(submenu.items.count == 1)
        #expect(view.choice.rows.map(\.title) == ["shop", "notes"])
        #expect(view.choice.rows.map(\.mark) == [.gitHub, .folder])
        #expect(view.choice.rows.map(\.help) == ["shop", "notes"].map(world.path), "the whole path")
        #expect(GitHubMark.image.isTemplate && GitHubMark.image.representations.count == 1)
    }

    private func rows(_ count: Int) -> [ProjectsMenu.Row] {
        ProjectsMenu.rows(
            for: (0..<count).map { .init(path: "/Users/me/app\($0)", kind: .repository) }, home: "/Users/me")
    }

    private func view(
        _ count: Int, apps: [ProjectApp] = [terminal, editor], onOpen: @escaping (String) -> Void = { _ in }
    ) -> ProjectRowsView {
        let rows = ProjectsMenu.rows(
            for: (0..<count).map { .init(path: "/Users/me/app\($0)", kind: .repository) }, home: "/Users/me")
        return ProjectRowsView(rows: rows, apps: apps) { onOpen("\($0.path) \($1?.name ?? "other")") }
    }

    @Test("A short list is as tall as its lines, also with the apps unfolded; a long one stops mid-row and scrolls")
    func height() {
        let short = view(3)
        #expect(short.frame.height == 72)
        short.choice.activate(.project(1))
        #expect(short.frame.height == 144)
        short.choice.activate(.project(1))
        #expect(short.frame.height == 72)
        let long = view(48)
        #expect(long.frame.height == 252)
        long.choice.activate(.project(1))
        #expect(long.frame.height == 252)
    }

    @Test("A click shows the apps under that project only, and a click on one opens it there")
    func chooses() {
        var opened: [String] = []
        let choice = view(3) { opened.append($0) }.choice
        choice.activate(.project(0))
        choice.activate(.project(1))
        #expect(choice.lines == [.project(0), .project(1), .app(0), .app(1), .otherApp, .project(2)])
        #expect(opened.isEmpty)
        choice.activate(.app(1))
        choice.activate(.otherApp)
        #expect(opened == ["/Users/me/app1 Editor", "/Users/me/app1 other"])
    }

    @Test("Another app is asked for once and stays in the list; a cancelled choice opens nothing")
    func otherApp() async throws {
        let world = try World()
        defer { world.clean() }
        let list = await loaded(world)
        let shop = try #require(list.projects.first)
        await list.openInOtherApp(shop)
        #expect(world.opened.isEmpty)
        let nova = ProjectApp(id: "example.nova", name: "Nova", url: URL(filePath: "/Applications/Nova.app"), kind: .editor)
        world.picked = nova
        await list.openInOtherApp(shop)
        #expect(world.opened.map(\.app) == ["example.nova"])
        #expect(world.list().apps() == [nova, Self.terminal, Self.editor])
    }

    @Test("The panel for another app opens above other apps' windows: the menu-bar app is not the active one")
    func pickerIsInFront() {
        #expect(ProjectApp.picker().level == .floating)
    }

    /// `role: types` as an app's `Info.plist` has them.
    private func info(_ id: String, category: String = "utilities", _ roles: [(String, [String])]) -> [String: Any] {
        [
            "CFBundleIdentifier": id, "LSApplicationCategoryType": "public.app-category." + category,
            "CFBundleDocumentTypes": roles.map { ["CFBundleTypeRole": $0.0, "LSItemContentTypes": $0.1] },
        ]
    }

    @Test("An app's own description says what it is, so a terminal or an editor nobody listed is found")
    func kinds() {
        let shell = ("Shell", ["public.unix-executable"]), folders = ("Editor", ["public.folder"])
        #expect(ProjectApp.kind(info: info("a.terminal", [("Editor", ["public.directory"]), shell])) == .terminal)
        #expect(ProjectApp.kind(info: info("a.terminal", category: "developer-tools", [folders, shell])) == .terminal)
        #expect(ProjectApp.kind(info: info("an.editor", category: "developer-tools", [folders])) == .editor)
        #expect(ProjectApp.kind(info: info("com.jetbrains.pycharm", category: "developer-tools", [])) == .editor)
        // Finder, Notes, a viewer of folders, a text editor.
        #expect(ProjectApp.kind(info: info("com.apple.finder", category: "productivity", [folders])) == nil)
        #expect(ProjectApp.kind(info: info("a.viewer", category: "developer-tools", [("Viewer", ["public.folder"])])) == nil)
        #expect(ProjectApp.kind(info: info("a.text", category: "developer-tools", [("Editor", ["public.unix-executable"])])) == nil)
        #expect(ProjectApp.kind(info: [:]) == nil)
    }

    @Test("Terminal is on every macOS, and it is found without being listed")
    func terminalIsFound() {
        let apps = ProjectApp.installed(picked: [])
        #expect(apps.first { $0.id == "com.apple.Terminal" }?.kind == .terminal)
        #expect(Set(apps.map(\.id)).count == apps.count)
        #expect(!apps.contains { $0.id == "com.apple.finder" })
    }

    @Test("The tip stands beside the menu, level with the line, on the side with more room, and stays on screen")
    func tipPlace() {
        let screen = NSRect(x: 0, y: 0, width: 1500, height: 900), size = NSSize(width: 300, height: 30)
        func frame(_ menu: NSRect, lineY: CGFloat) -> NSRect {
            let line = NSRect(x: menu.minX, y: lineY, width: menu.width, height: 24)
            return MenuTip.frame(size: size, beside: menu, line: line, screen: screen)
        }
        let right = NSRect(x: 900, y: 400, width: 200, height: 250), left = NSRect(x: 300, y: 0, width: 200, height: 250)
        #expect(frame(right, lineY: 500) == NSRect(x: 592, y: 497, width: 300, height: 30))
        #expect(frame(left, lineY: 100).minX == 508)
        #expect(frame(left, lineY: -10).minY == 0)
    }

    @Test("The arrow keys walk projects and apps and stop at the ends; Return unfolds, then opens")
    func keys() throws {
        var opened: [String] = []
        let view = view(3) { opened.append($0) }
        func press(_ key: NSEvent.SpecialKey) throws {
            let text = String(key.unicodeScalar)
            view.keyDown(
                with: try #require(
                    NSEvent.keyEvent(
                        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                        characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: 0)))
        }
        try press(.carriageReturn)
        #expect(view.choice.unfolded == nil, "nothing is chosen yet")
        for _ in 0..<5 { try press(.downArrow) }
        #expect(view.choice.selected == .project(2))
        try press(.upArrow)
        try press(.carriageReturn)
        #expect(opened.isEmpty && view.choice.unfolded == 1)
        try press(.downArrow)
        try press(.carriageReturn)
        #expect(opened == ["/Users/me/app1 Terminal"])
    }

    @Test("A terminal gets one private script that starts Claude Code, an editor the folder itself")
    func opens() async throws {
        let world = try World()
        defer { world.clean() }
        let list = await loaded(world)
        let shop = try #require(list.projects.first)
        await list.open(shop, in: Self.terminal)
        let script = try #require(world.opened.first)
        #expect(script.app == Self.terminal.id && script.item.pathExtension == "command")
        #expect(try String(contentsOf: script.item, encoding: .utf8).contains("folder='\(world.path("shop"))'"))
        await list.open(shop, in: Self.editor)
        #expect(world.opened.count == 2 && world.opened[1].app == Self.editor.id)
        #expect(world.opened[1].item.path(percentEncoded: false) == world.path("shop/"))
        #expect(world.surfaces.isEmpty)
    }

    @Test("The app chosen last comes first, also after a restart")
    func lastApp() async throws {
        let world = try World()
        defer { world.clean() }
        let list = await loaded(world)
        #expect(list.apps() == [Self.terminal, Self.editor])
        await list.open(try #require(list.projects.first), in: Self.editor)
        #expect(world.list().apps() == [Self.editor, Self.terminal])
        world.apps = [Self.terminal]
        #expect(list.apps() == [Self.terminal], "an app that was removed is not offered")
    }

    @Test("A folder that is gone by the click is said so, nothing opens, and it leaves the list until used again")
    func gone() async throws {
        let world = try World()
        defer { world.clean() }
        let list = await loaded(world)
        let shop = try #require(list.projects.first)
        try FileManager.default.removeItem(atPath: shop.path)
        await list.open(shop, in: Self.editor)
        #expect(world.opened.isEmpty && world.leftScripts.isEmpty)
        #expect(world.surfaces.first?.current == AppDialogs.projectGone(path: "~/shop"))
        #expect(list.projects.map(\.path) == [world.path("notes")])
        // Back, but not used since: still out, also after a restart. Used again: in.
        try FileManager.default.createDirectory(atPath: shop.path, withIntermediateDirectories: true)
        #expect(await loaded(world).projects.count == 1)
        try world.write(["shop": Date().timeIntervalSince1970 + 60])
        list.refresh()
        await list.settled()
        #expect(list.projects.count == 2)
    }

    @Test("When the app does not open it, the reason is shown; the script is removed, the user's folder never")
    func cannotOpen() async throws {
        let world = try World()
        defer { world.clean() }
        world.openProblem = "No app."
        let list = await loaded(world)
        let shop = try #require(list.projects.first)
        await list.open(shop, in: Self.terminal)
        #expect(world.surfaces.last?.current == AppDialogs.couldNotOpen("Terminal", "No app."))
        #expect(world.leftScripts.isEmpty)
        await list.open(shop, in: Self.editor)
        #expect(world.surfaces.last?.current == AppDialogs.couldNotOpen("Editor", "No app."))
        #expect(FileManager.default.fileExists(atPath: shop.path))
    }

    @Test("A config folder seen in a hook adds its projects, also after a restart")
    func secondConfig() async throws {
        let world = try World()
        defer { world.clean() }
        try FileManager.default.createDirectory(
            at: world.home.appending(path: ".claude-other"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: world.home.appending(path: "website"), withIntermediateDirectories: true)
        try world.write(["website": 9000], config: ".claude-other")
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
    override func string(forKey key: String) -> String? { values[key] as? String }
    override func stringArray(forKey key: String) -> [String]? { values[key] as? [String] }
}

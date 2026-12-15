import AppKit
import os
import UnibrowCore

/// The menu's Projects: the folders of the user's Claude Code sessions (``RecentProjects``), and opening one in a
/// terminal with Claude Code (``TerminalScript``) or in an editor (``ProjectApp``).
///
/// Not observable on purpose. The list is read again whenever the menu opens, and the submenu takes the newest one
/// when it opens itself, so nothing changes under the pointer.
@MainActor
final class ProjectList {
    private(set) var projects: [ClaudeProject] = []

    let home: String
    /// Claude Code's config folders: the one this app writes its hooks to, then those that sessions were seen in.
    /// The app is started without the user's shell, so it cannot know a `CLAUDE_CONFIG_DIR` set there; a session's
    /// own hook tells it, and the folder is remembered for the next launch.
    private(set) var configs: [ClaudeConfigFolder]
    static let maxConfigs = 8
    static let configsKey = "claudeConfigFolders"

    private let reader: RecentProjects
    private let places: ProjectPlaces
    private let scripts: URL
    private let shell: String
    private let defaults: UserDefaults
    private let dialogs: UnibrowDialogs
    /// The apps on this host, with those the user picked (bundle IDs).
    private let installedApps: @MainActor ([String]) -> [ProjectApp]
    private let pickApp: @MainActor () async -> ProjectApp?
    /// Opens a script or a folder in an app; returns why it could not.
    private let openItem: @MainActor (URL, ProjectApp) async -> String?
    static let lastAppKey = "projectApp"
    static let pickedAppsKey = "pickedProjectApps"
    private var refreshing: Task<Void, Never>?
    /// Folders a click found gone, and when: left out until a newer session shows up in them.
    private var gone: [String: Date]
    static let goneKey = "goneProjects"
    private let logger = Logger(subsystem: "dev.andriitk.unibrow", category: "projects")

    /// `home`, `settingsFile` and `scripts` have no defaults: a test that forgets one must not reach the user's files.
    init(
        home: URL, settingsFile: URL, scripts: URL, defaults: UserDefaults, dialogs: UnibrowDialogs,
        places: ProjectPlaces? = nil, shell: String = TerminalScript.loginShell(),
        installedApps: @escaping @MainActor ([String]) -> [ProjectApp] = ProjectApp.installed(picked:),
        pickApp: @escaping @MainActor () async -> ProjectApp? = ProjectApp.pick,
        openItem: @escaping @MainActor (URL, ProjectApp) async -> String? = ProjectApp.open(_:in:)
    ) {
        let path = home.path(percentEncoded: false)
        self.home = path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
        gone = defaults.dictionary(forKey: Self.goneKey) as? [String: Date] ?? [:]
        self.places = places ?? ProjectPlaces(home: self.home)
        self.scripts = scripts
        self.shell = shell
        self.defaults = defaults
        self.dialogs = dialogs
        self.installedApps = installedApps
        self.pickApp = pickApp
        self.openItem = openItem
        reader = RecentProjects(places: self.places)
        configs = [ClaudeConfigFolder(settingsFile: settingsFile)]
        for path in defaults.stringArray(forKey: Self.configsKey) ?? [] {
            remember(ClaudeConfigFolder(settingsFile: URL(filePath: path).appending(path: "settings.json")))
        }
    }

    /// Reads the list again, off the main thread; a reading already running covers the request.
    func refresh() {
        guard refreshing == nil else { return }
        refreshing = Task(priority: .userInitiated) { [reader, configs, scripts] in
            let loaded = await Task.detached { reader.load(configs: configs) }.value
            await Task.detached(priority: .utility) { TerminalScript.sweep(scripts) }.value
            // What Claude Code forgot, or is used again, needs no note.
            let used = Dictionary(uniqueKeysWithValues: loaded.map { ($0.path, $0.lastUsed) })
            setGone(gone.filter { path, found in used[path].map { $0 <= found } ?? false })
            projects = loaded.filter { gone[$0.path] == nil }
            refreshing = nil
        }
    }

    /// Waits for a running reading (tests).
    func settled() async { await refreshing?.value }

    /// A session's transcript names its config folder: one not seen before joins the list and is remembered.
    func note(transcript: String?) {
        guard let transcript, let config = ClaudeConfigFolder(transcriptPath: transcript), remember(config) else {
            return
        }
        defaults.set(configs.dropFirst().map(\.path), forKey: Self.configsKey)
    }

    @discardableResult
    private func remember(_ config: ClaudeConfigFolder) -> Bool {
        guard !configs.contains(config), configs.count < Self.maxConfigs else { return false }
        configs.append(config)
        return true
    }

    /// The apps a project can be opened in, the one chosen last first.
    func apps() -> [ProjectApp] {
        let last = defaults.string(forKey: Self.lastAppKey)
        let apps = installedApps(defaults.stringArray(forKey: Self.pickedAppsKey) ?? [])
        return apps.filter { $0.id == last } + apps.filter { $0.id != last }
    }

    /// Asks for an app that is not in the list, keeps it there and opens the project in it.
    func openInOtherApp(_ project: ClaudeProject) async {
        guard let app = await pickApp() else { return }
        if !apps().contains(where: { $0.id == app.id }) {
            defaults.set((defaults.stringArray(forKey: Self.pickedAppsKey) ?? []) + [app.id], forKey: Self.pickedAppsKey)
        }
        await open(project, in: app)
    }

    /// Opens the project in `app`: a terminal starts Claude Code in its folder, an editor shows the folder.
    func open(_ project: ClaudeProject, in app: ProjectApp) async {
        let path = project.path
        defaults.set(app.id, forKey: Self.lastAppKey)
        let prepared = await Task.detached(priority: .userInitiated) { [places, scripts, shell] () -> Prepared in
            if places.isGone(path) { return .gone }
            guard app.kind == .terminal else { return .ready(URL(filePath: path, directoryHint: .isDirectory)) }
            do {
                return .ready(try TerminalScript.write(folder: path, shell: shell, in: scripts))
            } catch {
                return .failed(error.localizedDescription)
            }
        }.value
        switch prepared {
        case .gone:
            setGone(gone.merging([path: Date()]) { $1 })
            projects.removeAll { $0.path == path }
            dialogs.show(
                AppDialogs.projectGone(path: ClaudeProject.displayPath(path, home: home)),
                id: AppDialogs.ID.project, replacing: true)
        case .failed(let problem):
            report(problem, app)
        case .ready(let item):
            guard let problem = await openItem(item, app) else { return }
            // Only ever the script, never the user's folder.
            if app.kind == .terminal { try? FileManager.default.removeItem(at: item) }
            report(problem, app)
        }
    }

    private func setGone(_ paths: [String: Date]) {
        guard paths != gone else { return }
        gone = paths
        defaults.set(paths, forKey: Self.goneKey)
    }

    private enum Prepared: Sendable {
        case gone, ready(URL), failed(String)
    }

    private func report(_ problem: String, _ app: ProjectApp) {
        logger.error("Cannot open \(app.id, privacy: .public): \(problem, privacy: .public)")
        dialogs.show(AppDialogs.couldNotOpen(app.name, problem), id: AppDialogs.ID.project, replacing: true)
    }
}

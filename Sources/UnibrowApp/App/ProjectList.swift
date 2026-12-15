import AppKit
import os
import UnibrowCore

/// The menu's Projects: which folders Claude Code was used in (``RecentProjects``), and opening a terminal with
/// Claude Code in one of them (``TerminalScript``).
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
    private var places: ProjectPlaces
    /// Guarded folders (Documents, Desktop…) macOS let the app read after a click; the list looks there from then on.
    private var opened: Set<String>
    static let openedKey = "openedProjectPlaces"
    private let scripts: URL
    private let shell: String
    private let defaults: UserDefaults
    private let dialogs: UnibrowDialogs
    /// Hands the script to the system's app for it; returns why it could not.
    private let openScript: @MainActor (URL) async -> String?
    private var refreshing: Task<Void, Never>?
    /// Folders a click found gone, and when: left out until a newer session shows up in them.
    private var gone: [String: Date]
    static let goneKey = "goneProjects"
    private let logger = Logger(subsystem: "dev.andriitk.unibrow", category: "projects")

    /// `home`, `settingsFile` and `scripts` have no defaults: a test that forgets one must not reach the user's files.
    init(
        home: URL, settingsFile: URL, scripts: URL, defaults: UserDefaults, dialogs: UnibrowDialogs,
        places: ProjectPlaces? = nil, shell: String = TerminalScript.loginShell(),
        openScript: @escaping @MainActor (URL) async -> String? = ProjectList.openWithDefaultApp
    ) {
        let path = home.path(percentEncoded: false)
        self.home = path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
        opened = Set(defaults.stringArray(forKey: Self.openedKey) ?? [])
        gone = defaults.dictionary(forKey: Self.goneKey) as? [String: Date] ?? [:]
        self.places = (places ?? ProjectPlaces(home: self.home)).opening(opened)
        self.scripts = scripts
        self.shell = shell
        self.defaults = defaults
        self.dialogs = dialogs
        self.openScript = openScript
        reader = RecentProjects(home: self.home, places: self.places)
        configs = [ClaudeConfigFolder(settingsFile: settingsFile)]
        for path in defaults.stringArray(forKey: Self.configsKey) ?? [] {
            remember(ClaudeConfigFolder(settingsFile: URL(filePath: path).appending(path: "settings.json")))
        }
    }

    /// Reads the list again, off the main thread; a reading already running covers the request.
    func refresh() {
        guard refreshing == nil else { return }
        refreshing = Task(priority: .userInitiated) { [reader, configs, scripts] in
            let loaded = await reader.load(configs: configs)
            await Task.detached(priority: .utility) { TerminalScript.sweep(scripts) }.value
            // What Claude Code forgot, or is used again, needs no note.
            let used = Dictionary(uniqueKeysWithValues: loaded.map { ($0.path, $0.lastUsed ?? .distantPast) })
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

    /// Opens a terminal with Claude Code in the project's folder.
    func open(_ project: ClaudeProject) async {
        let path = project.path
        let (prepared, place) = await Task.detached(priority: .userInitiated) {
            [places, scripts, shell] () -> (Prepared, String?) in
            if places.isGone(path) { return (.gone, nil) }
            let place = places.openedPlace(path)
            do {
                return (.ready(try TerminalScript.write(folder: path, shell: shell, in: scripts)), place)
            } catch {
                return (.failed(error.localizedDescription), place)
            }
        }.value
        if let place, opened.insert(place).inserted {
            defaults.set(opened.sorted(), forKey: Self.openedKey)
            places = places.opening(opened)
            await reader.open(opened)
        }
        switch prepared {
        case .gone:
            setGone(gone.merging([path: Date()]) { $1 })
            projects.removeAll { $0.path == path }
            dialogs.show(
                AppDialogs.projectGone(path: ClaudeProject.displayPath(path, home: home)),
                id: AppDialogs.ID.project, replacing: true)
        case .failed(let problem):
            report(problem)
        case .ready(let script):
            guard let problem = await openScript(script) else { return }
            try? FileManager.default.removeItem(at: script)
            report(problem)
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

    private func report(_ problem: String) {
        logger.error("Cannot open a terminal: \(problem, privacy: .public)")
        dialogs.show(AppDialogs.couldNotOpenTerminal(problem), id: AppDialogs.ID.project, replacing: true)
    }

    /// The app the user chose for `.command` files: Terminal, unless they picked another. No Automation permission is
    /// needed, as no app is scripted.
    static func openWithDefaultApp(_ script: URL) async -> String? {
        do {
            _ = try await NSWorkspace.shared.open(script, configuration: NSWorkspace.OpenConfiguration())
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}

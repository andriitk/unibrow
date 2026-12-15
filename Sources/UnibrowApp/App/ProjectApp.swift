import AppKit
import UniformTypeIdentifiers

/// An installed app a project can be opened in.
struct ProjectApp: Equatable, Identifiable, Sendable {
    enum Kind: Sendable {
        /// Runs Claude Code in the project's folder (``TerminalScript``).
        case terminal
        /// Opens the project; the user starts Claude Code there. No editor documents a way to start it in a folder.
        case editor
    }

    /// The bundle ID.
    var id: String
    var name: String
    var url: URL
    var kind: Kind

    var help: String {
        switch kind {
        case .terminal: "Starts Claude Code there in \(name)."
        case .editor: "Opens the project in \(name). Start Claude Code in its terminal."
        }
    }

    /// What an app is, from its own `Info.plist`; `nil` when it is neither. No list of terminals or editors is kept:
    /// the user may have any.
    ///
    /// A terminal says it is the shell for executables (Terminal, iTerm, Ghostty, kitty, WezTerm, Hyper and Rio do;
    /// nothing else does). An editor is a developer tool that says it edits folders. JetBrains' apps open folders
    /// but do not say so.
    static func kind(info: [String: Any]) -> Kind? {
        let documents = info["CFBundleDocumentTypes"] as? [[String: Any]] ?? []
        func opens(_ types: Set<String>, as role: String) -> Bool {
            documents.contains {
                $0["CFBundleTypeRole"] as? String == role
                    && !types.isDisjoint(with: $0["LSItemContentTypes"] as? [String] ?? [])
            }
        }
        if opens(["public.unix-executable"], as: "Shell") { return .terminal }
        if jetBrains.contains(info["CFBundleIdentifier"] as? String ?? "") { return .editor }
        return info["LSApplicationCategoryType"] as? String == "public.app-category.developer-tools"
            && opens(["public.folder", "public.directory"], as: "Editor") ? .editor : nil
    }

    private static let jetBrains: Set<String> = [
        "com.jetbrains.pycharm", "com.jetbrains.pycharm.ce", "com.jetbrains.intellij", "com.jetbrains.intellij.ce",
        "com.jetbrains.WebStorm", "com.jetbrains.goland", "com.jetbrains.PhpStorm", "com.jetbrains.rubymine",
        "com.jetbrains.CLion", "com.jetbrains.rider", "com.jetbrains.rustrover", "com.jetbrains.datagrip",
        "com.jetbrains.dataspell", "com.google.android.studio",
    ]

    /// The app at `url`, whatever it is: one the user picks that is no terminal gets the folder.
    init?(url: URL) {
        guard let info = Bundle(url: url)?.infoDictionary, let id = info["CFBundleIdentifier"] as? String else { return nil }
        self.init(
            id: id, name: url.deletingPathExtension().lastPathComponent, url: url, kind: Self.kind(info: info) ?? .editor)
    }

    init(id: String, name: String, url: URL, kind: Kind) {
        (self.id, self.name, self.url, self.kind) = (id, name, url, kind)
    }

    /// The terminals, then the editors macOS knows on this host, and the apps in `picked` (bundle IDs).
    @MainActor
    static func installed(picked: [String]) -> [ProjectApp] {
        let workspace = NSWorkspace.shared
        let claimed = [UTType.unixExecutable, .folder, .directory].flatMap(workspace.urlsForApplications(toOpen:))
            .filter { Bundle(url: $0)?.infoDictionary.flatMap(kind(info:)) != nil }
        let known = (jetBrains.sorted() + picked).compactMap(workspace.urlForApplication(withBundleIdentifier:))
        var seen = Set<String>()
        let apps = (claimed + known).compactMap(ProjectApp.init(url:)).filter { seen.insert($0.id).inserted }
        return [Kind.terminal, .editor].flatMap { kind in
            apps.filter { $0.kind == kind }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    /// The panel asked last. One for another project takes its place, so the answer is always for the last click.
    @MainActor private static weak var openPicker: NSOpenPanel?

    /// Lets the user pick any app.
    @MainActor
    static func pick() async -> ProjectApp? {
        openPicker?.cancel(nil)
        let panel = picker()
        openPicker = panel
        async let answer = panel.begin()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        guard await answer == .OK else { return nil }
        return panel.url.flatMap(ProjectApp.init(url:))
    }

    @MainActor
    static func picker() -> NSOpenPanel {
        let panel = NSOpenPanel()
        panel.message = "Choose an app to open projects in. It stays in the list."
        panel.prompt = "Choose"
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(filePath: "/Applications", directoryHint: .isDirectory)
        // Like the app's dialogs: a menu-bar app is not the active one, and its windows open behind the others.
        panel.level = .floating
        return panel
    }

    /// Opens a script or a folder in the app; returns why it could not. No app is scripted, so macOS asks for no
    /// Automation permission.
    @MainActor
    static func open(_ item: URL, in app: ProjectApp) async -> String? {
        do {
            _ = try await NSWorkspace.shared.open(
                [item], withApplicationAt: app.url, configuration: NSWorkspace.OpenConfiguration())
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}

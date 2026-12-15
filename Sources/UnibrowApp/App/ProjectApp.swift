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

    private static let terminals = [
        "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable",
        "net.kovidgoyal.kitty", "com.github.wez.wezterm",
    ]
    private static let editors = [
        "com.todesktop.230313mzl4w4u92",  // Cursor
        "com.microsoft.VSCode", "com.microsoft.VSCodeInsiders", "com.vscodium", "com.exafunction.windsurf",
        "dev.zed.Zed", "com.jetbrains.pycharm", "com.jetbrains.pycharm.ce", "com.jetbrains.intellij",
        "com.jetbrains.intellij.ce", "com.jetbrains.WebStorm", "com.jetbrains.goland", "com.jetbrains.PhpStorm",
        "com.jetbrains.rubymine", "com.jetbrains.CLion", "com.jetbrains.rider", "com.jetbrains.rustrover",
        "com.google.android.studio",
    ]

    /// The apps on this host, terminals first. A terminal counts only if it says it runs `.command` files.
    @MainActor
    static func installed() -> [ProjectApp] {
        let workspace = NSWorkspace.shared
        let runners = Set(
            (UTType(filenameExtension: "command").map(workspace.urlsForApplications(toOpen:)) ?? [])
                .compactMap { Bundle(url: $0)?.bundleIdentifier })
        func app(_ id: String, _ kind: Kind) -> ProjectApp? {
            workspace.urlForApplication(withBundleIdentifier: id).map {
                ProjectApp(id: id, name: $0.deletingPathExtension().lastPathComponent, url: $0, kind: kind)
            }
        }
        return terminals.filter(runners.contains).compactMap { app($0, .terminal) } + editors.compactMap { app($0, .editor) }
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

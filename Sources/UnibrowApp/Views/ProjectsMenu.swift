import AppKit
import UnibrowCore

/// The Projects submenu: one line per folder Claude Code was used in, the newest first. A click opens a terminal
/// with Claude Code there. It is filled when it opens and stays as it is until it closes.
@MainActor
final class ProjectsMenu: NSObject, NSMenuDelegate {
    /// One line, as plain data.
    struct Row: Equatable {
        var project: ClaudeProject
        var title: String
        var symbol: String
        /// What the symbol says, for VoiceOver.
        var symbolLabel: String
        var help: String
    }

    /// The line of the main menu; long-lived, so a rebuilt menu keeps its submenu.
    let item = NSMenuItem(title: "Projects", action: nil, keyEquivalent: "")
    private let list: ProjectList
    private let menu = NSMenu(title: "Projects")

    init(list: ProjectList) {
        self.list = list
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        item.submenu = menu
        item.toolTip = "Folders you used Claude Code in. Choose one to open Claude Code there in a terminal."
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for row in Self.rows(for: list.projects, home: list.home) { menu.addItem(makeItem(row)) }
        // Every folder vanished since the main menu opened.
        if menu.items.isEmpty {
            let empty = NSMenuItem(title: "No recent projects", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
    }

    static func rows(for projects: [ClaudeProject], home: String) -> [Row] {
        zip(projects, ClaudeProject.titles(for: projects.map(\.path), home: home)).map { project, title in
            let isRepository = project.kind == .repository
            return Row(
                project: project, title: title,
                symbol: isRepository ? "arrow.triangle.branch" : "folder",
                symbolLabel: isRepository ? "Git repository" : "Folder",
                help: ClaudeProject.displayPath(project.path, home: home))
        }
    }

    private func makeItem(_ row: Row) -> NSMenuItem {
        let item = NSMenuItem(title: row.title, action: #selector(open(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = ProjectBox(row.project)
        item.toolTip = row.help
        item.image = NSImage(systemSymbolName: row.symbol, accessibilityDescription: row.symbolLabel)
        // macOS 27 hides menu images unless asked; here the image tells a repository from a folder
        // (see `StatusMenu.statusItem`).
        #if compiler(>=6.4)
            if #available(macOS 27, *) { item.preferredImageVisibility = .visible }
        #endif
        return item
    }

    @objc private func open(_ sender: NSMenuItem) {
        guard let project = (sender.representedObject as? ProjectBox)?.project else { return }
        Task { await list.open(project) }
    }
}

/// A project in a menu item's `representedObject` (an Objective-C object).
private final class ProjectBox: NSObject {
    let project: ClaudeProject
    init(_ project: ClaudeProject) { self.project = project }
}

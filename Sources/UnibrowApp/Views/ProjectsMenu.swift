import AppKit
import SwiftUI
import UnibrowCore

/// The Projects submenu: one line per folder Claude Code was used in, the newest first (``ProjectRows``). A click
/// opens a terminal with Claude Code there. It is filled when it opens and stays as it is until it closes.
@MainActor
final class ProjectsMenu: NSObject, NSMenuDelegate {
    /// One line, as plain data.
    struct Row: Equatable {
        enum Mark: Equatable {
            case gitHub, folder

            /// What the mark says, for VoiceOver.
            var label: String { self == .gitHub ? "repository" : "folder" }
        }

        var project: ClaudeProject
        var title: String
        var mark: Mark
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
        let rows = Self.rows(for: list.projects, home: list.home)
        let entry = NSMenuItem(title: "No recent projects", action: nil, keyEquivalent: "")
        if rows.isEmpty {
            // Every folder vanished since the main menu opened.
            entry.isEnabled = false
        } else {
            entry.view = ProjectRowsView(rows: rows) { [weak self] in self?.open($0) }
        }
        menu.addItem(entry)
    }

    static func rows(for projects: [ClaudeProject], home: String) -> [Row] {
        zip(projects, ClaudeProject.titles(for: projects.map(\.path), home: home)).map { project, title in
            Row(
                project: project, title: title, mark: project.kind == .repository ? .gitHub : .folder,
                help: ClaudeProject.displayPath(project.path, home: home))
        }
    }

    /// A menu does not close by itself on a click in a view.
    private func open(_ project: ClaudeProject) {
        (menu.supermenu ?? menu).cancelTracking()
        Task { await list.open(project) }
    }
}

/// The rows in the menu, with the keys a menu has: up, down, Return and Space.
final class ProjectRowsView: NSHostingView<ProjectRows> {
    private let rows: [ProjectsMenu.Row]
    let selection = ProjectSelection()
    private let onOpen: (ClaudeProject) -> Void

    init(rows: [ProjectsMenu.Row], onOpen: @escaping (ClaudeProject) -> Void) {
        self.rows = rows
        self.onOpen = onOpen
        super.init(rootView: ProjectRows(rows: rows, selection: selection, onOpen: onOpen))
        frame = NSRect(origin: .zero, size: ProjectRows.size(for: rows))
    }

    @available(*, unavailable)
    required init(rootView: ProjectRows) { fatalError("init(rows:onOpen:)") }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(rows:onOpen:)") }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
    }

    override func keyDown(with event: NSEvent) {
        switch event.specialKey {
        case .downArrow: selection.move(1, count: rows.count)
        case .upArrow: selection.move(-1, count: rows.count)
        case .carriageReturn, .enter: openSelected()
        default:
            if event.charactersIgnoringModifiers == " " { openSelected() } else { super.keyDown(with: event) }
        }
    }

    private func openSelected() {
        if let index = selection.index { onOpen(rows[index].project) }
    }
}

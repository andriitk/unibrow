import AppKit
import SwiftUI
import UnibrowCore

/// The Projects submenu: one line per project of the user's sessions, the newest first (``ProjectRows``). A click shows
/// the apps it can be opened in. It is filled when it opens and stays as it is until it closes.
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
        /// The whole path, shown beside the menu while the line is lit.
        var help: String
    }

    /// The line of the main menu; long-lived, so a rebuilt menu keeps its submenu.
    let item = NSMenuItem(title: "Claude Code Projects", action: nil, keyEquivalent: "")
    private let list: ProjectList
    private let menu = NSMenu(title: "Claude Code Projects")

    init(list: ProjectList) {
        self.list = list
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        item.submenu = menu
        StatusMenu.show("folder", on: item)
        item.toolTip = "The projects of your Claude Code sessions. Choose one, then the app to open it in."
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let rows = Self.rows(for: list.projects, home: list.home)
        let entry = NSMenuItem(title: "No recent projects", action: nil, keyEquivalent: "")
        if rows.isEmpty {
            // Every folder vanished since the main menu opened.
            entry.isEnabled = false
        } else {
            entry.view = ProjectRowsView(rows: rows, apps: list.apps()) { [weak self] in self?.open($0, in: $1) }
        }
        menu.addItem(entry)
    }

    /// The menu may keep the view until it opens again: its tip must not stay behind.
    func menuDidClose(_ menu: NSMenu) {
        (menu.items.first?.view as? ProjectRowsView)?.choice.selected = nil
    }

    static func rows(for projects: [ClaudeProject], home: String) -> [Row] {
        zip(projects, ClaudeProject.titles(for: projects.map(\.path), home: home)).map { project, title in
            Row(
                project: project, title: title, mark: project.kind == .repository ? .gitHub : .folder,
                help: ClaudeProject.fullPath(project.path))
        }
    }

    /// A menu does not close by itself on a click in a view.
    private func open(_ project: ClaudeProject, in app: ProjectApp?) {
        (menu.supermenu ?? menu).cancelTracking()
        Task {
            if let app { await list.open(project, in: app) } else { await list.openInOtherApp(project) }
        }
    }
}

/// The rows in the menu, with the keys a menu has: up, down, Return and Space. Grows while the apps of a short list
/// show; the menu follows its size.
final class ProjectRowsView: NSHostingView<ProjectRows> {
    let choice: ProjectChoice
    let tip = MenuTip()
    /// The list's clip view, watched so that the tip stays level with its line while the list scrolls.
    private weak var watched: NSClipView?

    init(rows: [ProjectsMenu.Row], apps: [ProjectApp], onOpen: @escaping (ClaudeProject, ProjectApp?) -> Void) {
        choice = ProjectChoice(rows: rows, apps: apps, onOpen: onOpen)
        super.init(rootView: ProjectRows(choice: choice))
        frame = NSRect(origin: .zero, size: ProjectRows.size(for: choice))
        choice.onResize = { [weak self] in
            guard let self else { return }
            setFrameSize(ProjectRows.size(for: choice))
        }
        choice.onSelect = { [weak self] in self?.updateTip() }
    }

    @available(*, unavailable)
    required init(rootView: ProjectRows) { fatalError("init(rows:apps:onOpen:)") }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(rows:apps:onOpen:)") }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
        if window == nil { tip.hide() }
    }

    @objc private func updateTip() {
        guard let window, let line = choice.selected, let index = choice.lines.firstIndex(of: line) else {
            return tip.hide()
        }
        // Lines are equally tall; the list may be scrolled. A line the keys reached past the edge is about to scroll to it.
        let clip = Self.scrollView(in: self)?.contentView
        if let clip, clip !== watched {
            watched = clip
            clip.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(
                self, selector: #selector(updateTip), name: NSView.boundsDidChangeNotification, object: clip)
        }
        let scrolled = clip?.bounds.minY ?? 0
        let top = min(max(CGFloat(index) * ProjectRows.rowHeight - scrolled, 0), bounds.height - ProjectRows.rowHeight)
        let y = isFlipped ? top : bounds.height - top - ProjectRows.rowHeight
        let rect = NSRect(x: 0, y: y, width: bounds.width, height: ProjectRows.rowHeight)
        tip.show(choice.help(for: line), beside: window.frame, line: window.convertToScreen(convert(rect, to: nil)))
    }

    private static func scrollView(in view: NSView) -> NSScrollView? {
        (view as? NSScrollView) ?? view.subviews.lazy.compactMap { scrollView(in: $0) }.first
    }

    override func keyDown(with event: NSEvent) {
        switch event.specialKey {
        case .downArrow: choice.move(1)
        case .upArrow: choice.move(-1)
        case .carriageReturn, .enter: choice.activateSelected()
        default:
            if event.charactersIgnoringModifiers == " " { choice.activateSelected() } else { super.keyDown(with: event) }
        }
    }
}

import SwiftUI
import UnibrowCore

/// The list inside the Projects submenu: the newest projects at once, the rest by scrolling. A menu would grow to the
/// whole screen instead. The last row that fits shows by half, so that there is more to see is plain. A click on a
/// project unfolds the apps it can be opened in right under it.
struct ProjectRows: View {
    let choice: ProjectChoice

    /// Where the list goes on past its edge: that edge fades out.
    @State private var hidden = Hidden()

    private struct Hidden: Equatable {
        var above = false
        var below = false
    }

    static let rowHeight: CGFloat = 24
    static let visibleRows: CGFloat = 10.5
    private static let inset: CGFloat = 5
    private static let widths: ClosedRange<CGFloat> = 200...350

    /// The list's size in the menu: as tall as its lines up to ``visibleRows``, as wide as its longest title.
    static func size(for choice: ProjectChoice) -> CGSize {
        let font = NSFont.menuFont(ofSize: 0)
        func width(_ text: String) -> CGFloat { (text as NSString).size(withAttributes: [.font: font]).width }
        let titles = choice.rows.map { width($0.title) + 86 } + choice.apps.map { width($0.name) + 98 }
        return CGSize(
            width: min(max((titles.max() ?? 0).rounded(.up), widths.lowerBound), widths.upperBound),
            height: rowHeight * min(CGFloat(choice.lines.count), visibleRows))
    }

    var body: some View {
        let size = Self.size(for: choice)
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(choice.lines, id: \.self) { line in
                        switch line {
                        case .project(let index): project(index, line)
                        case .app(let index): app(choice.apps[index], line)
                        case .otherApp: otherApp(line)
                        }
                    }
                }
            }
            .modifier(WatchEdges { hidden = Hidden(above: $0, below: $1) })
            .mask { fade }
            .onChange(of: choice.keyMoves) {
                if let line = choice.selected { scroll.scrollTo(line) }
            }
            // The unfolded apps come into view; the project stays on screen with them.
            .onChange(of: choice.unfolded) {
                guard let project = choice.unfolded else { return }
                withAnimation(.easeOut(duration: 0.15)) { scroll.scrollTo(ProjectChoice.Line.otherApp) }
                if CGFloat(choice.apps.count + 2) > Self.visibleRows { scroll.scrollTo(ProjectChoice.Line.project(project), anchor: .top) }
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityLabel("Claude Code Projects")
    }

    private var fade: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(hidden.above ? 0 : 1), .black], startPoint: .top, endPoint: .bottom)
                .frame(height: 18)
            Color.black
            LinearGradient(colors: [.black, .black.opacity(hidden.below ? 0 : 1)], startPoint: .top, endPoint: .bottom)
                .frame(height: 18)
        }
    }

    private func project(_ index: Int, _ line: ProjectChoice.Line) -> some View {
        let row = choice.rows[index]
        let isUnfolded = choice.unfolded == index
        return button(line, title: row.title) {
            Group {
                if row.mark == .gitHub {
                    Image(nsImage: GitHubMark.image).resizable().frame(width: 14, height: 14)
                } else {
                    Image(systemName: "folder").font(.system(size: 12))
                }
            }
            .frame(width: 18)
        } trailing: {
            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .rotationEffect(.degrees(isUnfolded ? 90 : 0))
                .opacity(isUnfolded || choice.selected == line ? 0.8 : 0.35)
        }
        .accessibilityLabel("\(row.title), \(row.mark.label)")
        .accessibilityHint("\(row.help). Shows the apps to open it in")
        .accessibilityValue(isUnfolded ? "Expanded" : "Collapsed")
    }

    private func app(_ app: ProjectApp, _ line: ProjectChoice.Line) -> some View {
        button(line, title: app.name, indent: 26) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path(percentEncoded: false)))
                .resizable()
                .frame(width: 17, height: 17)
                .frame(width: 18)
        } trailing: {
            EmptyView()
        }
        .accessibilityLabel("Open in \(app.name)")
        .accessibilityHint(app.help)
    }

    private func otherApp(_ line: ProjectChoice.Line) -> some View {
        button(line, title: "Other App…", indent: 26) {
            Image(systemName: "ellipsis.circle").font(.system(size: 13)).frame(width: 18)
        } trailing: {
            EmptyView()
        }
        .accessibilityHint(choice.help(for: line))
    }

    private func button(
        _ line: ProjectChoice.Line, title: String, indent: CGFloat = 0, @ViewBuilder icon: () -> some View,
        @ViewBuilder trailing: () -> some View
    ) -> some View {
        let isSelected = choice.selected == line
        return Button {
            choice.activate(line)
        } label: {
            HStack(spacing: 8) {
                icon().accessibilityHidden(true)
                Text(title)
                    .font(.system(size: NSFont.menuFont(ofSize: 0).pointSize))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
                trailing().accessibilityHidden(true)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(Color(nsColor: .selectedMenuItemTextColor)) : AnyShapeStyle(.primary))
            .padding(.leading, 10 + indent)
            .padding(.trailing, 10)
            .frame(height: Self.rowHeight)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? Color(nsColor: .selectedContentBackgroundColor) : .clear))
            .padding(.horizontal, Self.inset)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(line)
        .onHover { inside in
            if inside { choice.selected = line } else if choice.selected == line { choice.selected = nil }
        }
    }
}

/// Tells whether rows are hidden above and below. macOS 14 cannot say: no edge fades there.
private struct WatchEdges: ViewModifier {
    let onChange: (_ above: Bool, _ below: Bool) -> Void

    func body(content: Content) -> some View {
        if #available(macOS 15, *) {
            content.onScrollGeometryChange(for: [Bool].self) { scroll in
                [scroll.visibleRect.minY > 1, scroll.visibleRect.maxY < scroll.contentSize.height - 1]
            } action: { _, hidden in
                onChange(hidden[0], hidden[1])
            }
        } else {
            content
        }
    }
}

/// What the list shows and which line is lit, shared by the pointer and the keys.
@MainActor @Observable
final class ProjectChoice {
    enum Line: Hashable {
        case project(Int)
        /// An app under the unfolded project.
        case app(Int)
        /// Under the apps: pick one that is not listed.
        case otherApp
    }

    let rows: [ProjectsMenu.Row]
    let apps: [ProjectApp]
    var selected: Line? {
        didSet { if selected != oldValue { onSelect() } }
    }
    /// The project whose apps show.
    private(set) var unfolded: Int?
    /// Counts the moves by key: only those scroll the list.
    private(set) var keyMoves = 0
    @ObservationIgnored var onResize: () -> Void = {}
    @ObservationIgnored var onSelect: () -> Void = {}
    /// Without an app: the user wants another one.
    private let onOpen: (ClaudeProject, ProjectApp?) -> Void

    init(rows: [ProjectsMenu.Row], apps: [ProjectApp], onOpen: @escaping (ClaudeProject, ProjectApp?) -> Void) {
        self.rows = rows
        self.apps = apps
        self.onOpen = onOpen
    }

    /// Top to bottom.
    var lines: [Line] {
        rows.indices.flatMap { index in
            [.project(index)] + (index == unfolded ? apps.indices.map(Line.app) + [.otherApp] : [])
        }
    }

    /// What the tip beside the menu says about a line.
    func help(for line: Line) -> String {
        switch line {
        case .project(let index): rows[index].help
        case .app(let index): apps[index].help
        case .otherApp: "Choose any app. It stays in the list."
        }
    }

    func move(_ step: Int) {
        let lines = lines
        guard !lines.isEmpty else { return }
        let next = selected.flatMap(lines.firstIndex(of:)).map { min(max($0 + step, 0), lines.count - 1) }
        selected = lines[next ?? (step > 0 ? 0 : lines.count - 1)]
        keyMoves += 1
    }

    func activateSelected() {
        if let selected { activate(selected) }
    }

    func activate(_ line: Line) {
        switch line {
        case .project(let index):
            unfolded = unfolded == index ? nil : index
            onResize()
        case .app(let index):
            if let unfolded { onOpen(rows[unfolded].project, apps[index]) }
        case .otherApp:
            if let unfolded { onOpen(rows[unfolded].project, nil) }
        }
    }
}

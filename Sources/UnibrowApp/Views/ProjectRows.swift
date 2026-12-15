import SwiftUI
import UnibrowCore

/// The list inside the Projects submenu: the newest projects at once, the rest by scrolling. A menu would grow to the
/// whole screen instead. The last row that fits shows by half, so that there is more to see is plain.
struct ProjectRows: View {
    let rows: [ProjectsMenu.Row]
    /// The row the pointer or the arrow keys are on.
    let selection: ProjectSelection
    let onOpen: (ClaudeProject) -> Void

    /// Where the list goes on past its edge: that edge fades out.
    @State private var hidden = Hidden()

    private struct Hidden: Equatable {
        var above = false
        var below = false
    }

    static let rowHeight: CGFloat = 24
    static let visibleRows: CGFloat = 10.5
    private static let inset: CGFloat = 5
    private static let widths: ClosedRange<CGFloat> = 190...340

    /// The list's size in the menu: as tall as its rows up to ``visibleRows``, as wide as its longest title.
    static func size(for rows: [ProjectsMenu.Row]) -> CGSize {
        let font = NSFont.menuFont(ofSize: 0)
        let title = rows.map { ($0.title as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        return CGSize(
            width: min(max((title + 72).rounded(.up), widths.lowerBound), widths.upperBound),
            height: rowHeight * min(CGFloat(rows.count), visibleRows))
    }

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(rows.indices, id: \.self) { index in
                        row(index)
                    }
                }
            }
            .modifier(WatchEdges { hidden = Hidden(above: $0, below: $1) })
            .mask { fade }
            .onChange(of: selection.keyMoves) {
                if let index = selection.index { scroll.scrollTo(index) }
            }
        }
        .frame(width: Self.size(for: rows).width, height: Self.size(for: rows).height)
        .accessibilityLabel("Projects")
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

    private func row(_ index: Int) -> some View {
        let row = rows[index]
        let isSelected = selection.index == index
        return Button {
            onOpen(row.project)
        } label: {
            HStack(spacing: 8) {
                Group {
                    if row.mark == .gitHub {
                        Image(nsImage: GitHubMark.image).resizable().frame(width: 14, height: 14)
                    } else {
                        Image(systemName: "folder").font(.system(size: 12))
                    }
                }
                .frame(width: 18)
                .accessibilityHidden(true)
                Text(row.title)
                    .font(.system(size: NSFont.menuFont(ofSize: 0).pointSize))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? AnyShapeStyle(Color(nsColor: .selectedMenuItemTextColor)) : AnyShapeStyle(.primary))
            .padding(.horizontal, 10)
            .frame(height: Self.rowHeight)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? Color(nsColor: .selectedContentBackgroundColor) : .clear))
            .padding(.horizontal, Self.inset)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(index)
        .help(row.help)
        .onHover { inside in
            if inside { selection.index = index } else if selection.index == index { selection.index = nil }
        }
        .accessibilityLabel("\(row.title), \(row.mark.label)")
        .accessibilityHint("Opens Claude Code there in a terminal")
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

/// Which row is lit, shared by the pointer and the keys.
@MainActor @Observable
final class ProjectSelection {
    var index: Int?
    /// Counts the moves by key: only those scroll the list.
    private(set) var keyMoves = 0

    func move(_ step: Int, count: Int) {
        guard count > 0 else { return }
        index = index.map { min(max($0 + step, 0), count - 1) } ?? (step > 0 ? 0 : count - 1)
        keyMoves += 1
    }
}

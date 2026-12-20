import AppKit
public import SwiftUI
public import UnibrowCore

/// What the island holds, in four kinds, for the strip beside the camera
/// while the list is open or something has just arrived. Declared in rank order: what needs the user first.
public enum NotchStatus: Int, CaseIterable, Comparable, Sendable {
    /// A request to answer, or a background agent waiting for input.
    case needsYou
    /// A session that stopped on an error.
    case failed
    /// An agent or background task still working after its session replied.
    case working
    /// A session that finished its turn.
    case finished

    public static func < (lhs: NotchStatus, rhs: NotchStatus) -> Bool { lhs.rawValue < rhs.rawValue }

    /// `1 needs you`, `3 need you`, `2 failed`, `1 working`, `4 finished`.
    public func text(count: Int) -> String {
        switch self {
        case .needsYou: count == 1 ? "1 needs you" : "\(count) need you"
        case .failed: "\(count) failed"
        case .working: "\(count) working"
        case .finished: "\(count) finished"
        }
    }
}

/// One label of the strip: a kind and how many.
public struct NotchStatusItem: Hashable, Sendable {
    public let status: NotchStatus
    public let count: Int

    public init(status: NotchStatus, count: Int) {
        self.status = status
        self.count = count
    }

    public var text: String { status.text(count: count) }
}

extension NotchStatus {
    /// The strip has two places: the two highest-ranked kinds that have
    /// anything, the higher one first (left of the camera). Kinds with a
    /// count of zero or less never show; the rest stay in the list below.
    public static func strip(_ counts: [NotchStatus: Int]) -> [NotchStatusItem] {
        counts
            .filter { $0.value > 0 }
            .sorted { $0.key < $1.key }
            .prefix(2)
            .map { NotchStatusItem(status: $0.key, count: $0.value) }
    }
}

extension NotchHost {
    /// How many of each kind the island holds: requests and agents waiting
    /// for input need you, failed agents failed, finished sessions
    /// finished, and working is what the updates' blue lines count, agents
    /// and background tasks summed, so "3 working" matches "2 agents still
    /// working" plus "1 agent still working". Failed counts agents for the
    /// same reason: "3 failed" matches the row "3 agents failed".
    public var statusCounts: [NotchStatus: Int] {
        let failed = alerts.items.filter(\.isFailure).count
        return [
            .needsYou: queue.count + alerts.count - failed,
            .failed: failed,
            .working: finished.updateItems.reduce(0) { $0 + ($1.backgroundWork?.total ?? 0) },
            .finished: finished.finishedItems.count,
        ]
    }

    /// The strip's labels: at most two, by rank.
    public var statusStrip: [NotchStatusItem] { NotchStatus.strip(statusCounts) }
}

// MARK: - Views

extension NotchStatus {
    /// The kind's colour: the orange of a request, the red of a failed card,
    /// the blue of an update, the green of a finished session. Also the menu's, for the same kinds.
    public var tint: Color {
        switch self {
        case .needsYou: .orange
        case .failed: NotchStatus.failureRed
        case .working: NotchIndicator.updateTint
        case .finished: .green
        }
    }

    /// The red of a failed session's card and the right wing's `!`.
    static let failureRed = Color(red: 1, green: 0.35, blue: 0.32)
}

/// The strip in the camera band while the list is open and while an arrival
/// peeks: the first label at the left edge, the second at the right edge, the
/// camera between them.
struct StatusStrip: View {
    let items: [NotchStatusItem]
    /// The camera housing's width, kept clear.
    let gap: CGFloat
    /// Marks move only while the strip is on screen.
    let isActive: Bool

    /// From the strip's edge to a label.
    private static let inset: CGFloat = 14
    /// The least air between a label and the camera.
    private static let clearance: CGFloat = 5

    /// The narrowest strip that shows `items` whole beside a camera `gap` wide. The camera is in the middle, so both
    /// sides get the room the wider label needs.
    static func minWidth(_ items: [NotchStatusItem], gap: CGFloat) -> CGFloat {
        guard let label = items.map(StatusLabel.width).max() else { return gap }
        return gap + 2 * (inset + label + clearance)
    }

    var body: some View {
        HStack(spacing: 0) {
            slot(items.first)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, Self.inset)
            Spacer(minLength: gap)
            slot(items.count > 1 ? items[1] : nil)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, Self.inset)
        }
        // While the island is still narrower (it grows and shrinks on a spring), its edge
        // cuts the strip; the labels are never pushed behind the camera.
        .frame(minWidth: Self.minWidth(items, gap: gap))
    }

    @ViewBuilder
    private func slot(_ item: NotchStatusItem?) -> some View {
        if let item {
            StatusLabel(item: item, isActive: isActive)
        }
    }
}

/// `3 need you`: the kind's mark, then the words, in its colour.
struct StatusLabel: View {
    let item: NotchStatusItem
    let isActive: Bool
    @Environment(\.notchMarks) private var marks

    private static let spacing: CGFloat = 5

    /// The label's width, known before it is drawn: the island is sized for it in the same frame the label changes.
    static func width(_ item: NotchStatusItem) -> CGFloat {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        let words = (item.text as NSString).size(withAttributes: [.font: font]).width
        return NotchMark.side + spacing + words.rounded(.up)
    }

    var body: some View {
        HStack(spacing: Self.spacing) {
            MarkView(mark: marks[item.status], isActive: isActive, arrival: item)
            Text(item.text)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .foregroundStyle(item.status.tint)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.text)
    }
}

/// A small robot, drawn cell by cell like Unibrow's mark, in the current
/// colour: there is no robot among SF Symbols (checked against the macOS
/// symbol catalogue). 9 × 6 cells of 1.5 pt (3 px on Retina), the size of an
/// 11 pt symbol. Marks a subagent next to its name.
struct RobotGlyph: View {
    /// `#` filled, `.` empty: antenna, a head with two eyes and ears, a mouth.
    nonisolated static let rows = [
        "....#....",
        ".#######.",
        "##.###.##",
        ".#######.",
        ".##...##.",
        ".#######.",
    ]
    nonisolated static let columns = 9
    nonisolated static let cell: CGFloat = 1.5

    var body: some View {
        PixelShape(rows: Self.rows, columns: Self.columns)
            .frame(width: CGFloat(Self.columns) * Self.cell, height: CGFloat(Self.rows.count) * Self.cell)
            .accessibilityHidden(true)
    }
}

/// A terminal, `>_` in a frame, drawn like ``RobotGlyph`` and as large:
/// marks a background task (a shell) where the robot marks an agent.
/// SF Symbols' `apple.terminal` exists on macOS 14, but as a line drawing it
/// does not sit beside the pixel robot.
struct TerminalGlyph: View {
    /// `#` filled, `.` empty: a frame, a prompt `>` and a cursor `_`.
    nonisolated static let rows = [
        "#########",
        "#.#.....#",
        "#..#....#",
        "#.#.###.#",
        "#.......#",
        "#########",
    ]

    var body: some View {
        PixelShape(rows: Self.rows, columns: RobotGlyph.columns)
            .frame(width: CGFloat(RobotGlyph.columns) * RobotGlyph.cell, height: CGFloat(Self.rows.count) * RobotGlyph.cell)
            .accessibilityHidden(true)
    }
}

/// The `#` cells of `rows` as one shape, scaled to the frame it gets.
private struct PixelShape: Shape {
    let rows: [String]
    let columns: Int

    func path(in rect: CGRect) -> Path {
        let width = rect.width / CGFloat(columns)
        let height = rect.height / CGFloat(rows.count)
        var path = Path()
        for (y, row) in rows.enumerated() {
            for (x, cell) in row.enumerated() where cell == "#" {
                path.addRect(CGRect(x: rect.minX + CGFloat(x) * width, y: rect.minY + CGFloat(y) * height, width: width, height: height))
            }
        }
        return path
    }
}

/// `✳ Claude Code`: which agent tool the event comes from, first in a card's chip row.
struct SourceChip: View {
    let source: EventSource

    /// The orange of a source, a little warmer than a request's.
    static let tint = Color(red: 0xF8 / 255, green: 0x9A / 255, blue: 0x22 / 255)

    var body: some View {
        HStack(spacing: 3) {
            Text("✳")
                .font(.system(size: 9, weight: .bold))
            Text(source.name)
                .lineLimit(1)
        }
        .font(.system(size: 10, weight: .semibold))
        .foregroundStyle(Self.tint)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(.white.opacity(0.08), in: Capsule())
        .fixedSize()
        .hoverLabel(Self.label(source))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.label(source))
    }

    /// `Event from Claude Code`.
    static func label(_ source: EventSource) -> String { "Event from \(source.name)" }
}

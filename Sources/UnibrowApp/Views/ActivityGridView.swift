import UnibrowCore
import SwiftUI

/// The activity grid in the menu: GitHub-style squares by day, or a bar a week, coloured by the prompts; pointing
/// at one shows its tokens, prompts and tool calls on a card beside it. It draws `ActivityGrid`s; they are rebuilt only
/// when the totals or the day change, not on hover.
struct ActivityGridView: View {
    /// One per way to show it; empty until the first count ends.
    let grids: [ActivityGrid.Mode: ActivityGrid]
    let mode: ActivityGrid.Mode
    let onPick: (ActivityGrid.Mode) -> Void

    /// The square the pointer is on.
    struct Spot: Equatable {
        let column: Int
        let row: Int
    }

    @State private var hovered: Spot?
    @State private var hoveredMode: ActivityGrid.Mode?
    @Environment(\.colorScheme) private var colorScheme

    static let cell: CGFloat = 9
    static let gap: CGFloat = 2
    private static let labelWidth: CGFloat = 26
    private static let headerHeight: CGFloat = 20
    private static let monthsHeight: CGFloat = 11
    private static let spacing: CGFloat = 4
    private static var pitch: CGFloat { cell + gap }
    /// The weekday labels start in the menu's title column (measured on macOS 27: 31 pt, after the checkmark column;
    /// the section headers sit there too), not at the menu's edge.
    private static let leading: CGFloat = {
        if #available(macOS 27, *) { return 31 }
        return 14
    }()

    /// `hovered` starts it with the pointer on a square (for a drawing).
    init(
        grids: [ActivityGrid.Mode: ActivityGrid], mode: ActivityGrid.Mode, hovered: Spot? = nil,
        onPick: @escaping (ActivityGrid.Mode) -> Void
    ) {
        self.grids = grids
        self.mode = mode
        self.onPick = onPick
        _hovered = State(initialValue: hovered)
    }

    var body: some View {
        Group {
            if let grid = grids[mode] {
                content(grid)
            } else {
                Text("Counting activity…").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.leading, Self.leading)
        .padding(.trailing, 14)
        .padding(.vertical, 4)
        // The menu keeps this view between openings: no card may wait there for the next one.
        .onDisappear {
            hovered = nil
            hoveredMode = nil
        }
    }

    private func content(_ grid: ActivityGrid) -> some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            header(grid)
            VStack(alignment: .leading, spacing: Self.spacing) {
                months(grid)
                HStack(alignment: .top, spacing: 0) {
                    weekdays(grid)
                    ForEach(Array(grid.weeks.enumerated()), id: \.offset) { column, week in
                        VStack(spacing: 0) {
                            ForEach(0..<7, id: \.self) { row in square(week[row], at: Spot(column: column, row: row)) }
                        }
                    }
                }
                HStack(spacing: 6) {
                    Text(grid.headline)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // Hidden, not gone: the menu keeps its size whatever is picked.
                    legend.opacity(mode == .daily ? 1 : 0)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(grid.accessibilitySummary)
        }
        .overlay(alignment: .topLeading) {
            if let hovered, let detail = grid.weeks[hovered.column][hovered.row]?.detail {
                card(detail, at: hovered, columns: grid.weeks.count)
                    // The frame is what the card's guides move it in.
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    // MARK: Header

    private func header(_ grid: ActivityGrid) -> some View {
        HStack(spacing: 8) {
            Text(grid.tokens ?? "")
                .font(.system(size: NSFont.menuFont(ofSize: 0).pointSize, weight: .semibold))
                .lineLimit(1)
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                ForEach(ActivityGrid.Mode.allCases, id: \.self) { pick($0) }
            }
            .background(Capsule().fill(.quaternary.opacity(0.6)))
            .fixedSize()
        }
        .frame(height: Self.headerHeight)
    }

    private func pick(_ choice: ActivityGrid.Mode) -> some View {
        let isOn = choice == mode
        return Button {
            hovered = nil
            onPick(choice)
        } label: {
            Text(choice.title)
                // One weight for on and off: the switch must not change its width under the pointer.
                .font(.system(size: 11))
                .foregroundStyle(isOn || hoveredMode == choice ? .primary : .secondary)
                .padding(.horizontal, 8)
                .frame(height: Self.headerHeight)
                .background(Capsule().fill(.primary.opacity(isOn ? 0.16 : 0)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside {
                hoveredMode = choice
            } else if hoveredMode == choice {
                hoveredMode = nil
            }
        }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Card

    /// Beside the square, on the side with room, so that it never covers what it speaks about; inside the grid's
    /// bounds, because the menu cuts off the rest.
    private func card(_ detail: ActivityGrid.Detail, at spot: Spot, columns: Int) -> some View {
        let left = Self.labelWidth + Self.gap + CGFloat(spot.column) * Self.pitch
        let width = Self.labelWidth + Self.gap + CGFloat(columns) * Self.pitch
        let gridTop = Self.headerHeight + Self.monthsHeight + 2 * Self.spacing
        let middle = gridTop + (mode == .daily ? CGFloat(spot.row) * Self.pitch + Self.cell / 2 : 3.5 * Self.pitch)
        let height = gridTop + 7 * Self.pitch + Self.spacing + 13
        return VStack(alignment: .leading, spacing: 1) {
            Text(detail.title).font(.system(size: 10.5)).foregroundStyle(.secondary)
            if let tokens = detail.tokens {
                Text(tokens).font(.system(size: 14, weight: .semibold)).padding(.bottom, 2)
            }
            ForEach(detail.counts, id: \.self) { Text($0).font(.system(size: 11)) }
        }
        .monospacedDigit()
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background {
            let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
            shape.fill(colorScheme == .dark ? Color(white: 0.2) : .white)
                .overlay(shape.strokeBorder(.primary.opacity(0.14), lineWidth: 1))
                .compositingGroup()
                .shadow(color: .black.opacity(0.3), radius: 6, y: 2)
        }
        .alignmentGuide(.leading) { card in
            let right = left + Self.cell + 6
            return -(right + card.width <= width ? right : max(0, left - 6 - card.width))
        }
        .alignmentGuide(.top) { card in -min(max(0, middle - card.height / 2), max(0, height - card.height)) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Grid

    private func months(_ grid: ActivityGrid) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear.frame(height: Self.monthsHeight)
            ForEach(grid.months, id: \.column) { label in
                Text(label.title)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .offset(x: Self.labelWidth + Self.gap + CGFloat(label.column) * (Self.cell + Self.gap))
            }
        }
    }

    private func weekdays(_ grid: ActivityGrid) -> some View {
        VStack(alignment: .leading, spacing: Self.gap) {
            ForEach(Array(grid.weekdays.enumerated()), id: \.offset) { _, name in
                Text(name)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .frame(width: Self.labelWidth, height: Self.cell, alignment: .leading)
            }
        }
        .padding(.trailing, Self.gap)
    }

    /// The square with the gap around it, so that the pointer never falls between two.
    private func square(_ cell: ActivityGrid.Cell?, at spot: Spot) -> some View {
        let isPointed = mode == .daily ? hovered == spot : hovered?.column == spot.column
        return ZStack {
            if let cell {
                let shape = RoundedRectangle(cornerRadius: 2, style: .continuous)
                shape.fill(color(level: cell.level))
                    .overlay {
                        shape.strokeBorder(
                            Color.primary.opacity(isPointed ? 0.9 : cell.isToday ? 0.55 : 0), lineWidth: 1)
                    }
                    .frame(width: Self.cell, height: Self.cell)
            }
        }
        .frame(width: Self.pitch, height: Self.pitch, alignment: .topLeading)
        .contentShape(Rectangle())
        .onHover { inside in
            if inside, cell != nil {
                hovered = spot
            } else if hovered == spot {
                hovered = nil
            }
        }
    }

    private var legend: some View {
        HStack(spacing: Self.gap) {
            Text("Less")
            ForEach(0...ActivityGrid.maxLevel, id: \.self) { level in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(color(level: level))
                    .frame(width: Self.cell, height: Self.cell)
            }
            Text("More")
        }
        .fixedSize()
        .accessibilityHidden(true)
    }

    /// Brand amber (`#F89A22`) in four steps; an empty day is a faint square. Solid colours, mixed over
    /// a fixed grey: translucent squares took the colour of the real menu's material,
    /// which on macOS 27 is darker (#202020) than the render's #303030, so every level looked muted (owner
    /// 2026-11-23; measured in a real NSMenu: level 1 rgb 102,71,38 translucent vs 112,82,44 designed).
    private func color(level: Int) -> Color {
        let dark = colorScheme == .dark
        let base: Double = dark ? 48 : 239
        guard level > 0 else {
            let grey = dark ? Self.mix(base, 255, 0.14) : Self.mix(base, 0, 0.09)
            return Color(red: grey / 255, green: grey / 255, blue: grey / 255)
        }
        let steps: [Double] = [0.32, 0.55, 0.78, 1.0]
        let step = steps[min(level, steps.count) - 1]
        return Color(
            red: Self.mix(base, 0xF8, step) / 255, green: Self.mix(base, 0x9A, step) / 255,
            blue: Self.mix(base, 0x22, step) / 255)
    }

    private static func mix(_ from: Double, _ to: Double, _ amount: Double) -> Double { from + (to - from) * amount }
}

extension ActivityGrid.Mode {
    var title: String {
        switch self {
        case .daily: "Daily"
        case .weekly: "Weekly"
        case .cumulative: "Cumulative"
        }
    }
}

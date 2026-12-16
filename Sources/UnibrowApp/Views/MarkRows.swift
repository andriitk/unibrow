import SwiftUI
import UnibrowCore
import UnibrowNotchUI

/// A row per state with its five marks. A click picks.
struct MarkRows: View {
    let marks: NotchMarks
    let onPick: (NotchMark) -> Void
    /// The mark under the pointer plays, and says its name in place of the chosen one's.
    @State private var hovered: NotchMark?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(NotchStatus.allCases, id: \.self) { row($0) }
        }
        // The menu keeps this view between openings.
        .onDisappear { hovered = nil }
    }

    private func row(_ status: NotchStatus) -> some View {
        let named = hovered?.status == status ? hovered : nil
        return HStack(spacing: 5) {
            VStack(alignment: .leading, spacing: 0) {
                Text(status.menuTitle).font(.system(size: 12, weight: .semibold))
                Text((named ?? marks[status]).title).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(width: 78, alignment: .leading)
            ForEach(NotchMark.all(status)) { chip($0) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(status.menuTitle)
    }

    private func chip(_ mark: NotchMark) -> some View {
        let isChosen = marks[mark.status] == mark
        let isHovered = hovered == mark
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return Button {
            onPick(mark)
        } label: {
            // A chosen working mark keeps moving; one that plays once plays for the pointer.
            MarkView(mark: mark, isActive: isChosen || isHovered, arrival: isHovered)
                .frame(maxWidth: .infinity)
                .frame(height: 26)
                // As in the notch, whatever the menu's colour.
                .background(.black, in: shape)
                .overlay {
                    shape.strokeBorder(
                        isChosen ? AnyShapeStyle(mark.status.tint) : AnyShapeStyle(.primary.opacity(isHovered ? 0.45 : 0.12)),
                        lineWidth: isChosen ? 2 : 1)
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside {
                hovered = mark
            } else if hovered == mark {
                hovered = nil
            }
        }
        .accessibilityLabel(mark.title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

extension NotchStatus {
    fileprivate var menuTitle: String {
        switch self {
        case .needsYou: "Needs you"
        case .failed: "Failed"
        case .working: "Working"
        case .finished: "Finished"
        }
    }
}

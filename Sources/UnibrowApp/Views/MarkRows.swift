import AppKit
import SwiftUI
import UnibrowCore
import UnibrowNotchUI

/// The Marks submenu: a row per state with its five marks, and a way back to the defaults. A click picks; the menu
/// stays open, as with the sound row.
@MainActor
final class MarksMenu: NSObject, NSMenuDelegate {
    /// The line of the main menu; long-lived, so a rebuilt menu keeps its submenu.
    let item = NSMenuItem(title: "Marks", action: nil, keyEquivalent: "")
    private let model: AppModel
    private let menu = NSMenu(title: "Marks")
    private let rows = NSHostingView(rootView: MarkRows(marks: NotchMarks()) { _ in })
    private let reset = NSMenuItem(title: "Use Default Marks", action: nil, keyEquivalent: "")

    init(model: AppModel) {
        self.model = model
        super.init()
        let entry = NSMenuItem()
        entry.view = rows
        reset.target = self
        reset.action = #selector(useDefaults)
        menu.autoenablesItems = false
        menu.items = [entry, .separator(), reset]
        menu.delegate = self
        item.submenu = menu
        item.toolTip = "The small moving drawing for each state."
    }

    func menuNeedsUpdate(_ menu: NSMenu) { render() }

    private func render() {
        reset.isEnabled = model.marks != NotchMarks()
        rows.rootView = MarkRows(marks: model.marks) { [weak self] mark in
            self?.model.marks.choose(mark)
            self?.render()
        }
        rows.frame = NSRect(origin: .zero, size: rows.fittingSize)
    }

    @objc private func useDefaults() { model.marks = NotchMarks() }
}

struct MarkRows: View {
    let marks: NotchMarks
    let onPick: (NotchMark) -> Void
    /// The mark under the pointer plays, and says its name in place of the chosen one's.
    @State private var hovered: NotchMark?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(NotchStatus.allCases, id: \.self) { row($0) }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .fixedSize()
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
                .frame(width: 32, height: 26)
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

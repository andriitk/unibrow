import SwiftUI
import UnibrowCore
import UnibrowNotchUI

/// Which notices the notch shows: a title, and a capsule per kind in the notch's own colour and words. A click turns
/// the kind on or off; the menu stays open, as with the sound row. The last kind that is on stays on, and a click on
/// it says so where the note about requests is, so the menu keeps its size.
struct NoticeFilterRow: View {
    let filter: NoticeFilter
    /// What the screen Unibrow lives on has at its top: names the place in the title.
    let cutout: ScreenCutout
    let onToggle: (NoticeKind) -> Void

    /// The last kind was clicked: ``lastKindHint`` shows for a moment.
    @State private var showsLastKindHint = false
    /// Counts those clicks, so that each one starts the time again.
    @State private var refusals = 0
    @State private var hovered: NoticeKind?

    static func title(_ cutout: ScreenCutout) -> String { "Show in the \(cutout.placeName)" }
    /// What the choice does not cover, said where it is made.
    static let note = "Requests always show"
    static let lastKindHint = "One kind stays on"
    private static let hintTime: Duration = .seconds(4)

    /// Starts in the menu's title column, like the sound row and the activity grid (measured on macOS 27: 31 pt).
    private static let leading: CGFloat = {
        if #available(macOS 27, *) { return 31 }
        return 14
    }()

    /// `showsLastKindHint` starts it as after a click on the last kind (for a drawing).
    init(
        filter: NoticeFilter, cutout: ScreenCutout, showsLastKindHint: Bool = false, hovered: NoticeKind? = nil,
        onToggle: @escaping (NoticeKind) -> Void
    ) {
        self.filter = filter
        self.cutout = cutout
        self.onToggle = onToggle
        _showsLastKindHint = State(initialValue: showsLastKindHint)
        _hovered = State(initialValue: hovered)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(Self.title(cutout))
                    .font(.system(size: NSFont.menuFont(ofSize: 0).pointSize))
                Spacer(minLength: 0)
                Text(showsLastKindHint ? Self.lastKindHint : Self.note)
                    .font(.system(size: 11, weight: showsLastKindHint ? .semibold : .regular))
                    .foregroundStyle(showsLastKindHint ? .primary : .secondary)
            }
            .lineLimit(1)
            HStack(spacing: 4) {
                ForEach(NoticeKind.menuOrder, id: \.self) { kind in
                    capsule(kind)
                }
            }
        }
        .fixedSize()
        .padding(.leading, Self.leading)
        .padding(.trailing, 14)
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Self.title(cutout))
        .task(id: refusals) {
            guard showsLastKindHint else { return }
            try? await Task.sleep(for: Self.hintTime)
            guard !Task.isCancelled else { return }
            showsLastKindHint = false
        }
        // The menu keeps this view between openings: neither may wait there for the next one.
        .onDisappear {
            showsLastKindHint = false
            hovered = nil
        }
    }

    private func click(_ kind: NoticeKind) {
        guard filter.toggling(kind) != nil else {
            showsLastKindHint = true
            refusals += 1
            AccessibilityNotification.Announcement(Self.lastKindHint).post()
            return
        }
        showsLastKindHint = false
        onToggle(kind)
    }

    private func capsule(_ kind: NoticeKind) -> some View {
        let isOn = filter.contains(kind)
        let tint = kind.status.tint
        return Button {
            click(kind)
        } label: {
            HStack(spacing: 4) {
                NoticeDot(tint: tint, isOn: isOn)
                Text(kind.menuTitle)
                    .lineLimit(1)
            }
            .fixedSize()
            // One weight for on and off: the row must not change its width under the pointer.
            .font(.system(size: 11.5))
            .foregroundStyle(isOn ? .primary : .secondary)
            .padding(.leading, 4)
            .padding(.trailing, 7)
            .frame(height: 20)
            .background(Capsule().fill(isOn ? AnyShapeStyle(tint.opacity(0.2)) : AnyShapeStyle(.clear)))
            .background(Capsule().fill(.quaternary.opacity(hovered == kind ? 1 : 0)))
            .overlay(Capsule().strokeBorder(.quaternary, lineWidth: isOn ? 0 : 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(kind.menuHelp)
        .onHover { inside in
            if inside {
                hovered = kind
            } else if hovered == kind {
                hovered = nil
            }
        }
        .accessibilityLabel(kind.menuTitle)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityHint(kind.menuHelp)
        .accessibilityAddTraits(.isToggle)
    }
}

/// A kind's dot: filled with a tick while it shows, an empty ring while it does not, so the colour is never the only
/// sign.
private struct NoticeDot: View {
    let tint: Color
    let isOn: Bool

    var body: some View {
        ZStack {
            if isOn {
                Circle().fill(tint)
                // Dark on all four colours, light menu and dark: white is too weak on the green and the orange.
                Image(systemName: "checkmark")
                    .font(.system(size: 6.5, weight: .black))
                    .foregroundStyle(.black.opacity(0.8))
            } else {
                Circle().strokeBorder(.tertiary, lineWidth: 1.5)
            }
        }
        .frame(width: 12, height: 12)
        .accessibilityHidden(true)
    }
}

extension NoticeKind {
    /// The notch's order: what needs the user first (``NotchStatus``). The iPhone lists its alert kinds the same way.
    static let menuOrder = allCases.sorted { $0.status < $1.status }

    /// The kind as the notch's status words count it: its place and its colour.
    var status: NotchStatus {
        switch self {
        case .needsInput: .needsYou
        case .turnFailed: .failed
        case .update: .working
        case .finished: .finished
        }
    }

    /// The notch's own word for it: "Background agent needs input", "1 failed", "Updates", "Finished".
    var menuTitle: String {
        switch self {
        case .needsInput: "Needs input"
        case .turnFailed: "Failed"
        case .update: "Updates"
        case .finished: "Finished"
        }
    }

    var menuHelp: String {
        switch self {
        case .needsInput: "A background agent waits for your input."
        case .turnFailed: "A session stopped on an error."
        case .update: "Claude Code replied, and its agents or tasks still work."
        case .finished: "A session finished its turn. Nothing to do."
        }
    }
}

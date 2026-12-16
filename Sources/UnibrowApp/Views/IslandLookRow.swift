import SwiftUI
import UnibrowCore
import UnibrowNotchUI

/// What the open notch is made of: a title and a capsule per look. A click picks it; the menu stays open, as with the
/// sound row.
struct IslandLookRow: View {
    let selected: IslandLook
    /// Names the place in the title, like ``NoticeFilterRow``.
    let cutout: ScreenCutout
    let onPick: (IslandLook) -> Void

    static func title(_ cutout: ScreenCutout) -> String { "Open \(cutout.placeName)" }
    /// What the choice does not cover, said where it is made.
    static let note = "Closed, it stays black"

    /// Starts in the menu's title column, like the sound row (measured on macOS 27: 31 pt).
    private static let leading: CGFloat = {
        if #available(macOS 27, *) { return 31 }
        return 14
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(Self.title(cutout)).font(.system(size: NSFont.menuFont(ofSize: 0).pointSize))
                Text(Self.note).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            // The two long names just fit the menu's width.
            HStack(spacing: 4) {
                ForEach(IslandLook.allCases, id: \.self) { capsule($0) }
            }
        }
        .fixedSize()
        .padding(.leading, Self.leading)
        .padding(.trailing, 14)
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Self.title(cutout))
    }

    private func capsule(_ look: IslandLook) -> some View {
        let isSelected = look == selected
        return Button {
            onPick(look)
        } label: {
            HStack(spacing: 3) {
                if isSelected { Image(systemName: "checkmark").font(.system(size: 8, weight: .heavy)) }
                Text(look.menuTitle).lineLimit(1)
            }
            .fixedSize()
            .font(.system(size: 11.5, weight: isSelected ? .semibold : .regular))
            .padding(.horizontal, 6.5)
            .frame(height: 20)
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background(Capsule().fill(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(look.menuTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension IslandLook {
    var menuTitle: String {
        switch self {
        case .black: "Default"
        case .smoke: "Smoke Liquid Glass"
        case .clear: "Clear Liquid Glass"
        }
    }
}

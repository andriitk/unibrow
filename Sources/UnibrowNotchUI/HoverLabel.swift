import SwiftUI

// What a chip, mark or button in the notch is, shown while the pointer rests on it.
//
// `.help` shows nothing here: the notch is a non-activating panel and AppKit
// draws tooltips only for the active app. So the notch draws its own: a view
// marked `.hoverLabel("…")` reports its bounds while hovered, and the island
// (`.hoverLabelHost()`) draws a bubble under it, or above it near the
// island's bottom edge, kept inside the island's width.

struct HoverLabelItem: Equatable {
    let text: String
    let anchor: Anchor<CGRect>
}

struct HoverLabelKey: PreferenceKey {
    static let defaultValue: [HoverLabelItem] = []
    static func reduce(value: inout [HoverLabelItem], nextValue: () -> [HoverLabelItem]) {
        value.append(contentsOf: nextValue())
    }
}

extension EnvironmentValues {
    /// Draws the label with this text as if hovered: for renders in tests.
    @Entry var hoverLabelShown: String?
}

private struct HoverLabel: ViewModifier {
    let text: String
    @State private var isHovered = false
    @Environment(\.hoverLabelShown) private var shown

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
            .anchorPreference(key: HoverLabelKey.self, value: .bounds) { anchor in
                isHovered || shown == text ? [HoverLabelItem(text: text, anchor: anchor)] : []
            }
            .accessibilityHint(text)
    }
}

private struct HoverLabelHost: ViewModifier {
    func body(content: Content) -> some View {
        content.overlayPreferenceValue(HoverLabelKey.self) { items in
            GeometryReader { proxy in
                // One under the pointer in practice; a test may show several.
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    let target = proxy[item.anchor]
                    let room = proxy.size
                    // Under the target, unless that leaves too little room before the bottom edge.
                    let below = room.height - target.maxY >= 44 || target.minY < 44
                    HoverBubble(text: item.text)
                        .frame(maxWidth: min(room.width - 16, 380), alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .alignmentGuide(.leading) { size in
                            -min(max(8, target.minX), room.width - size.width - 8)
                        }
                        .alignmentGuide(.top) { size in
                            below ? -(target.maxY + 4) : -(target.minY - 4 - size.height)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .transition(.opacity)
                }
            }
            .allowsHitTesting(false)
            .animation(.easeOut(duration: 0.12), value: items.last?.text)
        }
    }
}

/// The bubble itself: light text on a raised dark plate.
struct HoverBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white.opacity(0.92))
            .lineLimit(4)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color(white: 0.2), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white.opacity(0.1)))
            .shadow(color: .black.opacity(0.5), radius: 6, y: 2)
    }
}

extension View {
    /// Says what this is while the pointer rests on it (and to VoiceOver as a hint).
    func hoverLabel(_ text: String) -> some View {
        modifier(HoverLabel(text: text))
    }

    /// Draws the hover labels of everything inside; once, around the island's content.
    func hoverLabelHost() -> some View {
        modifier(HoverLabelHost())
    }
}

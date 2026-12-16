public import SwiftUI
import UnibrowCore

/// What the open list is made of. Closed, and while something peeks, the island is black whatever is chosen: it
/// continues the camera's housing, and glass beside it would show the seam.
public enum IslandLook: String, CaseIterable, Sendable {
    case black
    /// Dark glass: the colours behind come through, the shapes hardly.
    case smoke
    /// Lighter glass: the shapes behind show between the cards.
    case clear

    /// Whether this system can draw the glass ones.
    public static var hasGlass: Bool {
        #if compiler(>=6.2)
        if #available(macOS 26, *) { return true }
        #endif
        return false
    }

    /// What is drawn now: black unless the list is open on a system with glass that may be transparent.
    static func shown(_ chosen: IslandLook, mode: IslandMode, reduceTransparency: Bool, hasGlass: Bool = hasGlass) -> IslandLook {
        mode == .expanded && hasGlass && !reduceTransparency ? chosen : .black
    }

    /// How much warm black lies on the glass: right under the camera band, in the middle and at the bottom edge, however
    /// long the list is.
    var tint: (top: Double, middle: Double, bottom: Double) {
        switch self {
        case .black: (1, 1, 1)
        case .smoke: (0.84, 0.62, 0.48)
        case .clear: (0.66, 0.40, 0.18)
        }
    }

    /// How much more lies under a card, so that its words read over a white page (``GlassPlate``).
    var plate: Double {
        switch self {
        case .black: 0
        case .smoke: 0.34
        case .clear: 0.58
        }
    }

    static let ink = Color(red: 9 / 255, green: 7 / 255, blue: 6 / 255)
}

/// The island's ground: black, and over an open list glass that starts below the camera band.
struct IslandGround: View {
    let shape: AnyShape
    let look: IslandLook
    let bandHeight: CGFloat

    var body: some View {
        ZStack {
            if look != .black {
                glass
                    .overlay { shade }
                    .overlay { rim }
                    .clipShape(shape)
                    .transition(.opacity)
            }
            shape.fill(.black).opacity(look == .black ? 1 : 0)
        }
    }

    @ViewBuilder private var glass: some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            // Clear: nothing is blurred between the cards; the cards themselves are the glass.
            if look == .smoke { Color.clear.glassEffect(.clear, in: shape) } else { Color.clear }
        }
        #endif
    }

    /// The light on a glass edge: over a dark page it is what tells glass from black. None beside the camera.
    private var rim: some View {
        GeometryReader { proxy in
            let band = min(bandHeight / max(proxy.size.height, 1), 0.9)
            // Clipped to the shape, so half of the line shows: 1 pt.
            shape.stroke(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: band), .init(color: .white.opacity(0.14), location: band + (1 - band) * 0.4),
                        .init(color: .white.opacity(0.34), location: 1),
                    ], startPoint: .top, endPoint: .bottom), lineWidth: 2)
        }
    }

    /// Solid beside the camera, then thinner and thinner down to the bottom edge.
    private var shade: some View {
        GeometryReader { proxy in
            let band = min(bandHeight / max(proxy.size.height, 1), 0.9)
            let tint = look.tint
            LinearGradient(
                stops: [
                    .init(color: .black, location: band),
                    .init(color: IslandLook.ink.opacity(tint.top), location: band + (1 - band) * 0.12),
                    .init(color: IslandLook.ink.opacity(tint.middle), location: band + (1 - band) * 0.5),
                    .init(color: IslandLook.ink.opacity(tint.bottom), location: 1),
                ], startPoint: .top, endPoint: .bottom)
        }
    }
}

extension EnvironmentValues {
    /// What the views are drawn on; anything but black is glass.
    @Entry var islandLook: IslandLook = .black
}

/// White at an opacity chosen for black ground. On glass the same words need more of it.
struct Ink: ShapeStyle {
    let opacity: Double

    func resolve(in environment: EnvironmentValues) -> Color {
        .white.opacity(environment.islandLook == .black ? opacity : opacity + (1 - opacity) * 0.45)
    }
}

extension ShapeStyle where Self == Ink {
    static func ink(_ opacity: Double) -> Ink { Ink(opacity: opacity) }
}

/// Darkens the glass under a card or a heading; nothing on black.
private struct GlassPlate: ViewModifier {
    let radius: CGFloat
    /// How far the plate reaches past the view.
    let outset: CGSize
    @Environment(\.islandLook) private var look

    func body(content: Content) -> some View {
        content.background {
            if look != .black {
                let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
                lens(shape)
                    .overlay { shape.fill(IslandLook.ink.opacity(look.plate)) }
                    .overlay { shape.strokeBorder(.white.opacity(0.09)) }
                    .padding(.horizontal, -outset.width)
                    .padding(.vertical, -outset.height)
            }
        }
    }

    /// Clear is glass card by card.
    @ViewBuilder private func lens(_ shape: RoundedRectangle) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *), look == .clear {
            Color.clear.glassEffect(.clear, in: shape)
        } else {
            Color.clear
        }
        #else
        Color.clear
        #endif
    }
}

extension View {
    func glassPlate(_ radius: CGFloat, outset: CGSize = .zero) -> some View {
        modifier(GlassPlate(radius: radius, outset: outset))
    }

    /// For a heading that stands on the glass itself.
    func glassHeading() -> some View { glassPlate(9, outset: CGSize(width: 6, height: 2)) }
}

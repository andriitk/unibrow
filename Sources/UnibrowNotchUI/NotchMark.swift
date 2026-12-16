import AppKit
public import SwiftUI

/// A small moving drawing that says a state: one of five per ``NotchStatus``, the user's choice in the menu.
public struct NotchMark: Hashable, Sendable, Identifiable {
    public let status: NotchStatus
    /// How the choice is stored. Never change one.
    public let name: String
    /// "Dot Globe".
    public let title: String

    public var id: Self { self }

    /// The marks of `status`, its default first.
    public static func all(_ status: NotchStatus) -> [NotchMark] {
        drawings.lazy.map(\.mark).filter { $0.status == status }
    }

    /// The points a mark is drawn at.
    static let side: CGFloat = 14

    /// A mark's frames as they are stored (`MarkData.swift`).
    struct Drawing: Sendable {
        let mark: NotchMark
        let color: Int
        /// Cells per side.
        let side: Int
        let milliseconds: Int
        /// Runs as long as it shows; otherwise plays once and rests on its last frame.
        let repeats: Bool
        /// The frame that stands for the mark when nothing moves; a place in `order`.
        let still: Int
        /// What plays, as places among the stored frames.
        let order: [Int]
        /// The frames' opacities, a byte per cell: deflated, base64.
        let packed: String
    }
}

/// The chosen mark of every state.
public struct NotchMarks: Equatable, Sendable {
    private var chosen: [NotchStatus: NotchMark] = [:]

    /// The defaults.
    public init() {}

    /// Reads ``stored``; a state or a name this version does not know gets the default.
    public init(stored: [String: String]) {
        for status in NotchStatus.allCases {
            chosen[status] = NotchMark.all(status).first { $0.name == stored[status.storedName] }
        }
    }

    /// State to mark, only what differs from the default: a later version may choose better defaults.
    public var stored: [String: String] {
        var result: [String: String] = [:]
        for status in NotchStatus.allCases where self[status] != NotchMark.all(status)[0] {
            result[status.storedName] = self[status].name
        }
        return result
    }

    public subscript(status: NotchStatus) -> NotchMark { chosen[status] ?? NotchMark.all(status)[0] }

    public mutating func choose(_ mark: NotchMark) { chosen[mark.status] = mark }

    public static func == (lhs: NotchMarks, rhs: NotchMarks) -> Bool { lhs.stored == rhs.stored }
}

extension NotchStatus {
    /// Never change one: the choice for that state would be lost.
    fileprivate var storedName: String {
        switch self {
        case .needsYou: "needsYou"
        case .failed: "failed"
        case .working: "working"
        case .finished: "finished"
        }
    }
}

extension EnvironmentValues {
    @Entry var notchMarks = NotchMarks()
}

/// A mark's frames, ready to show.
@MainActor
struct MarkFrames {
    /// What plays; a picture may come more than once.
    let frames: [CGImage]
    let still: CGImage
    let seconds: Double
    let repeats: Bool

    private static var made: [NotchMark: MarkFrames] = [:]

    /// Made once per mark, on first use.
    static func of(_ mark: NotchMark) -> MarkFrames? {
        if let known = made[mark] { return known }
        guard let drawing = NotchMark.drawings.first(where: { $0.mark == mark }), let new = MarkFrames(drawing) else { return nil }
        made[mark] = new
        return new
    }

    init?(_ drawing: NotchMark.Drawing) {
        let count = drawing.side * drawing.side
        guard let packed = NSData(base64Encoded: drawing.packed),
            let cells = try? packed.decompressed(using: .zlib) as Data, cells.count.isMultiple(of: count)
        else { return nil }
        let pictures = stride(from: 0, to: cells.count, by: count).compactMap { start in
            Self.picture(cells[start..<(start + count)], side: drawing.side, color: drawing.color)
        }
        guard pictures.count * count == cells.count, drawing.order.allSatisfy(pictures.indices.contains),
            drawing.order.indices.contains(drawing.still)
        else { return nil }
        frames = drawing.order.map { pictures[$0] }
        still = frames[drawing.still]
        seconds = Double(drawing.milliseconds) / 1000
        repeats = drawing.repeats
    }

    private static func picture(_ alphas: Data, side: Int, color: Int) -> CGImage? {
        var pixels = Data(capacity: alphas.count * 4)
        for alpha in alphas {
            for shift in [16, 8, 0] { pixels.append(UInt8((color >> shift & 0xFF) * Int(alpha) / 255)) }
            pixels.append(alpha)
        }
        guard let provider = CGDataProvider(data: pixels as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }
        return CGImage(
            width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil,
            shouldInterpolate: false, intent: .defaultIntent)
    }

    /// The frames as one animation that the system plays: the app does nothing while it runs.
    func animation() -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: "contents")
        // Equal neighbours are one long frame.
        var values: [CGImage] = []
        var times: [NSNumber] = []
        for (index, frame) in frames.enumerated() where values.last !== frame {
            values.append(frame)
            times.append(NSNumber(value: Double(index) / Double(frames.count)))
        }
        animation.values = values
        animation.keyTimes = times + [1]
        animation.calculationMode = .discrete
        animation.duration = seconds * Double(frames.count)
        animation.repeatCount = repeats ? .infinity : 1
        // As slow as the drawing allows; the display need not keep its full pace for it.
        let rate = Float(1 / seconds).rounded(.up)
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: min(8, rate), maximum: max(16, rate), preferred: rate)
        return animation
    }
}

/// A state's mark, 14 pt. It stands still under Reduce Motion and while nobody sees it.
public struct MarkView: View {
    let mark: NotchMark
    let isActive: Bool
    /// For a mark that plays once: it plays when this changes, and not each time the mark comes into view again. `nil`:
    /// it only rests.
    let arrival: AnyHashable?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(mark: NotchMark, isActive: Bool, arrival: AnyHashable? = nil) {
        self.mark = mark
        self.isActive = isActive
        self.arrival = arrival
    }

    public var body: some View {
        Group {
            if let frames = MarkFrames.of(mark) {
                if reduceMotion || !(frames.repeats ? isActive : arrival != nil) {
                    Image(decorative: frames.still, scale: 1)
                        .interpolation(frames.still.width > Int(NotchMark.side) ? .medium : .none).resizable()
                } else {
                    MovingMark(mark: mark, isActive: isActive, arrival: arrival)
                }
            }
        }
        .frame(width: NotchMark.side, height: NotchMark.side)
        .accessibilityHidden(true)
    }
}

private struct MovingMark: NSViewRepresentable {
    let mark: NotchMark
    let isActive: Bool
    let arrival: AnyHashable?

    func makeNSView(context: Context) -> MarkLayerView { MarkLayerView() }

    func updateNSView(_ view: MarkLayerView, context: Context) {
        view.show(mark, isActive: isActive, arrival: arrival)
    }
}

final class MarkLayerView: NSView {
    private var mark: NotchMark?
    private var isActive = false
    private var arrival: AnyHashable?
    /// The arrival a once-mark has already played for.
    private var played: AnyHashable?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.magnificationFilter = .nearest
        // A fine drawing has a cell per Retina pixel: on a 1x display four cells blend into one.
        layer?.minificationFilter = .linear
        layer?.contentsGravity = .resizeAspect
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    /// Never in the way of a click on the row under it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ mark: NotchMark, isActive: Bool, arrival: AnyHashable?) {
        guard mark != self.mark || isActive != self.isActive || arrival != self.arrival else { return }
        if mark != self.mark { played = nil }
        self.mark = mark
        self.isActive = isActive
        self.arrival = arrival
        play()
    }

    /// A layer loses its animations with its window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        play()
    }

    private func play() {
        guard let layer, let mark, let frames = MarkFrames.of(mark) else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contents = frames.still
        CATransaction.commit()
        guard isActive, window != nil else { return layer.removeAnimation(forKey: "mark") }
        if !frames.repeats {
            guard let arrival, arrival != played else { return }
            played = arrival
        }
        layer.add(frames.animation(), forKey: "mark")
    }
}

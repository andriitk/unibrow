import AppKit

/// A tooltip beside a menu. AppKit draws its own only for the active app, and a menu-bar app is not, so a view inside
/// the menu that sets one shows nothing.
@MainActor
final class MenuTip {
    /// How long the pointer rests on the first line; from then on the tip follows it at once.
    private static let delay: TimeInterval = 0.45
    private static let gap: CGFloat = 8
    private static let maxWidth: CGFloat = 420

    private(set) var panel: NSPanel?
    private var waiting: Timer?

    /// Shows `text` beside `menu`, level with `line` (both in screen coordinates).
    func show(_ text: String, beside menu: NSRect, line: NSRect) {
        waiting?.invalidate()
        guard panel == nil else { return place(text, beside: menu, line: line) }
        // A timer in the common modes: an open menu runs the main loop in a mode of its own.
        let timer = Timer(timeInterval: Self.delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.place(text, beside: menu, line: line) }
        }
        RunLoop.main.add(timer, forMode: .common)
        waiting = timer
    }

    func hide() {
        waiting?.invalidate()
        waiting = nil
        panel?.orderOut(nil)
        panel = nil
    }

    private func place(_ text: String, beside menu: NSRect, line: NSRect) {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .toolTipsFont(ofSize: 0)
        label.textColor = .labelColor
        label.isSelectable = false
        // A path has no spaces to break at.
        label.lineBreakMode = .byCharWrapping
        label.preferredMaxLayoutWidth = Self.maxWidth
        let fitting = label.sizeThatFits(NSSize(width: Self.maxWidth, height: .greatestFiniteMagnitude))
        let size = NSSize(width: fitting.width.rounded(.up) + 16, height: fitting.height.rounded(.up) + 10)
        label.frame = NSRect(x: 8, y: 5, width: size.width - 16, height: size.height - 10)

        let plate = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        plate.material = .toolTip
        plate.state = .active
        plate.wantsLayer = true
        plate.layer?.cornerRadius = 7
        plate.layer?.masksToBounds = true
        plate.addSubview(label)

        let panel = panel ?? makePanel()
        panel.contentView = plate
        let screen = (NSScreen.screens.first { $0.frame.intersects(menu) } ?? NSScreen.main)?.visibleFrame ?? menu
        panel.setFrame(Self.frame(size: size, beside: menu, line: line, screen: screen), display: true)
        panel.orderFrontRegardless()
        self.panel = panel
    }

    /// On the side with more room: the other one has the menu this one hangs on. Never over the list.
    static func frame(size: NSSize, beside menu: NSRect, line: NSRect, screen: NSRect) -> NSRect {
        let isLeft = menu.minX - screen.minX > screen.maxX - menu.maxX
        let x = isLeft ? menu.minX - gap - size.width : menu.maxX + gap
        let y = min(max(line.midY - size.height / 2, screen.minY), screen.maxY - size.height)
        return NSRect(x: min(max(x, screen.minX), screen.maxX - size.width), y: y, width: size.width, height: size.height)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        panel.setAccessibilityElement(false)
        return panel
    }
}

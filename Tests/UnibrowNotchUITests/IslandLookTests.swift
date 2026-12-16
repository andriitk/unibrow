import AppKit
import SwiftUI
import Testing
import UnibrowCore
@testable import UnibrowNotchUI

@Suite("Island look")
struct IslandLookTests {
    @Test("Only the open list is glass: closed and peeking it stays black", arguments: IslandLook.allCases)
    func onlyOpen(_ chosen: IslandLook) {
        for mode in IslandMode.allCases {
            let shown = IslandLook.shown(chosen, mode: mode, reduceTransparency: false, hasGlass: true)
            #expect(shown == (mode == .expanded ? chosen : .black), "\(mode)")
        }
    }

    @Test("Black with Reduce Transparency and on a system without glass", arguments: IslandLook.allCases)
    func fallback(_ chosen: IslandLook) {
        #expect(IslandLook.shown(chosen, mode: .expanded, reduceTransparency: true, hasGlass: true) == .black)
        #expect(IslandLook.shown(chosen, mode: .expanded, reduceTransparency: false, hasGlass: false) == .black)
    }

    /// The glass itself only exists on the screen, so this puts a window there for some seconds and photographs
    /// exactly that window's place, which its own backdrop fills.
    @MainActor
    @Test("Photographs the glass", .enabled(if: ProcessInfo.processInfo.environment["UNIBROW_GLASS_SHOTS"] != nil))
    func photograph() async throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["UNIBROW_GLASS_SHOTS"] ?? "")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = NSApplication.shared
        let screen = try #require(NSScreen.screens.first)
        let size = CGSize(width: 620, height: 560)
        let origin = CGPoint(x: screen.frame.minX + 60, y: screen.frame.minY + 120)
        func window(_ view: some View, level: NSWindow.Level) -> NSPanel {
            let panel = NSPanel(
                contentRect: CGRect(origin: origin, size: size), styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered, defer: false)
            panel.isReleasedWhenClosed = false
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.hidesOnDeactivate = false
            panel.level = level
            panel.contentView = NSHostingView(rootView: view.frame(width: size.width, height: size.height, alignment: .top))
            panel.orderFrontRegardless()
            return panel
        }
        let full = PeekFixtures.host(.request(Requests.bash))
        full.alerts.record(PeekFixtures.failure)
        full.finished.record(PeekFixtures.update)
        full.finished.record(FinishedSession(sessionID: "d1", cwd: "/p/shop"))
        full.peek = nil
        // One failure over a terminal: short, dark behind, the hardest place to look like glass.
        let short = PeekFixtures.host(.alert(PeekFixtures.failure))
        short.peek = nil
        let island = IslandState(notchSize: CGSize(width: 185, height: 32))
        let pages = [
            ("light", AnyView(Page(dark: false)), full), ("dark", AnyView(Page(dark: true)), full),
            ("terminal", AnyView(Terminal()), short), ("white", AnyView(Page(dark: false)), short), ("desk", AnyView(Desk()), full),
        ]
        for (name, page, host) in pages {
            let back = window(page, level: .statusBar + 1)
            let front = window(NotchRootView(model: host, island: island), level: .statusBar + 2)
            defer { back.close(); front.close() }
            for cutout in [ScreenCutout.notch, .island] {
                island.cutout = cutout
                island.notchSize = cutout == .island ? CGSize(width: 59, height: 40) : CGSize(width: 185, height: 32)
                for look in IslandLook.allCases {
                    island.look = look
                    for open in [false, true] where open || look == .clear {
                        island.isExpanded = open
                        try await Task.sleep(for: .milliseconds(900))
                        let top = screen.frame.maxY - origin.y - size.height
                        let shot = Process()
                        shot.executableURL = URL(filePath: "/usr/sbin/screencapture")
                        shot.arguments = [
                            "-x", "-R\(Int(origin.x)),\(Int(top)),\(Int(size.width)),\(Int(size.height))",
                            folder.appending(path: "\(name)-\(cutout)-\(look.rawValue)-\(open ? "open" : "closed").png").path(),
                        ]
                        try shot.run()
                        shot.waitUntilExit()
                        #expect(shot.terminationStatus == 0)
                    }
                }
            }
        }
    }

    private struct Terminal: View {
        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(0..<26, id: \.self) { line in
                    Text("› build step \(line) " + String(repeating: "compiling module ", count: 1 + line * 3 % 5))
                        .foregroundStyle([Color.white, .green, .white, .cyan, .orange][line % 5])
                }
            }
            .font(.system(size: 13, design: .monospaced))
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(10)
            .background(Color(white: 0.12))
            .clipped()
        }
    }

    /// A coloured desktop with a window on it.
    private struct Desk: View {
        var body: some View {
            ZStack {
                LinearGradient(colors: [.indigo, .pink, .orange, .teal], startPoint: .topLeading, endPoint: .bottomTrailing)
                ForEach(0..<7, id: \.self) { index in
                    Capsule().fill([Color.yellow, .mint, .purple, .blue][index % 4].opacity(0.8))
                        .frame(width: 260, height: 34).rotationEffect(.degrees(-28))
                        .offset(x: CGFloat(index * 97 % 460) - 230, y: CGFloat(index * 83) - 240)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
    }

    private struct Page: View {
        let dark: Bool

        var body: some View {
            VStack(alignment: .leading, spacing: 9) {
                ForEach(0..<24, id: \.self) { line in
                    HStack {
                        Text(String(repeating: "lorem ipsum dolor ", count: 2 + line % 4))
                            .foregroundStyle(dark ? .white : .black)
                        if line % 5 == 2 { Circle().fill(.blue).frame(width: 60, height: 60) }
                        if line % 7 == 3 { Rectangle().fill(.red).frame(width: 120, height: 40) }
                    }
                    .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(10)
            .background(dark ? Color(white: 0.1) : .white)
            .clipped()
        }
    }
}

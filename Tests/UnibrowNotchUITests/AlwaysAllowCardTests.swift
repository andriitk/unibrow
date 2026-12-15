import AppKit
import SwiftUI
import Testing
import UnibrowCore
@testable import UnibrowNotchUI

/// The card's "Always", pressed the way VoiceOver presses it, in the real island.
@MainActor
@Suite("Always allow on the card", .serialized)
struct AlwaysAllowCardTests {
    @MainActor
    private final class Scene {
        let host: RecordingHost
        let window: NSWindow
        private let view: NSView

        convenience init(_ requests: [PendingRequest]) {
            let host = RecordingHost()
            for request in requests { host.queue.append(request) }
            let island = IslandState(notchSize: CGSize(width: 185, height: 32))
            island.isExpanded = true
            self.init(host, NSHostingView(rootView: NotchRootView(model: host, island: island).frame(width: 620, height: 620)))
        }

        init(_ host: RecordingHost, _ view: NSView) {
            self.host = host
            self.view = view
            // SwiftUI builds its accessibility tree only once an assistive app has announced itself to the process.
            let announce = NSSelectorFromString("accessibilitySetValue:forAttribute:")
            (NSApplication.shared as NSObject).perform(announce, with: true as NSNumber, with: "AXEnhancedUserInterface")
            let canvas = CGRect(x: -4000, y: -4000, width: 620, height: 620)
            window = NSWindow(contentRect: canvas, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = view
            window.orderFrontRegardless()
        }

        func settle() async throws { try await Task.sleep(for: .milliseconds(700)) }

        /// SwiftUI's accessibility elements answer to the names of `NSAccessibilityProtocol` without conforming to it.
        private func buttons() -> [NSObject] {
            var found: [NSObject] = []
            func walk(_ element: NSObject) {
                if element.value(forKey: "accessibilityRole") as? String == "AXButton" { found.append(element) }
                for child in element.value(forKey: "accessibilityChildren") as? [NSObject] ?? [] { walk(child) }
            }
            walk(view)
            return found
        }

        private func label(_ button: NSObject) -> String { button.value(forKey: "accessibilityLabel") as? String ?? "" }

        var labels: [String] { buttons().map(label) }

        private func button(_ name: String) throws -> NSObject {
            try #require(buttons().first { label($0) == name }, "no button \(name) in \(labels)")
        }

        func frame(_ name: String) throws -> CGRect {
            try #require(button(name).value(forKey: "accessibilityFrame") as? NSValue).rectValue
        }

        func pressLast(_ name: String) throws {
            let button = try #require(buttons().last { label($0) == name })
            _ = button.perform(#selector(NSAccessibilityProtocol.accessibilityPerformPress))
        }

        func press(_ name: String) throws {
            _ = try button(name).perform(#selector(NSAccessibilityProtocol.accessibilityPerformPress))
        }
    }

    private static let wideProject =
        "This project: Any curl command, to any address, It can also send files from this host and save over them, curl *"

    @Test("Always only opens the choices; the second press grants exactly what its label says")
    func twoPresses() async throws {
        let scene = Scene([SuggestionFixtures.curl])
        defer { scene.window.close() }
        try await scene.settle()
        #expect(scene.labels.contains("Allow") && scene.labels.contains("Deny"))
        #expect(!scene.labels.contains { $0.hasPrefix("This project") })
        try scene.press("Always allow")
        try await scene.settle()
        #expect(scene.host.calls.isEmpty)
        #expect(scene.labels.filter { $0.hasPrefix("This ") }.count == 4)

        try scene.press(Self.wideProject)
        let request = SuggestionFixtures.curl
        let wide = try #require(AlwaysAllow(request: request, home: "/Users/me").choices.last?.grant(for: .project))
        #expect(wide.updates == [SuggestionFixtures.rules([("Bash", "curl *")])])
        #expect(scene.host.calls == [.decide(request.id, .grant(wide))])
    }

    @Test("Allow and Deny stay one press, open or closed")
    func oneClick() async throws {
        let scene = Scene([SuggestionFixtures.curl])
        defer { scene.window.close() }
        try await scene.settle()
        let places = [try scene.frame("Deny"), try scene.frame("Allow")]
        try scene.press("Allow")
        try scene.press("Always allow")
        try await scene.settle()
        #expect(places == [try scene.frame("Deny"), try scene.frame("Allow")])
        #expect(places[0].width > 20 && places[0].maxX < places[1].minX)
        try scene.press("Deny")
        let id = SuggestionFixtures.curl.id
        #expect(scene.host.calls == [.decide(id, .allow), .decide(id, .deny)])
    }

    @Test("Opened low in a long list, the choices are scrolled into view")
    func revealed() async throws {
        let last = SuggestionFixtures.curl
        let scene = Scene([SuggestionFixtures.webFetch, SuggestionFixtures.risky, SuggestionFixtures.touch, last])
        defer { scene.window.close() }
        try await scene.settle()
        try scene.pressLast("Always allow")
        try await scene.settle()
        // The island's list is 460 points high, under a 32 point band.
        let bottom = scene.window.frame.maxY - 32 - 460
        #expect(try scene.frame(Self.wideProject).minY > bottom)
    }

    @Test("Choices open for one request close when the same view shows another")
    func viewReuse() async throws {
        let host = RecordingHost()
        func card(_ request: PendingRequest) -> RequestCard {
            let actions = CardActions(host: host, request: request)
            return RequestCard(
                context: RequestContext(request: request, bringToFront: {}), onDecide: actions.decide, onSendToTerminal: {})
        }
        let view = NSHostingView(rootView: card(SuggestionFixtures.curl))
        let scene = Scene(host, view)
        defer { scene.window.close() }
        try await scene.settle()
        try scene.press("Always allow")
        try await scene.settle()
        #expect(scene.labels.contains(Self.wideProject))
        view.rootView = card(SuggestionFixtures.npmRun)
        try await scene.settle()
        #expect(scene.labels.contains("Always allow") && !scene.labels.contains { $0.hasPrefix("This ") })
    }

    @Test("A plan keeps its one-press Always; a request without proposals has none")
    func planAndNone() async throws {
        let plan = SuggestionFixtures.request(
            "ExitPlanMode", ["plan": .string("Do it")],
            [.object(["type": .string("setMode"), "mode": .string("acceptEdits"), "destination": .string("session")])])
        let scene = Scene([plan])
        defer { scene.window.close() }
        try await scene.settle()
        try scene.press("Always")
        #expect(scene.host.calls == [.decide(plan.id, .allowAlways)])

        let bare = Scene([SuggestionFixtures.bash("curl https://example.com", "Fetch", [])])
        defer { bare.window.close() }
        try await bare.settle()
        #expect(bare.labels.contains("Allow") && !bare.labels.contains { $0.hasPrefix("Always") })
    }
}

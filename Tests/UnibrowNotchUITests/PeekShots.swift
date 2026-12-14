import AppKit
import SwiftUI
import Testing
import UnibrowCore
@testable import UnibrowNotchUI

/// With `UNIBROW_DIALOG_SHOTS` set to a folder, the arrival peek is drawn there: one picture per kind of peek, and the
/// frames of its transitions, taken from a real window while SwiftUI animates. The camera is a grey shape on top, so a
/// label behind it shows.
@MainActor
@Suite("Peek shots", .serialized, .enabled(if: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] != nil))
struct PeekShots {
    private static let notch14 = CGSize(width: 185, height: 32)
    private static let notch16 = CGSize(width: 220, height: 38)

    /// The app's panel, so the open list fits.
    private static let canvas = CGSize(width: 620, height: 600)

    private func folder(_ name: String) throws -> URL {
        let url = URL(filePath: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] ?? "").appending(path: name)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test("Every kind of peek, beside every kind of cut-out")
    func kinds() throws {
        let folder = try folder("peek-kinds")
        for (name, host) in PeekFixtures.all {
            try still(host, IslandState(notchSize: Self.notch14), to: folder.appending(path: "\(name).png"))
        }
        let busy = PeekFixtures.busy()
        try still(busy, IslandState(notchSize: Self.notch16), to: folder.appending(path: "busy-16-inch.png"))
        try still(busy, IslandState(notchSize: CGSize(width: 190, height: 32), cutout: .none), to: folder.appending(path: "busy-no-notch.png"))
        try still(busy, IslandState(notchSize: CGSize(width: 59, height: 40), cutout: .island), to: folder.appending(path: "busy-dynamic-island.png"))
    }

    @Test("Frames: first arrival, one more arrival, peek closes, peek opens on hover")
    func transitions() async throws {
        let folder = try folder("peek-transitions")
        let request = Requests.bash

        let first = RecordingHost()
        try await film("1-hidden-to-peek", host: first, in: folder) { _ in
            first.queue.append(request)
            first.peek = .request(request)
        }
        let resting = PeekFixtures.busy()
        let peek = resting.peek
        resting.peek = nil
        try await film("2-resting-to-peek", host: resting, in: folder) { _ in resting.peek = peek }
        try await film("3-peek-to-resting", host: resting, in: folder) { _ in resting.peek = nil }
        resting.peek = peek
        try await film("4-peek-to-open", host: resting, in: folder) { $0.isExpanded = true }
        resting.peek = nil
        try await film("5-resting-to-open", host: resting, in: folder) { $0.isExpanded = true }
        // The open list is left with one kind: the other label goes at once, with no ghost.
        try await film("6-open-label-goes", host: resting, in: folder, expanded: true) { _ in
            resting.alerts.removeAll()
            resting.finished.removeAll()
        }
    }

    private func scene(_ host: RecordingHost, _ island: IslandState, height: CGFloat) -> some View {
        NotchRootView(model: host, island: island)
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(white: 0.3))
                    .frame(width: island.notchSize.width, height: island.cutout == .island ? 35 : island.notchSize.height)
                    .padding(.top, island.cutout == .island ? 5 : 0)
            }
            .frame(width: 620, height: height)
            .background(Color(white: 0.75))
    }

    private func still(_ host: RecordingHost, _ island: IslandState, to url: URL) throws {
        let renderer = ImageRenderer(content: scene(host, island, height: 100))
        renderer.scale = 2
        let tiff = try #require(renderer.nsImage?.tiffRepresentation)
        try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])).write(to: url)
    }

    /// Lets the scene settle, applies `change`, then saves a frame about every 40 ms, named by its time.
    private func film(_ name: String, host: RecordingHost, in folder: URL, expanded: Bool = false, change: (IslandState) -> Void) async throws {
        _ = NSApplication.shared
        let island = IslandState(notchSize: Self.notch14)
        island.isExpanded = expanded
        let view = NSHostingView(rootView: scene(host, island, height: Self.canvas.height))
        let window = NSWindow(
            contentRect: CGRect(origin: CGPoint(x: -4000, y: -4000), size: Self.canvas), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.orderFrontRegardless()
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(700))
        let clock = ContinuousClock()
        let start = clock.now
        change(island)
        for step in 0..<18 {
            try await clock.sleep(until: start + .milliseconds(40 * step + 5))
            let time = start.duration(to: clock.now)
            // Only the top: the band, and the peek's row or the first card.
            let top = CGRect(x: 0, y: view.isFlipped ? 0 : Self.canvas.height - 130, width: Self.canvas.width, height: 130)
            let rep = try #require(view.bitmapImageRepForCachingDisplay(in: top))
            view.cacheDisplay(in: top, to: rep)
            let milliseconds = Int(time / .milliseconds(1))
            let png = try #require(rep.representation(using: .png, properties: [:]))
            try png.write(to: folder.appending(path: String(format: "%@-%04dms.png", name, milliseconds)))
        }
    }
}

/// A host per kind of peek, each holding the item that peeks, as the app does.
@MainActor
enum PeekFixtures {
    static var all: [(name: String, host: RecordingHost)] {
        let plan = Requests.tool("ExitPlanMode", input: ##"{"plan":"# Move the notch words\n1. Reuse the strip"}"##)
        return [
            ("request", host(.request(Requests.bash))),
            ("question", host(.request(Requests.question))),
            ("plan", host(.request(plan))),
            ("mcp-form", host(.request(Requests.form))),
            ("needs-input", host(.alert(SessionAlert(sessionID: "w1", cwd: "/p/shop", kind: .needsInput(title: nil, message: "Which branch?"))))),
            ("failure", host(.alert(failure))),
            ("finished", host(.finished(FinishedSession(sessionID: "d1", cwd: "/p/shop")))),
            ("update", host(.finished(update))),
            ("busy", busy()),
        ]
    }

    static let failure = SessionAlert(sessionID: "f1", cwd: "/p/shop", kind: .stopFailure(.rateLimit, details: nil))
    static let update = FinishedSession(sessionID: "u1", cwd: "/p/shop", kind: .update(BackgroundWork(agents: 2)))

    /// Something of every kind waits, and a request has just come in.
    static func busy() -> RecordingHost {
        let host = host(.request(Requests.bash))
        for _ in 0..<11 { host.queue.append(Requests.tool("Bash", input: #"{"command":"make"}"#)) }
        host.alerts.record(failure)
        host.finished.record(update)
        host.finished.record(FinishedSession(sessionID: "d1", cwd: "/p/shop"))
        return host
    }

    static func host(_ peek: NotchPeek) -> RecordingHost {
        let host = RecordingHost()
        switch peek {
        case .request(let request): host.queue.append(request)
        case .alert(let alert): host.alerts.record(alert)
        case .finished(let notice): host.finished.record(notice)
        }
        host.peek = peek
        return host
    }
}

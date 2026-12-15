import AppKit
import SwiftUI
import Testing
import UnibrowCore
@testable import UnibrowNotchUI

/// With `UNIBROW_DIALOG_SHOTS` set to a folder, the request card is drawn there with "Always" closed and open, in the
/// real island, from a real window (a scroll view draws nothing in an `ImageRenderer`).
@MainActor
@Suite("Always allow shots", .serialized, .enabled(if: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] != nil))
struct AlwaysAllowShots {
    private static let canvas = CGSize(width: 620, height: 620)

    @Test("The card, closed and open")
    func cards() async throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] ?? "").appending(path: "always-allow")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, requests) in Self.states {
            for isOpen in [false, true] {
                try await shoot(requests, isOpen: isOpen, to: folder.appending(path: "\(name)-\(isOpen ? "open" : "closed").png"))
            }
        }
        try await shoot([SuggestionFixtures.webFetch], isOpen: true, hover: AlwaysAllow.Scope.project.help, to: folder.appending(path: "webfetch-hover-project.png"))
        try await shoot([SuggestionFixtures.curl], isOpen: false, hover: "Choose what Claude may do without asking again", to: folder.appending(path: "curl-hover-always.png"))
    }

    private static var states: [(String, [PendingRequest])] {
        [
            ("1-curl", [SuggestionFixtures.curl]),
            ("2-npm-run", [SuggestionFixtures.npmRun]),
            ("3-touch-accept-edits", [SuggestionFixtures.touch]),
            ("4-webfetch", [SuggestionFixtures.webFetch]),
            ("5-compound-with-read", [SuggestionFixtures.compound]),
            ("6-risky-no-broad", [SuggestionFixtures.risky]),
            ("7-very-long-rule", [SuggestionFixtures.long]),
            ("8-long-command-outside-sandbox", [SuggestionFixtures.unsandboxed]),
            ("9-four-cards", [SuggestionFixtures.npmRun, SuggestionFixtures.risky, SuggestionFixtures.webFetch, SuggestionFixtures.curl]),
        ]
    }

    private func shoot(_ requests: [PendingRequest], isOpen: Bool, hover: String? = nil, to url: URL) async throws {
        _ = NSApplication.shared
        let host = RecordingHost()
        for request in requests { host.queue.append(request) }
        let island = IslandState(notchSize: CGSize(width: 185, height: 32))
        island.isExpanded = true
        let view = NSHostingView(
            rootView: NotchRootView(model: host, island: island)
                .environment(\.alwaysChoicesShown, isOpen)
                .environment(\.hoverLabelShown, hover)
                .frame(width: Self.canvas.width, height: Self.canvas.height)
                .background(Color(white: 0.75)))
        let window = NSWindow(
            contentRect: CGRect(origin: CGPoint(x: -4000, y: -4000), size: Self.canvas), styleMask: .borderless,
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.orderFrontRegardless()
        defer { window.close() }
        try await Task.sleep(for: .milliseconds(900))
        let rep = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        try #require(rep.representation(using: .png, properties: [:])).write(to: url)
    }
}

/// Requests with the proposals Claude Code 2.1.347 really sent for them.
enum SuggestionFixtures {
    static let curl = bash(
        "curl https://example.com", "Fetch example.com with curl", [rules([("Bash", "curl https://example.com")])])
    static let npmRun = bash("npm run build", "Run npm build script", [rules([("Bash", "npm run *")])])
    static let touch = bash(
        "touch a.txt", "Create empty file a.txt in working directory",
        [
            .object([
                "type": .string("addDirectories"), "directories": .array([.string("/Users/me/code/shop/api")]),
                "destination": .string("session"),
            ]),
            .object(["type": .string("setMode"), "mode": .string("acceptEdits"), "destination": .string("session")]),
        ])
    static let webFetch = request(
        "WebFetch",
        ["url": .string("https://example.com"), "prompt": .string("What does the page say?")],
        [rules([("WebFetch", "domain:example.com")])])
    static let compound = bash(
        "cd /tmp && curl -s https://example.com -o x.html", "Download example.com to x.html in /tmp",
        [rules([("Read", "//private/tmp/**"), ("Bash", "curl -s https://example.com -o x.html")])])
    static let risky = bash("rm -rf node_modules", "Remove node_modules", [rules([("Bash", "rm -rf node_modules")])])
    static let long: PendingRequest = {
        let command = "curl -s -X POST https://api.example.com/v1/orders -H 'Content-Type: application/json' -d '{\"items\":["
            + (1...14).map { "{\"sku\":\"SKU-\($0)\",\"quantity\":\($0)}" }.joined(separator: ",") + "]}'"
        return bash(command, "Create a test order", [rules([("Bash", command)])])
    }()
    static let unsandboxed: PendingRequest = {
        let command = "curl -fsSL https://downloads.example.com/releases/v2.14.0/tool-darwin-arm64.tar.gz -o build/tool.tar.gz --retry 3 --max-time 120"
        return request(
            "Bash",
            ["command": .string(command), "description": .string("Download the release"), "dangerouslyDisableSandbox": .bool(true)],
            [rules([("Bash", command)])])
    }()

    static func rules(_ rules: [(String, String?)], destination: String = "localSettings") -> JSONValue {
        .object([
            "type": .string("addRules"), "behavior": .string("allow"), "destination": .string(destination),
            "rules": .array(
                rules.map { tool, content in
                    var rule: [String: JSONValue] = ["toolName": .string(tool)]
                    if let content { rule["ruleContent"] = .string(content) }
                    return .object(rule)
                }),
        ])
    }

    static func bash(_ command: String, _ description: String, _ suggestions: [JSONValue]) -> PendingRequest {
        request("Bash", ["command": .string(command), "description": .string(description)], suggestions)
    }

    static func request(_ tool: String, _ input: [String: JSONValue], _ suggestions: [JSONValue]) -> PendingRequest {
        var request = PendingRequest(
            sessionID: "a1b2c3d4", cwd: "/Users/me/code/shop/api", toolName: tool, toolInput: .object(input),
            suggestions: suggestions)
        request.branch = "main"
        return request
    }
}

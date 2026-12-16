import AppKit
import Testing
@testable import UnibrowApp

/// The symbols before the menu's lines.
@MainActor
@Suite("Menu symbols")
struct MenuSymbolTests {
    @Test("Every line of the app's own menu has a symbol that exists, whatever the state")
    func everyLine() {
        var states = [MenuStates.plain, MenuStates.plain, MenuStates.plain]
        states[0].claude = .connectedByApp
        states[1].claude = .notConnected
        states[1].isPaused = true
        states[2].pending = 2
        states[2].availableVersion = "9.0.0"
        for item in states.flatMap(StatusMenu.items(for:)) {
            let symbol: String?
            switch item {
            case .text(let title, let given):
                // A warning brings its own sign.
                if title.hasPrefix("⚠︎") { continue }
                symbol = given
            case .button(let action, _, _, _, _), .toggle(let action, _, _, _): symbol = action.symbol
            case .update: symbol = StatusMenu.Action.installUpdate.symbol
            // The submenus set theirs themselves.
            case .header, .settings, .activity, .entry, .projects, .separator: continue
            }
            let line = NSMenuItem(title: "Line", action: nil, keyEquivalent: "")
            StatusMenu.show(symbol, on: line)
            #expect(line.image != nil, "\(item)")
        }
    }
}

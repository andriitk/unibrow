import AppKit
import SwiftUI
import Testing
import UnibrowCore
@testable import UnibrowNotchUI

@MainActor
@Suite("Island mode")
struct IslandModeTests {
    @Test("The camera band: nothing while hidden, the ears only at rest, the status words in a peek and in the open list")
    func band() {
        #expect(IslandMode.allCases.map(\.band) == [.empty, .ears, .status, .status])
    }

    @Test("Every kind of arrival shows the words of the open list from the start, then the ears again")
    func arrival() {
        for (name, host) in PeekFixtures.all {
            #expect(host.islandMode(isExpanded: false) == .peek, "\(name)")
            #expect(host.islandMode(isExpanded: true) == .expanded, "\(name)")
            host.peek = nil
            #expect(host.islandMode(isExpanded: false) == .compact, "\(name)")
        }
    }

    @Test("An empty island is hidden, even with a peek left over or the pointer on it")
    func hidden() {
        let host = RecordingHost()
        host.peek = .request(Requests.bash)
        #expect(host.islandMode(isExpanded: false) == .hidden)
        #expect(host.islandMode(isExpanded: true) == .hidden)
    }

    @Test("The words count what has just arrived, by the open list's ranks")
    func words() {
        let words = Dictionary(uniqueKeysWithValues: PeekFixtures.all.map { ($0.name, $0.host.statusStrip.map(\.text)) })
        #expect(words == [
            "request": ["1 needs you"], "question": ["1 needs you"], "plan": ["1 needs you"], "mcp-form": ["1 needs you"],
            "needs-input": ["1 needs you"], "failure": ["1 failed"], "finished": ["1 finished"], "update": ["2 working"],
            "busy": ["12 need you", "1 failed"],
        ])
    }

    @Test("A label's width is known before it is drawn", arguments: NotchStatus.allCases, [1, 12, 100])
    func labelWidth(status: NotchStatus, count: Int) {
        let item = NotchStatusItem(status: status, count: count)
        let drawn = NSHostingView(rootView: StatusLabel(item: item, isActive: false)).fittingSize.width
        #expect(abs(StatusLabel.width(item) - drawn) <= 1)
    }

    @Test("A peek is as wide as before when the words fit, else just wide enough to keep them off the camera")
    func peekWidth() {
        func width(_ host: RecordingHost, notch: CGFloat) -> CGFloat {
            let island = IslandState(notchSize: CGSize(width: notch, height: 32))
            let view = NSHostingView(rootView: NotchRootView(model: host, island: island).frame(width: 620, height: 100))
            view.frame = CGRect(x: 0, y: 0, width: 620, height: 100)
            view.layoutSubtreeIfNeeded()
            return island.islandFrame.width
        }
        let finished = PeekFixtures.host(.finished(FinishedSession(sessionID: "d1", cwd: "/p/shop")))
        #expect(width(finished, notch: 170) == 380)
        let request = PeekFixtures.host(.request(Requests.bash))
        #expect(width(request, notch: 59) == 380)
        for notch in [185.0, 190, 220] {
            let side = (width(request, notch: notch) - notch) / 2
            let label = StatusLabel.width(NotchStatusItem(status: .needsYou, count: 1))
            // Shoulder 6, inset 14, the label, 5 of air.
            #expect(abs(side - (6 + 14 + label + 5)) < 0.01)
        }
    }
}

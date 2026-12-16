import AppKit
import QuartzCore
import SwiftUI
import Testing
import UnibrowCore
@testable import UnibrowNotchUI

@MainActor
@Suite("Notch marks")
struct NotchMarkTests {
    @Test("Five marks per state, each with a name of its own", arguments: NotchStatus.allCases)
    func five(_ status: NotchStatus) {
        let marks = NotchMark.all(status)
        #expect(marks.count == 5)
        #expect(Set(marks.map(\.name)).count == 5 && Set(marks.map(\.title)).count == 5)
    }

    @Test("Every drawing opens, shows something at rest and moves", arguments: NotchMark.drawings.map(\.mark))
    func opens(_ mark: NotchMark) throws {
        let drawing = try #require(NotchMark.drawings.first { $0.mark == mark })
        let frames = try #require(MarkFrames.of(mark))
        #expect(frames.frames.count == drawing.order.count)
        let pixels = try #require(frames.still.dataProvider?.data) as Data
        #expect(pixels.contains { $0 > 128 })
        // One that plays once rests on what it ends with.
        if !frames.repeats { #expect(frames.still === frames.frames.last) }
        let animation = frames.animation()
        let values = try #require(animation.values), times = try #require(animation.keyTimes)
        #expect(values.count > 1 && times.count == values.count + 1)
        #expect(times.map(\.doubleValue) == times.map(\.doubleValue).sorted() && times.first == 0 && times.last == 1)
        #expect(animation.repeatCount == (frames.repeats ? .infinity : 1))
    }

    @Test("A choice is kept by name; what is the default or unknown is not")
    func stored() throws {
        var marks = NotchMarks()
        #expect(marks.stored.isEmpty && marks[.working].name == "globe")
        marks.choose(try #require(NotchMark.all(.failed).first { $0.name == "skull" }))
        marks.choose(NotchMark.all(.working)[0])
        #expect(marks.stored == ["failed": "skull"])
        #expect(NotchMarks(stored: marks.stored) == marks)
        #expect(NotchMarks(stored: ["failed": "unicorn", "asleep": "skull"]) == NotchMarks())
    }

    @Test("A mark that plays once plays for a new arrival, not each time it shows; a working one whenever it shows")
    func playsOnce() {
        let window = NSWindow(contentRect: .init(x: -4000, y: -4000, width: 20, height: 20), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let view = MarkLayerView()
        window.contentView = view
        func moves(_ status: NotchStatus, active: Bool, arrival: Int) -> Bool {
            view.layer?.removeAllAnimations()
            view.show(NotchMark.all(status)[0], isActive: active, arrival: arrival)
            return view.layer?.animation(forKey: "mark") != nil
        }
        #expect(moves(.finished, active: true, arrival: 1))
        #expect(!moves(.finished, active: false, arrival: 1))
        #expect(!moves(.finished, active: true, arrival: 1))
        #expect(moves(.finished, active: true, arrival: 2))
        #expect(moves(.working, active: true, arrival: 2))
        #expect(!moves(.working, active: false, arrival: 2))
        #expect(moves(.working, active: true, arrival: 2))
    }
}

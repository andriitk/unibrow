import AppKit
import SwiftUI
import Testing
@testable import UnibrowApp
import UnibrowCore
import UnibrowNotchUI

/// The menu's activity grid, drawn. With `UNIBROW_DIALOG_SHOTS` set to a folder, the drawings are saved there.
@MainActor
@Suite("Activity grid drawn")
struct ActivityGridViewTests {
    private static let grids: [ActivityGrid.Mode: ActivityGrid] = {
        let calendar = Calendar.current
        let now = Date()
        var days: [ActivityDay: ActivityTotals] = [:]
        for back in 0..<150 where back % 7 != 5 && back % 11 != 3 {
            guard let date = calendar.date(byAdding: .day, value: -back, to: now),
                let day = ActivityDay(date, calendar: calendar)
            else { continue }
            let prompts = (back * 37 % 60 + 3) * (160 - back) / 160
            days[day] = ActivityTotals(
                prompts: prompts, toolCalls: prompts * 8, sessions: 1 + prompts / 9,
                tokens: .init(input: prompts * 62_400, output: prompts * (4_000 + back % 9 * 1_500)))
        }
        let snapshot = ActivitySnapshot(days: days, firstDay: days.keys.min())
        return Dictionary(uniqueKeysWithValues: ActivityGrid.Mode.allCases.map {
            ($0, ActivityGrid(snapshot: snapshot, now: now, calendar: calendar, weeks: StatusMenu.weeks, mode: $0))
        })
    }()

    private func view(_ mode: ActivityGrid.Mode, hovered: ActivityGridView.Spot? = nil) -> ActivityGridView {
        ActivityGridView(grids: Self.grids, mode: mode, hovered: hovered) { _ in }
    }

    @Test("The menu keeps its size whatever is picked or pointed at")
    func oneSize() {
        func size(_ view: some View) -> CGSize { NSHostingView(rootView: view).fittingSize }
        let daily = size(view(.daily))
        for mode in ActivityGrid.Mode.allCases {
            #expect(size(view(mode)) == daily, "\(mode)")
            #expect(size(view(mode, hovered: .init(column: 25, row: 0))) == daily, "\(mode), pointed at")
        }
    }

    @Test("Saves the drawings when asked to", .enabled(if: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] != nil))
    func saveDrawings() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] ?? "")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let views: [(String, ActivityGridView)] = [
            ("1-daily", view(.daily)), ("2-daily-hover", view(.daily, hovered: .init(column: 12, row: 2))),
            ("3-daily-top-right", view(.daily, hovered: .init(column: 24, row: 0))),
            ("4-weekly", view(.weekly)), ("5-weekly-hover", view(.weekly, hovered: .init(column: 18, row: 4))),
            ("7-nothing", view(.daily, hovered: .init(column: 0, row: 0))),
            ("6-cumulative-hover", view(.cumulative, hovered: .init(column: 13, row: 4))),
        ]
        for dark in [true, false] {
            let sheet = VStack(alignment: .leading, spacing: 14) { ForEach(views, id: \.0) { $0.1 } }
                .padding(12)
                .background(dark ? Color(white: 0.125) : Color(white: 0.96))
                .environment(\.colorScheme, dark ? .dark : .light)
            let renderer = ImageRenderer(content: sheet)
            renderer.scale = 2
            let tiff = try #require(renderer.nsImage?.tiffRepresentation)
            let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
            try png.write(to: folder.appending(path: "activity-\(dark ? "dark" : "light").png"))
        }
    }
}

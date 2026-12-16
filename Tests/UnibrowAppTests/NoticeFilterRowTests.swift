import AppKit
import SwiftUI
import Testing
@testable import UnibrowApp
import UnibrowCore
import UnibrowNotchUI

/// The menu's notices row, drawn. With `UNIBROW_DIALOG_SHOTS` set to a folder, the drawings are saved there as PNG
/// files at 2x, between the rows that surround it in the menu.
@MainActor
@Suite("Notices row drawn")
struct NoticeFilterRowTests {
    private func size(_ view: some View) -> CGSize { NSHostingView(rootView: view).fittingSize }

    private func row(
        _ filter: NoticeFilter, cutout: ScreenCutout = .notch, hint: Bool = false, hovered: NoticeKind? = nil
    ) -> NoticeFilterRow {
        NoticeFilterRow(filter: filter, cutout: cutout, showsLastKindHint: hint, hovered: hovered, onToggle: { _ in })
    }

    @Test("The row has one size whatever is on, and the menu is no wider for it")
    func oneSize() {
        let all = size(row(.all))
        for filter in NoticeFilterTests.every {
            #expect(size(row(filter)) == all, "\(filter.kinds)")
            #expect(size(row(filter, cutout: .island)) == all, "\(filter.kinds) on an island")
            #expect(size(row(filter, hint: true)) == all, "\(filter.kinds) with the hint")
        }
        let grid = ActivityGrid(
            snapshot: ActivitySnapshot(days: [:], firstDay: nil), now: .now, calendar: .current, weeks: StatusMenu.weeks)
        #expect(all.width <= size(ActivityGridView(grids: [.daily: grid], mode: .daily) { _ in }).width)
    }

    @Test("The look row makes the menu no wider")
    func lookRowFits() {
        for look in IslandLook.allCases {
            for cutout in [ScreenCutout.notch, .island, .none] {
                let width = size(IslandLookRow(selected: look, cutout: cutout, onPick: { _ in })).width
                #expect(width <= size(row(.all)).width, "\(look), \(cutout)")
            }
        }
    }

    /// A stand-in for the menu: the rows around the real one, on the colours measured in a real menu.
    private func menu(_ middle: NoticeFilterRow, dark: Bool) -> some View {
        func line(_ title: String, tick: Bool = false, dim: Bool = false) -> some View {
            HStack(spacing: 0) {
                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).opacity(tick ? 1 : 0)
                    .frame(width: 31)
                Text(title).font(.system(size: 13)).foregroundStyle(dim ? .tertiary : .primary)
            }
            .frame(height: 22)
        }
        return VStack(alignment: .leading, spacing: 0) {
            line("No pending approvals", dim: true)
            line("Pause (ask in Terminal)")
            line("Play Sound", tick: true)
            SoundPickerRow(selected: .system, onPick: { _ in })
            middle
            line("Exact Window Focus")
        }
        .padding(.vertical, 6)
        .background(dark ? Color(white: 0.125) : Color(white: 0.96))
        .environment(\.colorScheme, dark ? .dark : .light)
    }

    @Test("Saves the drawings when asked to", .enabled(if: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] != nil))
    func saveDrawings() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] ?? "")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let some = try #require(NoticeFilter.all.toggling(.update))
        let one = try #require(NoticeFilter.withoutFinishedSessions.toggling(.needsInput))
        let rows: [(String, NoticeFilterRow)] = [
            ("1-all-on", row(.all)),
            ("2-one-off", row(some)),
            ("3-old-switch-off", row(.withoutFinishedSessions)),
            ("4-one-left", row(one)),
            ("5-one-left-clicked", row(one, hint: true, hovered: .turnFailed)),
            ("6-hover-on", row(some, hovered: .finished)),
            ("7-hover-off", row(some, hovered: .update)),
            ("8-island", row(.all, cutout: .island)),
        ]
        for (name, row) in rows {
            for dark in [false, true] {
                let renderer = ImageRenderer(content: menu(row, dark: dark))
                renderer.scale = 2
                let tiff = try #require(renderer.nsImage?.tiffRepresentation)
                let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
                try png.write(to: folder.appending(path: "\(name)-\(dark ? "dark" : "light").png"))
            }
        }
    }
}

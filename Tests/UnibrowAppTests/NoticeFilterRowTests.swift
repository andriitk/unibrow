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

    @Test("The row has one size whatever is on, and fits the panel")
    func oneSize() {
        let all = size(row(.all))
        for filter in NoticeFilterTests.every {
            #expect(size(row(filter)) == all, "\(filter.kinds)")
            #expect(size(row(filter, cutout: .island)) == all, "\(filter.kinds) on an island")
            #expect(size(row(filter, hint: true)) == all, "\(filter.kinds) with the hint")
        }
        #expect(all.width <= SettingsPanel.width)
    }

    @Test("The look row fits the panel")
    func lookRowFits() {
        for look in IslandLook.allCases {
            for cutout in [ScreenCutout.notch, .island, .none] {
                let width = size(IslandLookRow(selected: look, cutout: cutout, onPick: { _ in })).width
                #expect(width <= SettingsPanel.width, "\(look), \(cutout)")
            }
        }
    }

    @Test("The sounds fit the panel", arguments: NotchSound.allCases)
    func soundsFit(_ sound: NotchSound) {
        #expect(size(SoundPickerRow(selected: sound) { _ in }).width <= SettingsPanel.width)
    }

    /// The panel on the colours measured in a real menu.
    private func panel(_ values: SettingsPanel.Values, dark: Bool) -> some View {
        SettingsPanel(values: values) { _ in }
            .background(dark ? Color(white: 0.125) : Color(white: 0.96))
            .environment(\.colorScheme, dark ? .dark : .light)
    }

    @Test("The panel keeps its size whatever is chosen")
    func panelSize() {
        var off = SettingsPanel.Values(look: .clear)
        let size = size(panel(off, dark: true))
        off.isPaused = true
        off.playsSound = false
        off.windowFocus = true
        off.marks.choose(NotchMark.all(.failed)[3])
        off.sound = .powerUp
        #expect(self.size(panel(off, dark: true)) == size)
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
                let renderer = ImageRenderer(
                    content: row.padding(14).background(dark ? Color(white: 0.125) : Color(white: 0.96))
                        .environment(\.colorScheme, dark ? .dark : .light))
                renderer.scale = 2
                let tiff = try #require(renderer.nsImage?.tiffRepresentation)
                let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
                try png.write(to: folder.appending(path: "\(name)-\(dark ? "dark" : "light").png"))
            }
        }
        var chosen = SettingsPanel.Values(sound: .powerUp, look: .smoke, windowFocus: true, launchAtLogin: true)
        chosen.marks.choose(NotchMark.all(.needsYou)[2])
        for dark in [false, true] {
            let renderer = ImageRenderer(content: panel(chosen, dark: dark))
            renderer.scale = 2
            let png = NSBitmapImageRep(cgImage: try #require(renderer.cgImage)).representation(using: .png, properties: [:])
            try #require(png).write(to: folder.appending(path: "9-settings-\(dark ? "dark" : "light").png"))
        }
    }
}

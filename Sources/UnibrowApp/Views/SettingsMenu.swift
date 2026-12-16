import AppKit
import SwiftUI
import UnibrowCore
import UnibrowNotchUI

/// The Settings submenu: one panel with everything there is to choose. A click changes it at once and the menu stays
/// open, so the next one can be set too.
@MainActor
final class SettingsMenu: NSObject, NSMenuDelegate {
    /// The line of the main menu; long-lived, so a rebuilt menu keeps its submenu.
    let item = NSMenuItem(title: "Settings", action: nil, keyEquivalent: "")
    private let model: AppModel
    private let menu = NSMenu(title: "Settings")
    private let panel = NSHostingView(rootView: SettingsPanel(values: .init()) { _ in })
    private var isOpen = false

    init(model: AppModel) {
        self.model = model
        super.init()
        let entry = NSMenuItem()
        entry.view = panel
        menu.items = [entry]
        menu.autoenablesItems = false
        menu.delegate = self
        item.submenu = menu
        item.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: nil)
        // As in ``StatusMenu/statusItem(title:symbol:isOn:)``: macOS 27 hides it unless asked.
        #if compiler(>=6.4)
            if #available(macOS 27, *) { item.preferredImageVisibility = .visible }
        #endif
    }

    func menuNeedsUpdate(_ menu: NSMenu) { render() }
    func menuWillOpen(_ menu: NSMenu) {
        isOpen = true
        watch()
    }
    func menuDidClose(_ menu: NSMenu) { isOpen = false }

    /// Follows the settings while the panel shows (the `unibrow` command changes some too).
    private func watch() {
        guard isOpen else { return }
        withObservationTracking {
            render()
        } onChange: { [weak self] in
            Task { @MainActor in self?.watch() }
        }
    }

    private func render() {
        panel.rootView = SettingsPanel(values: .init(model: model)) { [weak self] in self?.apply($0) }
        let size = panel.fittingSize
        if panel.frame.size != size { panel.frame = NSRect(origin: .zero, size: size) }
    }

    private func apply(_ change: SettingsPanel.Change) {
        switch change {
        case .paused: model.isPaused.toggle()
        case .playsSound: model.playsSound.toggle()
        case .sound(let sound): model.pick(sound)
        case .notices(let kind): model.toggleNotices(kind)
        case .look(let look): model.islandLook = look
        case .mark(let mark): model.marks.choose(mark)
        case .defaultMarks: model.marks = NotchMarks()
        case .launchAtLogin:
            LoginItem.setEnabled(!LoginItem.isEnabled)
            // The system's answer, which nothing observes.
            render()
        case .windowFocus:
            // The permission lives in System Settings, so both directions open it: the menu must not cover it.
            (item.menu ?? menu).cancelTracking()
            model.toggleWindowFocus()
        }
    }
}

/// Everything there is to choose, in groups.
struct SettingsPanel: View {
    /// What the panel shows, read once.
    struct Values: Equatable {
        var isPaused = false
        var playsSound = true
        var sound = NotchSound.system
        var notices = NoticeFilter.all
        /// What the screen Unibrow lives on has at its top: the panel calls the place by its name.
        var cutout = ScreenCutout.notch
        /// `nil` where the system has no glass: then there is nothing to choose.
        var look: IslandLook?
        var marks = NotchMarks()
        var windowFocus = false
        var launchAtLogin = false
    }

    enum Change {
        case paused, playsSound, sound(NotchSound), notices(NoticeKind), look(IslandLook), mark(NotchMark), defaultMarks
        case windowFocus, launchAtLogin
    }

    let values: Values
    let onChange: (Change) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            group {
                toggle("Pause", note: "Claude Code asks in the terminal", isOn: values.isPaused, .paused)
            }
            group {
                toggle("Play Sound", note: "When Claude Code needs you", isOn: values.playsSound, .playsSound)
                SoundPickerRow(selected: values.sound) { onChange(.sound($0)) }
                    .disabled(!values.playsSound)
                    .opacity(values.playsSound ? 1 : 0.4)
            }
            group {
                NoticeFilterRow(filter: values.notices, cutout: values.cutout) { onChange(.notices($0)) }
                if let look = values.look {
                    Divider()
                    IslandLookRow(selected: look, cutout: values.cutout) { onChange(.look($0)) }
                }
            }
            group {
                HStack(alignment: .firstTextBaseline) {
                    Text("Marks").font(Self.titleFont)
                    Spacer(minLength: 12)
                    Button("Use Defaults") { onChange(.defaultMarks) }
                        .buttonStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundStyle(Color.accentColor)
                        // Keeps its place: nothing moves under the pointer.
                        .opacity(values.marks == NotchMarks() ? 0 : 1)
                        .disabled(values.marks == NotchMarks())
                        .accessibilityHidden(values.marks == NotchMarks())
                        .accessibilityLabel("Use Default Marks")
                }
                MarkRows(marks: values.marks) { onChange(.mark($0)) }
            }
            group {
                toggle(
                    "Exact Window Focus", note: "Raises the session's own window",
                    isOn: values.windowFocus, .windowFocus)
                Divider()
                toggle("Launch at Login", note: nil, isOn: values.launchAtLogin, .launchAtLogin)
            }
        }
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
    }

    static let titleFont = Font.system(size: NSFont.menuFont(ofSize: 0).pointSize)
    /// The widest row, the sounds, just fits.
    static let width: CGFloat = 322

    private func group(@ViewBuilder _ rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8, content: rows)
            .frame(width: Self.width, alignment: .leading)
            .padding(10)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func toggle(_ title: String, note: String?, isOn: Bool, _ change: Change) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: { _ in onChange(change) })) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Self.titleFont)
                if let note { Text(note).font(.system(size: 11)).foregroundStyle(.secondary) }
            }
            .lineLimit(1)
        }
        .toggleStyle(MenuSwitch())
    }
}

/// A switch drawn by hand: a menu's window is never the key one, and there the system draws its switches grey. The
/// whole line is clickable.
private struct MenuSwitch: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 12) {
                configuration.label
                Spacer(minLength: 0)
                Capsule()
                    .fill(configuration.isOn ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.2)))
                    .frame(width: 30, height: 18)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 1, y: 0.5).padding(2)
                    }
                    .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

extension SettingsPanel.Values {
    @MainActor
    init(model: AppModel) {
        self.init(
            isPaused: model.isPaused, playsSound: model.playsSound, sound: model.sound, notices: model.notices,
            cutout: NotchGeometry.preferredCutout(), look: IslandLook.hasGlass ? model.islandLook : nil,
            marks: model.marks, windowFocus: model.windowFocusEnabled, launchAtLogin: LoginItem.isEnabled)
    }
}

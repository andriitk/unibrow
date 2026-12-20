import Foundation
import Testing
@testable import UnibrowCore

/// `brew upgrade` runs the cask's uninstall step, `unibrow disconnect`, and nothing put the hooks back: the upgraded
/// app stayed disconnected from Claude Code. The note the step leaves is taken at the app's next start.
@Suite struct HomebrewReconnectTests {
    private struct World {
        let home: URL
        var settingsFile: URL { home.appending(path: ".claude/settings.json") }
        var supportDirectory: URL { home.appending(path: "Library/Application Support/Unibrow") }

        init() throws {
            home = FileManager.default.temporaryDirectory.appending(path: "brew-reconnect-\(UUID().uuidString)")
            try FileManager.default.createDirectory(
                at: home.appending(path: ".claude"), withIntermediateDirectories: true)
            try Data(#"{"model":"opus"}"#.utf8).write(to: settingsFile)
        }

        var hasNote: Bool {
            FileManager.default.fileExists(
                atPath: HomebrewReconnect.noteFile(supportDirectory: supportDirectory).path(percentEncoded: false))
        }

        func remove() { try? FileManager.default.removeItem(at: home) }
    }

    @Test func onlyBrewsOwnMarkerSaysHomebrewRunsTheCommand() {
        #expect(HomebrewReconnect.isRunByHomebrew(environment: ["HOMEBREW_COMMAND_DEPTH": "1"]))
        // What `brew shellenv` puts in every terminal is not enough.
        #expect(!HomebrewReconnect.isRunByHomebrew(environment: ["HOMEBREW_PREFIX": "/opt/homebrew"]))
        #expect(!HomebrewReconnect.isRunByHomebrew(environment: [:]))
    }

    @Test func theNextStartConnectsAgainOnceAndKeepsTheOtherSettings() throws {
        let world = try World()
        defer { world.remove() }
        #expect(ClaudeHooks.connect(file: world.settingsFile) == nil)
        #expect(ClaudeHooks.disconnect(file: world.settingsFile) == nil)
        // The app's folder does not have to exist yet.
        #expect(
            HomebrewReconnect.leaveNote(settingsFile: world.settingsFile, supportDirectory: world.supportDirectory)
                == nil)
        #expect(world.hasNote)

        let outcome = HomebrewReconnect.reconnect(
            settingsFile: world.settingsFile, supportDirectory: world.supportDirectory)
        #expect(outcome == .reconnected)
        #expect(ClaudeHooks.isConnected(file: world.settingsFile))
        #expect(String(decoding: try Data(contentsOf: world.settingsFile), as: UTF8.self).contains("\"model\""))
        #expect(!world.hasNote)
        // Taken: the start after it changes nothing.
        #expect(
            HomebrewReconnect.reconnect(settingsFile: world.settingsFile, supportDirectory: world.supportDirectory)
                == .nothing)
    }

    @Test func withoutANoteNothingIsWritten() throws {
        let world = try World()
        defer { world.remove() }
        let before = try Data(contentsOf: world.settingsFile)
        #expect(
            HomebrewReconnect.reconnect(settingsFile: world.settingsFile, supportDirectory: world.supportDirectory)
                == .nothing)
        #expect(try Data(contentsOf: world.settingsFile) == before)
    }

    /// The note names the file the hooks came out of; an app that acts on another file leaves both alone.
    @Test func aNoteAboutAnotherSettingsFileConnectsNothing() throws {
        let world = try World()
        defer { world.remove() }
        let other = world.home.appending(path: ".claude-work/settings.json")
        #expect(HomebrewReconnect.leaveNote(settingsFile: other, supportDirectory: world.supportDirectory) == nil)
        let before = try Data(contentsOf: world.settingsFile)
        #expect(
            HomebrewReconnect.reconnect(settingsFile: world.settingsFile, supportDirectory: world.supportDirectory)
                == .nothing)
        #expect(try Data(contentsOf: world.settingsFile) == before)
        #expect(!world.hasNote)
    }

    @Test func aFailedReconnectSaysWhyAndIsNotTriedForever() throws {
        let world = try World()
        defer { world.remove() }
        #expect(
            HomebrewReconnect.leaveNote(settingsFile: world.settingsFile, supportDirectory: world.supportDirectory)
                == nil)
        try Data("not json".utf8).write(to: world.settingsFile)
        #expect(
            HomebrewReconnect.reconnect(settingsFile: world.settingsFile, supportDirectory: world.supportDirectory)
                == .failed(.unreadableSettings))
        #expect(!world.hasNote)
    }

    @Test func removingTheNoteIsIdempotent() throws {
        let world = try World()
        defer { world.remove() }
        HomebrewReconnect.removeNote(supportDirectory: world.supportDirectory)
        #expect(
            HomebrewReconnect.leaveNote(settingsFile: world.settingsFile, supportDirectory: world.supportDirectory)
                == nil)
        HomebrewReconnect.removeNote(supportDirectory: world.supportDirectory)
        HomebrewReconnect.removeNote(supportDirectory: world.supportDirectory)
        #expect(!world.hasNote)
    }
}

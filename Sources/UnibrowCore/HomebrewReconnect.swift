public import Foundation

/// Homebrew runs a cask's uninstall step on every upgrade and reinstall too, and the step cannot tell which of them it
/// runs for. Unibrow's step is `unibrow disconnect` (it must take the hooks out when the app goes), so `brew upgrade`
/// used to leave the new version disconnected from Claude Code, with nothing to say so.
///
/// Run by Homebrew, `disconnect` leaves a note, and the app's next start takes it and connects again. After an
/// upgrade Homebrew opens the app again; after a reinstall the next start does it; an app that was removed does not
/// start, so its hooks stay out. A `disconnect` of the user's own, from a terminal or the menu, removes the note.
///
/// The decision is made by the version that runs the step, so it also works under a cask from before this note (an
/// app that updated itself keeps the cask Homebrew installed it with).
public enum HomebrewReconnect {
    /// `brew` sets it for each command it runs, and the processes the command starts (a cask's scripts) inherit it.
    /// `brew shellenv` does not set it, so a terminal does not have it.
    public static let environmentKey = "HOMEBREW_COMMAND_DEPTH"

    /// Whether Homebrew runs this process (``environmentKey`` is set).
    public static func isRunByHomebrew(environment: [String: String]) -> Bool {
        environment[environmentKey] != nil
    }

    /// The note, in the app's folder: the path of the settings file the hooks were taken out of.
    public static func noteFile(supportDirectory: URL) -> URL {
        supportDirectory.appending(path: "reconnect-after-homebrew")
    }

    /// Leaves the note, creating the app's folder (owner-only) when it is not there. Returns why it could not, `nil`
    /// when done.
    public static func leaveNote(settingsFile: URL, supportDirectory: URL) -> String? {
        do {
            try FileManager.default.createDirectory(
                at: supportDirectory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try Data(settingsFile.path(percentEncoded: false).utf8)
                .write(to: noteFile(supportDirectory: supportDirectory), options: .atomic)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// Removes the note, if there is one.
    public static func removeNote(supportDirectory: URL) {
        try? FileManager.default.removeItem(at: noteFile(supportDirectory: supportDirectory))
    }

    /// What ``reconnect(settingsFile:supportDirectory:)`` did.
    public enum Outcome: Equatable, Sendable {
        /// No note, or one about another settings file than the app's.
        case nothing
        case reconnected
        case failed(ClaudeHooks.Problem)
    }

    /// At the app's start: takes the note and, when it names `settingsFile` (the file the app connects), connects that
    /// file again. The note is gone afterwards whatever happened, so a failure is told once, not at every start.
    public static func reconnect(settingsFile: URL, supportDirectory: URL) -> Outcome {
        let note = noteFile(supportDirectory: supportDirectory)
        guard let data = try? Data(contentsOf: note) else { return .nothing }
        removeNote(supportDirectory: supportDirectory)
        guard String(decoding: data, as: UTF8.self) == settingsFile.path(percentEncoded: false) else { return .nothing }
        if let problem = ClaudeHooks.connect(file: settingsFile) { return .failed(problem) }
        return .reconnected
    }
}

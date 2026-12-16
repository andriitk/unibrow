public import Foundation

/// The file Claude Code writes a background task's output to:
/// `/tmp/claude-<uid>/<project>/<session>/tasks/<id>.output`. It is made the
/// moment the task starts, so its date says since when a task runs that this
/// app never saw start (it was started later). Only the date is read, never
/// the output. Claude Code does not document the place: without the file the
/// task's row has no time, as before.
public enum BackgroundTaskOutput {
    /// Where Claude Code keeps these files for this user.
    public static let folder = URL(filePath: "/private/tmp/claude-\(getuid())", directoryHint: .isDirectory)

    /// When the task started; `nil` without such a file, or for an ID that could leave the folder.
    /// `transcriptPath` is the session's main transcript: its folder and name are the project's and the session's.
    public static func startedAt(transcriptPath: String, taskID: String, in folder: URL = folder) -> Date? {
        let transcript = URL(filePath: transcriptPath)
        guard SubagentMeta.isPlainID(taskID), transcript.pathExtension == "jsonl" else { return nil }
        let file = folder
            .appending(path: transcript.deletingLastPathComponent().lastPathComponent)
            .appending(path: transcript.deletingPathExtension().lastPathComponent)
            .appending(path: "tasks/\(taskID).output")
        // Of the file itself, not of what a link points to: an agent's "output" is a link to its transcript.
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: file.path),
              attributes[.type] as? FileAttributeType == .typeRegular
        else { return nil }
        return attributes[.creationDate] as? Date
    }
}

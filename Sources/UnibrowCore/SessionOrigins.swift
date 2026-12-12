public import Foundation

/// The folder each session started in, which names its project on every
/// card: a session started in `~/Jarvis` stays "Jarvis" after it moves into
/// `~/Jarvis/memory`. Hook payloads carry only the current `cwd`.
///
/// The first event the app sees from a session decides it. When that event's
/// `transcript_path` sits in Claude Code's project folder for one of the
/// `cwd`'s ancestors (the folder name is the start folder with every
/// character but letters and digits made `-`), that ancestor is the start
/// folder even if the app saw the session only later; otherwise the first
/// `cwd` seen is.
///
/// Bounded: a session is dropped on `SessionEnd`, and at most `maxSessions`
/// are kept (the least recently started go first).
public struct SessionOrigins: Sendable, Equatable {
    private var folders: [String: String] = [:]
    private var order: [String] = []

    public static let maxSessions = 200

    public init() {}

    /// The folder `sessionID` started in, once any event from it was seen.
    public func folder(sessionID: String) -> String? { folders[sessionID] }

    public mutating func handle(_ event: HookEvent, payload: HookPayload) {
        guard let sessionID = payload.sessionID else { return }
        if event == .sessionEnd {
            folders[sessionID] = nil
            order.removeAll { $0 == sessionID }
            return
        }
        guard folders[sessionID] == nil, let cwd = payload.cwd, !cwd.isEmpty else { return }
        folders[sessionID] = Self.startFolder(cwd: cwd, transcriptPath: payload.transcriptPath) ?? cwd
        order.append(sessionID)
        if order.count > Self.maxSessions {
            for dropped in order.prefix(order.count - Self.maxSessions) { folders[dropped] = nil }
            order.removeFirst(order.count - Self.maxSessions)
        }
    }

    /// The ancestor of `cwd` (itself included) whose Claude Code project
    /// folder holds the transcript; `nil` when none does.
    static func startFolder(cwd: String, transcriptPath: String?) -> String? {
        guard let transcriptPath else { return nil }
        let projectFolder = URL(filePath: transcriptPath).deletingLastPathComponent().lastPathComponent
        var candidate = URL(filePath: cwd).standardizedFileURL.path(percentEncoded: false)
        while true {
            if candidate.count > 1, candidate.hasSuffix("/") { candidate.removeLast() }
            if encode(candidate) == projectFolder { return candidate }
            let parent = (candidate as NSString).deletingLastPathComponent
            if parent == candidate || parent.isEmpty { return nil }
            candidate = parent
        }
    }

    /// Claude Code's project folder name for `path`: `/Users/me/my.app` → `-Users-me-my-app`.
    static func encode(_ path: String) -> String {
        String(path.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" })
    }
}

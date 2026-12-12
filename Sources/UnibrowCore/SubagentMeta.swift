public import Foundation

/// Claude Code's own record of a subagent, written when it starts:
/// `<transcript without .jsonl>/subagents/agent-<agent_id>.meta.json`, with
/// `agentType` and `description` (the task). Read for an agent the app never
/// saw start (it was started later), so its card and rows still name its
/// task. One small file per agent, read at most `maxBytes`.
public enum SubagentMeta {
    public static let maxBytes = 16 * 1024

    /// The record's file for `agentID` in the session whose transcript is
    /// at `transcriptPath` (the main transcript, or a subagent's own one in
    /// its `subagents` folder). `nil` for an ID that could leave the folder.
    public static func url(transcriptPath: String, agentID: String) -> URL? {
        guard !agentID.isEmpty, agentID.count <= 128,
              agentID.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") })
        else { return nil }
        var session = URL(filePath: transcriptPath)
        if session.deletingLastPathComponent().lastPathComponent == "subagents" {
            session = session.deletingLastPathComponent().deletingLastPathComponent()
        } else {
            guard session.pathExtension == "jsonl" else { return nil }
            session = session.deletingPathExtension()
        }
        return session.appending(path: "subagents/agent-\(agentID).meta.json")
    }

    /// The agent's type and task; `nil` when there is no such record or it cannot be read.
    public static func read(transcriptPath: String, agentID: String) -> (type: String?, description: String?)? {
        guard let url = url(transcriptPath: transcriptPath, agentID: agentID),
              let handle = try? FileHandle(forReadingFrom: url)
        else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: maxBytes), data.count < maxBytes,
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        let type = object["agentType"] as? String
        let description = object["description"] as? String
        return type == nil && description == nil ? nil : (type, description)
    }
}

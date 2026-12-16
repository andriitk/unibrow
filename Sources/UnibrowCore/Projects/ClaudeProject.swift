public import Foundation

/// A folder Claude Code sessions ran in, as the menu's Projects list shows it.
public struct ClaudeProject: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// A git repository or a folder inside one, kept on GitHub as far as can be told.
        case repository
        /// Anything else, a repository known not to be on GitHub included.
        case folder
    }

    /// The absolute path, exactly as Claude Code recorded it.
    public var path: String
    public var kind: Kind
    /// When its newest session last wrote something.
    public var lastUsed: Date

    public init(path: String, kind: Kind, lastUsed: Date = .distantPast) {
        self.path = path
        self.kind = kind
        self.lastUsed = lastUsed
    }

    /// Longest title; a longer one loses its middle.
    static let maxTitle = 48

    /// One title per path: the folder's name, and for folders of the same name as much of the parent as tells them
    /// apart (`shop — clients`, `shop — archive/clients`). Names are untrusted text: one line, nothing invisible.
    public static func titles(for paths: [String], home: String) -> [String] {
        let places = paths.map { path -> (name: String, parents: [String]) in
            var parts = ToolSummary.abbreviatingHome(path, home: home).split(separator: "/").map(String.init)
            let name = parts.popLast() ?? path
            return (name, parts)
        }
        let groups = Dictionary(grouping: places.indices) { places[$0].name }
        return places.indices.map { index in
            let (name, parents) = places[index]
            let others = (groups[name] ?? []).filter { $0 != index }.map { places[$0].parents }
            guard !others.isEmpty, !parents.isEmpty else { return shown(name) }
            let depth = (1...parents.count).first { depth in
                !others.contains { $0.suffix(depth) == parents.suffix(depth) }
            }
            return shown(name) + " — " + shown(parents.suffix(depth ?? parents.count).joined(separator: "/"))
        }
    }

    /// The path for a tooltip or a dialog, with `~` for the home folder and nothing invisible in it.
    public static func displayPath(_ path: String, home: String) -> String {
        oneLine(ToolSummary.abbreviatingHome(path, home: home))
    }

    /// The whole path, nothing shortened and nothing invisible in it.
    public static func fullPath(_ path: String) -> String { oneLine(path) }

    /// The folder's name, safe to show.
    public static func displayName(_ path: String) -> String { shown((path as NSString).lastPathComponent) }

    private static func shown(_ text: String) -> String {
        let line = oneLine(text)
        guard line.count > maxTitle else { return line }
        let half = (maxTitle - 1) / 2
        return line.prefix(half) + "…" + line.suffix(half)
    }

    private static func oneLine(_ text: String) -> String {
        ToolSummary.escaped(text).text.replacing("\n", with: "\\n").replacing("\t", with: "\\t")
    }
}

/// One of Claude Code's configuration folders: `~/.claude`, or the folder `CLAUDE_CONFIG_DIR` names.
public struct ClaudeConfigFolder: Sendable, Hashable {
    public let path: String

    /// The folder Claude Code's settings file is in.
    public init(settingsFile: URL) {
        path = Self.trimmed(settingsFile.deletingLastPathComponent().path(percentEncoded: false))
    }

    /// The folder a session's transcript belongs to: `<folder>/projects/<project>/<session>.jsonl`. `nil` for a path
    /// of any other shape.
    public init?(transcriptPath: String) {
        let parts = transcriptPath.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count >= 5, parts[0].isEmpty, parts[parts.count - 3] == "projects",
              transcriptPath.hasSuffix(".jsonl"), !transcriptPath.contains("\0"),
              !parts.dropFirst().contains(where: { $0.isEmpty || $0 == "." || $0 == ".." })
        else { return nil }
        path = parts.dropLast(3).joined(separator: "/")
    }

    var transcripts: String { path + "/projects" }

    /// Its transcripts, a folder per project.
    public var projects: URL { URL(filePath: transcripts, directoryHint: .isDirectory) }

    /// The folders of the accounts in `home`: `~/.claude`, and what people name beside it for another account
    /// (`~/.claude-work`). Only those with transcripts.
    public static func accounts(home: URL) -> [ClaudeConfigFolder] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: home.path(percentEncoded: false))) ?? []
        return names.filter { $0.hasPrefix(".claude") }.sorted()
            .map { ClaudeConfigFolder(settingsFile: home.appending(path: $0).appending(path: "settings.json")) }
            .filter { folder in
                var isFolder: ObjCBool = false
                return FileManager.default.fileExists(atPath: folder.transcripts, isDirectory: &isFolder) && isFolder.boolValue
            }
    }

    private static func trimmed(_ path: String) -> String {
        path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}

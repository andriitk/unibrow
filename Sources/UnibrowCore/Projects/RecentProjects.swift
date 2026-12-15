import Darwin
public import Foundation

/// The projects of the user's Claude Code sessions, the one used last first.
///
/// A project is a folder a session ran in, so the sessions are the only source: for every
/// `<config>/projects/<folder>/` the newest transcript says which folder that was (`cwd`), whether it was in a git
/// branch (`gitBranch`), and, by its date, when it was last used. No folder of the user's is searched for projects.
/// The iPhone's list is made the same way.
///
/// Runs off the main thread and only when asked.
public struct RecentProjects: Sendable {
    /// How much of a transcript is searched for its folder. It is in the first lines, but a hook's output or a long
    /// first prompt may come before it.
    static let transcriptHead = 1024 * 1024
    /// How many transcripts of one folder are tried; one of a session that never got going names no folder.
    static let triedTranscripts = 5

    private let places: ProjectPlaces

    public init(places: ProjectPlaces) { self.places = places }

    /// The projects of every config folder in `configs`.
    public func load(configs: [ClaudeConfigFolder]) -> [ClaudeProject] {
        var roots: [String] = []
        for config in configs {
            // Two accounts may share one history through a link: it is read once.
            if let real = Self.realPath(config.transcripts), !roots.contains(real) { roots.append(real) }
        }
        var found: [String: ClaudeProject] = [:]
        for root in roots {
            for folder in (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? [] {
                guard let project = project(transcripts: root + "/" + folder) else { continue }
                if let known = found[project.path], known.lastUsed >= project.lastUsed { continue }
                found[project.path] = project
            }
        }
        return found.values.sorted { ($1.lastUsed, $0.path) < ($0.lastUsed, $1.path) }
    }

    private func project(transcripts folder: String) -> ClaudeProject? {
        let transcripts = Self.transcripts(in: folder)
        guard let newest = transcripts.first,
              let session = transcripts.prefix(Self.triedTranscripts).lazy.compactMap({ Self.session($0.url) }).first,
              places.isCandidate(session.folder)
        else { return nil }
        let kind: ClaudeProject.Kind
        switch places.look(at: session.folder) {
        case .found(let seen): kind = seen
        case .gone: return nil
        // Where the app may not look, the session's word is enough. A click finds out whether the folder is there.
        case .notLooked, .notLookedOnServer: kind = session.hasBranch ? .repository : .folder
        }
        return ClaudeProject(path: session.folder, kind: kind, lastUsed: newest.date)
    }

    // MARK: Transcripts

    struct Session: Equatable {
        var folder: String
        var hasBranch: Bool
    }

    /// The two fields of a transcript's line that are read; the rest is skipped.
    private struct Line: Decodable {
        var cwd: String?
        var gitBranch: String?
    }

    /// The folder the session started in: the first line that names one. Outside a repository Claude Code writes the
    /// branch as `HEAD` or leaves it out; a repository with a detached HEAD looks the same and counts as a folder.
    static func session(_ transcript: URL) -> Session? {
        guard let handle = try? FileHandle(forReadingFrom: transcript) else { return nil }
        defer { try? handle.close() }
        var rest = Data(), read = 0
        while read < transcriptHead, let chunk = try? handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
            read += chunk.count
            rest.append(chunk)
            while let end = rest.firstIndex(of: UInt8(ascii: "\n")) {
                let line = try? JSONDecoder().decode(Line.self, from: rest[..<end])
                rest.removeSubrange(...end)
                guard let line, let folder = line.cwd, folder.hasPrefix("/") else { continue }
                return Session(
                    folder: folder.count > 1 && folder.hasSuffix("/") ? String(folder.dropLast()) : folder,
                    hasBranch: !["", "HEAD"].contains(line.gitBranch ?? ""))
            }
        }
        return nil
    }

    /// The transcripts right in `folder`, the newest first. Subagents' own are deeper and do not count.
    private static func transcripts(in folder: String) -> [(url: URL, date: Date)] {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .isRegularFileKey]
        let files = try? FileManager.default.contentsOfDirectory(
            at: URL(filePath: folder, directoryHint: .isDirectory), includingPropertiesForKeys: Array(keys))
        return (files ?? []).compactMap { url -> (url: URL, date: Date)? in
            guard url.pathExtension == "jsonl", let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true, let date = values.contentModificationDate
            else { return nil }
            return (url, date)
        }
        .sorted { $0.date > $1.date }
    }

    private static func realPath(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}

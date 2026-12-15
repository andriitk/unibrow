import Darwin
public import Foundation

/// The folders Claude Code was used in, newest first, from what Claude Code itself keeps:
///
/// - the paths are the keys of `projects` in its `.claude.json`; nothing else of that file is kept;
/// - the newest transcript in `<config>/projects/<encoded path>/` says when the folder was last used. The encoding
///   loses characters, so it is only ever applied to a known path, never undone;
/// - that transcript's `gitBranch` tells a repository from a folder where ``ProjectPlaces`` may not look.
///
/// Runs off the main thread and only when asked. The list file can be large and is rewritten often: it is parsed
/// again only when its date or size changed, and while it cannot be read whole the last good list stays.
public actor RecentProjects {
    /// More than anyone scrolls through; keeps a list file gone wild from filling the menu.
    public static let limit = 500
    /// A larger list file is not read.
    static let maxListBytes = 32 * 1024 * 1024
    /// How much of a transcript is searched for its branch; Claude Code writes it in the first lines.
    static let transcriptHead = 64 * 1024

    private struct ListFile {
        var size: Int
        var changed: Date
        /// Path → when its last session started, if recorded.
        var projects: [String: Date?]
    }

    private let home: String
    private var places: ProjectPlaces
    private var read: [String: ListFile] = [:]

    public init(home: String, places: ProjectPlaces) {
        self.home = home
        self.places = places
    }

    /// Guarded folders the app may look at from now on.
    public func open(_ guarded: Set<String>) { places = places.opening(guarded) }

    /// The projects of every config folder in `configs`.
    public func load(configs: [ClaudeConfigFolder]) -> [ClaudeProject] {
        var started: [String: Date?] = [:]
        var transcriptFolders: [String] = []
        for config in configs {
            for file in config.listFiles(home: home) {
                for (path, date) in projects(in: file) {
                    started[path] = [started[path] ?? nil, date].compactMap { $0 }.max()
                }
            }
            // Two accounts may share one history through a link: it is listed once.
            if let real = Self.realPath(config.transcripts), !transcriptFolders.contains(real) {
                transcriptFolders.append(real)
            }
        }

        struct Candidate {
            var path: String
            var lastUsed: Date?
            var transcript: URL?
        }
        let candidates = started.filter { places.isCandidate($0.key) }.map { path, start in
            let newest = transcriptFolders.compactMap { Self.newestTranscript(in: $0 + "/" + Self.encode(path)) }
                .max { $0.date < $1.date }
            return Candidate(path: path, lastUsed: [start, newest?.date].compactMap { $0 }.max(), transcript: newest?.url)
        }
        .sorted { ($1.lastUsed ?? .distantPast, $0.path) < ($0.lastUsed ?? .distantPast, $1.path) }

        var result: [ClaudeProject] = []
        for candidate in candidates where result.count < Self.limit {
            switch places.look(at: candidate.path) {
            case .found(let kind):
                result.append(.init(path: candidate.path, kind: kind, lastUsed: candidate.lastUsed))
            case .gone:
                continue
            case .notLooked, .notLookedOnServer:
                // Whether it still exists is not known. It is listed all the same: Claude Code deletes transcripts
                // after a month, so without one it may well be a project to come back to. A click finds out.
                let isRepository = candidate.transcript.map(Self.recordsBranch) ?? false
                result.append(
                    .init(
                        path: candidate.path, kind: isRepository ? .repository : .folder, lastUsed: candidate.lastUsed))
            }
        }
        return result
    }

    // MARK: The list file

    private struct List: Decodable {
        struct Entry: Decodable {
            var lastStart: Date?

            enum CodingKeys: String, CodingKey { case lastStartTime }

            /// Never fails: an entry of an unknown shape still names its folder.
            init(from decoder: any Decoder) throws {
                let values = try? decoder.container(keyedBy: CodingKeys.self)
                let milliseconds = try? values?.decodeIfPresent(Double.self, forKey: .lastStartTime)
                lastStart = milliseconds.map { Date(timeIntervalSince1970: $0 / 1000) }
            }
        }
        var projects: [String: Entry]?
    }

    private func projects(in file: String) -> [String: Date?] {
        var status = stat()
        guard stat(file, &status) == 0, status.st_mode & S_IFMT == S_IFREG else {
            read[file] = nil
            return [:]
        }
        let size = Int(status.st_size)
        let changed = Date(
            timeIntervalSince1970: Double(status.st_mtimespec.tv_sec) + Double(status.st_mtimespec.tv_nsec) / 1e9)
        if let known = read[file], known.size == size, known.changed == changed { return known.projects }
        guard size <= Self.maxListBytes, let data = try? Data(contentsOf: URL(filePath: file)),
              let list = try? JSONDecoder().decode(List.self, from: data)
        else { return read[file]?.projects ?? [:] }
        let projects = (list.projects ?? [:]).mapValues(\.lastStart)
        read[file] = ListFile(size: size, changed: changed, projects: projects)
        return projects
    }

    // MARK: Transcripts

    /// Claude Code's folder name for `path`: every UTF-16 unit but ASCII letters and digits becomes `-`. A path over
    /// 200 units gets a shortened name with a hash, which is not followed here.
    static func encode(_ path: String) -> String {
        String(
            decoding: path.utf16.map { unit -> UInt16 in
                switch unit {
                case 0x30...0x39, 0x41...0x5A, 0x61...0x7A: unit
                default: 0x2D
                }
            }, as: UTF16.self)
    }

    private static func newestTranscript(in folder: String) -> (url: URL, date: Date)? {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .isRegularFileKey]
        let files = try? FileManager.default.contentsOfDirectory(
            at: URL(filePath: folder, directoryHint: .isDirectory), includingPropertiesForKeys: Array(keys))
        return (files ?? []).compactMap { url -> (url: URL, date: Date)? in
            guard url.pathExtension == "jsonl", let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true, let date = values.contentModificationDate
            else { return nil }
            return (url, date)
        }
        .max { $0.date < $1.date }
    }

    /// Whether the session recorded a git branch. Outside a repository Claude Code writes `HEAD` (or nothing); a
    /// repository with a detached HEAD looks the same and counts as a folder. A quote inside a message is escaped, so
    /// text that mentions the field is not taken for it.
    static func recordsBranch(_ transcript: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: transcript) else { return false }
        defer { try? handle.close() }
        guard let head = try? handle.read(upToCount: transcriptHead),
              let field = head.range(of: Data(#""gitBranch":""#.utf8))
        else { return false }
        let branch = head[field.upperBound...].prefix { $0 != UInt8(ascii: "\"") }
        return !branch.isEmpty && !branch.elementsEqual("HEAD".utf8)
    }

    private static func realPath(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}

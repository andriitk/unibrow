public import Foundation

/// Counts Claude Code's activity for the menu's grid by reading the
/// transcripts under the `projects` folder of every account (`~/.claude/projects`, `~/.claude-work/projects`, …).
///
/// What counts: a main-thread `user` line the person typed is a prompt (a
/// slash command counts; tool results, `isMeta` lines, compact summaries and
/// Claude Code's own wrappers do not); each `tool_use` block of a main-thread
/// `assistant` line is a tool call; a subagent's lines (`isSidechain`, or a
/// file under `subagents`) count for neither. Tokens are summed over every
/// answer, subagents included, once per answer. A line counts once, by its `uuid`, on the local day of its
/// `timestamp` (``ActivityLedger``), so reading a file again changes nothing.
///
/// Cost: each ``refresh()`` reads only what was appended since the last one,
/// also across launches: how far each file was read is saved with the totals,
/// in one write. Memory is bounded by one chunk plus one line (``lineCap``).
/// Nothing leaves the Mac: the totals are saved to one local file.
public actor ActivityCounter {
    /// Lines longer than this are skipped (a pasted image is megabytes of base64 on one line).
    static let lineCap = 8 * 1024 * 1024
    static let chunkSize = 1024 * 1024

    private let configuration: ActivityConfiguration
    private var ledger: ActivityLedger
    private var isDirty = false
    private var lastSave: ContinuousClock.Instant?

    /// Counts with `configuration` (its file holds the totals between launches).
    public init(configuration: ActivityConfiguration) {
        self.configuration = configuration
        ledger =
            configuration.file.map { ActivityStore(url: $0).load(limits: configuration.limits) }
            ?? ActivityLedger(limits: configuration.limits)
    }

    /// Reads what is new under the `projects` folders and returns the totals the grid draws; `nil` when today has no
    /// calendar day. A folder not counted before has old days too, which are settled: then everything is read again.
    public func refresh(projects: [URL]) -> ActivitySnapshot? {
        let calendar = configuration.calendar
        guard let today = ActivityDay(configuration.now(), calendar: calendar),
              let window = ledger.window(today: today, calendar: calendar)
        else { return nil }
        // Accounts may share one history through a link: the same folder is read once. (Listing a link finds nothing.)
        let folders = Set(projects.map { $0.resolvingSymlinksInPath() }.filter(Self.isFolder))
        let keys = Set(folders.map { ActivityLine.key($0.path(percentEncoded: false)) })
        var earlier: ActivityLedger?
        if !keys.isSubset(of: ledger.folders ?? []) {
            earlier = ledger
            ledger = ActivityLedger(limits: configuration.limits)
            ledger.folders = keys
            isDirty = true
        }
        var present: Set<UInt64> = []
        for file in folders.flatMap(Self.transcripts) {
            let path = file.path(percentEncoded: false)
            present.insert(ActivityLine.key(path))
            read(file, path: path, window: window, calendar: calendar)
        }
        ledger.keepFiles(present)
        ledger.endPass()
        if let earlier { ledger.merge(earlier) }
        // Only after a whole pass: settling closes old days, so the first launch must count all history first.
        if ledger.settle(today: today, calendar: calendar) { isDirty = true }
        saveIfDue()
        guard let first = today.adding(days: -(ActivitySnapshot.maxDays - 1), calendar: calendar) else { return nil }
        return ActivitySnapshot(days: ledger.totals(since: first), firstDay: ledger.firstDay)
    }

    /// Saves the totals now (the app quits).
    public func flush() {
        save()
    }

    // MARK: Files

    private static func isFolder(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
    }

    /// `<projects>/<project>/<session>.jsonl`. A linked project folder is skipped: it is another folder's content and
    /// would be read twice. The session's subagents are in `<project>/<session>/subagents`, at any depth.
    private static func transcripts(in projects: URL) -> [URL] {
        let manager = FileManager.default
        let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey]
        guard let folders = try? manager.contentsOfDirectory(at: projects, includingPropertiesForKeys: keys) else {
            return []
        }
        var result: [URL] = []
        for folder in folders {
            guard let values = try? folder.resourceValues(forKeys: Set(keys)),
                  values.isDirectory == true, values.isSymbolicLink != true,
                  let entries = try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            else { continue }
            result += entries.filter { $0.pathExtension == "jsonl" }
            for entry in entries where entry.pathExtension.isEmpty {
                let subagents = entry.appending(path: "subagents")
                // It does not go into linked folders.
                let files = manager.enumerator(at: subagents, includingPropertiesForKeys: nil)
                while let file = files?.nextObject() as? URL {
                    if file.pathExtension == "jsonl" { result.append(file) }
                }
            }
        }
        return result
    }

    private func read(_ url: URL, path: String, window: ClosedRange<ActivityDay>, calendar: Calendar) {
        let file = ActivityLine.key(path)
        var status = stat()
        // `lstat`: a linked file is not followed.
        guard lstat(path, &status) == 0, status.st_mode & S_IFMT == S_IFREG else {
            ledger.files[file] = nil
            return
        }
        let identity = UInt64(status.st_ino)
        let size = UInt64(status.st_size)
        var state = ledger.files[file] ?? .init(identity: identity, offset: 0)
        // Replaced or cut: from the start (lines already counted are skipped by their `uuid`).
        if state.identity != identity || size < state.offset { state = .init(identity: identity, offset: 0) }
        defer {
            if ledger.files[file] != state {
                ledger.files[file] = state
                isDirty = true
            }
        }
        guard size > state.offset, let handle = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? handle.close() }
        guard (try? handle.seek(toOffset: state.offset)) != nil else { return }

        let session = url.deletingPathExtension().lastPathComponent
        let isSubagent = path.contains("/subagents/")
        var pending = Data()
        var skipping = false
        var position = state.offset
        while position < size {
            // A pool per chunk: what Foundation hands out autoreleased would pile up over the whole history.
            let ended = autoreleasepool {
                let wanted = Int(min(UInt64(Self.chunkSize), size - position))
                guard let chunk = try? handle.read(upToCount: wanted), !chunk.isEmpty else { return true }
                position += UInt64(chunk.count)
                var start = chunk.startIndex
                while let newline = Self.newline(in: chunk, from: start) {
                    if skipping {
                        skipping = false
                    } else if pending.count + (newline - start) <= Self.lineCap {
                        pending.append(chunk[start..<newline])
                        count(pending, session: session, isSubagent: isSubagent, window: window, calendar: calendar)
                    }
                    pending.removeAll(keepingCapacity: true)
                    start = chunk.index(after: newline)
                    // Everything up to this newline is done: the next refresh starts after it.
                    state.offset = position - UInt64(chunk.endIndex - start)
                }
                if !skipping {
                    pending.append(chunk[start...])
                    if pending.count > Self.lineCap {
                        pending.removeAll()
                        skipping = true
                    }
                }
                return false
            }
            if ended { break }
        }
    }

    private static func newline(in chunk: Data, from start: Data.Index) -> Data.Index? {
        chunk.withUnsafeBytes { bytes in
            let from = start - chunk.startIndex
            guard let base = bytes.baseAddress, from < bytes.count,
                let found = memchr(base + from, 0x0A, bytes.count - from)
            else { return nil }
            return chunk.startIndex + (UnsafeRawPointer(found) - base)
        }
    }

    private func count(
        _ line: Data, session: String, isSubagent: Bool, window: ClosedRange<ActivityDay>, calendar: Calendar
    ) {
        guard let event = TranscriptActivity(line: line, isSubagent: isSubagent),
              let date = TranscriptActivity.date(event.timestamp),
              let day = ActivityDay(date, calendar: calendar)
        else { return }
        let counted = ActivityLine(
            key: ActivityLine.key(event.uuid), session: ActivityLine.key(event.sessionID ?? session),
            day: day, prompts: event.prompts, toolCalls: event.toolCalls,
            answer: event.answerID.map { .init(key: ActivityLine.key($0), tokens: event.tokens) })
        if ledger.record(counted, window: window) { isDirty = true }
    }

    // MARK: Saving

    private func saveIfDue() {
        guard isDirty else { return }
        if let lastSave, ContinuousClock.now - lastSave < configuration.saveDelay { return }
        save()
    }

    private func save() {
        guard isDirty, let file = configuration.file else { return }
        if (try? ActivityStore(url: file).save(ledger)) != nil {
            isDirty = false
            lastSave = .now
        }
    }
}

/// What one transcript line adds to the activity counts, or nothing.
struct TranscriptActivity: Equatable {
    let uuid: String
    let sessionID: String?
    let timestamp: String
    let prompts: Int
    let toolCalls: Int
    /// The answer an assistant line belongs to (`message.id`) and the tokens the whole answer used.
    let answerID: String?
    let tokens: ActivityTokens

    /// `nil` for a line that does not count (see ``ActivityCounter``) or is not a transcript line.
    init?(line: Data, isSubagent: Bool = false) {
        // Only `user` and `assistant` lines can count: skip decoding the rest.
        guard line.range(of: Self.userMark) != nil || line.range(of: Self.assistantMark) != nil,
              let head = try? JSONDecoder().decode(Head.self, from: line),
              let uuid = head.uuid, let timestamp = head.timestamp
        else { return nil }
        let isMain = !head.isSidechain && !isSubagent
        let isPrompt = isMain && head.type == "user" && head.isPersonPrompt && !head.isMeta && !head.isCompactSummary
        let tools = isMain && head.type == "assistant" ? head.toolUses : 0
        guard isPrompt || tools > 0 || head.tokens.total > 0 else { return nil }
        self.uuid = uuid
        sessionID = head.sessionID
        self.timestamp = timestamp
        prompts = isPrompt ? 1 : 0
        toolCalls = tools
        answerID = head.tokens.total > 0 ? head.answerID : nil
        tokens = head.tokens
    }

    private static let userMark = Data(#""type":"user""#.utf8)
    private static let assistantMark = Data(#""type":"assistant""#.utf8)

    /// A transcript `timestamp` (ISO 8601, with or without fractional seconds).
    static func date(_ raw: String) -> Date? {
        guard raw.utf8.count <= 64 else { return nil }
        if let date = try? Date(raw, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) {
            return date
        }
        return try? Date(raw, strategy: Date.ISO8601FormatStyle())
    }

    /// What the person typed: a slash command counts; Claude Code's other
    /// wrappers (`<local-command-stdout>`, `<bash-input>`,
    /// `<task-notification>`, interrupt notices) do not.
    static func isPersonPrompt(_ text: String) -> Bool {
        let trimmed = text.drop(while: \.isWhitespace)
        if trimmed.hasPrefix("<command-name>") || trimmed.hasPrefix("<command-message>") { return true }
        guard let first = trimmed.first, first != "<" else { return false }
        return !trimmed.hasPrefix("[Request interrupted")
    }

    /// The fields of a line the count needs, decoded leniently: an unexpected type in one does not discard the line.
    private struct Head: Decodable {
        let type: String?
        let timestamp: String?
        let uuid: String?
        let sessionID: String?
        let isSidechain: Bool
        let isMeta: Bool
        let isCompactSummary: Bool
        let isPersonPrompt: Bool
        let toolUses: Int
        let answerID: String?
        let tokens: ActivityTokens

        private enum Keys: String, CodingKey {
            case type, timestamp, uuid, sessionId, isSidechain, isMeta, isCompactSummary, message
        }

        private enum MessageKeys: String, CodingKey {
            case content, id, usage
        }

        /// The usage of an answer; the cache read again (`cache_read_input_tokens`) is left out on purpose
        /// (``ActivityTokens``).
        private enum UsageKeys: String, CodingKey {
            case input = "input_tokens"
            case cacheWrite = "cache_creation_input_tokens"
            case output = "output_tokens"
        }

        /// None without a usage. A number no answer can have (Claude's contexts are some millions at most) counts as none.
        private static func tokens(_ message: KeyedDecodingContainer<MessageKeys>) -> ActivityTokens {
            guard let usage = try? message.nestedContainer(keyedBy: UsageKeys.self, forKey: .usage) else { return .init() }
            func number(_ key: UsageKeys) -> Int {
                let value = (try? usage.decodeIfPresent(Int.self, forKey: key)) ?? 0
                return (0...100_000_000).contains(value) ? value : 0
            }
            return .init(input: number(.input) + number(.cacheWrite), output: number(.output))
        }

        private struct Block: Decodable {
            let type: String?

            private enum Keys: String, CodingKey {
                case type
            }

            init(from decoder: any Decoder) throws {
                type = try? decoder.container(keyedBy: Keys.self).decodeIfPresent(String.self, forKey: .type)
            }
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: Keys.self)
            type = try? container.decodeIfPresent(String.self, forKey: .type)
            timestamp = try? container.decodeIfPresent(String.self, forKey: .timestamp)
            uuid = try? container.decodeIfPresent(String.self, forKey: .uuid)
            sessionID = try? container.decodeIfPresent(String.self, forKey: .sessionId)
            isSidechain = (try? container.decodeIfPresent(Bool.self, forKey: .isSidechain)) ?? false
            isMeta = (try? container.decodeIfPresent(Bool.self, forKey: .isMeta)) ?? false
            isCompactSummary = (try? container.decodeIfPresent(Bool.self, forKey: .isCompactSummary)) ?? false
            guard type == "user" || type == "assistant",
                  let message = try? container.nestedContainer(keyedBy: MessageKeys.self, forKey: .message)
            else {
                isPersonPrompt = false
                toolUses = 0
                answerID = nil
                tokens = .init()
                return
            }
            let answer = type == "assistant" ? try? message.decodeIfPresent(String.self, forKey: .id) : nil
            answerID = answer
            tokens = answer == nil ? .init() : Self.tokens(message)
            let blocks = (try? message.decode([Block].self, forKey: .content)) ?? []
            if blocks.isEmpty {
                // Not an array: a user line with plain string content is a typed prompt.
                let text = type == "user" ? try? message.decode(String.self, forKey: .content) : nil
                isPersonPrompt = text.map(TranscriptActivity.isPersonPrompt) ?? false
                toolUses = 0
                return
            }
            isPersonPrompt =
                type == "user" && blocks.contains { $0.type == "text" || $0.type == "image" }
                && !blocks.contains { $0.type == "tool_result" }
            toolUses = type == "assistant" ? blocks.count(where: { $0.type == "tool_use" }) : 0
        }
    }
}

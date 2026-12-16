import Foundation
import Testing
@testable import UnibrowCore

/// The menu's activity counts, through the counter that reads the transcripts:
/// what counts, once, on which local day, and that a restart does not count
/// anything again.
@Suite struct ActivityCounterTests {
    static let kyiv: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Kyiv") ?? .gmt
        return calendar
    }()
    /// 2026-01-10 14:00 in Kyiv.
    static let now = Date(timeIntervalSince1970: 1_768_046_400)
    static let today = ActivityDay(year: 2026, month: 1, day: 10)!

    let root: URL
    let projects: URL
    let store: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "unibrow-activity-\(UUID().uuidString)")
        projects = root.appending(path: "projects")
        store = root.appending(path: "support/activity.json")
        try FileManager.default.createDirectory(
            at: projects.appending(path: "-shop"), withIntermediateDirectories: true)
    }

    func counter(saveDelay: Duration = .zero) -> ActivityCounter {
        ActivityCounter(
            configuration: ActivityConfiguration(
                file: store, calendar: Self.kyiv, now: { Self.now }, saveDelay: saveDelay))
    }

    func transcript(_ name: String = "s1", in folder: String = "-shop") -> URL {
        projects.appending(path: folder).appending(path: "\(name).jsonl")
    }

    func append(_ lines: [String], to file: URL, newline: Bool = true) throws {
        let text = lines.joined(separator: "\n") + (newline ? "\n" : "")
        if let handle = try? FileHandle(forWritingTo: file) {
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(text.utf8))
            try handle.close()
        } else {
            try Data(text.utf8).write(to: file)
        }
    }

    static func prompt(_ id: Int, _ text: String = "fix the test", at time: String = "2026-01-10T09:00:00.000Z",
                       extra: String = "") -> String {
        let content = String(data: try! JSONEncoder().encode(text), encoding: .utf8)!
        return #"{"type":"user","uuid":"\#(uuid(id))","sessionId":"s1","timestamp":"\#(time)"\#(extra),"#
            + #""message":{"role":"user","content":\#(content)}}"#
    }

    static func tools(_ id: Int, count: Int, at time: String = "2026-01-10T09:00:05.000Z", extra: String = "") -> String {
        let blocks = (0..<count).map { #"{"type":"tool_use","id":"t\#($0)","name":"Bash","input":{}}"# }
        return #"{"type":"assistant","uuid":"\#(uuid(id))","sessionId":"s1","timestamp":"\#(time)"\#(extra),"#
            + #""message":{"role":"assistant","content":[{"type":"text","text":"ok"},\#(blocks.joined(separator: ","))]}}"#
    }

    static func uuid(_ id: Int) -> String {
        String(format: "00000000-0000-4000-8000-%012d", id)
    }

    @Test func aTypedPromptAndEachToolCallCountOnTheirLocalDay() async throws {
        try append([Self.prompt(1), Self.tools(2, count: 3)], to: transcript())
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days == [Self.today: ActivityTotals(prompts: 1, toolCalls: 3, sessions: 1)])
    }

    /// 22:30 UTC on the 9th is 00:30 on the 10th in Kyiv.
    @Test func theDayIsTheLocalOne() async throws {
        try append([Self.prompt(1, at: "2026-01-09T22:30:00.000Z")], to: transcript())
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days.keys.map(\.description) == ["2026-01-10"])
    }

    @Test func whatThePersonDidNotTypeDoesNotCount() async throws {
        let toolResult =
            #"{"type":"user","uuid":"\#(Self.uuid(20))","sessionId":"s1","timestamp":"2026-01-10T09:00:00.000Z","#
            + #""message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"t0","content":"done"}]}}"#
        try append(
            [
                Self.prompt(10, extra: #","isSidechain":true"#),
                Self.prompt(11, extra: #","isMeta":true"#),
                Self.prompt(12, extra: #","isCompactSummary":true"#),
                Self.prompt(13, "<local-command-stdout>hello</local-command-stdout>"),
                Self.prompt(14, "<task-notification>done</task-notification>"),
                Self.prompt(15, "[Request interrupted by user]"),
                Self.tools(16, count: 2, extra: #","isSidechain":true"#),
                toolResult,
                #"{"type":"summary","summary":"a title"}"#,
                "not json at all",
            ], to: transcript())
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days.isEmpty)
    }

    @Test func aSlashCommandIsAPrompt() async throws {
        try append([Self.prompt(1, "<command-name>/clear</command-name>")], to: transcript())
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days[Self.today]?.prompts == 1)
    }

    @Test func aPromptWithAPictureCounts() async throws {
        let line =
            #"{"type":"user","uuid":"\#(Self.uuid(1))","sessionId":"s1","timestamp":"2026-01-10T09:00:00.000Z","#
            + #""message":{"role":"user","content":[{"type":"image","source":{}},{"type":"text","text":"look"}]}}"#
        try append([line], to: transcript())
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days[Self.today]?.prompts == 1)
    }

    @Test func readingAgainCountsOnlyWhatWasAdded() async throws {
        let counter = counter()
        try append([Self.prompt(1)], to: transcript())
        _ = await counter.refresh(projects: [projects])
        _ = await counter.refresh(projects: [projects])
        try append([Self.prompt(2), Self.tools(3, count: 1)], to: transcript())
        let snapshot = try #require(await counter.refresh(projects: [projects]))
        #expect(snapshot.days[Self.today] == ActivityTotals(prompts: 2, toolCalls: 1, sessions: 1))
    }

    @Test func aLineStillBeingWrittenCountsOnceItIsComplete() async throws {
        let counter = counter()
        let line = Self.prompt(1)
        let cut = line.index(line.startIndex, offsetBy: 40)
        try append([String(line[..<cut])], to: transcript(), newline: false)
        #expect(try #require(await counter.refresh(projects: [projects])).days.isEmpty)
        try append([String(line[cut...])], to: transcript())
        #expect(try #require(await counter.refresh(projects: [projects])).days[Self.today]?.prompts == 1)
    }

    /// A restart reads every file from the start; the saved totals know the lines by their `uuid`.
    @Test func aRestartCountsNothingTwice() async throws {
        try append([Self.prompt(1), Self.tools(2, count: 2)], to: transcript())
        let first = counter()
        let before = try #require(await first.refresh(projects: [projects]))
        await first.flush()
        #expect(FileManager.default.fileExists(atPath: store.path(percentEncoded: false)))
        let after = try #require(await counter().refresh(projects: [projects]))
        #expect(after == before)
    }

    /// A resumed or forked session repeats lines of the old one in a new file.
    @Test func aLineCopiedIntoAnotherSessionCountsOnce() async throws {
        try append([Self.prompt(1)], to: transcript("s1"))
        try append([Self.prompt(1), Self.prompt(2)], to: transcript("s2"))
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days[Self.today]?.prompts == 2)
    }

    @Test func aLinkedProjectFolderIsNotReadTwice() async throws {
        try append([Self.prompt(1)], to: transcript())
        let elsewhere = root.appending(path: "elsewhere")
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        try Data((Self.prompt(7) + "\n").utf8).write(to: elsewhere.appending(path: "x.jsonl"))
        try FileManager.default.createSymbolicLink(at: projects.appending(path: "-linked"), withDestinationURL: elsewhere)
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days[Self.today]?.prompts == 1)
    }

    @Test func aHugeLineIsSkippedAndTheNextOnesStillCount() async throws {
        let huge = Self.prompt(1, String(repeating: "x", count: ActivityCounter.lineCap + 10))
        try append([Self.prompt(2), huge, Self.prompt(3)], to: transcript())
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days[Self.today]?.prompts == 2)
    }

    /// One line of an answer, as Claude Code writes it: the whole answer's usage on every line.
    static func answer(
        _ id: Int, message: String, tokens: (input: Int, cacheWrite: Int, cacheRead: Int, output: Int),
        tool: Bool = false, at time: String = "2026-01-10T09:00:05.000Z", extra: String = ""
    ) -> String {
        let block = tool ? #"{"type":"tool_use","id":"t","name":"Bash","input":{}}"# : #"{"type":"text","text":"ok"}"#
        return #"{"type":"assistant","uuid":"\#(uuid(id))","sessionId":"s1","timestamp":"\#(time)"\#(extra),"#
            + #""message":{"id":"\#(message)","role":"assistant","content":[\#(block)],"usage":{"#
            + #""input_tokens":\#(tokens.input),"cache_creation_input_tokens":\#(tokens.cacheWrite),"#
            + #""cache_read_input_tokens":\#(tokens.cacheRead),"output_tokens":\#(tokens.output)}}}"#
    }

    @Test func anAnswersTokensCountOnceWithoutTheCacheReadAgain() async throws {
        let usage = (input: 3, cacheWrite: 1_000, cacheRead: 90_000, output: 200)
        try append(
            [
                Self.answer(1, message: "msg_a", tokens: usage), Self.answer(2, message: "msg_a", tokens: usage, tool: true),
                Self.answer(3, message: "msg_b", tokens: (1, 0, 0, 9)),
            ], to: transcript())
        // A fork repeats the lines under ids of its own.
        try append([Self.answer(4, message: "msg_a", tokens: usage)], to: transcript("s2"))
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days[Self.today] == ActivityTotals(toolCalls: 1, sessions: 1, tokens: .init(input: 1_004, output: 209)))
    }

    @Test func aSubagentAddsItsTokensAndNothingElse() async throws {
        let folder = projects.appending(path: "-shop/s1/subagents/deeper")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try append([Self.prompt(1)], to: transcript())
        try append(
            [
                Self.prompt(2, "look into it"),
                Self.answer(3, message: "msg_s", tokens: (0, 500, 7, 50), tool: true, extra: #","isSidechain":true"#),
            ], to: folder.appending(path: "agent-1.jsonl"))
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days[Self.today] == ActivityTotals(prompts: 1, sessions: 1, tokens: .init(input: 500, output: 50)))
    }

    @Test func tokensSurviveARestartAndAreNotCountedAgain() async throws {
        try append([Self.prompt(1), Self.answer(2, message: "msg_a", tokens: (1, 2, 3, 4))], to: transcript())
        let first = try #require(await counter().refresh(projects: [projects]))
        let second = try #require(await counter().refresh(projects: [projects]))
        #expect(first.days[Self.today]?.tokens == .init(input: 3, output: 4))
        #expect(second == first)
        try FileManager.default.removeItem(at: transcript())
        #expect(try #require(await counter().refresh(projects: [projects])) == first, "the totals stay when the transcript is gone")
    }

    /// What was read stays read after a restart. The first line is replaced by another one of the same length: a counter
    /// that read the file from the start again would count it.
    @Test func aRestartReadsOnlyWhatWasAdded() async throws {
        try append([Self.prompt(1)], to: transcript())
        _ = await counter().refresh(projects: [projects])
        let handle = try FileHandle(forWritingTo: transcript())
        try handle.write(contentsOf: Data(Self.prompt(7).utf8))
        try handle.close()
        try append([Self.prompt(2)], to: transcript())
        #expect(try #require(await counter().refresh(projects: [projects])).days[Self.today]?.prompts == 2)
    }

    @Test func aReplacedFileIsReadFromItsStartAfterARestart() async throws {
        try append([Self.prompt(1), Self.prompt(2)], to: transcript())
        _ = await counter().refresh(projects: [projects])
        try FileManager.default.removeItem(at: transcript())
        try append([Self.prompt(3)], to: transcript())
        #expect(try #require(await counter().refresh(projects: [projects])).days[Self.today]?.prompts == 3)
    }

    /// The file of 0.5.0 has no tokens: its days get them from the transcripts, and keep their other totals.
    @Test func anOlderFileGetsItsTokensFromTheTranscripts() async throws {
        try append([Self.prompt(1), Self.answer(2, message: "msg_a", tokens: (1, 2, 3, 4), tool: true)], to: transcript())
        _ = await counter().refresh(projects: [projects])
        var file = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: store)) as? [String: Any])
        var days = try #require(file["days"] as? [[String: Any]])
        for index in days.indices {
            days[index]["inputTokens"] = nil
            days[index]["outputTokens"] = nil
            days[index]["answerKeys"] = nil
        }
        file["days"] = days
        file["files"] = nil
        try JSONSerialization.data(withJSONObject: file).write(to: store)
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days[Self.today] == ActivityTotals(prompts: 1, toolCalls: 1, sessions: 1, tokens: .init(input: 3, output: 4)))
    }

    @Test func aBrokenUsageCountsAsNoTokens() async throws {
        let broken = Self.answer(1, message: "msg_a", tokens: (-5, .max, 0, 4))
        try append([broken], to: transcript())
        #expect(try #require(await counter().refresh(projects: [projects])).days[Self.today]?.tokens == .init(output: 4))
    }

    /// Two accounts can share one history: the second one's `projects` is then a link to the first one's.
    @Test func theProjectsFolderItselfMayBeALink() async throws {
        try append([Self.prompt(1)], to: transcript())
        let link = root.appending(path: "linked-projects")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: projects)
        #expect(await counter().refresh(projects: [link])?.days[Self.today]?.prompts == 1)
        #expect(await counter().refresh(projects: [link, projects])?.days[Self.today]?.prompts == 1)
        // The same files by the other path count nothing twice.
        #expect(await counter().refresh(projects: [projects])?.days[Self.today]?.prompts == 1)
    }

    @Test func everyAccountCounts() async throws {
        let work = root.appending(path: "work/projects")
        try FileManager.default.createDirectory(at: work.appending(path: "-api"), withIntermediateDirectories: true)
        try append([Self.prompt(1), Self.answer(2, message: "msg_a", tokens: (1, 2, 3, 4))], to: transcript())
        // The second account also has a copy of the first one's session.
        try append(
            [Self.prompt(1), Self.prompt(3), Self.answer(4, message: "msg_b", tokens: (10, 20, 30, 40))],
            to: work.appending(path: "-api/s9.jsonl"))
        let snapshot = try #require(await counter().refresh(projects: [projects, work]))
        #expect(snapshot.days[Self.today] == ActivityTotals(prompts: 2, sessions: 1, tokens: .init(input: 33, output: 44)))
    }

    /// 2025-10-01 is long settled on 2026-01-10. An account first seen then still brings its old days.
    @Test func anAccountFoundLaterBringsItsOldDays() async throws {
        let old = try #require(ActivityDay(year: 2025, month: 10, day: 1))
        let work = root.appending(path: "work/projects")
        try FileManager.default.createDirectory(at: work.appending(path: "-api"), withIntermediateDirectories: true)
        try append([Self.prompt(1, at: "2025-10-01T09:00:00.000Z")], to: transcript())
        try append([Self.prompt(2, at: "2025-10-01T09:00:00.000Z")], to: work.appending(path: "-api/s2.jsonl"))
        #expect(await counter().refresh(projects: [projects])?.days[old]?.prompts == 1)
        #expect(await counter().refresh(projects: [projects, work])?.days[old]?.prompts == 2)
        #expect(await counter().refresh(projects: [projects, work])?.days[old]?.prompts == 2)
        #expect(await counter().refresh(projects: [projects])?.days[old]?.prompts == 2, "an account's totals stay")
    }

    /// The file of an earlier version: prompts on every day, tokens on none, the old days settled.
    @Test func settledDaysOfAnOlderFileGetTheirTokensToo() async throws {
        let old = try #require(ActivityDay(year: 2025, month: 10, day: 1))
        let gone = try #require(ActivityDay(year: 2025, month: 10, day: 2))
        let at = "2025-10-01T09:00:00.000Z"
        try append([Self.prompt(1, at: at), Self.answer(2, message: "msg_a", tokens: (1, 2, 3, 4), at: at)], to: transcript())
        try append([Self.prompt(3, at: "2025-10-02T09:00:00.000Z")], to: transcript("s2"))
        _ = await counter().refresh(projects: [projects])
        try FileManager.default.removeItem(at: transcript("s2"))
        var file = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: store)) as? [String: Any])
        var days = try #require(file["days"] as? [[String: Any]])
        for index in days.indices {
            days[index]["inputTokens"] = nil
            days[index]["outputTokens"] = nil
        }
        file["days"] = days
        try JSONSerialization.data(withJSONObject: file).write(to: store)
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days[old]?.prompts == 1 && snapshot.days[old]?.tokens == .init(input: 3, output: 4))
        #expect(snapshot.days[gone]?.prompts == 1, "what only the file knows stays")
    }

    @Test func aLaterLineOfAnAnswerAddsOnlyWhatItSaysMore() async throws {
        try append(
            [
                Self.answer(1, message: "msg_a", tokens: (10, 0, 0, 1)), Self.answer(2, message: "msg_a", tokens: (10, 0, 0, 90)),
                Self.answer(3, message: "msg_a", tokens: (10, 0, 0, 90)),
            ], to: transcript())
        #expect(await counter().refresh(projects: [projects])?.days[Self.today]?.tokens == .init(input: 10, output: 90))
    }

    @Test func theAccountsAreTheClaudeFoldersWithTranscripts() throws {
        for path in [".claude/projects", ".claude-work/projects", ".claude-empty", "claude/projects"] {
            try FileManager.default.createDirectory(at: root.appending(path: path), withIntermediateDirectories: true)
        }
        let names = ClaudeConfigFolder.accounts(home: root).map { URL(filePath: $0.path).lastPathComponent }
        #expect(names == [".claude", ".claude-work"])
    }

    @Test func aMissingProjectsFolderIsAnEmptyGrid() async throws {
        try FileManager.default.removeItem(at: projects)
        let snapshot = try #require(await counter().refresh(projects: [projects]))
        #expect(snapshot.days.isEmpty)
    }
}

import Foundation
import Testing
@testable import UnibrowCore

private struct Words: Equatable {
    let title: String
    let tokens: String?
    let counts: [String]
}

extension ActivityGrid.Detail {
    fileprivate var words: Words { Words(title: title, tokens: tokens, counts: counts.map { "\($0.value) \($0.noun)" }) }
}

/// What the menu's grid says and how far it fills, by day, by week and added up.
@Suite struct ActivityGridTests {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Kyiv") ?? .gmt
        calendar.firstWeekday = 2
        return calendar
    }()
    /// Saturday 2026-01-10, 14:00 in Kyiv.
    static let now = Date(timeIntervalSince1970: 1_768_046_400)

    static func day(_ month: Int, _ day: Int, _ year: Int = 2026) -> ActivityDay { ActivityDay(year: year, month: month, day: day)! }

    func grid(_ days: [ActivityDay: ActivityTotals], _ mode: ActivityGrid.Mode, weeks: Int = 3) -> ActivityGrid {
        ActivityGrid(
            snapshot: ActivitySnapshot(days: days, firstDay: days.keys.min()), now: Self.now, calendar: Self.calendar,
            weeks: weeks, mode: mode, locale: Locale(identifier: "en_US"))
    }

    func filled(_ grid: ActivityGrid) -> [Int] { grid.weeks.map { $0.count { ($0?.level ?? 0) > 0 } } }

    /// Three weeks: Dec 22 – 28 (10 prompts), Dec 29 – Jan 4 (70), Jan 5 – 10 (20 on two days).
    static let days: [ActivityDay: ActivityTotals] = [
        day(12, 23, 2025): ActivityTotals(prompts: 10, toolCalls: 4, sessions: 1, tokens: .init(input: 800, output: 100)),
        day(12, 31, 2025): ActivityTotals(prompts: 70, toolCalls: 30, sessions: 2, tokens: .init(input: 3_930_000, output: 310_000)),
        day(1, 8): ActivityTotals(prompts: 5, toolCalls: 1, sessions: 1),
        day(1, 10): ActivityTotals(prompts: 15, toolCalls: 1, sessions: 2, tokens: .init(input: 266_000_000)),
    ]

    @Test func aDaySaysItsTokensAndEverythingElse() throws {
        let grid = grid(Self.days, .daily)
        let wednesday = try #require(grid.weeks[1][2])
        #expect(wednesday.detail.words == .init(
            title: "Wed, Dec 31", tokens: "4.2M tokens", counts: ["70 prompts", "30 tool calls", "2 sessions"]))
        #expect(wednesday.level == 4)
        let split = try #require(wednesday.detail.split)
        #expect(split.input == "3.9M" && split.output == "310K")
        #expect(abs(split.outputShare - 0.0731) < 0.0001)
        let saturday = try #require(grid.weeks[2][5])
        #expect(saturday.isToday)
        #expect(grid.weeks[2][6] == nil, "tomorrow has no square")
        let thursday = try #require(grid.weeks[2][3])
        #expect(thursday.detail.tokens == nil && thursday.detail.split == nil, "no tokens known: none claimed")
        #expect(grid.weeks[0][0]?.detail.counts == [])
        #expect(grid.tokens == "270M tokens")
        #expect(grid.headline == "100 prompts in the last 3 weeks")
    }

    @Test func aWeekIsABarOfItsPrompts() throws {
        let grid = grid(Self.days, .weekly)
        #expect(filled(grid) == [1, 7, 2])
        #expect(grid.weeks[0].map { $0?.level } == [0, 0, 0, 0, 0, 0, 4], "it fills from the bottom")
        let last = try #require(grid.weeks[2][0])
        #expect(last.detail.title == "Jan 5 – Jan 10", "the running week ends today")
        #expect(last.detail.tokens == "266M tokens")
        #expect(last.detail.words.counts == ["20 prompts", "2 tool calls", "2 active days"])
        #expect(grid.weeks[2].allSatisfy { $0?.detail == last.detail }, "the whole bar says the same")
        #expect(grid.weekdays == Array(repeating: "", count: 7))
    }

    @Test func addedUpTheLastBarIsEverything() throws {
        let grid = grid(Self.days, .cumulative)
        #expect(filled(grid) == [1, 6, 7])
        #expect(grid.weeks[1][0]?.detail.words == .init(
            title: "Up to Jan 4", tokens: "4.2M tokens", counts: ["80 prompts", "34 tool calls", "2 active days"]))
        #expect(grid.weeks[2][0]?.detail.tokens == grid.tokens)
        #expect(grid.weeks[2][0]?.detail.split == grid.split && grid.split?.output == "310K")
    }

    @Test(arguments: ActivityGrid.Mode.allCases) func nothingYetIsAnEmptyGrid(_ mode: ActivityGrid.Mode) {
        let grid = grid([:], mode)
        #expect(filled(grid) == [0, 0, 0])
        #expect(grid.tokens == nil)
        #expect(grid.weeks[0][0]?.detail.counts == [])
    }

    @Test(arguments: [
        (1, "1 token"), (950, "950 tokens"), (9_960, "10K tokens"), (1_000_000, "1M tokens"),
        (4_240_000, "4.2M tokens"), (45_300_000, "45M tokens"), (1_310_000_000, "1.3B tokens"),
    ]) func tokensInWords(_ value: Int, _ words: String) { #expect(ActivityGrid.tokens(value) == words) }
}

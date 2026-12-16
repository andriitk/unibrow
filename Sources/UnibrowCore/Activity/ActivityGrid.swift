public import Foundation

/// The Mac menu's activity grid as data: a column per week, the newest on the right, seven squares each. By day it is
/// the GitHub-style calendar, one row per weekday in the user's calendar order. By week, or added up, a column is a
/// bar that fills from the bottom. Squares and bars follow the prompts; tokens are said in words. The view only draws
/// it.
public struct ActivityGrid: Equatable, Sendable {
    /// What a square stands for.
    public enum Mode: String, CaseIterable, Sendable {
        /// A day; its colour is the day's prompts.
        case daily
        /// A seventh of the busiest week; the column is the week.
        case weekly
        /// A seventh of everything in the span; the column is all weeks up to its own.
        case cumulative
    }

    /// A number and what it counts: "405", "tool calls".
    public struct Count: Equatable, Sendable {
        public let value: String
        public let noun: String

        init(_ value: Int, _ noun: String) {
            self.value = value.formatted()
            self.noun = value == 1 ? noun : noun + "s"
        }
    }

    /// Input and output of some tokens, for a bar with a number at each end.
    public struct Split: Equatable, Sendable {
        /// "3.9M".
        public let input: String
        /// "310K".
        public let output: String
        /// Output's part of both, 0…1.
        public let outputShare: Double

        /// `nil` when there are no tokens.
        init?(_ tokens: ActivityTokens) {
            guard tokens.total > 0 else { return nil }
            input = ActivityGrid.short(tokens.input)
            output = ActivityGrid.short(tokens.output)
            outputShare = Double(tokens.output) / (Double(tokens.input) + Double(tokens.output))
        }
    }

    /// What pointing at a square says, for a small card.
    public struct Detail: Equatable, Sendable {
        /// "Thu, Nov 19", "Nov 16 – Nov 22", "Up to Nov 22".
        public let title: String
        /// "4.2M tokens"; `nil` when none were used, or the transcripts were deleted before they were counted.
        public let tokens: String?
        /// The tokens by kind; `nil` like ``tokens``.
        public let split: Split?
        /// 47 prompts, 405 tool calls, 15 sessions; more than a day says its active days in place of the sessions,
        /// which would count a session once for every day it ran. Empty when nothing happened.
        public let counts: [Count]

        /// The large line of the card: the tokens, or the prompts of a day without any.
        public var headline: String {
            tokens ?? counts.first.map { "\($0.value) \($0.noun)" } ?? "No activity"
        }

        /// What stands beside ``headline``.
        public var rest: [Count] { tokens == nil ? Array(counts.dropFirst()) : counts }
    }

    /// One square.
    public struct Cell: Equatable, Sendable {
        /// 0 (empty) … 4. By day ``ActivityGrid/level(_:busiest:)`` of the prompts; in a bar 4 or 0.
        public let level: Int
        /// What it says; the same in a whole bar.
        public let detail: Detail
        /// Today's square (by day only).
        public let isToday: Bool
    }

    /// A month name over the week it starts in.
    public struct MonthLabel: Equatable, Sendable {
        /// The column (week) it stands over.
        public let column: Int
        /// "Nov".
        public let title: String
    }

    /// The highest level.
    public static let maxLevel = 4

    /// What the squares stand for.
    public let mode: Mode
    /// Weeks, oldest first; each has seven slots from the top: by day in weekday order, `nil` for the days after today.
    public let weeks: [[Cell?]]
    /// Month names, at least three columns apart.
    public let months: [MonthLabel]
    /// One label per row: the short names of Monday, Wednesday and Friday, empty for the other rows (and for bars).
    public let weekdays: [String]
    /// "312 prompts in the last 26 weeks" (or "No prompts in the last 26 weeks").
    public let headline: String
    /// "270M tokens", the span's; `nil` when none are known.
    public let tokens: String?
    /// The span's tokens by kind; `nil` like ``tokens``.
    public let split: Split?
    /// The whole grid in one sentence, for VoiceOver.
    public let accessibilitySummary: String

    /// The grid of the `weeks` weeks that end with the week of `now`.
    public init(
        snapshot: ActivitySnapshot, now: Date, calendar: Calendar, weeks: Int, mode: Mode = .daily,
        locale: Locale = .autoupdatingCurrent
    ) {
        let weeks = max(1, min(weeks, ActivitySnapshot.maxDays / 7))
        var calendar = calendar
        calendar.locale = locale
        let today = ActivityDay(now, calendar: calendar)
        let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let first = calendar.date(byAdding: .day, value: -7 * (weeks - 1), to: startOfWeek) ?? startOfWeek

        var days: [[(ActivityDay, ActivityTotals)?]] = []
        for column in 0..<weeks {
            var week: [(ActivityDay, ActivityTotals)?] = []
            for row in 0..<7 {
                guard let date = calendar.date(byAdding: .day, value: column * 7 + row, to: first),
                    let day = ActivityDay(date, calendar: calendar), today.map({ day <= $0 }) ?? true
                else {
                    week.append(nil)
                    continue
                }
                week.append((day, snapshot.days[day] ?? ActivityTotals()))
            }
            days.append(week)
        }
        let shown = days.flatMap { $0.compactMap { $0 } }
        let format = Self.dayFormat(calendar: calendar, locale: locale)
        let words = Words(format: format, calendar: calendar)
        self.mode = mode
        self.weeks =
            switch mode {
            case .daily: Self.calendarCells(days, today: today, words: words)
            case .weekly: Self.bars(days.map { Sum($0) }, title: words.range)
            case .cumulative: Self.bars(Sum.running(days.map { Sum($0) }), title: words.upTo)
            }
        months = Self.monthLabels(days.map { $0.compactMap { $0?.0 } }, calendar: calendar, locale: locale)
        weekdays = (0..<7).map { row in
            let weekday = (calendar.firstWeekday - 1 + row) % 7 + 1 // 1 = Sunday
            return mode == .daily && [2, 4, 6].contains(weekday) ? calendar.shortWeekdaySymbols[weekday - 1] : ""
        }

        let all = Sum(shown)
        let prompts = all.prompts
        let active = shown.count { $0.1.prompts > 0 }
        let span = weeks == 1 ? "the last week" : "the last \(weeks) weeks"
        headline = prompts == 0 ? "No prompts in \(span)" : "\(Self.count(prompts, "prompt")) in \(span)"
        tokens = Self.tokens(all.tokens.total)
        split = Split(all.tokens)
        var summary = "Activity, \(span): "
        if prompts == 0 {
            summary += "no prompts."
        } else {
            summary += "\(Self.count(prompts, "prompt")) on \(Self.count(active, "day"))."
            if let top = shown.max(by: { $0.1.prompts < $1.1.prompts || ($0.1.prompts == $1.1.prompts && $0.0 > $1.0) }
            ),
                let date = top.0.date(in: calendar)
            {
                summary += " Busiest: \(date.formatted(format)), \(Self.count(top.1.prompts, "prompt"))."
            }
        }
        if let tokens, let split { summary += " \(tokens): \(split.input) input, \(split.output) output." }
        if let today, let totals = shown.first(where: { $0.0 == today })?.1 {
            summary += " Today: \(Self.count(totals.prompts, "prompt"))."
        }
        accessibilitySummary = summary
    }

    // MARK: Squares

    /// Several days added up.
    private struct Sum {
        var first: ActivityDay?
        var last: ActivityDay?
        var prompts = 0
        var toolCalls = 0
        var tokens = ActivityTokens()
        var activeDays = 0

        init(_ days: [(ActivityDay, ActivityTotals)?]) {
            for case let (day, totals)? in days {
                first = first ?? day
                last = day
                prompts += totals.prompts
                toolCalls += totals.toolCalls
                tokens = tokens + totals.tokens
                if totals != ActivityTotals() { activeDays += 1 }
            }
        }

        /// Each with everything before it.
        static func running(_ sums: [Sum]) -> [Sum] {
            var total = Sum([])
            return sums.map { sum in
                total.first = total.first ?? sum.first
                total.last = sum.last ?? total.last
                total.prompts += sum.prompts
                total.toolCalls += sum.toolCalls
                total.tokens = total.tokens + sum.tokens
                total.activeDays += sum.activeDays
                return total
            }
        }

        var counts: [Count] {
            guard activeDays > 0 else { return [] }
            return [Count(prompts, "prompt"), Count(toolCalls, "tool call"), Count(activeDays, "active day")]
        }
    }

    private static func calendarCells(
        _ days: [[(ActivityDay, ActivityTotals)?]], today: ActivityDay?, words: Words
    ) -> [[Cell?]] {
        let busiest = days.lazy.joined().compactMap { $0?.1.prompts }.max() ?? 0
        return days.map { week in
            week.map { slot in
                slot.map { day, totals in
                    let counts = [
                        Count(totals.prompts, "prompt"), Count(totals.toolCalls, "tool call"),
                        Count(totals.sessions, "session"),
                    ]
                    return Cell(
                        level: level(totals.prompts, busiest: busiest),
                        detail: Detail(
                            title: words.day(day), tokens: tokens(totals.tokens.total), split: Split(totals.tokens),
                            counts: totals == ActivityTotals() ? [] : counts),
                        isToday: day == today)
                }
            }
        }
    }

    private static func bars(_ sums: [Sum], title: (ActivityDay, ActivityDay) -> String) -> [[Cell?]] {
        let highest = sums.map(\.prompts).max() ?? 0
        return sums.map { sum in
            guard let first = sum.first, let last = sum.last else { return Array(repeating: nil, count: 7) }
            let filled = step(sum.prompts, of: highest, steps: 7)
            let detail = Detail(
                title: title(first, last), tokens: tokens(sum.tokens.total), split: Split(sum.tokens), counts: sum.counts)
            return (0..<7).map { row in
                Cell(level: row >= 7 - filled ? maxLevel : 0, detail: detail, isToday: false)
            }
        }
    }

    /// 0 for no prompts; otherwise 1…4 in equal steps up to the busiest day of the span (which is 4).
    public static func level(_ prompts: Int, busiest: Int) -> Int { step(prompts, of: busiest, steps: maxLevel) }

    /// 0 for nothing; otherwise 1…`steps` in equal steps up to `highest`.
    private static func step(_ value: Int, of highest: Int, steps: Int) -> Int {
        guard value > 0, highest > 0 else { return 0 }
        return min(steps, (value * steps + highest - 1) / highest) // ceil(steps × value / highest)
    }

    // MARK: Words

    /// Days in the user's own order and month names.
    private struct Words {
        let format: Date.FormatStyle
        let calendar: Calendar

        func day(_ day: ActivityDay) -> String { day.date(in: calendar)?.formatted(format) ?? day.description }

        private func short(_ day: ActivityDay) -> String {
            guard let date = day.date(in: calendar) else { return day.description }
            var format = Date.FormatStyle.dateTime.month(.abbreviated).day()
            format.calendar = calendar
            format.timeZone = calendar.timeZone
            format.locale = self.format.locale
            return date.formatted(format)
        }

        /// Both months, always: the system's own short form of a range may order day and month another way than its
        /// form of a day (English with a European region).
        func range(_ first: ActivityDay, _ last: ActivityDay) -> String {
            first == last ? short(last) : "\(short(first)) – \(short(last))"
        }

        func upTo(_ first: ActivityDay, _ last: ActivityDay) -> String { "Up to \(short(last))" }
    }

    private static func dayFormat(calendar: Calendar, locale: Locale) -> Date.FormatStyle {
        var format = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        format.locale = locale
        return format
    }

    private static func count(_ value: Int, _ noun: String) -> String {
        "\(value.formatted()) \(noun)\(value == 1 ? "" : "s")"
    }

    /// "950 tokens", "4.2M tokens", "270M tokens"; `nil` for none. In English like the words around it: another
    /// language's short form ("4,2 млн") would stand before an English word.
    static func tokens(_ value: Int) -> String? {
        guard value > 0 else { return nil }
        return "\(short(value)) \(value == 1 ? "token" : "tokens")"
    }

    /// "950", "4.2M", "270M".
    private static func short(_ value: Int) -> String {
        let style = IntegerFormatStyle<Int>.number.notation(.compactName).locale(Locale(identifier: "en_US"))
        let whole = value.formatted(style.precision(.fractionLength(0)))
        // "4.2M" says more than "4M"; "27M" and "270M" are exact enough.
        return whole.count(where: \.isNumber) > 1 ? whole : value.formatted(style.precision(.fractionLength(0...1)))
    }

    /// A label over each week that holds a month's first day, when it is at least three columns from the previous one
    /// (the first column's month too, if the next label is far enough).
    private static func monthLabels(_ weeks: [[ActivityDay]], calendar: Calendar, locale: Locale) -> [MonthLabel] {
        var symbols = calendar.shortMonthSymbols
        if symbols.count != 12 { symbols = (1...12).map { String($0) } }
        var labels: [MonthLabel] = []
        for (column, week) in weeks.enumerated() {
            let starts = week.first { $0.day == 1 } ?? (column == 0 ? week.first : nil)
            guard let starts else { continue }
            if let last = labels.last, column - last.column < 3 {
                // The first column's month gives way to a real month start right after it.
                if last.column == 0, week.contains(where: { $0.day == 1 }) {
                    labels[labels.count - 1] = .init(
                        column: column, title: symbols[starts.month - 1])
                }
                continue
            }
            labels.append(MonthLabel(column: column, title: symbols[starts.month - 1]))
        }
        return labels
    }
}

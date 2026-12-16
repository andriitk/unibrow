import SwiftUI
import UnibrowCore

/// The first line of an alert, update or finished row, the same for all
/// three: the project's mark (GitHub's for a repository whose `origin` is
/// there, else a folder) and name, the source chip (`✳ Claude Code`), the
/// branch chip when there is a branch,
/// the session chip, the subagent chip when a subagent sent the notice, the
/// agents badge while subagents work in the session, then the button that
/// opens the session's app, and the age. Which agents work is the next line
/// (``AgentsLine``): their names do not fit here.
///
/// It never wraps or breaks a word. When the line is too narrow it drops
/// detail in a fixed order, so the project name stays readable as long as
/// possible: first the branch chip, then the app's name on the button (the
/// arrow stays, the name moves to the tooltip) and the subagent chip, then
/// the source chip. Only the last layout lets the project name truncate, and
/// has no mark.
struct SessionPlaceRow: View {
    let projectName: String
    /// The repository root the session works in; `nil` outside git.
    var projectRoot: String?
    let branch: String?
    let sessionTag: String
    let sessionID: String
    /// The agent tool the notice comes from; `nil` shows no source chip.
    var source: EventSource?
    /// The subagent the notice comes from; `nil` for the main agent.
    var agent: RunningSubagents.Label?
    /// The session's working subagents; `nil` when there are none.
    var agents: RunningSubagents.Badge?
    /// The app the session runs in; `nil` hides the button.
    let hostAppName: String?
    let since: Date
    let onOpen: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            ViewThatFits(in: .horizontal) {
                line(showsBranch: true, namesApp: true, showsSource: true, truncatesProject: false)
                line(showsBranch: false, namesApp: true, showsSource: true, truncatesProject: false)
                line(showsBranch: false, namesApp: false, showsSource: true, truncatesProject: false)
                line(showsBranch: false, namesApp: false, showsSource: false, truncatesProject: false)
                line(showsBranch: false, namesApp: false, showsSource: false, truncatesProject: true)
            }
            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                Text(CardHeader.age(from: since, to: timeline.date))
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.ink(0.4))
                    .fixedSize()
            }
            .hoverLabel("At \(CardHeader.clock(since))")
        }
    }

    /// `Project unibrow in ~/code/unibrow`, or just the name outside git.
    static func projectLabel(name: String, root: String?) -> String {
        guard let root else { return "Project \(name)" }
        return "Project \(name) in \((root as NSString).abbreviatingWithTildeInPath)"
    }

    private func line(showsBranch: Bool, namesApp: Bool, showsSource: Bool, truncatesProject: Bool) -> some View {
        HStack(spacing: 6) {
            if !truncatesProject {
                ProjectMark(projectRoot: projectRoot)
                    .foregroundStyle(.ink(0.55))
            }
            Text(projectName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.ink(0.9))
                .lineLimit(1)
                .fixedSize(horizontal: !truncatesProject, vertical: false)
                .hoverLabel(Self.projectLabel(name: projectName, root: projectRoot))
            if showsSource, let source {
                SourceChip(source: source)
            }
            if showsBranch, let branch {
                Chip(text: Chip.shortened(branch), symbol: "arrow.triangle.branch")
                    .hoverLabel(Chip.branchLabel(branch))
            }
            Chip(text: sessionTag, symbol: "terminal")
                .hoverLabel(Chip.sessionLabel(sessionID))
            if namesApp, let agent {
                Chip(text: Chip.subagent(agent), symbol: "person.2")
                    .hoverLabel(Chip.subagentHelp(agent).replacingOccurrences(of: "Asked by", with: "From"))
                    .accessibilityLabel("Subagent \(agent.title)")
            }
            if let agents {
                Chip(text: agents.count, symbol: "person.3")
                    .hoverLabel(agents.help)
            }
            Spacer(minLength: 4)
            if let hostAppName {
                Button(action: onOpen) {
                    HStack(spacing: 3) {
                        if namesApp { Text(hostAppName) }
                        Image(systemName: "arrow.up.forward").imageScale(.small)
                    }
                }
                .buttonStyle(.pill(.quiet))
                .hoverLabel("Open the session in \(hostAppName)")
                .accessibilityLabel("Open the session in \(hostAppName)")
            }
        }
    }
}

/// Who works in the session, under its first line (whose badge says how
/// many): `Site designer · Promo video (waiting on 1 shell)`. One line; a
/// long list ends in `…`, and the help text has every agent with its type.
struct AgentsLine: View {
    let agents: RunningSubagents.Badge

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.turn.down.right")
                .font(.system(size: 8, weight: .semibold))
            Text(agents.names)
                .font(.system(size: 10, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .foregroundStyle(.ink(0.55))
        .hoverLabel(agents.help)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(agents.help)
    }
}

/// An update's working agents, then its background tasks, one per row under its blue line:
/// `↳ >_ Bash  Wait two minutes   ✻ 1m` for a task,
/// `↳ 🤖 general-purpose  Notch states audit   ✻ 4m`. A running agent has
/// the working mark; one that waits on a shell says so instead.
/// At most `maxShown` rows, then `+N more`; every agent is in the hover label.
struct SubagentRows: View {
    let rows: [RunningSubagents.Row]

    static let maxShown = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(rows.prefix(Self.maxShown)) { row in
                SubagentRow(row: row)
            }
            if rows.count > Self.maxShown {
                Text(Self.more(rows.count))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.ink(0.4))
                    .padding(.leading, 12)
            }
        }
    }

    /// `+3 more`.
    static func more(_ count: Int) -> String { "+\(count - maxShown) more" }
}

private struct SubagentRow: View {
    let row: RunningSubagents.Row
    @Environment(\.notchMarks) private var marks

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.turn.down.right")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.ink(0.45))
            Group {
                if row.kind == .task { TerminalGlyph() } else { RobotGlyph() }
            }
            .foregroundStyle(.ink(0.55))
            Text(row.name)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.ink(0.8))
                .lineLimit(1)
                .fixedSize()
            if let description = row.description {
                Text(description)
                    .font(.system(size: 11))
                    .foregroundStyle(.ink(0.5))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 4)
            if let note = row.waitingNote {
                Text(note)
                    .font(.system(size: 10))
                    .foregroundStyle(.ink(0.4))
                    .lineLimit(1)
                    .fixedSize()
            } else {
                MarkView(mark: marks[.working], isActive: true)
            }
            SubagentAge(startedAt: row.startedAt)
        }
        .hoverLabel(SubagentRows.label(row))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SubagentRows.label(row))
    }
}

/// How long a row's work runs, at the right edge of a column as wide as the widest age, known or not: the marks
/// before it stand one under the other.
struct SubagentAge: View {
    let startedAt: Date?

    var body: some View {
        ZStack(alignment: .trailing) {
            ForEach(["now", "59m", "23h"], id: \.self) { Text($0).hidden() }
            if let startedAt {
                TimelineView(.periodic(from: .now, by: 30)) { timeline in
                    Text(CardHeader.age(from: startedAt, to: timeline.date))
                }
            }
        }
        .font(.system(size: 10, weight: .medium, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(.ink(0.4))
        .lineLimit(1)
        .fixedSize()
    }
}

extension SubagentRows {
    /// `Subagent general-purpose #2: Notch states audit, working since 17:03:12`;
    /// for a task `Background Bash: Wait two minutes` and its command on the next line.
    static func label(_ row: RunningSubagents.Row) -> String {
        if row.kind == .task {
            let what = row.description.map { "Background \(row.name): \($0)" } ?? "Background \(row.name)"
            let command = row.command.flatMap { $0 == row.description ? nil : "\n$ \($0)" } ?? ""
            let since = row.startedAt.map { "\nRunning since \(CardHeader.clock($0))" } ?? ""
            return what + command + since
        }
        let who = row.description.map { "Subagent \(row.name): \($0)" } ?? "Subagent \(row.name)"
        let state = row.waitingNote ?? row.startedAt.map { "working since \(CardHeader.clock($0))" } ?? "working"
        return "\(who), \(state)"
    }
}

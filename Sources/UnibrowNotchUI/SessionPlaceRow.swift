import SwiftUI
import UnibrowCore

/// The first line of an alert, update or finished row, the same for all
/// three: the project's mark (GitHub's for a repository whose `origin` is
/// there, else a folder) and name, the branch chip when there is a branch,
/// the session chip, the subagent chip when a subagent sent the notice, the
/// agents badge while subagents work in the session, then the button that
/// opens the session's app, and the age. Which agents work is the next line
/// (``AgentsLine``): their names do not fit here.
///
/// It never wraps or breaks a word. When the line is too narrow it drops
/// detail in a fixed order, so the project name stays readable as long as
/// possible: first the branch chip, then the app's name on the button (the
/// arrow stays, the name moves to the tooltip) and the subagent chip. Only
/// the last layout lets the project name truncate, and has no mark.
struct SessionPlaceRow: View {
    let projectName: String
    /// The repository root the session works in; `nil` outside git.
    var projectRoot: String?
    let branch: String?
    let sessionTag: String
    let sessionID: String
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
                line(showsBranch: true, namesApp: true, truncatesProject: false)
                line(showsBranch: false, namesApp: true, truncatesProject: false)
                line(showsBranch: false, namesApp: false, truncatesProject: false)
                line(showsBranch: false, namesApp: false, truncatesProject: true)
            }
            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                Text(CardHeader.age(from: since, to: timeline.date))
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.4))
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

    private func line(showsBranch: Bool, namesApp: Bool, truncatesProject: Bool) -> some View {
        HStack(spacing: 6) {
            if !truncatesProject {
                ProjectMark(projectRoot: projectRoot)
                    .foregroundStyle(.white.opacity(0.55))
            }
            Text(projectName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
                .fixedSize(horizontal: !truncatesProject, vertical: false)
                .hoverLabel(Self.projectLabel(name: projectName, root: projectRoot))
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
        .foregroundStyle(.white.opacity(0.55))
        .hoverLabel(agents.help)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(agents.help)
    }
}

import AppKit
import SwiftUI
import UnibrowCore

/// Sessions that need the user without a request to answer: a turn that
/// stopped on an API error, or a background agent waiting for input. A
/// session's failures share one row ("3 agents failed") that unfolds to a
/// line per agent. A click opens the session's window.
struct AlertSection: View {
    let model: any NotchHost

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(model.alerts.rows) { row in
                Group {
                    switch row {
                    case .failures(let alerts) where alerts.count > 1:
                        FailedAgentsRow(
                            alerts: alerts,
                            agents: model.subagents.badge(sessionID: row.newest.sessionID),
                            label: label,
                            onOpen: { model.open($0) },
                            onDismiss: { model.dismiss($0) }
                        )
                    default:
                        AlertRow(
                            alert: row.newest,
                            agents: model.subagents.badge(sessionID: row.newest.sessionID),
                            agent: label(row.newest),
                            onOpen: { model.open([row.newest]) },
                            onDismiss: { model.dismiss([row.newest]) }
                        )
                    }
                }
                .transition(.opacity)
            }
        }
    }

    /// The subagent an alert comes from; `nil` for the main agent.
    private func label(_ alert: SessionAlert) -> RunningSubagents.Label? {
        model.subagents.label(sessionID: alert.sessionID, agentID: alert.agentID, agentType: alert.agentType)
    }
}

/// Several agents of one session failed: one red row with how many, which
/// unfolds to a line per agent, each with its own open and dismiss.
struct FailedAgentsRow: View {
    /// The session's failures, newest first; more than one.
    let alerts: [SessionAlert]
    let agents: RunningSubagents.Badge?
    let label: (SessionAlert) -> RunningSubagents.Label?
    let onOpen: ([SessionAlert]) -> Void
    let onDismiss: ([SessionAlert]) -> Void

    @State private var isHovered = false
    @State private var isExpanded: Bool

    init(
        alerts: [SessionAlert], agents: RunningSubagents.Badge?, label: @escaping (SessionAlert) -> RunningSubagents.Label?,
        expanded: Bool = false, onOpen: @escaping ([SessionAlert]) -> Void, onDismiss: @escaping ([SessionAlert]) -> Void
    ) {
        self.alerts = alerts
        self.agents = agents
        self.label = label
        self.onOpen = onOpen
        self.onDismiss = onDismiss
        _isExpanded = State(initialValue: expanded)
    }

    private var newest: SessionAlert { alerts[0] }

    private var hostApp: NSRunningApplication? {
        alerts.lazy.compactMap(\.hostPID).first.flatMap { NSRunningApplication(processIdentifier: $0) }
    }

    /// `Rate limit reached`, or each distinct reason once.
    private var reasons: String {
        var seen: [String] = []
        for title in alerts.compactMap(\.failureTitle) where !seen.contains(title) { seen.append(title) }
        return seen.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            RowMark(slot: NotchArtwork.Slot(newest), hoverText: NotchArtwork.Slot.hoverText(failures: alerts))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                SessionPlaceRow(
                    projectName: newest.projectName, projectRoot: newest.projectRoot, branch: newest.branch,
                    sessionTag: newest.sessionTag, sessionID: newest.sessionID, source: newest.source, agent: nil,
                    agents: agents, hostAppName: hostApp?.localizedName, since: newest.receivedAt,
                    onOpen: { onOpen(alerts) })
                if let agents { AgentsLine(agents: agents) }

                Text(SessionAlerts.failedHeadline(count: alerts.count))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(NotchStatus.failureRed)

                if !reasons.isEmpty {
                    Text(reasons)
                        .font(.system(size: 11))
                        .foregroundStyle(.ink(0.6))
                        .lineLimit(2)
                }

                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isExpanded.toggle() }
                } label: {
                    Label(isExpanded ? "Less" : "Agents", systemImage: isExpanded ? "chevron.up" : "chevron.down")
                        .imageScale(.small)
                }
                .buttonStyle(.pill(.quiet))

                if isExpanded {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(alerts) { alert in
                            FailedAgentLine(
                                alert: alert, agent: label(alert),
                                onOpen: { onOpen([alert]) }, onDismiss: { onDismiss([alert]) })
                        }
                    }
                }
            }

            Button { onDismiss(alerts) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
            }
            .buttonStyle(.pill(.quiet))
            .hoverLabel("Dismiss all")
            .opacity(isHovered ? 1 : 0.4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(NotchStatus.failureRed.opacity(isHovered ? 0.16 : 0.1))
        )
        .glassPlate(10)
        .contentShape(Rectangle())
        .onTapGesture { onOpen(alerts) }
        .onHover { isHovered = $0 }
    }
}

/// `🤖 Explore #2  Rate limit reached  ✕`: one failed agent of a session.
private struct FailedAgentLine: View {
    let alert: SessionAlert
    /// `nil` for the main agent.
    let agent: RunningSubagents.Label?
    let onOpen: () -> Void
    let onDismiss: () -> Void

    @State private var isHovered = false

    private var name: String { agent?.title ?? (alert.agentID == nil ? "Main agent" : "Agent") }

    var body: some View {
        HStack(spacing: 6) {
            // The main agent has no robot; its name still lines up with the others'.
            RobotGlyph().opacity(alert.agentID == nil ? 0 : 1)
            Text(name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.ink(0.85))
                .lineLimit(1)
                .truncationMode(.tail)
            Text(alert.failureTitle ?? "")
                .font(.system(size: 11))
                .foregroundStyle(.ink(0.6))
                .lineLimit(1)
            Spacer(minLength: 4)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
            }
            .buttonStyle(.pill(.quiet))
            .hoverLabel("Dismiss")
            .opacity(isHovered ? 1 : 0.4)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name): \(alert.failureTitle ?? "")")
    }
}

private struct AlertRow: View {
    let alert: SessionAlert
    let agents: RunningSubagents.Badge?
    /// The subagent the alert comes from; `nil` for the main agent.
    let agent: RunningSubagents.Label?
    let onOpen: () -> Void
    let onDismiss: () -> Void

    @State private var isHovered = false
    @State private var isShowingDetails = false

    private var hostApp: NSRunningApplication? {
        alert.hostPID.flatMap { NSRunningApplication(processIdentifier: $0) }
    }

    private var tint: Color { alert.isFailure ? NotchStatus.failureRed : .orange }

    private var details: String? {
        if case .stopFailure(_, let details) = alert.kind { details } else { nil }
    }

    /// The failure's hint, or the agent's own message.
    private var subtitle: String? {
        switch alert.kind {
        case .stopFailure(let error, _): error.hint
        case .needsInput(let title, let message):
            [title, message].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            RowMark(slot: NotchArtwork.Slot(alert))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                SessionPlaceRow(
                    projectName: alert.projectName, projectRoot: alert.projectRoot, branch: alert.branch,
                    sessionTag: alert.sessionTag, sessionID: alert.sessionID, source: alert.source, agent: agent, agents: agents, hostAppName: hostApp?.localizedName,
                    since: alert.receivedAt, onOpen: onOpen)
                if let agents { AgentsLine(agents: agents) }

                Text(alert.headline)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tint)
                    .fixedSize(horizontal: false, vertical: true)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.ink(0.6))
                        .lineLimit(isShowingDetails ? nil : 2)
                }

                if let details {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { isShowingDetails.toggle() }
                    } label: {
                        Label(isShowingDetails ? "Less" : "Details", systemImage: isShowingDetails ? "chevron.up" : "chevron.down")
                            .imageScale(.small)
                    }
                    .buttonStyle(.pill(.quiet))

                    if isShowingDetails {
                        ScrollView(.vertical) {
                            Text(details)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.ink(0.8))
                                .textSelection(.enabled)
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 140)
                        .fixedSize(horizontal: false, vertical: true)
                        .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
            }
            .buttonStyle(.pill(.quiet))
            .hoverLabel("Dismiss")
            .opacity(isHovered ? 1 : 0.4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tint.opacity(isHovered ? 0.16 : 0.1))
        )
        .glassPlate(10)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .onHover { isHovered = $0 }
    }
}

import AppKit
import SwiftUI
import UnibrowCore

/// What every card needs to know about its request besides the tool itself.
struct RequestContext {
    let request: PendingRequest
    /// The subagent that asks; `nil` when the main agent does.
    var agent: RunningSubagents.Label?
    let bringToFront: () -> Void

    var hostApp: NSRunningApplication? {
        request.hostPID.flatMap { NSRunningApplication(processIdentifier: $0) }
    }

    /// "Cursor", "iTerm2", "PyCharm"… or a generic fallback.
    var hostAppName: String {
        hostApp?.localizedName ?? "Terminal"
    }
}

/// Shared card header, two rows: the artwork's drawing, the title, the
/// subagent that asks (``SubagentAttribution``), host app and age; then,
/// from the card's left edge like the body, the tool as the first chip
/// before branch and session.
struct CardHeader: View {
    let context: RequestContext
    let symbol: String
    let title: String

    /// Hovering `↳ type` shows the subagent's whole task over the chips.
    /// `.help` would not: the notch is a non-activating panel, and AppKit
    /// draws tooltips only for the active app.
    @State private var showsAgentTask: Bool

    init(context: RequestContext, symbol: String, title: String, showsAgentTask: Bool = false) {
        self.context = context
        self.symbol = symbol
        self.title = title
        _showsAgentTask = State(initialValue: showsAgentTask)
    }

    var body: some View {
        // Every row after the first starts at the card's left edge, like
        // the card's body below it: one edge, nothing indented.
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                RowMark(slot: .request(context.request))
                titleText
                if let agent = context.agent {
                    SubagentAttribution(label: agent)
                        .onHover { showsAgentTask = $0 }
                }
                Spacer(minLength: 6)
                trailing
            }
            HStack(spacing: 6) {
                ToolChip(symbol: symbol)
                chips
            }
            // The card's whole width, so the bubble has room to be wide.
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .topLeading) {
                if showsAgentTask, let agent = context.agent {
                    SubagentTaskBubble(text: SubagentAttribution.task(agent))
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.12), value: showsAgentTask)
        }
        // The bubble may reach past the chips over the card's body.
        .zIndex(1)
    }

    private var titleText: some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white.opacity(0.9))
            .lineLimit(1)
            .layoutPriority(1)
    }

    @ViewBuilder
    private var chips: some View {
        if let branch = context.request.branch {
            Chip(text: Chip.shortened(branch), symbol: "arrow.triangle.branch")
                .help("Git branch \(branch)")
        }
        // The start of the Claude Code session ID: the same on every card
        // that comes from one terminal, different across terminals.
        Chip(text: context.request.sessionTag, symbol: "terminal")
            .help("Claude Code session \(context.request.sessionID)")
    }

    @ViewBuilder
    private var trailing: some View {
        if let app = context.hostApp, let name = app.localizedName {
            Button(action: context.bringToFront) {
                HStack(spacing: 3) {
                    Text(name)
                    Image(systemName: "arrow.up.forward")
                        .imageScale(.small)
                }
            }
            .buttonStyle(.pill(.quiet))
            .help("Show \(name)")
        }

        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            Text(Self.age(from: context.request.receivedAt, to: timeline.date))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.4))
        }
    }

    /// `now`, `12s`, `3m`, `1h`.
    static func age(from start: Date, to end: Date) -> String {
        let seconds = max(0, Int(end.timeIntervalSince(start)))
        switch seconds {
        case ..<3: return "now"
        case ..<60: return "\(seconds)s"
        case ..<3600: return "\(seconds / 60)m"
        default: return "\(seconds / 3600)h"
        }
    }
}

/// Who asks when it is a subagent, next to the tool's title, the way the
/// session rows' ``AgentsLine`` names working agents: `↳ video-producer`.
/// The type says who it is at a glance; the task and number are in the
/// help. A card from the main agent has none, so its absence means "main".
struct SubagentAttribution: View {
    let label: RunningSubagents.Label

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.turn.down.right")
                .font(.system(size: 8, weight: .semibold))
            Text(Self.text(label))
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .foregroundStyle(.white.opacity(0.55))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.task(label))
    }

    /// What the hover shows: `Subagent Explore #2: Notch test subagent 2`.
    static func task(_ label: RunningSubagents.Label) -> String {
        guard let description = label.description else { return "Subagent \(label.name)" }
        return "Subagent \(label.name): \(description)"
    }

    /// Types that say nothing about the job; their task names them instead.
    static let genericTypes: Set<String> = ["general-purpose", "claude"]

    /// `video-producer`, `reviewer #2`; for a generic type the task when it
    /// is known, `Site 2.0 designer, round 4`, else `general-purpose #2`.
    static func text(_ label: RunningSubagents.Label) -> String {
        if genericTypes.contains(label.type), let description = label.description {
            return Chip.shortened(description, limit: 26)
        }
        return "\(Chip.shortened(label.type))\(label.numberSuffix)"
    }
}

/// The subagent's whole task, drawn by the card itself on hover.
struct SubagentTaskBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white.opacity(0.9))
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color(white: 0.2), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white.opacity(0.1)))
            .shadow(color: .black.opacity(0.5), radius: 6, y: 2)
            .allowsHitTesting(false)
    }
}

struct Chip: View {
    let text: String
    let symbol: String?
    var color: Color = .white.opacity(0.55)

    var body: some View {
        HStack(spacing: 3) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 8, weight: .semibold))
            }
            Text(text)
                .lineLimit(1)
        }
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(color)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(.white.opacity(0.08), in: Capsule())
        .fixedSize()
    }

    /// The subagent's task when it is known, `Site 2.0 designer, round 4`;
    /// else `subagent: general-purpose #2`, where only the type is shortened:
    /// the word and the number always show whole. A task takes the room the
    /// longest type chip takes.
    static func subagent(_ label: RunningSubagents.Label) -> String {
        if let description = label.description { return shortened(description, limit: 26) }
        return "subagent: \(shortened(label.type))\(label.numberSuffix)"
    }

    /// `Asked by the subagent “Site 2.0 designer, round 4” (designer #2)`:
    /// the whole task, with the type and number the chip has no room for.
    static func subagentHelp(_ label: RunningSubagents.Label) -> String {
        guard let description = label.description else { return "Asked by the subagent \(label.name)" }
        return "Asked by the subagent “\(description)” (\(label.name))"
    }

    /// Keeps chips compact: `feature/payment-retries` → `feature/p…nt-retries`.
    static func shortened(_ text: String, limit: Int = 20) -> String {
        guard text.count > limit else { return text }
        let head = (limit - 1) / 2
        return "\(text.prefix(head))…\(text.suffix(limit - 1 - head))"
    }
}

/// The rounded container every card sits in.
struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(12)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(0.06))
            )
    }
}

extension View {
    func cardBackground() -> some View { modifier(CardBackground()) }
}

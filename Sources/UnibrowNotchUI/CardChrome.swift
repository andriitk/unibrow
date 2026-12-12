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
/// before branch and session. Every part says what it is on hover
/// (``View/hoverLabel(_:)``).
struct CardHeader: View {
    let context: RequestContext
    let symbol: String
    let title: String
    /// What the tool chip says on hover; `nil`: Claude Code wants to use `title`.
    var toolLabel: String?

    var body: some View {
        // Every row after the first starts at the card's left edge, like
        // the card's body below it: one edge, nothing indented.
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                RowMark(slot: .request(context.request))
                titleText
                if let agent = context.agent {
                    SubagentAttribution(label: agent)
                        .hoverLabel(SubagentAttribution.task(agent))
                }
                Spacer(minLength: 6)
                trailing
            }
            HStack(spacing: 6) {
                ToolChip(symbol: symbol)
                    .hoverLabel(toolLabel ?? "Claude Code wants to use \(title)")
                chips
            }
        }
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
        SourceChip(source: context.request.source)
        if let branch = context.request.branch {
            Chip(text: Chip.shortened(branch), symbol: "arrow.triangle.branch")
                .hoverLabel(Chip.branchLabel(branch))
        }
        // The start of the Claude Code session ID: the same on every card
        // that comes from one terminal, different across terminals.
        Chip(text: context.request.sessionTag, symbol: "terminal")
            .hoverLabel(Chip.sessionLabel(context.request.sessionID))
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
            .hoverLabel("Bring \(name), where this session runs, to the front")
        }

        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            Text(Self.age(from: context.request.receivedAt, to: timeline.date))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.4))
        }
        .hoverLabel("Asked at \(Self.clock(context.request.receivedAt))")
    }

    /// `17:03:12` in the user's own time format.
    static func clock(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .standard)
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
/// session rows' ``AgentsLine`` names working agents: `↳ 🤖 video-producer`,
/// the robot (``RobotGlyph``) saying it is an agent, not a person or a tool.
/// The type says who it is at a glance; the task and number are in its
/// hover label. A card from the main agent has none, so its absence means "main".
struct SubagentAttribution: View {
    let label: RunningSubagents.Label

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.turn.down.right")
                .font(.system(size: 8, weight: .semibold))
            RobotGlyph()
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

    /// `Git branch: feature/payment-retries`.
    static func branchLabel(_ branch: String) -> String { "Git branch: \(branch)" }

    /// The whole session ID and why the short tag is worth reading.
    static func sessionLabel(_ sessionID: String) -> String {
        "Claude Code session \(sessionID). Cards with the same tag come from the same session."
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

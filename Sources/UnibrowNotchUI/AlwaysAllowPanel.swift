import SwiftUI
import UnibrowCore

/// "Always" on a card: opens what can be allowed for good, never grants anything itself.
struct AlwaysButton: View {
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 4) {
                Text("Always")
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .opacity(0.6)
            }
        }
        .buttonStyle(.pill(.secondary))
        .hoverLabel(isOpen ? "Close without allowing anything" : "Choose what Claude may do without asking again")
        .accessibilityLabel("Always allow")
        .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
    }
}

/// What "Always" offers (``AlwaysAllow``), each choice with its words, its rule and for how long. The click that
/// grants is here, next to what it grants.
struct AlwaysAllowPanel: View {
    let choices: [AlwaysAllow.Choice]
    let onGrant: (PermissionGrant) -> Void

    @Environment(\.revealInList) private var reveal
    @Namespace private var panel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Allow now, and don’t ask again for")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.55))
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(choices.enumerated()), id: \.offset) { index, choice in
                if index > 0 { Divider().overlay(.white.opacity(0.06)) }
                ChoiceRow(choice: choice, onGrant: onGrant)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        // A little taller than the panel: the list fades out at its bottom edge.
        .background { Color.clear.padding(.bottom, -40).id(panel) }
        .task {
            // Once the list has grown by this panel.
            try? await Task.sleep(for: .milliseconds(60))
            if !Task.isCancelled { reveal(panel) }
        }
    }
}

private struct ChoiceRow: View {
    let choice: AlwaysAllow.Choice
    let onGrant: (PermissionGrant) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(choice.permissions.enumerated()), id: \.offset) { index, permission in
                if index == 0 {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        title(permission)
                        Spacer(minLength: 0)
                        ForEach(choice.scopes, id: \.self, content: button)
                    }
                } else {
                    title(permission)
                        .padding(.top, 3)
                }
                if let detail = permission.detail {
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                        .fixedSize(horizontal: false, vertical: true)
                }
                RuleText(rule: permission.rule)
            }
        }
    }

    private func title(_ permission: AlwaysAllow.Permission) -> some View {
        Text(permission.title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(permission.isBroad ? Color.orange : .white.opacity(0.9))
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func button(_ scope: AlwaysAllow.Scope) -> some View {
        if let grant = choice.grant(for: scope) {
            Button(scope.label) { onGrant(grant) }
                .buttonStyle(.pill(.secondary))
                .hoverLabel(scope.help)
                .accessibilityLabel("\(scope.label): \(spoken)")
        }
    }

    /// Everything the button grants, for VoiceOver, which reads the button without the text beside it.
    private var spoken: String {
        choice.permissions
            .map { [$0.title, $0.detail, $0.rule].compactMap(\.self).joined(separator: ", ") }
            .joined(separator: "; ")
    }
}

/// The rule as Claude Code keeps it, whole: a long one scrolls, it is never cut.
private struct RuleText: View {
    let rule: String

    /// About five lines of the panel.
    private static let maxHeight: CGFloat = 76

    var body: some View {
        ScrollView(.vertical) {
            Text(rule)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white.opacity(0.75))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: Self.maxHeight)
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension AlwaysAllow.Scope {
    var label: String {
        switch self {
        case .session: "This session"
        case .project: "This project"
        }
    }

    var help: String {
        switch self {
        case .session: "Until this Claude Code session ends. Nothing is saved."
        case .project: "For you, in every session of this project. Claude Code saves it in .claude/settings.local.json."
        }
    }
}

/// Scrolls the request list just enough to show what opened in it; outside a list it does nothing.
struct RevealInList {
    var scroll: ScrollViewProxy?

    @MainActor
    func callAsFunction(_ id: Namespace.ID) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { scroll?.scrollTo(id) }
    }
}

extension EnvironmentValues {
    /// Scrolls the request list until a view in it shows.
    @Entry var revealInList = RevealInList()
    /// Draws every card's "Always" open: for renders in tests.
    @Entry var alwaysChoicesShown = false
}

import AppKit
import SwiftUI
import UnibrowCore

/// One pending permission request: what Claude wants to do, and the answers.
struct RequestCard: View {
    let context: RequestContext
    let onDecide: (PermissionChoice) -> Void
    let onSendToTerminal: () -> Void

    @State private var isShowingDetail = false
    /// The request whose "Always" was clicked: its choices are open under the buttons. An ID for the same reason
    /// as `reviewedRequestID`: an open panel carried over would put a grant for another request under the pointer.
    @State private var choosingAlwaysID: PendingRequest.ID?
    @Environment(\.alwaysChoicesShown) private var alwaysChoicesShown
    /// The request whose detail the user opened. Allow waits for it whenever
    /// the headline alone does not show the whole input. An ID, not a flag,
    /// so a review never carries over if SwiftUI reuses this view for
    /// another request.
    @State private var reviewedRequestID: PendingRequest.ID?

    private var request: PendingRequest { context.request }
    private var showsAlwaysChoices: Bool { choosingAlwaysID == request.id || alwaysChoicesShown }

    var body: some View {
        let summary = ToolSummary(toolName: request.toolName, input: request.toolInput, cwd: request.cwd)
        let review = summary.review
        let always = AlwaysAllow(request: request, home: NSHomeDirectory())
        VStack(alignment: .leading, spacing: 8) {
            CardHeader(context: context, symbol: summary.symbol, title: summary.title)

            // An input that fits is never cut; anything longer is reviewed in
            // the detail, so the headline may stay a short label. With the
            // detail open the command is read there, whole: not twice.
            if !(isShowingDetail && Self.repeatsHeadline(summary.detail)) {
                Text(summary.headline.isEmpty ? "—" : summary.headline)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.white)
                    .lineLimit(isShowingDetail || review.fitsInHeadline ? nil : 3)
                    .truncationMode(.tail)
                    .textSelection(.enabled)
                    .modifier(CommandField(isOn: Self.showsCommandField(request.toolName)))
            }

            if let caption = summary.caption, !caption.isEmpty {
                Text(caption)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(2)
            }

            if let impact = request.impact {
                ImpactSection(note: impact)
            }

            if Self.hasNotes(review) {
                ReviewNotes(review: review)
            }

            if isShowingDetail, let detail = summary.detail {
                DetailView(detail: detail)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                ForEach(summary.footnotes, id: \.self) { footnote in
                    Text(footnote)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }

            if !review.canApproveHere {
                TooLongNote(hostAppName: context.hostAppName, onSendToTerminal: onSendToTerminal)
            }

            actions(summary: summary, always: always)

            // Under the buttons, so that Allow and Deny stay where they were.
            if showsAlwaysChoices, !always.choices.isEmpty {
                AlwaysAllowPanel(choices: always.choices) { onDecide(.grant($0)) }
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cardBackground()
        .contextMenu {
            Button("Answer in \(context.hostAppName)", systemImage: "arrow.up.forward.app", action: onSendToTerminal)
            Button("Copy Details", systemImage: "doc.on.doc") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(request.toolInput.prettyString, forType: .string)
            }
        }
    }

    private static func hasNotes(_ review: ToolSummary.Review) -> Bool {
        !review.notes.isEmpty || review.isTruncated || review.hasEscapedCharacters
            || review.hasNonASCII || !review.extraKeys.isEmpty
    }

    /// The opened detail is the command or text the headline starts with.
    private static func repeatsHeadline(_ detail: ToolSummary.Detail?) -> Bool {
        if case .code = detail { return true }
        return false
    }

    /// "Show full command (6 lines)": how much there is to read, on the button that shows it.
    static func showLabel(noun: String, review: ToolSummary.Review) -> String {
        review.isMultiLine ? "Show full \(noun) (\(review.lineCount) lines)" : "Show full \(noun)"
    }

    private func actions(summary: ToolSummary, always: AlwaysAllow) -> some View {
        let review = summary.review
        let mustReview = review.requiresExpanding && reviewedRequestID != request.id
        let noun = review.extraKeys.isEmpty ? Self.noun(for: request.toolName) : "input"
        // Allow is never gated: the notes and "Show full …" make hidden content
        // visible, and the user decides whether to open it.
        let allowHelp = !review.canApproveHere
            ? "Too long to show here in full. Open it in \(context.hostAppName) to read all of it."
            : mustReview ? "Not all of the \(noun) is shown; open it to check" : nil
        return HStack(spacing: 6) {
            if summary.detail != nil {
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        isShowingDetail.toggle()
                        if isShowingDetail { reviewedRequestID = request.id }
                    }
                } label: {
                    Label(
                        isShowingDetail ? "Less" : mustReview ? Self.showLabel(noun: noun, review: review) : "Details",
                        systemImage: isShowingDetail ? "chevron.up" : "chevron.down"
                    )
                    .imageScale(.small)
                }
                .buttonStyle(.pill(mustReview ? .secondary : .quiet))
            }

            Spacer(minLength: 0)

            Button(request.isPlanApproval ? "Keep Planning" : "Deny") { onDecide(.deny) }
                .buttonStyle(.pill(.destructive))
                .hoverLabel(request.isPlanApproval ? "Reject the plan and keep planning" : "Refuse this tool call")

            if request.isPlanApproval {
                if !request.suggestions.isEmpty {
                    Button("Always") { onDecide(.allowAlways) }
                        .buttonStyle(.pill(.secondary))
                        .hoverLabel("Allow and don't ask again for this kind of call")
                }
            } else if !always.choices.isEmpty {
                AlwaysButton(isOpen: showsAlwaysChoices) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        choosingAlwaysID = choosingAlwaysID == request.id ? nil : request.id
                    }
                }
            }

            Button(request.isPlanApproval ? "Approve" : "Allow") { onDecide(.allow) }
                .buttonStyle(.pill(.primary))
                .hoverLabel(allowHelp ?? (request.isPlanApproval ? "Approve the plan and start working" : "Run this tool call once"))
        }
    }

    /// A command is read in its own inset field, like a line in a terminal.
    static func showsCommandField(_ toolName: String) -> Bool { noun(for: toolName) == "command" }

    /// What "Show full …" reveals.
    static func noun(for toolName: String) -> String {
        switch toolName {
        case "Bash": "command"
        case "Edit", "MultiEdit": "change"
        case "Write", "NotebookEdit": "content"
        case "ExitPlanMode": "plan"
        default: "input"
        }
    }
}

// MARK: - Command field

/// The command inside a subtle inset: rounded, a little lighter than the card.
private struct CommandField: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            content
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(.white.opacity(0.07))
                )
        } else {
            content
        }
    }
}

// MARK: - Impact

/// What a risky command would affect, looked up by the relay. Information
/// only: it changes nothing about Allow.
private struct ImpactSection: View {
    let note: ImpactNote

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Label("Impact", systemImage: "scope")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.orange)
                .fixedSize()
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(note.lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(2)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

// MARK: - Review notes

/// Says why Allow waits: how much there is and whether anything is hidden.
private struct ReviewNotes: View {
    let review: ToolSummary.Review

    var body: some View {
        // One row when it fits, otherwise one chip per line: never clipped.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { chips }
            VStack(alignment: .leading, spacing: 4) { chips }
        }
    }

    @ViewBuilder
    private var chips: some View {
        // What the card knows, in words.
        ForEach(review.notes, id: \.text) { note in
            Chip(
                text: note.text, symbol: note.isWarning ? "exclamationmark.shield" : "info.circle",
                color: note.isWarning ? .orange : .white.opacity(0.55))
        }
        // What it does not know, by name: a field of a newer Claude Code must not pass unseen.
        ForEach(review.flaggedKeys, id: \.self) { key in
            Chip(text: "Sets \(key)", symbol: "exclamationmark.shield", color: .orange)
                .hoverLabel("This request sets \(key). Open it to see the value.")
        }
        let others = review.extraKeys.filter { !review.flaggedKeys.contains($0) }
        if !others.isEmpty {
            Chip(text: Self.alsoSets(others), symbol: "plus.circle")
                .hoverLabel("Open the request to see: " + others.joined(separator: ", "))
        }
        if review.isTruncated {
            Chip(text: "\(review.hiddenCharacters) characters not shown", symbol: "scissors")
        }
        if review.hasNonASCII {
            Chip(text: "non-ASCII characters", symbol: "character", color: .orange)
                .hoverLabel("The command contains characters outside ASCII, which can look like others")
        }
        if review.hasEscapedCharacters {
            Chip(text: "hidden characters shown escaped", symbol: "exclamationmark.triangle", color: .orange)
                .hoverLabel("Control, bidi or invisible characters appear as \\r, \\u{…}")
        }
    }
}

extension ReviewNotes {
    /// "Also sets: mode" for one or two fields, "Also sets 3 other fields" for more.
    static func alsoSets(_ keys: [String]) -> String {
        keys.count <= 2 ? "Also sets: " + keys.joined(separator: ", ") : "Also sets \(keys.count) other fields"
    }
}

/// The detail was cut for display, so only the terminal can show all of it.
private struct TooLongNote: View {
    let hostAppName: String
    let onSendToTerminal: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text("Too long to show here in full.")
                .foregroundStyle(.white.opacity(0.7))
            Spacer(minLength: 0)
            Button("Answer in \(hostAppName)", action: onSendToTerminal)
                .buttonStyle(.pill(.quiet))
        }
        .font(.system(size: 11))
    }
}

// MARK: - Detail

private struct DetailView: View {
    let detail: ToolSummary.Detail

    var body: some View {
        // Long lines wrap: the whole command is read by scrolling down only.
        ScrollView(.vertical) {
            content
                .font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: 220)
        .fixedSize(horizontal: false, vertical: true)
        .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    @ViewBuilder
    private var content: some View {
        switch detail {
        case .code(let text), .text(let text):
            Text(text)
                .foregroundStyle(.white.opacity(0.85))
        case .diff(let removed, let added):
            VStack(alignment: .leading, spacing: 0) {
                DiffLines(text: removed, sign: "−", color: .red)
                DiffLines(text: added, sign: "+", color: .green)
            }
        }
    }
}

private struct DiffLines: View {
    let text: String
    let sign: String
    let color: Color

    var body: some View {
        if !text.isEmpty {
            Text(
                text.split(separator: "\n", omittingEmptySubsequences: false)
                    .map { "\(sign) \($0)" }
                    .joined(separator: "\n")
            )
            .foregroundStyle(color.opacity(0.9))
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color.opacity(0.12))
        }
    }
}

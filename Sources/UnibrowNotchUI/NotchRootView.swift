public import SwiftUI
import UnibrowCore

/// Coordinate space of the panel canvas, used to report the island frame.
private let canvasSpace = "unibrow.canvas"

/// The whole island: grows out of the notch, shows a pending count, peeks at
/// new requests and expands into the request list on hover.
///
/// The host puts it in a panel at the top of the screen, keeps `island`
/// current (notch size, hover) and sets `\.beginTyping` so text fields can
/// take the keyboard.
public struct NotchRootView: View {
    let model: any NotchHost
    let island: IslandState

    public init(model: any NotchHost, island: IslandState) {
        self.model = model
        self.island = island
    }

    private enum Metrics {
        static let shoulder: CGFloat = 6
        static let peekWidth: CGFloat = 380
        static let expandedWidth: CGFloat = 500
    }

    private var mode: IslandMode { model.islandMode(isExpanded: island.isExpanded) }

    @Environment(\.notchArtwork) private var artwork
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var look: IslandLook {
        IslandLook.shown(island.look, mode: mode, reduceTransparency: reduceTransparency)
    }

    /// A wing's width, set by the artwork.
    private var wing: CGFloat { artwork.wingWidth }

    /// On a Mac with a Dynamic Island the island is a pill under the top edge, rounded all round;
    /// under a notch it hangs from the edge, with shoulders where it meets the menu bar.
    private var floats: Bool { island.cutout == .island }
    private var shoulder: CGFloat { floats ? 0 : Metrics.shoulder }

    private var width: CGFloat {
        let notch = island.notchSize.width
        switch mode {
        case .hidden: return notch
        case .compact: return notch + 2 * wing
        case .peek:
            // Wider only when a status label would not fit beside the camera.
            let strip = StatusStrip.minWidth(model.statusStrip, gap: notch)
            return max(notch + 2 * wing, Metrics.peekWidth, strip + 2 * shoulder)
        case .expanded: return max(notch + 2 * wing, Metrics.expandedWidth)
        }
    }

    public var body: some View {
        island(content)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .coordinateSpace(.named(canvasSpace))
            .environment(\.colorScheme, .dark)
            .environment(\.notchMarks, island.marks)
            .animation(.spring(response: 0.38, dampingFraction: 0.8), value: mode)
            .animation(.spring(response: 0.32, dampingFraction: 0.85), value: model.queue.count)
            .animation(.spring(response: 0.32, dampingFraction: 0.85), value: model.finished.count)
            .animation(.spring(response: 0.32, dampingFraction: 0.85), value: model.alerts.count)
            // A peek may need another width when its labels change without any count above changing.
            .animation(.spring(response: 0.32, dampingFraction: 0.85), value: mode == .peek ? width : 0)
    }

    private func island(_ content: some View) -> some View {
        let radius: CGFloat =
            mode == .expanded ? 22 : (mode == .peek ? 18 : (floats ? island.bandHeight / 2 : island.notchSize.height / 2.4))
        let shape = floats
            ? AnyShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            : AnyShape(IslandShape(shoulderRadius: shoulder, bottomRadius: radius))

        return content
            // Hover labels are drawn over the content, inside the island's shape.
            .hoverLabelHost()
            .frame(width: width - 2 * shoulder)
            .padding(.horizontal, shoulder)
            .environment(\.islandLook, look)
            .background { IslandGround(shape: shape, look: look, bandHeight: island.bandHeight) }
            .clipShape(shape)
            // Glass brings its own; through it, this one would fall from every word.
            .shadow(color: .black.opacity(mode == .expanded && look == .black ? 0.45 : 0), radius: 18, y: 8)
            .opacity(mode == .hidden ? 0 : 1)
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named(canvasSpace))
            } action: { frame in
                island.islandFrame = frame
            }
            .onChange(of: mode == .hidden) { _, hidden in
                if hidden { island.isExpanded = false }
            }
            .padding(.top, floats ? ScreenCutout.islandTopGap : 0)
    }

    @ViewBuilder
    private var content: some View {
        VStack(spacing: 0) {
            wings
                .frame(height: island.bandHeight)

            switch mode {
            case .peek:
                Group {
                    switch model.peek {
                    case .request(let request):
                        PeekRow(request: request)
                    case .alert(let alert):
                        AlertPeekRow(alert: alert)
                    case .finished(let notice):
                        FinishedPeekRow(notice: notice)
                    case nil:
                        EmptyView()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .transition(.opacity.combined(with: .move(edge: .top)))
            case .expanded:
                RequestListView(model: model)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            case .hidden, .compact:
                EmptyView()
            }
        }
    }

    /// The strips left and right of the camera housing. At rest: the
    /// artwork's drawing on the left, the indicator on the right (the ears).
    /// Open, and while an arrival peeks: the status strip says in words what
    /// the list holds. `IslandMode.band` says which; they fade into each other.
    /// When the list opens, the ears leave only once the island has started to
    /// grow, so nothing changes under the pointer before the wider shape is
    /// there. A peek has no pointer, and its row brings a drawing of its own,
    /// so the ears leave at once. The words come in after the ears either way.
    ///
    /// Hidden, the band holds nothing: the first arrival puts in the ears
    /// already invisible, so they cannot flash before the words.
    private var wings: some View {
        let words = mode.band == .status
        let expanded = mode == .expanded
        return ZStack {
            if mode.band != .empty {
                ears
                    // Only the fade has its own curve; in a peek the ears move with the island's edge.
                    .animation(words ? .easeOut(duration: 0.16).delay(expanded ? 0.1 : 0) : .easeOut(duration: 0.2).delay(0.12)) {
                        $0.opacity(words ? 0 : 1)
                    }
                    // Opening and closing the list, their place keeps to the fade.
                    .animation(expanded ? .easeOut(duration: 0.16).delay(0.1) : .easeOut(duration: 0.2).delay(0.12), value: expanded)
                    .accessibilityHidden(words)
            }
        }
        .frame(maxWidth: .infinity)
        .overlay {
            StatusStrip(items: model.statusStrip, gap: island.notchSize.width, isActive: words)
                // The labels change in place, never with the list's springs: a label removed in an
                // animated update (two kinds became one) stayed behind as a faint ghost in the band.
                .transaction(value: model.statusStrip) { $0.animation = nil }
                // They come in where they stay. From a peek to the list they are already there, and
                // move out with the island's edge.
                .transaction(value: words) { $0.animation = nil }
                .opacity(words ? 1 : 0)
                .animation(words ? .easeOut(duration: 0.2).delay(0.2) : .easeOut(duration: 0.1), value: words)
                .accessibilityHidden(!words)
        }
    }

    private var ears: some View {
        HStack(spacing: 0) {
            Group {
                if let indicator = model.indicator {
                    artwork.draw(.wing(indicator, expanded: mode == .expanded))
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 12)

            Spacer(minLength: island.notchSize.width)

            Group {
                if let indicator = model.indicator {
                    IndicatorBadge(
                        item: NotchStatusItem(status: indicator.status, count: model.statusCounts[indicator.status] ?? 0),
                        isActive: mode.band == .ears)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, 12)
        }
    }
}

// MARK: - Pieces

private struct ElicitationPeekRow: View {
    let request: PendingRequest
    let elicitation: ElicitationRequest

    var body: some View {
        HStack(spacing: 10) {
            RowMark(slot: .request(request))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(request.projectName) · \(elicitation.serverName)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.ink(0.6))
                    .lineLimit(1)
                Text(elicitation.message.isEmpty ? "An MCP server asks for input" : elicitation.message)
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct FinishedPeekRow: View {
    let notice: FinishedSession

    var body: some View {
        HStack(spacing: 10) {
            RowMark(slot: NotchArtwork.Slot(notice))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(notice.projectName) · \(notice.isUpdate ? "Update" : "Done")")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.ink(0.6))
                Text(notice.updateLine ?? notice.summary ?? "Claude finished and is waiting for you")
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct AlertPeekRow: View {
    let alert: SessionAlert

    var body: some View {
        HStack(spacing: 10) {
            RowMark(slot: NotchArtwork.Slot(alert))
            VStack(alignment: .leading, spacing: 2) {
                Text(alert.projectName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.ink(0.6))
                Text(alert.headline)
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct PeekRow: View {
    let request: PendingRequest

    var body: some View {
        if let elicitation = request.elicitation {
            ElicitationPeekRow(request: request, elicitation: elicitation)
        } else {
            toolRow
        }
    }

    @ViewBuilder
    private var toolRow: some View {
        let summary = ToolSummary(toolName: request.toolName, input: request.toolInput, cwd: request.cwd)
        HStack(spacing: 10) {
            RowMark(slot: .request(request))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(request.projectName) · \(summary.title)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.ink(0.6))
                Text(summary.headline)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
        }
    }
}

/// The right wing: the state's mark and how many, in its colour.
private struct IndicatorBadge: View {
    let item: NotchStatusItem
    /// The wing shows; while the words do, it only waits under them.
    let isActive: Bool
    @Environment(\.notchMarks) private var marks

    var body: some View {
        HStack(spacing: 4) {
            MarkView(mark: marks[item.status], isActive: isActive, arrival: item)
            Text("\(item.count)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .foregroundStyle(item.status.tint)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }

    private var accessibility: String {
        switch item.status {
        case .needsYou: item.count == 1 ? "1 item needs you" : "\(item.count) items need you"
        case .failed: item.count == 1 ? "A session failed" : "\(item.count) sessions failed"
        case .finished: item.count == 1 ? "A session finished" : "\(item.count) sessions finished"
        case .working: "Claude Code replied; background work goes on"
        }
    }
}

extension NotchIndicator {
    var status: NotchStatus {
        switch self {
        case .waiting: .needsYou
        case .failure: .failed
        case .done: .finished
        case .update: .working
        }
    }

    /// The calm blue of an update: lower than green, nothing to do.
    static let updateTint = Color(red: 0.36, green: 0.62, blue: 1)
}

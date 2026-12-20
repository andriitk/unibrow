import AppKit
import Foundation
import SwiftUI
import Testing
import UnibrowCore
@testable import UnibrowNotchUI

@MainActor
@Suite("Status strip")
struct StatusStripTests {
    @Test("Two places: the highest two kinds by rank, needs you > failed > working > finished, higher on the left")
    func ranking() {
        let all: [NotchStatus: Int] = [.finished: 4, .working: 2, .failed: 1, .needsYou: 3]
        #expect(NotchStatus.strip(all) == [.init(status: .needsYou, count: 3), .init(status: .failed, count: 1)])
        #expect(NotchStatus.strip([.finished: 1, .working: 2, .failed: 5]) == [
            .init(status: .failed, count: 5), .init(status: .working, count: 2),
        ])
        #expect(NotchStatus.strip([.finished: 1, .working: 2]) == [
            .init(status: .working, count: 2), .init(status: .finished, count: 1),
        ])
        #expect(NotchStatus.strip([.needsYou: 1, .finished: 1]) == [
            .init(status: .needsYou, count: 1), .init(status: .finished, count: 1),
        ])
    }

    @Test("One kind takes the left place alone; nothing, zero or less shows nothing")
    func fewKinds() {
        #expect(NotchStatus.strip([.working: 1]) == [.init(status: .working, count: 1)])
        #expect(NotchStatus.strip([.needsYou: 0, .failed: -1, .finished: 2]) == [.init(status: .finished, count: 2)])
        #expect(NotchStatus.strip([:]).isEmpty)
        #expect(NotchStatus.strip([.needsYou: 0]).isEmpty)
    }

    @Test("Labels read as words: one needs you, several need you")
    func texts() {
        #expect(NotchStatus.needsYou.text(count: 1) == "1 needs you")
        #expect(NotchStatus.needsYou.text(count: 3) == "3 need you")
        #expect(NotchStatus.failed.text(count: 1) == "1 failed")
        #expect(NotchStatus.working.text(count: 3) == "3 working")
        #expect(NotchStatus.finished.text(count: 1) == "1 finished")
    }

    @Test("The host's counts: requests and waiting agents need you, failures, the updates' agents and tasks, finished")
    func countsFromHost() {
        let host = RecordingHost()
        #expect(host.statusStrip.isEmpty)
        host.finished.record(FinishedSession(sessionID: "u1", cwd: "/p", kind: .update(BackgroundWork(agents: 2))))
        host.finished.record(FinishedSession(sessionID: "u2", cwd: "/p", kind: .update(BackgroundWork(agents: 1, tasks: 1))))
        // "2 agents still working" + "1 agent and 1 background task still working".
        #expect(host.statusStrip == [.init(status: .working, count: 4)])
        host.finished.record(FinishedSession(sessionID: "d1", cwd: "/p"))
        #expect(host.statusStrip == [.init(status: .working, count: 4), .init(status: .finished, count: 1)])
        host.alerts.record(SessionAlert(sessionID: "f1", cwd: "/p", kind: .stopFailure(.rateLimit, details: nil)))
        #expect(host.statusStrip == [.init(status: .failed, count: 1), .init(status: .working, count: 4)])
        host.queue.append(Requests.bash)
        host.alerts.record(SessionAlert(sessionID: "w1", cwd: "/p", kind: .needsInput(title: nil, message: "Hi")))
        #expect(host.statusCounts == [.needsYou: 2, .failed: 1, .working: 4, .finished: 1])
        #expect(host.statusStrip.map(\.text) == ["2 need you", "1 failed"])
    }

    @Test("Failed counts agents, as working does: three failed agents of one session are 3 failed")
    func failedCountsAgents() {
        let host = RecordingHost()
        for agent in ["a", "b", "c"] {
            var alert = SessionAlert(sessionID: "s1", cwd: "/p", kind: .stopFailure(.rateLimit, details: nil))
            alert.agentID = agent
            host.alerts.record(alert)
        }
        #expect(host.alerts.rows.count == 1)
        #expect(host.statusStrip == [.init(status: .failed, count: 3)])
        #expect(host.indicator == .failure)
    }

    @Test("Nothing is blue or still working once no work is left: the last agent's end is a finish")
    func nothingWorkingIsNeverBlue() {
        let host = RecordingHost()
        host.finished.record(FinishedSession(sessionID: "u1", cwd: "/p", kind: .update(BackgroundWork(agents: 2))))
        #expect(host.indicator == .update)
        host.finished.agentEnded(sessionID: "u1", agentID: nil)
        #expect(host.indicator == .update)
        #expect(host.statusCounts[.working] == 1)
        host.finished.agentEnded(sessionID: "u1", agentID: nil)
        // The invariant: working 0 <=> no update card, no blue ear, no "working" label.
        #expect(host.statusCounts[.working] == 0)
        #expect(host.finished.updateItems.isEmpty)
        #expect(host.indicator == .done)
        #expect(host.statusStrip == [.init(status: .finished, count: 1)])
        #expect(host.finished.items.first?.summary == "Claude Code replied · all agents done")

        // Even an update built with no work left is a finish everywhere.
        host.finished.record(FinishedSession(sessionID: "u2", cwd: "/p", kind: .update(BackgroundWork())))
        #expect(host.finished.updateItems.isEmpty)
        #expect(host.indicator == .done)
        #expect(host.statusCounts[.working] == 0)
        #expect(host.finished.items.allSatisfy { $0.updateLine == nil })
    }

    @Test("The robot is a whole grid: every row as wide, only filled and empty cells")
    func robot() {
        #expect(RobotGlyph.rows.allSatisfy { $0.count == RobotGlyph.columns && $0.allSatisfy { "#.".contains($0) } })
    }

    @Test("Every card names its source from the event; the chip says where the event comes from on hover")
    func source() {
        #expect(Requests.bash.source.name == "Claude Code")
        #expect(SessionAlert(sessionID: "s", cwd: "/p", kind: .needsInput(title: nil, message: "Hi")).source == .claudeCode)
        #expect(FinishedSession(sessionID: "s", cwd: "/p").source == .claudeCode)
        #expect(SourceChip.label(EventSource(name: "Codex")) == "Event from Codex")
    }

    @Test("A command sits in its own field; an edit or a plan does not")
    func commandField() {
        #expect(RequestCard.showsCommandField("Bash"))
        #expect(!RequestCard.showsCommandField("Edit"))
        #expect(!RequestCard.showsCommandField("ExitPlanMode"))
    }

    @Test("A background task's hover says what it is for, then its command and since when")
    func taskLabel() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let row = RunningSubagents.Row(
            kind: .task, id: "b1", name: "Bash", description: "Wait two minutes", command: "sleep 120",
            startedAt: start, waitingNote: nil)
        #expect(SubagentRows.label(row) == "Background Bash: Wait two minutes\n$ sleep 120\nRunning since \(CardHeader.clock(start))")
        let bare = RunningSubagents.Row(
            kind: .task, id: "b2", name: "Bash", description: "tail -f log", command: "tail -f log", startedAt: nil, waitingNote: nil)
        #expect(SubagentRows.label(bare) == "Background Bash: tail -f log")
    }

    @Test("The terminal is drawn on the robot's grid")
    func terminalGlyph() {
        #expect(TerminalGlyph.rows.count == RobotGlyph.rows.count)
        #expect(TerminalGlyph.rows.allSatisfy { $0.count == RobotGlyph.columns && $0.allSatisfy { "#.".contains($0) } })
    }

    @Test("Every age takes the same room, so the marks before them form one column")
    func ageColumn() {
        func width(_ seconds: Double?) -> CGFloat {
            NSHostingView(rootView: SubagentAge(startedAt: seconds.map { Date.now.addingTimeInterval(-$0) })).fittingSize.width
        }
        let column = width(nil)
        #expect(column > 10)
        for seconds in [0, 8, 48, 180, 3540, 3700, 82_800] as [Double] { #expect(width(seconds) == column) }
    }

    @Test("An update shows five agents, then how many more")
    func moreAgents() {
        #expect(SubagentRows.maxShown == 5)
        #expect(SubagentRows.more(8) == "+3 more")
    }
}

/// With `UNIBROW_DIALOG_SHOTS` set to a folder, the whole island is drawn there closed and open: two kinds in the
/// strip, working alone with its spinner, a subagent's command card and an update with its agents one per row.
@MainActor
@Suite("Status strip shots")
struct StatusStripShots {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] != nil))
    func drawIsland() throws {
        let folder = URL(filePath: ProcessInfo.processInfo.environment["UNIBROW_DIALOG_SHOTS"] ?? "")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let working = RecordingHost()
        func feed(_ event: HookEvent, _ json: String) { working.subagents.handle(event, payload: Requests.payload(json)) }
        feed(.subagentStart, #"{"session_id":"u1aa","agent_id":"a1","agent_type":"general-purpose"}"#)
        feed(.postToolUse, #"{"session_id":"u1aa","tool_name":"Agent","tool_response":{"agentId":"a1","description":"Notch states audit"}}"#)
        feed(.subagentStart, #"{"session_id":"u1aa","agent_id":"a2","agent_type":"designer"}"#)
        feed(.postToolUse, #"{"session_id":"u1aa","tool_name":"Agent","tool_response":{"agentId":"a2","description":"3 redesigns of the strip"}}"#)
        feed(.subagentStart, #"{"session_id":"u1aa","agent_id":"a3","agent_type":"video-producer"}"#)
        let stop = Requests.payload(
            #"{"session_id":"u1aa","cwd":"/p/unibrow","hook_event_name":"Stop","last_assistant_message":"Three agents are on it.","background_tasks":[{"id":"a1","type":"subagent","status":"running"},{"id":"a2","type":"subagent","status":"running"},{"id":"a3","type":"subagent","status":"running"},{"id":"b1","type":"shell","status":"running","description":"Wait two minutes for the probe","command":"sleep 120"}]}"#)
        var update = try #require(FinishedSession(stopPayload: stop, subagents: working.subagents))
        update.branch = "notch/status-strip"
        working.finished.record(update)
        try draw(working, expanded: false, to: folder.appending(path: "50-island-closed.png"))
        try draw(working, expanded: true, to: folder.appending(path: "51-island-working.png"))

        let busy = RecordingHost()
        busy.subagents = working.subagents
        var request = Requests.tool("Bash", input: #"{"command":"set -e; mkdir -p renders && ffmpeg -i in.mov -vf scale=1080:-2 renders/out.mp4"}"#)
        request.agentID = "a3"
        request.agentType = "video-producer"
        request.branch = "fix/notch-states"
        busy.queue.append(request)
        busy.alerts.record(SessionAlert(sessionID: "f1ff", cwd: "/p/unibrow", kind: .stopFailure(.rateLimit, details: nil)))
        busy.finished.record(update)
        try draw(busy, expanded: false, to: folder.appending(path: "52-island-busy-closed.png"))
        try draw(busy, expanded: true, to: folder.appending(path: "53-island-busy-open.png"))

        // The list itself (a scroll view draws nothing in an image renderer): the cards as the open island stacks them.
        let cards = VStack(alignment: .leading, spacing: 14) {
            RequestCard(
                context: RequestContext(request: request, agent: busy.subagents.label(for: request), bringToFront: {}),
                onDecide: { _ in }, onSendToTerminal: {})
            AlertSection(model: busy)
            NoticeSection(model: busy, kind: .update)
        }
        .frame(width: 476)
        .padding(12)
        .hoverLabelHost()
        .background(Color.black)
        try write(cards, to: folder.appending(path: "54-cards.png"))
    }

    private func write(_ view: some View, to url: URL) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let tiff = try #require(renderer.nsImage?.tiffRepresentation)
        let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: url)
    }

    private func draw(_ host: RecordingHost, expanded: Bool, to url: URL) throws {
        let island = IslandState(notchSize: CGSize(width: 190, height: 32))
        island.isExpanded = expanded
        let view = NotchRootView(model: host, island: island)
            .frame(width: 620, height: expanded ? 720 : 60)
            .background(Color(white: 0.75))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let tiff = try #require(renderer.nsImage?.tiffRepresentation)
        let png = try #require(NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]))
        try png.write(to: url)
    }
}

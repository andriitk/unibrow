import Foundation
import Observation
import UnibrowCore
import UnibrowNotchUI

/// What waits on the notch: hook requests and session notices, with the rules for how each one ends. The AppKit-free
/// part of ``AppModel``, so it is testable; sounds, peeks and window focus stay in the model.
///
/// **One exit.** Every path that takes a request off the list ends in ``finish(_:_:reporting:)``, and
/// `ApprovalQueue.remove` on the main actor is the only arbiter of who answered first: the notch, the hook going away,
/// the tool ending, or a ``NotchMirror``.
@MainActor
@Observable
final class NotchInbox {
    /// Requests older than this are dropped from the notch. Matches the timeout of the `PermissionRequest` hook, after which Claude
    /// Code stops waiting anyway.
    static let maxRequestAge: TimeInterval = 60 * 60

    /// Hard cap on the list. Beyond it requests go to the terminal, so a runaway agent can never make the app grow
    /// without bound.
    static let maxPendingRequests = 100

    /// How long after an answer deadline a card is dropped if the relay did not close its socket.
    private static let deadlineGrace: TimeInterval = 2

    /// What one hook message did, for the parts the inbox does not own.
    struct Arrival {
        let message: HookMessage
        let payload: HookPayload
        /// The hook process (used to find the app the session runs in).
        let hookPID: pid_t?
        /// The "finished" or "update" notice this message took off the notch.
        fileprivate(set) var retiredFinished: FinishedSession?
        /// The alerts this message retired.
        fileprivate(set) var retiredAlerts: [SessionAlert] = []
        /// The alert this message added (a failed turn, an agent waiting for input), and whether the notch shows it.
        fileprivate(set) var alert: SessionAlert?
        fileprivate(set) var showsAlert = false
        /// The request this message added to the list.
        fileprivate(set) var request: PendingRequest?
    }

    /// How a request leaves the list.
    private enum Exit {
        /// The hook gets this answer.
        case respond(Decision)
        /// The hook's connection is closed unanswered (the tool already ended or the request expired).
        case drop
        /// The hook already went away.
        case hookGone
    }

    private(set) var queue = ApprovalQueue()

    /// Sessions that finished their turn: an FYI, nothing waits for the user.
    private(set) var finished = FinishedSessions()

    /// Sessions that need the user without a request to answer: the turn failed on an API error, or a background
    /// agent waits for input.
    private(set) var alerts = SessionAlerts()

    /// Which of these notices the notch shows. The lists above hold every kind whatever this says, and the mirror is
    /// told about every kind: it has a choice of its own. So an update nobody sees still becomes the finished notice
    /// somebody does, and a kind turned on again shows what is still current.
    var filter = NoticeFilter.all

    /// The "finished" and "update" notices the notch shows.
    var shownFinished: FinishedSessions {
        FinishedSessions(items: finished.items.filter { filter.contains(NoticeKind($0)) })
    }

    /// The alerts the notch shows.
    var shownAlerts: SessionAlerts {
        SessionAlerts(items: alerts.items.filter { filter.contains(NoticeKind($0)) })
    }

    /// Subagents working per session. Kept here, and brought up to date before anything else a message does, so a
    /// request that arrives already carries its subagent's task for the card and for the mirror.
    private(set) var subagents = RunningSubagents()
    /// The folder each session started in, which names its project on every card.
    private(set) var origins = SessionOrigins()

    /// Called on every request that left the list, before the hook hears about it.
    @ObservationIgnored var onRequestClosed: ((PendingRequest) -> Void)?

    /// Called when the mirror dismissed a notice that was on the notch.
    @ObservationIgnored var onNoticeDismissedElsewhere: (() -> Void)?

    /// Called when the mirror showed a request (the model plays the same sound and peek as for a hook's request).
    @ObservationIgnored var onShownRequest: ((PendingRequest) -> Void)?

    /// `false` while the notch is paused. Set by the model.
    @ObservationIgnored var acceptsRequests: () -> Bool = { true }
    /// ``NotchMirrorEndpoint/showsFinished``. The app leaves it at `true`: ``filter`` is about the notch alone.
    @ObservationIgnored var showsFinishedSetting: () -> Bool = { true }

    @ObservationIgnored private let server: ApprovalServer
    @ObservationIgnored private let arrivalTime: () -> Date
    @ObservationIgnored private let taskOutputs: URL
    @ObservationIgnored private var mirror: (any NotchMirror)?
    /// Requests the mirror showed: no hook connection behind them; the mirror decides how they end.
    @ObservationIgnored private var shownByMirror: Set<UUID> = []

    /// An inbox answering on `server`. `arrivalTime` stamps new requests (tests backdate it to reach a deadline);
    /// `taskOutputs` is where Claude Code keeps its background tasks' output.
    init(
        server: ApprovalServer, arrivalTime: @escaping () -> Date = Date.init,
        taskOutputs: URL = BackgroundTaskOutput.folder
    ) {
        self.server = server
        self.taskOutputs = taskOutputs
        self.arrivalTime = arrivalTime
    }

    /// Tells `mirror` about requests and notices from now on and lets it reach the notch.
    func connect(_ mirror: any NotchMirror) {
        self.mirror = mirror
        mirror.connect(self)
    }

    // MARK: - Answers

    /// Answers a permission card with its button. Deny always ends Claude's turn, as Esc on the terminal's dialog does;
    /// rejecting a plan never does (``Decision/deny(_:)``).
    func decide(_ request: PendingRequest, _ choice: PermissionChoice) {
        if shownByMirror.contains(request.id) {
            answerShown(request.id, choice == .deny ? .deny : .approve)
            return
        }
        close(request.id, .respond(.notch(choice, for: request)), reporting: choice == .deny ? .denied : .approved)
    }

    /// Answers an `AskUserQuestion` request: chosen labels per question text.
    func answer(_ request: PendingRequest, with answers: [String: [String]]) {
        let input = UserQuestion.answeredInput(request.toolInput, answers: answers)
        if shownByMirror.contains(request.id) {
            answerShown(request.id, .answer(updatedInput: input))
            return
        }
        close(request.id, .respond(.allowWithInput(updatedInput: input)), reporting: .answered)
    }

    /// Answers an MCP elicitation from its card.
    func answerElicitation(_ request: PendingRequest, _ answer: ElicitationAnswer) {
        guard request.elicitation != nil else { return }
        close(request.id, .respond(.answerElicitation(answer)), reporting: .answered)
    }

    /// Hands the request back to the terminal prompt; `false` if it was already gone or has no terminal.
    @discardableResult
    func sendToTerminal(_ request: PendingRequest) -> Bool {
        guard !shownByMirror.contains(request.id) else { return false }
        return close(request.id, .respond(.passthrough), reporting: .withdrawn)
    }

    /// Hands every waiting request back to the terminal and clears the notices.
    func stepAside() {
        for request in queue.requests { close(request.id, .respond(.passthrough), reporting: .withdrawn) }
        finished.removeAll()
        alerts.removeAll()
        mirror?.retiredAll()
    }

    // MARK: - Notices

    func dismiss(_ notice: FinishedSession) {
        finished.remove(sessionID: notice.sessionID)
        mirror?.retired(sessionID: notice.sessionID, kinds: [NoticeKind(notice)])
    }

    func dismiss(_ alert: SessionAlert) {
        dismiss([alert])
    }

    /// Dismisses these alerts, and only these: another agent's in the same session stays.
    func dismiss(_ alerts: [SessionAlert]) {
        for alert in alerts { self.alerts.remove(alert.key) }
        alertsChanged(in: alerts.map(\.sessionID))
    }

    /// Dismisses every "finished" and "update" notice the notch shows. One it does not show was not seen here, so it
    /// stays, in the mirror too.
    func clearFinished() {
        for notice in shownFinished.items { dismiss(notice) }
    }

    /// Adds a "finished" or "update" notice; replaces the session's earlier one. Returns whether the notch shows it.
    @discardableResult
    func record(_ notice: FinishedSession) -> Bool {
        finished.record(notice)
        mirror?.recorded(notice, rows: notice.isUpdate ? subagents.rows(for: notice) : [])
        return filter.contains(NoticeKind(notice))
    }

    /// Adds an alert; replaces the earlier one of the same agent and kind (``SessionAlert/Key``). Returns whether the
    /// notch shows it.
    @discardableResult
    func record(_ alert: SessionAlert) -> Bool {
        alerts.record(alert)
        alertsChanged(in: [alert.sessionID])
        return filter.contains(NoticeKind(alert))
    }

    /// Tells the mirror what alerts each of `sessions` has now.
    private func alertsChanged(in sessions: some Sequence<String>) {
        guard let mirror else { return }
        var told: Set<String> = []
        for session in sessions where told.insert(session).inserted {
            mirror.alertsChanged(sessionID: session, alerts: alerts.items(sessionID: session))
        }
    }

    // MARK: - Server events

    /// Applies one server event. `accepting` is false while the notch is paused: new requests then go straight to the
    /// terminal. Returns what a hook message did; `nil` for a closed connection.
    func receive(_ event: ApprovalServer.Event, accepting: Bool) -> Arrival? {
        switch event {
        case .closed(let id):
            close(id, .hookGone, reporting: .hookGone)
            return nil
        case .message(let id, let message, let hookPID):
            let payload = HookPayload(raw: message.payload)
            var arrival = Arrival(message: message, payload: payload, hookPID: hookPID)
            origins.handle(message.event, payload: payload)
            subagents.handle(message.event, payload: payload)
            learnSubagentTasks(payload)
            learnTaskStarts(payload)
            // A subagent that ended for good leaves its session's update at once. The phone hears only of the
            // last one, when the update turns into a finished notice: one write, not one per agent.
            if message.event == .subagentStop, let sessionID = payload.sessionID,
               !subagents.agents(sessionID: sessionID).contains(where: { $0.id == payload.agentID }),
               let notice = finished.agentEnded(sessionID: sessionID, agentID: payload.agentID), !notice.isUpdate {
                mirror?.recorded(notice, rows: [])
                // The update is over and the notch shows no finished ones: nothing takes its place there.
                if !filter.contains(.finished) { arrival.retiredFinished = notice }
            }
            if let sessionID = payload.sessionID {
                // Any sign of life in a session retires its "finished" notice.
                if let notice = finished.items.first(where: { $0.sessionID == sessionID }) {
                    finished.handle(message.event, sessionID: sessionID, agentID: payload.agentID)
                    if finished.items.first(where: { $0.sessionID == sessionID }) == nil {
                        arrival.retiredFinished = notice
                    }
                }
                // The agent moved on: its alerts are stale (``SessionAlerts/handle(_:sessionID:agentID:)``).
                arrival.retiredAlerts = alerts.handle(message.event, sessionID: sessionID, agentID: payload.agentID)
                if !arrival.retiredAlerts.isEmpty { alertsChanged(in: [sessionID]) }
                // Told for every such event, not only while the notch still shows a notice: a mirror may keep its
                // copy longer than the notch does.
                if let mirror {
                    let retired = kindsRetired(by: message.event, sessionID: sessionID, agentID: payload.agentID)
                    if !retired.isEmpty { mirror.retired(sessionID: sessionID, kinds: retired) }
                }
            }
            // Recorded here, at once and whatever requests are open: an alert of one agent says nothing about
            // another's request, and an event that comes next must find it. Its host app is added later
            // (``setHostPID(_:ofAlert:)``).
            if accepting, var alert = SessionAlert(event: message.event, payload: payload) {
                alert.branch = message.branch
                alert.projectRoot = message.projectRoot
                alert.startFolder = origins.folder(sessionID: alert.sessionID)
                arrival.alert = alert
                arrival.showsAlert = record(alert)
            }
            if message.event.expectsDecision {
                arrival.request = enqueue(message, connection: id, accepting: accepting)
            } else {
                for request in queue.resolve(after: message.event, payload: payload) {
                    finish(request, .drop, reporting: .withdrawn)
                }
            }
            return arrival
        }
    }

    /// Records the terminal or IDE app a request's session runs in.
    func setHostPID(_ pid: Int32, of id: UUID) {
        queue.update(id: id) { $0.hostPID = pid }
    }

    /// Records the terminal or IDE app an alert's session runs in.
    func setHostPID(_ pid: Int32, ofAlert key: SessionAlert.Key) {
        alerts.update(key) { $0.hostPID = pid }
    }

    /// Removes whatever is too old at `date`.
    func sweep(now date: Date) {
        subagents.removeExpired(now: date)
        finished.removeExpired(now: date)
        alertsChanged(in: alerts.removeExpired(now: date).map(\.sessionID))
        for request in queue.removeExpired(now: date, maxAge: Self.maxRequestAge) {
            finish(request, .drop, reporting: .expired)
        }
    }

    // MARK: - Private

    /// Subagents and background tasks whose file was already looked for, so each is read at most once.
    private var taskLookups: Set<String> = []
    private static let maxTaskLookups = 1_000

    /// Names the subagents this payload mentions whose task is unknown (the app started after they did) from
    /// Claude Code's own record of them, one small file per agent (`SubagentMeta`).
    private func learnSubagentTasks(_ payload: HookPayload) {
        guard let sessionID = payload.sessionID, let transcript = payload.transcriptPath else { return }
        var ids = payload.agentID.map { [$0] } ?? []
        for task in payload.raw["background_tasks"]?.arrayValue ?? [] where task["type"]?.stringValue == "subagent" {
            if let id = task["id"]?.stringValue { ids.append(id) }
        }
        for id in ids where subagents.description(sessionID: sessionID, agentID: id) == nil {
            guard isFirstLookup("\(sessionID)/\(id)"),
                  let meta = SubagentMeta.read(transcriptPath: transcript, agentID: id)
            else { continue }
            subagents.learn(sessionID: sessionID, agentID: id, type: meta.type, description: meta.description)
        }
    }

    /// Since when the listed agents and background tasks run that started before the app did: the dates of Claude
    /// Code's own files (`SubagentMeta`, `BackgroundTaskOutput`). Without it their rows would have no time.
    private func learnTaskStarts(_ payload: HookPayload) {
        guard let sessionID = payload.sessionID, let transcript = payload.transcriptPath else { return }
        let seen = Set(subagents.agents(sessionID: sessionID).map(\.id))
        for task in payload.raw["background_tasks"]?.arrayValue ?? [] {
            guard let id = task["id"]?.stringValue, !seen.contains(id),
                  subagents.taskStart(sessionID: sessionID, taskID: id) == nil,
                  isFirstLookup("\(sessionID)/\(id)/start")
            else { continue }
            let date = task["type"]?.stringValue == "subagent"
                ? SubagentMeta.startedAt(transcriptPath: transcript, agentID: id)
                : BackgroundTaskOutput.startedAt(transcriptPath: transcript, taskID: id, in: taskOutputs)
            if let date, date <= .now { subagents.learnStart(sessionID: sessionID, id: id, at: date) }
        }
    }

    private func isFirstLookup(_ key: String) -> Bool {
        guard !taskLookups.contains(key) else { return false }
        if taskLookups.count >= Self.maxTaskLookups { taskLookups.removeAll() }
        taskLookups.insert(key)
        return true
    }

    /// The notch answered a request the mirror showed: the card goes now; the mirror decides what the answer does.
    private func answerShown(_ id: UUID, _ answer: MirrorAnswer) {
        guard close(id, .drop, reporting: .withdrawn) else { return }
        mirror?.answered(id, answer)
    }

    /// Which notices of `sessionID` `event`, fired by `agentID`, ends, by the notch's own rules applied to one sample
    /// of each kind. An alert's sample is the main agent's, the only one events retire besides a waiting agent's; a
    /// kind of alert counts as ended only when none of it is left in the session, so another agent's failure keeps
    /// the session's red notice in the mirror.
    private func kindsRetired(by event: HookEvent, sessionID: String, agentID: String?) -> Set<NoticeKind> {
        let session = "s"
        var kinds: Set<NoticeKind> = []
        let finishedSamples: [(NoticeKind, FinishedSession.Kind)] = [
            (.finished, .finished), (.update, .update(BackgroundWork(agents: 1))),
        ]
        for (kind, sample) in finishedSamples {
            var finished = FinishedSessions(items: [FinishedSession(sessionID: session, cwd: "", kind: sample)])
            finished.handle(event, sessionID: session, agentID: agentID)
            if finished.isEmpty { kinds.insert(kind) }
        }
        let samples: [(NoticeKind, SessionAlert.Kind)] = [
            (.turnFailed, .stopFailure(.other(""), details: nil)),
            (.needsInput, .needsInput(title: nil, message: "")),
        ]
        let left = Set(alerts.items(sessionID: sessionID).map(NoticeKind.init))
        for (kind, sample) in samples where !left.contains(kind) {
            var alerts = SessionAlerts(items: [SessionAlert(sessionID: session, cwd: "", kind: sample)])
            if !alerts.handle(event, sessionID: session, agentID: agentID).isEmpty { kinds.insert(kind) }
        }
        return kinds
    }

    private func enqueue(_ message: HookMessage, connection id: UUID, accepting: Bool) -> PendingRequest? {
        // Branch, repository root and the impact note come with the request (`HookMessage.pendingRequest`).
        guard accepting, queue.count < Self.maxPendingRequests,
            var request = message.pendingRequest(id: id, receivedAt: arrivalTime())
        else {
            server.respond(to: id, with: .passthrough)
            return nil
        }
        request.agentDescription = subagents.description(sessionID: request.sessionID, agentID: request.agentID)
        request.startFolder = origins.folder(sessionID: request.sessionID)
        queue.append(request)
        mirror?.opened(request) { [weak self] decision in self?.answerFromMirror(id, decision) ?? false }
        if let deadline = request.answerDeadline {
            // The relay gives up at the deadline and closes the socket, which drops the card; this catches a relay
            // that did not.
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow) + Self.deadlineGrace))
                self?.close(request.id, .drop, reporting: .expired)
            }
        }
        return request
    }

    /// The mirror's answer: delivered only if nothing else got there first.
    private func answerFromMirror(_ id: UUID, _ decision: Decision) -> Bool {
        guard let request = queue.remove(id: id) else { return false }
        finish(request, .respond(decision), reporting: nil)
        return true
    }

    /// Takes the request off the list if it is still there; `false` if something else already did.
    @discardableResult
    private func close(_ id: UUID, _ exit: Exit, reporting how: MirrorClose) -> Bool {
        guard let request = queue.remove(id: id) else { return false }
        finish(request, exit, reporting: how)
        return true
    }

    /// The one exit: `request` has just left the list. `how` tells the mirror why; `nil` when the mirror itself won.
    private func finish(_ request: PendingRequest, _ exit: Exit, reporting how: MirrorClose?) {
        onRequestClosed?(request)
        // A request the mirror showed has no hook, and the mirror already knows how it ends.
        if shownByMirror.remove(request.id) != nil { return }
        if let how { mirror?.closed(request.id, how) }
        switch exit {
        case .respond(let decision): server.respond(to: request.id, with: decision)
        case .drop: server.drop(request.id)
        case .hookGone: break
        }
    }
}

extension NotchInbox: NotchMirrorEndpoint {
    var isAccepting: Bool { acceptsRequests() }

    var showsFinished: Bool { showsFinishedSetting() }

    func show(_ request: PendingRequest) {
        guard acceptsRequests(), queue.count < Self.maxPendingRequests,
            !queue.requests.contains(where: { $0.id == request.id })
        else { return }
        // The mirror hears only approve or deny, so the card must not offer "don't ask again".
        var request = request
        request.suggestions = []
        queue.append(request)
        shownByMirror.insert(request.id)
        onShownRequest?(request)
    }

    func withdraw(_ id: UUID) {
        guard shownByMirror.contains(id) else { return }
        close(id, .drop, reporting: .withdrawn)
    }

    func dismissed(sessionID: String, generation: Int64) {
        if let notice = finished.items.first(where: { $0.sessionID == sessionID }),
            NoticeKind.generation(of: notice.finishedAt) == generation
        {
            finished.remove(sessionID: sessionID)
        }
        // The mirror shows a session's alerts as one notice of its newest one's generation: those it saw go, a newer
        // one stays. It hears what is left.
        let seen = alerts.items(sessionID: sessionID).filter { NoticeKind.generation(of: $0.receivedAt) <= generation }
        if !seen.isEmpty {
            for alert in seen { alerts.remove(alert.key) }
            alertsChanged(in: [sessionID])
        }
        onNoticeDismissedElsewhere?()
    }

    /// The session's dialog was answered in the terminal: its hook stays open until the tool ends, so the card is
    /// closed here. Only when exactly one request of the session is open and it arrived before the session was seen
    /// waiting: with two open the signal does not say which one was answered. The hook is dropped, never answered, so a
    /// wrong signal approves nothing: the terminal dialog still decides.
    func answeredInTerminal(sessionID: String, since: Date) {
        let open = queue.requests.filter {
            $0.sessionID.lowercased() == sessionID.lowercased() && !shownByMirror.contains($0.id)
        }
        guard open.count == 1, let request = open.first, request.elicitation == nil, request.receivedAt <= since
        else { return }
        close(request.id, .drop, reporting: .withdrawn)
    }
}

extension HookMessage {
    /// The card for a decision request (`PermissionRequest`, `Elicitation`) on connection `id`, carrying the session
    /// details the relay sent: branch, repository root and, for a risky Bash command, the impact note the card shows
    /// under "Impact". `nil` for any other event or a payload the core cannot read (the hook then falls back to the
    /// terminal).
    func pendingRequest(id: UUID, receivedAt: Date = .now) -> PendingRequest? {
        let payload = HookPayload(raw: payload)
        let parsed: PendingRequest? =
            switch event {
            case .permissionRequest: PendingRequest(payload: payload, id: id, receivedAt: receivedAt)
            case .elicitation:
                PendingRequest(
                    elicitationPayload: payload, propertyOrder: propertyOrder, id: id, receivedAt: receivedAt)
            default: nil
            }
        guard var request = parsed else { return nil }
        request.branch = branch
        request.projectRoot = projectRoot
        request.impact = impact
        return request
    }
}

extension Decision {
    /// The decision a permission card's button sends. Deny always ends Claude's turn, as Esc on the terminal's dialog
    /// does; rejecting a plan never does: it means "keep planning".
    static func notch(_ choice: PermissionChoice, for request: PendingRequest) -> Decision {
        switch choice {
        case .allow: .allow
        case .allowAlways: .allowAlways(updatedPermissions: request.suggestions)
        case .grant(let grant): .allowAlways(updatedPermissions: grant.updates)
        case .deny: .deny(request)
        }
    }
}

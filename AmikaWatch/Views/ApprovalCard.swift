// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import Foundation
import Observation
import SwiftUI
import AmikaCore

/// Wrist = approval button (steal list #3, #27; docs/V15_DESIGN.md section 2). The logic is AmikaCore's
/// `ApprovalHold` and `ApprovalQueue` (tested on Linux); this wires them to WatchConnectivity, a timer and haptics.
@MainActor
@Observable
final class ApprovalsWatchModel {
    static let shared = ApprovalsWatchModel()

    private(set) var queue = ApprovalQueue()
    private(set) var jobs = JobsSummary()
    private(set) var card: Approval?
    private(set) var hold = ApprovalHold()
    private(set) var note: String?
    private(set) var ringProgress: Double = 0
    /// The user's Haptics setting (WatchViewModel stores the synced settings under "amika.settings").
    var hapticsEnabled: Bool {
        if let stored = UserDefaults.standard.dictionary(forKey: "amika.settings"),
           case .settings(let sync)? = WCMessage(dictionary: stored) {
            return sync.settings.haptics
        }
        return AmikaSettings().haptics
    }

    /// `-AmikaUITestApprovals`: seeded approvals and jobs, no iPhone (UI tests and screenshots).
    let uiTestMode = ProcessInfo.processInfo.arguments.contains("-AmikaUITestApprovals")
    /// Request id -> approval id or "server/job"; one the link gave up on is kept for a late result (watch-link step 8).
    private var requests = ActionRequests()
    private var ticker: Timer?

    init() {
        if uiTestMode { seed() }
    }

    var summary: ApprovalsSummary { ApprovalsSummary(queue) }

    // MARK: - incoming (called from WatchViewModel.handle)

    func handle(_ message: WCMessage) {
        switch message {
        case .approvalsPush(let push):
            let before = summary.pendingCount
            queue.update(push.approvals)
            jobs = push.jobs
            if let card {
                // watch-link step 2: a card whose content changed is shown anew (a hold on the old one is void).
                switch CardAfterPush.of(shown: card, open: queue.open) {
                case .same: break
                case .gone: hideCard()
                case .changed(let now): showChanged(now)
                }
            }
            if summary.pendingCount > before { Haptics.play(.notification, enabled: hapticsEnabled) }
            showNextIfIdle()
        case .actionResult(let result):
            // watch-link step 8: a result that comes after the give-up still settles the card (not ignored).
            guard let target = requests.answered(result.id, now: now)?.target else { return }
            let outcome = ActionResult(ok: result.ok, result: result.result, error: result.error)
            // A decision that did not land leaves the approval pending: settle() opens it again (review B1).
            // watch-link step 3: the note says each result apart (it landed / the tool ran), in AmikaCore's words.
            note = ActionNote.after(outcome)
            if !queue.settle(target, outcome) { Haptics.play(.failure, enabled: hapticsEnabled) }
            showNextIfIdle()
        default:
            break
        }
    }

    func refresh() {
        guard !uiTestMode else { return }
        WatchConnectivityManager.shared.sendOrQueue(.approvalsRequest(id: UUID().uuidString, timestamp: now))
    }

    // MARK: - the card

    func showNextIfIdle() {
        guard card == nil || !hold.isOnScreen, let next = queue.nextCard else { return }
        card = next
        hold = ApprovalHold(cardTimeout: uiTestMode ? 600 : ApprovalHold.cardTimeout)
        _ = hold.handle(.show(at: now))
        ringProgress = 0
        startTicker()
    }

    /// needs-you: a card that left the screen, opened again from the Watch's Needs you list (still pending only).
    func reopen(_ id: String) {
        guard let approval = queue.open.first(where: { $0.id == id }) else { return }
        card = approval
        hold = ApprovalHold(cardTimeout: uiTestMode ? 600 : ApprovalHold.cardTimeout)
        _ = hold.handle(.show(at: now))
        ringProgress = 0
        startTicker()
    }

    /// watch-link step 2: the approval on screen changed: the new content, from the start of a new hold.
    private func showChanged(_ approval: Approval) {
        card = approval
        hold = ApprovalHold(cardTimeout: uiTestMode ? 600 : ApprovalHold.cardTimeout)
        _ = hold.handle(.show(at: now))
        ringProgress = 0
        note = ApprovalSeal.changedNote
        startTicker()
    }

    /// The card leaves with nothing decided (as at its timeout): it stays pending and in the lists.
    func leaveCard() { apply(.leave) }

    func pressDown() { apply(hold.handle(.pressDown(at: now))) }

    func pressUp() { apply(hold.handle(.pressUp(at: now))) }

    func tapDeny() { apply(hold.handle(.tapDeny(at: now))) }

    /// VoiceOver cannot hold a ring easily: its named action is an explicit approve, the same single decision.
    func accessibilityApprove() {
        guard let card, NeedsYouWatch.cardAnswers(detail: card.detail).contains(.approve) else { return }  // a cut detail: no Approve
        let t = now
        _ = hold.handle(.pressDown(at: t))
        apply(hold.handle(.pressUp(at: t + ApprovalHold.holdDuration)))
    }

    /// 20 times a second while a card is up: on a copy, written back only on a change (swiftui-pro round 1), so the card
    /// redraws while the ring fills, not all ten seconds it waits untouched (an @Observable write re-renders when equal).
    private func tick() {
        let t = now
        var next = hold
        let effect = next.handle(.tick(at: t))
        if next != hold { hold = next }
        let progress = hold.progress(at: t)
        if progress != ringProgress { ringProgress = progress }
        if effect != .none { apply(effect) }
    }

    private func apply(_ effect: ApprovalHold.Effect) {
        ringProgress = hold.progress(at: now)
        switch effect {
        case .ringStarted:
            Haptics.play(.click, enabled: hapticsEnabled)
        case .approve:
            Haptics.play(.success, enabled: hapticsEnabled)
            decide(.approve)
        case .deny:
            Haptics.play(.click, enabled: hapticsEnabled)
            decide(.deny)
        case .leave:
            if let card { queue.markLeftScreen(card.id) }  // stays pending in the inbox
            hideCard()
            showNextIfIdle()  // the next pending card, if any, without waiting for a push
        case .ringCancelled, .none:
            break
        }
    }

    private func decide(_ choice: ApprovalChoice) {
        guard let card else { return }
        queue.markDecided(card.id)
        hideCard()
        if uiTestMode {
            queue.remove(card.id)
            note = choice == .approve ? "Approved" : "Denied"
            showNextIfIdle()
            return
        }
        // watch-link step 2: sealed to exactly what the card showed.
        let ask = ApprovalDecisionAsk(id: UUID().uuidString, timestamp: now, approvalId: card.id, decision: choice,
                                      cardSeal: ApprovalSeal.seal(card))
        requests.sent(ask.id, target: card.id)
        note = choice == .approve ? "Approving..." : "Denying..."
        // Sent now, never queued: a decision must not arrive late, after the user moved on.
        WatchConnectivityManager.shared.send(.approvalDecision(ask)) { [weak self] error in
            // watch-link: the link gave up. `unknown` (it may have landed) is never said as "not sent".
            let why = (error as? LinkGaveUpError)?.why ?? .notSent
            Task { @MainActor in
                guard let self, self.requests.gaveUp(ask.id, now: self.now) != nil else { return }
                self.note = ActionNote.gaveUp(why)
                // Not decided after all: open again (badge counts it) and its card can come back (review B1).
                self.queue.decisionFailed(card.id)
                self.showNextIfIdle()
            }
        }
    }

    /// Delete All (review N8): no card, no queue, no job list, no note left on the wrist.
    func wipe() {
        hideCard()
        queue = ApprovalQueue()
        jobs = JobsSummary()
        hold = ApprovalHold()
        note = nil
        requests.removeAll()
    }

    private func hideCard() {
        card = nil
        ringProgress = 0
        ticker?.invalidate()
        ticker = nil
    }

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    // MARK: - jobs (#25: stop from the wrist)

    func stopCurrentJob() {
        guard let job = jobs.current else { return }
        if uiTestMode {
            jobs = JobsSummary(active: max(0, jobs.active - 1), needsYou: jobs.needsYou, current: nil)
            note = "Stopped"
            return
        }
        let ask = JobStopAsk(id: UUID().uuidString, timestamp: now, server: job.server, job: job.id)
        requests.sent(ask.id, target: job.key)
        note = "Stopping..."
        WatchConnectivityManager.shared.send(.jobStop(ask)) { [weak self] error in
            let why = (error as? LinkGaveUpError)?.why ?? .notSent
            Task { @MainActor in
                guard let self, self.requests.gaveUp(ask.id, now: self.now) != nil else { return }
                self.note = ActionNote.gaveUp(why, stopping: true)
            }
        }
    }

    private func seed() {
        queue.update([
            Approval(id: "oc-ui1", source: .openamikaCall, title: "Let Amika run gmail send_email?",
                     detail: "to: sam@example.com, body: 7 works for me.", server: "gmail", createdAt: "2026-12-01T15:00:00-05:00"),
            Approval(id: "oj-ui2", source: .openamikaJob, title: "hermes asks: OK to go on?", detail: "Book Luigi's, 7pm, 2 people?",
                     server: "hermes", job: "j-ok", createdAt: "2026-12-01T15:01:00-05:00"),
        ])
        jobs = JobsSummary(active: 3, needsYou: 1, current: Job(id: "j-ok", server: "hermes", task: "Book a table", state: .waiting,
                                                                needsYou: true))
        // With `-AmikaUITestNeedsYou` the cards have already left the screen: Home and the Needs you list are reached,
        // and the list's approval item opens its card again (NeedsYouWatchUITests).
        if NeedsYouWatchModel.uiTestSeeded { for a in queue.open { queue.markLeftScreen(a.id) } }
    }

    private var now: TimeInterval { Date().timeIntervalSince1970 }
}

/// Shown over the Watch home whenever an approval is waiting (#3: the primary Watch UI).
struct ApprovalOverlay: View {
    @Bindable var model = ApprovalsWatchModel.shared

    var body: some View {
        ZStack {
            Color.clear.frame(width: 1, height: 1).allowsHitTesting(false).accessibilityHidden(true)  // so .task always runs
            if let card = model.card {
                // A cover, not a floating card: opaque edge to edge, so Home does not show through and nothing
                // under it (hold-to-talk on her avatar, the buttons, the swipes) can be touched while it is up.
                ApprovalCardView(model: model, approval: card)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(AmikaPalette.watch.background).ignoresSafeArea())
                    .contentShape(Rectangle())
                    .accessibilityAddTraits(.isModal)
                    .transition(.opacity)
            }
        }
        .task {
            model.refresh()
            model.showNextIfIdle()
        }
    }
}

/// Hold the ring 0.8 s to approve (the ring fills, a haptic on completion); tap Deny to deny; Later decides nothing
/// (watch-link step 7, HIG 6: the card's answers are named, and one of them is neutral).
struct ApprovalCardView: View {
    @Bindable var model: ApprovalsWatchModel
    let approval: Approval
    /// True while the finger is down. SwiftUI resets it when the gesture ends or is cancelled.
    @GestureState private var touching = false
    /// This touch already sent its "down" (and, after sliding off, its "up").
    @State private var down = false
    @State private var released = false
    /// The ring grows with the text size so "Hold" stays inside it, up to what a 40 mm row has room for beside Deny
    /// (swiftui-pro round 2; was a fixed 60 pt).
    @ScaledMetric(relativeTo: .caption) private var ringSize: CGFloat = 60
    /// VoiceOver moves to the title when a card comes up: the cover is modal, and focus left on Home under it read
    /// nothing a double-tap could reach (swiftui-pro round 3, B22).
    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // The words scroll, the controls do not: on 40 mm three lines of title and of detail do not fit above
            // the ring, and a fixed stack squeezed the title to one line.
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    // Whole (swiftui-pro round 2): a line cap inside a scroll view only hid words at large text sizes.
                    Text(approval.title).font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($titleFocused)
                    Text(approval.detail).font(.footnote).foregroundStyle(.secondary)  // whole: what is offered for Approve is read
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 8) {
                Button(ApprovalCardWords.deny) { model.tapDeny() }
                    .font(.caption.bold())
                    .buttonStyle(.bordered)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("approvalDeny")
                // needs-you: a detail longer than 160 characters is cut on the wrist, and what was not read is not
                // approved here: Deny and "Open on iPhone" only (NeedsYouWatch.cardAnswers).
                if NeedsYouWatch.cardAnswers(detail: approval.detail).contains(.approve) {
                    ring
                } else {
                    Button(NeedsYouAnswer.openOnPhone.label) {
                        NeedsYouWatchModel.shared.openOnPhone(approval: approval.id)
                        model.leaveCard()  // nothing is decided: the card leaves and stays pending; the iPhone shows it whole
                    }
                    .font(.caption)
                    .accessibilityIdentifier("approvalOpenOnPhone")
                }
            }
            // HIG 6: neutral. Nothing is decided: the card leaves and the approval stays waiting (Needs you lists it).
            Button(ApprovalCardWords.later) { model.leaveCard() }
                .font(.caption)
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityIdentifier("approvalLater")
                .accessibilityHint(ApprovalCardWords.laterHint)
        }
        .padding(8)
        .task(id: approval.id) { titleFocused = true }  // each new card, not each redraw
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(Color.secondary.opacity(0.3), lineWidth: 6)
            Circle().trim(from: 0, to: model.ringProgress)
                .stroke(Color.green, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("Hold").font(.caption.bold()).minimumScaleFactor(0.7)
        }
        .frame(width: min(ringSize, 84), height: min(ringSize, 84))
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        // Finger down starts the ring, the model's ticker approves when it is full, finger up (or sliding off)
        // cancels one that is not. No long-press callback: its "done" could arrive a few ms before the ring was
        // full by the model's clock and cancel the hold.
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($touching) { _, state, _ in state = true }
                .onChanged { value in
                    if !down {
                        down = true
                        released = false
                        model.pressDown()
                    }
                    if !released, ApprovalHold.slidAway(dx: Double(value.translation.width), dy: Double(value.translation.height)) {
                        released = true
                        model.pressUp()
                    }
                }
                .onEnded { _ in endTouch() }
        )
        .onChange(of: touching) { _, isDown in
            if !isDown { endTouch() }  // also when the system cancels the touch (onEnded is skipped then)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("approvalHold")
        .accessibilityLabel("Hold to approve")
        // A double-tap does nothing here: approving is the named action, so the hint says where it is (swiftui-pro round 2).
        .accessibilityHint("Swipe up or down for Approve, then double-tap.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Approve") { model.accessibilityApprove() }
    }

    private func endTouch() {
        guard down else { return }
        down = false
        if !released { model.pressUp() }
        released = false
    }
}

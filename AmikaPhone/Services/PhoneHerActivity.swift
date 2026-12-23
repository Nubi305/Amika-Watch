// NOT COMPILED HERE (written on Linux; docs/DECISIONS.md D-07). Judged by the macOS CI.
import ActivityKit
import AmikaCore
import Foundation
import UIKit

/// everywhere step 3: her one Live Activity and Dynamic Island while she does something for them (AmikaCore
/// HerActivityPlan, tested there): thinking about their turn, helper jobs, things waiting for them, a timer she set,
/// a place reminder armed, her mind downloading. A firm reminder's countdown (PhoneReminderCountdown) wins: hers ends
/// while it is up. A crisis flag on the turn that started it, late or not, ends it at once and that turn shows none
/// again (R-2200). ActivityKit starts one only while the app is in front; updates and ends work from the background.
/// It replaces PhonePet's own activity (AmikaPetAttributes), which `start` ends when an older build left one up.
@MainActor
enum PhoneHerActivity {
    private static var activityId: String?
    private static var content: HerActivityContent?
    private static var chain: Task<Void, Never>?
    /// What she is doing now, one of each kind.
    private static var doings: [HerDoingKind: HerDoing] = [:]
    /// Turns the crisis screen flagged this launch, oldest first (the last 32 kept).
    private static var flagged: [String] = []
    /// The turn being answered now (SpeaksFirstPhone.turnBegins), for the thinking doing.
    private static var turnNow: String?
    private static var timerEnd: Task<Void, Never>?
    private static var started = false

    /// At launch: an older build's pet activity ends, and what she is doing now is read.
    static func start() {
        guard !started else { return }
        started = true
        endOrphans()
        // ActivityKit starts one only in front: a doing that began in the background gets its activity here.
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { @Sendable _ in
            Task { @MainActor in PhoneHerActivity.sourcesChanged() }
        }
        sourcesChanged()
    }

    /// Every activity no run of this app updates any more ends: an older build's pet activity, and one of hers that an
    /// earlier run left up (at launch, and when her look changes: PhoneModel.herLookChanged).
    static func endOrphans() {
        for id in Activity<AmikaPetAttributes>.activities.map(\.id) {
            inOrder { await Activity<AmikaPetAttributes>.activities.first { $0.id == id }?.end(nil, dismissalPolicy: .immediate) }
        }
        let mine = activityId
        for id in Activity<HerActivityAttributes>.activities.map(\.id) where id != mine {
            inOrder { await live(id)?.end(nil, dismissalPolicy: .immediate) }
        }
    }

    // MARK: what she is doing

    /// A turn of theirs began (SpeaksFirstPhone.turnBegins): the thinking doing that PhonePet raises belongs to it.
    static func turnBegan(_ turnId: String) {
        turnNow = turnId
        if var thinking = doings[.thinking] {
            thinking.turnId = turnId
            doings[.thinking] = thinking
            move()
        }
    }

    /// PhonePet's state (publishPet): a turn in progress is thinking; jobs run; things wait for them.
    static func pet(talking: Bool, jobsRunning: Int, needsYou: Int) {
        let thinking = talking ? HerDoing(kind: .thinking, turnId: turnNow) : nil
        let working = jobsRunning > 0 ? HerDoing(kind: .working, count: jobsRunning) : nil
        let waiting = needsYou > 0 ? HerDoing(kind: .needsYou, count: needsYou) : nil
        // Care began or ended, or she has a new look: what is up is drawn again with it.
        let stale = content.map { ($0.care ?? false) != AliveCareSource.now || $0.look != ArtPackFiles.kept.version } ?? false
        guard stale || doings[.thinking] != thinking || doings[.working] != working || doings[.needsYou] != waiting else { return }
        (doings[.thinking], doings[.working], doings[.needsYou]) = (thinking, working, waiting)
        move()
    }

    /// The turn door's verdict: a flagged turn's activity ends at once, and that turn starts none again.
    static func screened(_ turnId: String, _ screened: TurnDoor.Screened) {
        guard case .flagged = screened, !flagged.contains(turnId) else { return }
        flagged.append(turnId)
        if flagged.count > 32 { flagged.removeFirst(flagged.count - 32) }
        move()
    }

    /// Her mind's download moved (MindDownload): progress 0...1, nil when it stopped (done, failed or wiped).
    static func download(_ progress: Double?) {
        let next = progress.map { HerDoing(kind: .mindDownload, progress: $0) }
        // Updates only when the shown percent moves (iOS budgets a Live Activity's updates).
        let shown = { (d: HerDoing?) in d.map { Int((($0.progress ?? 0) * 100).rounded(.down)) } }
        guard shown(doings[.mindDownload]) != shown(next) else { return }
        doings[.mindDownload] = next
        move()
    }

    /// Her timers or place reminders changed (PhoneHands' ledger, PhonePlaceReminders): read them again.
    static func sourcesChanged(now: Date = Date()) {
        // review-57 M2: each carries the turn that booked it, so a late flag on that turn ends the activity at once
        let timer = HerActivitySources.timer(PhoneHands.shared.ledger.pending(.timer, now: now).map { (fireAt: $0.fireAt, turnId: $0.turnId) },
                                             now: now)
        doings[.timer] = timer
        if let end = timer?.endsAt { endTimer(at: end) } else { timerEnd?.cancel() }
        doings[.placeArmed] = HerActivitySources.placeArmed(turnIds: PhonePlaceReminders.shared.orders.map(\.turnId))
        move(now: now)
    }

    /// A timer ends on its own at its ring.
    private static func endTimer(at end: Date) {
        timerEnd?.cancel()
        timerEnd = Task { @MainActor in
            try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow) + 1))
            guard !Task.isCancelled else { return }
            sourcesChanged()
        }
    }

    // MARK: the activity

    private static var countdownLive: Bool { !Activity<ReminderCountdownAttributes>.activities.isEmpty }

    /// PhoneReminderCountdown started or ended a countdown: hers yields to it, or comes back.
    static func countdownChanged() { move() }

    static func move(now: Date = Date()) {
        guard !PhoneIntentDoor.deleting, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let action = HerActivityPlan.next(active: content, doings: Array(doings.values), countdownLive: countdownLive,
                                          flaggedTurns: Set(flagged).union(PhoneHands.shared.flaggedTurns),
                                          care: AliveCareSource.now, look: ArtPackFiles.kept.version, now: now)
        switch action {
        case .start(let next):
            guard UIApplication.shared.applicationState == .active else { return }  // ActivityKit: only in front
            do {
                let made = try Activity.request(attributes: HerActivityAttributes(startedAt: now),
                                                content: ActivityContent(state: next, staleDate: stale(next, now)))
                activityId = made.id
                content = next
            } catch {
                activityId = nil  // Live Activities off, or over iOS's limit: she works without one
            }
        case .update(let next):
            content = next
            guard let id = activityId else { return }
            let stale = stale(next, now)
            inOrder { await live(id)?.update(ActivityContent(state: next, staleDate: stale)) }
        case .end(let immediately):
            let last = content
            content = nil
            guard let id = activityId, let last else { return }
            activityId = nil
            inOrder { await live(id)?.end(ActivityContent(state: last, staleDate: nil), dismissalPolicy: immediately ? .immediate : .default) }
        case .nothing:
            break
        }
    }

    /// A timer's ring, else 15 minutes: an activity the app could not update reads as stale, not as now.
    private static func stale(_ content: HerActivityContent, _ now: Date) -> Date {
        content.endsAt ?? now.addingTimeInterval(15 * 60)
    }

    nonisolated private static func live(_ id: String) -> Activity<HerActivityAttributes>? {
        Activity<HerActivityAttributes>.activities.first { $0.id == id }
    }

    /// Each change waits for the one before it: two detached tasks could land out of order (swiftui-pro round 3, C8).
    private static func inOrder(_ change: @escaping @Sendable () async -> Void) {
        let previous = chain
        chain = Task.detached {
            await previous?.value
            await change()
        }
    }

    /// Delete All: every activity of hers ends at once, and what she knew of her doings goes.
    static func wipe() async {
        doings = [:]
        flagged = []
        turnNow = nil
        content = nil
        activityId = nil
        timerEnd?.cancel()
        let ids = Activity<HerActivityAttributes>.activities.map(\.id) + Activity<AmikaPetAttributes>.activities.map(\.id)
        await chain?.value
        for id in ids {
            await Task.detached {
                await Activity<HerActivityAttributes>.activities.first { $0.id == id }?.end(nil, dismissalPolicy: .immediate)
                await Activity<AmikaPetAttributes>.activities.first { $0.id == id }?.end(nil, dismissalPolicy: .immediate)
            }.value
        }
    }
}

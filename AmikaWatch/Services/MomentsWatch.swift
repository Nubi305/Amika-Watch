// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Device behaviour is not measured.
import Foundation
import Observation
import UserNotifications
import WatchKit
import AmikaCore

/// Heart & rituals on the Watch (docs/MOMENTS.md). AmikaCore MomentPolicy decides locally (toggle, quiet hours,
/// workout, cooldown); then one moment_request goes to the iPhone, which asks the Bridge's scheduler (the only
/// proactive counter). With Health Context off a stress check-in is not asked at all: the Watch shows it itself,
/// once a day (D-49). Only an allowed moment_push shows anything. No iPhone, no Bridge, no answer within 30 s:
/// no moment, except a stress check-in, which then falls back to the Watch's own (D-54). Bedtime is the Watch's own
/// nightly local notification at quiet-hours start (D-62, planBedtime), and the Breathe button is always there.
@MainActor
@Observable
final class MomentsWatch {
    static let shared = MomentsWatch()

    private enum Keys {
        static let ledger = "amika.moments.ledger"
        static let disclaimer = "amika.moments.disclaimerShown"
        static let askIds = "amika.moments.askIds"
        static let bedtime = "amika.moments.bedtime"
        static let careAt = "amika.moments.careAt"
        static let windDown = "amika.moments.windDown"
    }

    /// The moment on screen (an allowed push), and whether the health disclaimer comes first.
    private(set) var presented: MomentPush?
    private(set) var showingDisclaimer = false
    /// The morning brief text for MorningView (on demand or the morning moment).
    private(set) var morningText: String?
    private(set) var morningLoading = false

    var settings: () -> AmikaSettings = { AmikaSettings() }

    private var ledger: MomentLedger
    private var waiting: [String: MomentAsk] = [:]
    /// Saved on every change (saveAskIds; r5 NB1): an ask still out is resent under its id after a relaunch, and its
    /// late answer is known. Removed by wipe().
    private var askIds = MomentAskIds()
    /// True once planBedtime was called with the user's settings in hand (launch with saved settings, a sync).
    private var settingsKnown = false
    private let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    init() {
        if let data = UserDefaults.standard.data(forKey: Keys.ledger), let saved = try? JSONDecoder().decode(MomentLedger.self, from: data) {
            ledger = saved
        } else {
            ledger = MomentLedger()
        }
        if let data = UserDefaults.standard.data(forKey: Keys.askIds), let saved = try? JSONDecoder().decode(MomentAskIds.self, from: data) {
            askIds = saved
        }
        let args = ProcessInfo.processInfo.arguments
        if uiTest, args.contains("-AmikaUITestStress") {
            presented = MomentPush(id: "ui", kind: .stress, allowed: true, reason: "", text: MomentText.stressCheckIn, timestamp: 0)
            showingDisclaimer = true
        }
        if uiTest, args.contains("-AmikaUITestMorning") {
            morningText = "Good morning. It's 7:05am. You slept 7h 12m. 2 messages need you, first Sarah about dinner."
        }
    }

    private var disclaimerShown: Bool {
        get { UserDefaults.standard.bool(forKey: Keys.disclaimer) }
        set { UserDefaults.standard.set(newValue, forKey: Keys.disclaimer) }
    }

    // MARK: - triggers

    /// The app came to the front (a wrist raise with Amika on screen): maybe the morning moment.
    func wristRaised() {
        guard !uiTest else { return }
        planBedtime(settingsKnown: false)  // a night left out of the plan comes back on a later day (review NB4)
        Task { await consider(.morning) }
    }

    /// HealthKitManager saw the stress pattern.
    func stressPatternSeen() {
        Task { await consider(.stress) }
    }

    func consider(_ kind: MomentKind, now: Date = Date()) async {
        let health = HealthKitManager.shared
        let conditions = MomentConditions(now: now, calendar: .current, settings: settings(), focus: false,
                                          workoutActive: health.exercising, lastWorkoutEnded: health.lastWorkoutEnded)
        guard MomentPolicy.localBlock(kind, conditions, ledger: ledger) == nil else { return }
        // D-49: with Health Context off a stress check-in stays on the Watch (once a day, MomentPolicy): nothing is sent.
        if MomentPolicy.watchOnly(kind, conditions.settings), let push = MomentPolicy.watchOnlyPush(kind, at: now) {
            ledger.recordWatchOwn(kind, at: now)
            saveLedger()
            askIds.markShownByWatch(kind)  // an ask still out (Health Context was on then): its answer is not shown on top
            saveAskIds()
            present(push)
            return
        }
        // Asked once per window: a second wrist raise while the first ask is out does not ask again.
        guard !waiting.values.contains(where: { $0.kind == kind && !$0.onDemand }) else { return }
        let sleep = kind == .morning ? await health.sleepLastNight(now: now) : nil
        // The same id while unanswered (a lost push): the Bridge answers it again from memory, uncounted.
        let id = askIds.id(for: kind, now: now, make: { UUID().uuidString })
        saveAskIds()
        ask(MomentAsk(id: id, kind: kind, timestamp: now.timeIntervalSince1970, sleepMinutes: sleep))
    }

    /// MorningView opened: the brief on demand (not proactive, the Bridge does not count it).
    func openMorning() {
        guard !uiTest else { return }
        morningLoading = true
        // speaks-first: what the Watch has shows at once (the time, the next event it holds), never a skeleton for up
        // to 30 s while the iPhone asks a Mac that may not be there; sleep is added once read, a Bridge's brief replaces it.
        morningText = localMorning(sleep: nil)
        Task {
            let sleep = await HealthKitManager.shared.sleepLastNight()
            if morningLoading { morningText = localMorning(sleep: sleep) }
            ask(MomentAsk(id: UUID().uuidString, kind: .morning, timestamp: Date().timeIntervalSince1970, sleepMinutes: sleep,
                          onDemand: true))
        }
    }

    /// The morning from the Watch alone (AmikaCore MorningLocal, tested).
    private func localMorning(sleep: Int?) -> String {
        MorningLocal.text(now: Date(), calendar: .current, clock: HourClock.preferred(), settings: settings(), herLine: nil,
                          sleepMinutes: sleep, events: DayStore.read(), care: .unreadable)  // no memory here: no one is named
    }

    private func ask(_ request: MomentAsk) {
        waiting[request.id] = request
        WatchConnectivityManager.shared.send(.momentRequest(request), onError: { [weak self] _ in
            Task { @MainActor in self?.unanswered(request.id) }
        })
        Task {
            try? await Task.sleep(for: .seconds(MomentPolicy.watchWait))
            unanswered(request.id)
        }
    }

    /// No answer: no moment. The on-demand brief falls back to the time, from the Watch.
    private func unanswered(_ id: String) {
        guard let request = waiting.removeValue(forKey: id) else { return }
        if request.onDemand {
            morningLoading = false
            morningText = localMorning(sleep: request.sleepMinutes)  // what was shown at once stays
        } else {
            fallBack(request.kind)  // D-54: no answer at all (the iPhone away, the Mac asleep)
        }
    }

    /// D-54: a stress check-in with Health Context on and the Bridge unreachable: the Watch's own check-in (D-49's
    /// fixed message, one a local day) instead of nothing. The ask keeps its id; a late answer is not shown on top.
    private func fallBack(_ kind: MomentKind, now: Date = Date()) {
        let health = HealthKitManager.shared
        let conditions = MomentConditions(now: now, calendar: .current, settings: settings(), focus: false,
                                          workoutActive: health.exercising, lastWorkoutEnded: health.lastWorkoutEnded)
        guard let push = MomentPolicy.watchFallback(kind, conditions, ledger: ledger) else { return }
        ledger.recordWatchOwn(kind, at: now)
        saveLedger()
        askIds.markShownByWatch(kind)  // the ask this stands in for: a late answer is not shown on top
        saveAskIds()
        present(push)
    }

    // MARK: - answers (WatchViewModel hands every message it does not handle itself)

    func handle(_ message: WCMessage) {
        guard case .momentPush(let push) = message else { return }
        let request = waiting.removeValue(forKey: push.id)
        if request?.onDemand == true {
            morningLoading = false
            morningText = push.allowed && !push.text.isEmpty ? push.text : localMorning(sleep: request?.sleepMinutes)
            return
        }
        let now = Date()
        // An old copy of a morning answer while a resend of its id waits (r5 NB3): not the answer; keep waiting.
        if let request, MomentPolicy.staleAnswer(push, waiting: true, now: now) {
            waiting[push.id] = request
            return
        }
        // Any id this Watch asked, however late (r4 note 1): recorded; shown only in time (r4 note 3, MomentPolicy),
        // and a stress answer never on top of a check-in shown since its ask (r5 B5: Health Context went off meanwhile).
        guard let what = MomentPolicy.handling(push, askedAt: askIds.asked(push.id)?.at, waiting: request != nil, now: now,
                                               lastShown: ledger.lastShown(push.kind),
                                               shownByWatch: askIds.shownByWatch(push.id))
        else { return }
        // "unreachable" (the iPhone gave up on the Bridge, which may still have counted it): keep the id for a resend.
        if push.reason != MomentBlock.unreachable.rawValue {
            askIds.answered(push.id)
            saveAskIds()
        }
        if what.record { ledger.record(push.kind, at: now) }  // a refused morning too: not asked on every foreground
        if what.refuse { ledger.refuse(push.kind, at: now) }  // a refused stress check-in: not asked again today
        saveLedger()
        if MomentPolicy.fallsBackToWatch(push) { fallBack(push.kind, now: now) }  // D-54: the Bridge was not reached
        guard what.present else { return }  // refused, or too late to show
        if push.kind == .morning { morningText = push.text }
        present(push)
    }

    private func saveAskIds() {
        if let data = try? JSONEncoder().encode(askIds) { UserDefaults.standard.set(data, forKey: Keys.askIds) }
    }

    private func saveLedger() {
        if let data = try? JSONEncoder().encode(ledger) { UserDefaults.standard.set(data, forKey: Keys.ledger) }
    }

    /// The morning greeting hourly was opened (tapped, or it arrived with the app open): it said good morning, so the
    /// morning moment's sheet is not laid on top today (wrist part 1), including one already up or still on its way.
    func greetingOpened(now: Date = Date()) {
        UserDefaults.standard.set(now, forKey: HourlyGreeting.openedKey)
        if presented?.kind == .morning { presented = nil }
    }

    private func present(_ push: MomentPush, sound: Bool = true) {
        // A morning that arrives by itself (not one the user opened from a link) after the greeting hourly: no sheet.
        if sound, push.kind == .morning,
           HourlyGreeting.suppressesMorningSheet(openedAt: UserDefaults.standard.object(forKey: HourlyGreeting.openedKey) as? Date,
                                                 now: Date(), calendar: .current) { return }
        presented = push
        showingDisclaimer = HealthDisclaimer.shouldShow(alreadyShown: disclaimerShown, kind: push.kind)
        guard sound else { return }  // the user opened it
        Haptics.play(.notification, enabled: settings().haptics)
        if WKApplication.shared().applicationState != .active { notify(push) }
    }

    /// In the background: a plain local notification (no category: the notification categories are the alerts piece's).
    private func notify(_ push: MomentPush) {
        let content = UNMutableNotificationContent()
        content.title = "Amika"
        content.body = push.kind == .stress && !disclaimerShown ? "\(push.text) \(MomentText.healthDisclaimer)" : push.text
        content.threadIdentifier = "Amika"
        content.interruptionLevel = .active
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: MomentNotifications.identifier(for: push.id), content: content, trigger: nil))
    }

    // MARK: - bedtime (D-62): the Watch's own nightly local notification

    /// Plans (or removes) the bedtime wind-down: one local notification for tonight, at the start of quiet hours, with the
    /// fixed text and the Breathe link, and only when the iPhone's proactive gate passed that night (WindDownWord): with no
    /// word it stays quiet. Called at launch and whenever settings arrive from the iPhone. Before the
    /// user's settings are known, nothing is planned. wipe() removes it by name and plans it again.
    func planBedtime(settingsKnown known: Bool) {
        guard !uiTest else { return }
        if known { settingsKnown = true }
        guard settingsKnown else { return }
        let plan = BedtimeSchedule.plan(settings: settings(), device: .watch, memory: bedtimeMemory(), now: Date(), calendar: .current,
                                        word: windDownWord(),
                                        careAt: UserDefaults.standard.object(forKey: Keys.careAt) as? Date)
        apply(plan)
    }

    /// The iPhone's gate on the next wind-down, new or taken back.
    func heard(_ word: WindDownWord) {
        guard !uiTest else { return }
        UserDefaults.standard.set(word.kept(over: windDownWord()).dictionary(), forKey: Keys.windDown)
        planBedtime(settingsKnown: false)
    }

    private func windDownWord() -> WindDownWord? { UserDefaults.standard.dictionary(forKey: Keys.windDown).flatMap(WindDownWord.init(dictionary:)) }

    /// A crisis card shows on this Watch: tonight's wind-down goes at once, whether or not the iPhone knows of it.
    func careShown() {
        guard !uiTest else { return }
        UserDefaults.standard.set(Date(), forKey: Keys.careAt)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: BedtimeNotice.allIdentifiers)
        planBedtime(settingsKnown: false)
    }

    /// The Watch's Delete All, once its saved settings are gone: the defaults (bedtime on) are the settings now, and
    /// what was pending goes; tonight's is booked when the iPhone's gate says so (WindDownWord), sent after its own wipe.
    func planBedtimeAfterDeleteAll() {
        guard !uiTest else { return }
        settingsKnown = true
        apply(BedtimeSchedule.afterDeleteAll(device: .watch, now: Date(), calendar: .current))
    }

    /// Removes by name, then adds: no listing, so nothing waits and a wipe cannot race it (review NB3).
    private func apply(_ plan: BedtimePlan) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: plan.remove)
        for notice in plan.requests {
            let content = UNMutableNotificationContent()
            content.title = notice.title
            content.body = notice.body
            content.sound = .default
            content.threadIdentifier = "Amika"
            content.interruptionLevel = .active
            content.userInfo = notice.userInfo
            var parts = DateComponents()
            parts.hour = notice.hour
            parts.minute = notice.minute
            parts.weekday = notice.weekday
            if let once = notice.once { parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: once) }
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: notice.once == nil)
            // The same identifier: a new request replaces the pending one (quiet hours moved).
            center.add(UNNotificationRequest(identifier: notice.requestIdentifier, content: content, trigger: trigger))
        }
        if let data = try? JSONEncoder().encode(plan.memory) { UserDefaults.standard.set(data, forKey: Keys.bedtime) }
    }

    private func bedtimeMemory() -> BedtimeMemory {
        UserDefaults.standard.data(forKey: Keys.bedtime).flatMap { try? JSONDecoder().decode(BedtimeMemory.self, from: $0) } ?? BedtimeMemory()
    }

    /// amika://moment/bedtime (the wind-down notification, the Watch's own since D-62): her line and Breathe.
    func open(_ url: URL) {
        guard let kind = MomentLink.kind(for: url) else { return }
        if kind == .morning { return }  // Morning is its own screen on the home row
        if let push = MomentLink.push(for: kind, at: Date().timeIntervalSince1970) { present(push, sound: false) }
    }

    func acknowledgeDisclaimer() {
        disclaimerShown = true
        showingDisclaimer = false
    }

    func dismiss() {
        presented = nil
        showingDisclaimer = false
    }

    /// For the Watch's Delete All (like HourlyScheduler.wipe): when moments were shown, the disclaimer flag, the
    /// moment on screen and any ask still out. Called by the Watch's Delete All (WatchViewModel.wipeThisWatch).
    func wipe() {
        ledger = MomentLedger()
        waiting = [:]
        askIds = MomentAskIds()
        presented = nil
        showingDisclaimer = false
        morningText = nil
        morningLoading = false
        UserDefaults.standard.removeObject(forKey: Keys.ledger)
        UserDefaults.standard.removeObject(forKey: Keys.disclaimer)
        UserDefaults.standard.removeObject(forKey: Keys.askIds)
        UserDefaults.standard.removeObject(forKey: HourlyGreeting.openedKey)
        // Keys.bedtime stays (review r7 B-N2): Forget moments must not bring a second wind-down tonight. Delete All
        // removes it with every other key (WatchViewModel.wipeThisWatch) and plans from an empty memory.
        // The moment notifications carry its text (a stress check-in's too): delivered and pending go.
        let center = UNUserNotificationCenter.current()
        Task {
            let delivered = await center.deliveredNotifications().map(\.request.identifier)
            let pending = await center.pendingNotificationRequests().map(\.identifier)
            center.removeDeliveredNotifications(withIdentifiers: MomentNotifications.ours(delivered))
            center.removePendingNotificationRequests(withIdentifiers: MomentNotifications.listed(pending))
        }
        // The bedtime requests go by name, now, and are planned again under the settings as they are (Forget moments
        // keeps the wind-down; Delete All plans it again once the settings are the defaults: planBedtimeAfterDeleteAll).
        // The list above leaves them out, so a plan made while it was fetched stays (review NB3).
        center.removePendingNotificationRequests(withIdentifiers: BedtimeNotice.allIdentifiers)
        planBedtime(settingsKnown: false)
    }
}

// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Device behaviour is not measured.
import SwiftUI
import UIKit
import UserNotifications
import WatchConnectivity
import AmikaCore

/// Heart & rituals on the iPhone (docs/MOMENTS.md): a relay, nothing more. moment_request from the Watch goes to the
/// Bridge (POST /moments/claim, whose scheduler holds the only proactive count; or GET /moments/morning on demand)
/// and comes back as one moment_push. health_update goes on to /health-context only with Health Context on.
/// The decisions are AmikaCore MomentRelay's (tested).
@MainActor
enum HeartRelay {
    /// PhoneModel's relay hands every message it does not handle itself. True when it was a heart message.
    @discardableResult
    static func handle(_ message: WCMessage, model: PhoneModel) -> Bool {
        switch message {
        case .momentRequest(let ask):
            Task {
                let client = try? model.client()
                let push = await MomentRelay.answer(ask, now: Date(), settings: model.settings, claim: { request in
                    guard let client else { throw BridgeError.unreachable("no Bridge set up") }
                    return try await client.claimMoment(request)
                }, morning: {
                    guard let client else { throw BridgeError.unreachable("no Bridge set up") }
                    return try await client.morningBrief(sleepMinutes: ask.sleepMinutes)
                })
                PhoneConnectivityManager.shared.sendOrQueue(.momentPush(push))
            }
            return true
        case .healthUpdate(let update):
            guard let request = MomentRelay.healthContext(update, settings: model.settings) else { return true }
            Task { _ = try? await model.client().sendHealthContext(request) }
            return true
        default:
            return false
        }
    }
}

/// Settings: one toggle per moment (default on). Synced to the Watch and the Bridge with the rest of the settings.
struct MomentsSettingsSection: View {
    @Bindable var model: PhoneModel
    /// speaks-first: the notification of her first word says only that she has a word for the person (phone-local).
    @AppStorage(LockScreenWords.key) private var keepWordsOff = false
    /// speaks-first: she may ask how a thing the person told her went (phone-local; at most one a day within her 2).
    @AppStorage(SpeaksFirstPlan.followUpsKey) private var followUps = true

    var body: some View {
        Section {
            Toggle("Morning greeting", isOn: $model.settings.momentMorning)
                .accessibilityIdentifier("momentMorningToggle")
            Toggle("She asks how things went", isOn: $followUps)
                .accessibilityIdentifier("speaksFirstFollowUpsToggle")
            Toggle("Keep her words off the locked screen", isOn: $keepWordsOff)
                .accessibilityIdentifier("keepWordsOffLockScreenToggle")
            Toggle("Heart check-in", isOn: $model.settings.momentStress)
                .accessibilityIdentifier("momentStressToggle")
            Toggle("Bedtime wind-down", isOn: $model.settings.momentBedtime)
                .accessibilityIdentifier("momentBedtimeToggle")
        } header: {
            Text("Moments")
        } footer: {
            VStack(alignment: .leading, spacing: AmikaSpacing.s) {
                Text(MomentText.limitFooter).foregroundStyle(.amikaText)
                Text(SpeaksFirstPlan.footer).foregroundStyle(.amikaText)  // speaks-first
            }
        }
    }
}

/// D-62: the bedtime wind-down on the iPhone, only when no Watch app is installed (the Watch plans its own; one
/// sender, never both). One repeating local notification at the start of quiet hours with the fixed text; no
/// category (those are the alerts piece's). Planned again at launch, when settings change and when the Watch's state
/// changes. Delete All removes every pending request (PhoneModel.wipeThisPhone).
@MainActor
enum BedtimePhone {
    /// `settings` nil: the saved ones (PhoneModel's "amika.settings"), the defaults when none are saved yet.
    static func plan(settings given: AmikaSettings? = nil) {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        let saved = UserDefaults.standard.data(forKey: "amika.settings").flatMap { try? JSONDecoder().decode(AmikaSettings.self, from: $0) }
        let settings = given ?? saved ?? AmikaSettings()
        var paired = false
        var installed = false
        if WCSession.isSupported(), WCSession.default.activationState == .activated {
            paired = WCSession.default.isPaired
            installed = WCSession.default.isWatchAppInstalled
        }
        apply(BedtimeSchedule.plan(settings: settings, device: .phone(paired: paired, watchAppInstalled: installed),
                                   memory: memory(), now: Date(), calendar: .current))
    }

    /// Delete All on the iPhone, after its stores and pending requests are gone: the defaults (bedtime on) are the
    /// settings now, so the wind-down is planned at once, not at the next settings save (review NB2). With a Watch
    /// app there is nothing to plan here; the Watch does the same after its own wipe.
    static func planAfterDeleteAll() {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        var paired = false
        var installed = false
        if WCSession.isSupported(), WCSession.default.activationState == .activated {
            paired = WCSession.default.isPaired
            installed = WCSession.default.isWatchAppInstalled
        }
        apply(BedtimeSchedule.afterDeleteAll(device: .phone(paired: paired, watchAppInstalled: installed), now: Date(), calendar: .current))
    }

    private static let memoryKey = "amika.moments.bedtime"

    private static func memory() -> BedtimeMemory {
        UserDefaults.standard.data(forKey: memoryKey).flatMap { try? JSONDecoder().decode(BedtimeMemory.self, from: $0) } ?? BedtimeMemory()
    }

    /// Removes by name, then adds (review NB3: no listing, nothing to race).
    private static func apply(_ plan: BedtimePlan) {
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
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
            center.add(UNNotificationRequest(identifier: notice.requestIdentifier, content: content, trigger: trigger))
        }
        if let data = try? JSONEncoder().encode(plan.memory) { UserDefaults.standard.set(data, forKey: memoryKey) }
    }
}

/// speaks-first (docs/briefs/speaks-first.md): her own first words from this iPhone alone. AmikaCore's SpeaksFirstPlan
/// says what may be booked (at most 2 a day, never in quiet hours, nothing after a crisis-flagged turn until an
/// unflagged one, a follow-up asked once); SpeaksFirstWriter has her mind write each line and its gate pass it; this
/// books them as local notifications with a Reply action. With a Bridge set up the Mac's scheduler counts and this books
/// nothing. Her mind runs in the foreground only, so lines are written while the app is open and idle. Not measured:
/// any of it on a device; how often the app is opened in time.
@MainActor
enum SpeaksFirstPhone {
    private static let ledgerKey = "amika.speaksFirst.ledger"
    /// Her booked words by notification id, for the Morning view (her words stay on the phone; Delete All sweeps them).
    static let linesKey = "amika.speaksFirst.lines"
    private static var writing = false
    private static var lastWrite: Date?
    /// A write at most this often while the app stays open (each one is a turn of her model).
    private static let writeEvery: TimeInterval = 30 * 60

    static func ledger() -> SpeaksFirstLedger {
        UserDefaults.standard.data(forKey: ledgerKey).flatMap { try? JSONDecoder().decode(SpeaksFirstLedger.self, from: $0) }
            ?? SpeaksFirstLedger()
    }

    private static func save(_ ledger: SpeaksFirstLedger) {
        if let data = try? JSONEncoder().encode(ledger) { UserDefaults.standard.set(data, forKey: ledgerKey) }
    }

    static func lines() -> [String: String] {
        UserDefaults.standard.dictionary(forKey: linesKey) as? [String: String] ?? [:]
    }

    /// The crisis screen's verdict on one of the person's turns (PhoneModel.turnVerdict). A flagged turn cancels every
    /// pending line of hers at once; an unflagged one lifts the hold.
    static func turnEnded(flagged: Bool, at date: Date = Date()) {
        var ledger = ledger()
        ledger.turnEnded(flagged: flagged, at: date)
        save(ledger)
        if flagged { cancelPending(now: date) }
    }

    static func cancelPending(now: Date = Date()) {
        var ledger = ledger()
        let ids = ledger.pending(at: now).map(\.identifier)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        ledger.cancelPending(at: now)
        save(ledger)
        var kept = lines()
        for id in ids { kept[id] = nil }
        UserDefaults.standard.set(kept, forKey: linesKey)
    }

    /// While the app is in front and she is not talking: what the plan allows, written by her mind and booked.
    static func writeAhead(model: PhoneModel, now: Date = Date()) async {
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest"), !writing else { return }
        guard UIApplication.shared.applicationState == .active, !model.streaming.isBusy, !model.phoneTurnActive else { return }
        if let lastWrite, now.timeIntervalSince(lastWrite) < writeEvery { return }
        #if canImport(MindLlama)
        PhoneHerMind.shared.prepareIfReady()
        guard let turn = PhoneHerMind.shared.turn else { return }  // her mind is not here yet: nothing of hers
        writing = true
        defer { writing = false }
        lastWrite = now
        let store = (turn.session.memory as? MemoryStoreBrainMemory)?.store
        let followUps = UserDefaults.standard.object(forKey: SpeaksFirstPlan.followUpsKey) as? Bool ?? true
        let decision = SpeaksFirstPlan.decide(now: now, calendar: .current, settings: model.settings, ledger: ledger(),
                                              thread: store.flatMap(SpeaksFirstWriter.dueThread), macCounts: !model.apiKey.isEmpty,
                                              followUpsOn: followUps)
        if decision.cancelPending { cancelPending(now: now) }
        guard !decision.slots.isEmpty, await PhoneOnboarding.notificationsAllowed(options: [.alert, .sound]) else { return }
        for slot in decision.slots {
            let written = await SpeaksFirstWriter.write(slot, turn: turn, now: now, calendar: .current, clock: HourClock.preferred())
            // A flagged turn or Delete All while she wrote: nothing is booked.
            guard !ledger().careHold, PhoneHerMind.shared.turn === turn, let text = written.text else { continue }
            book(written.slot, text: text, hers: written.hers, now: now)
        }
        #endif
    }

    private static func book(_ slot: SpeaksFirstSlot, text: String, hers: Bool, now: Date) {
        let content = UNMutableNotificationContent()
        content.title = "Amika"
        content.body = LockScreenWords.body(text, keepOff: UserDefaults.standard.bool(forKey: LockScreenWords.key))
        content.categoryIdentifier = SpeaksFirstPlan.categoryIdentifier
        content.threadIdentifier = SpeaksFirstPlan.threadIdentifier
        content.sound = .default
        content.interruptionLevel = .active
        content.userInfo = ["kind": slot.kind.rawValue]
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: slot.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: slot.identifier, content: content, trigger: trigger)) { @Sendable _ in }
        var ledger = ledger()
        ledger.book(SpeaksFirstBooking(identifier: slot.identifier, kind: slot.kind, fireDate: slot.fireDate, hers: hers,
                                       threadKey: slot.thread?.key), now: now)
        save(ledger)
        var kept = lines().filter { key, _ in ledger.bookings.contains { $0.identifier == key } }
        kept[slot.identifier] = text
        UserDefaults.standard.set(kept, forKey: linesKey)
    }

    /// Her line for today that has rung, for the Morning view (nil: none yet today).
    static func todaysLine(now: Date = Date(), calendar: Calendar = .current) -> String? {
        let today = HourlyMute.dayKey(now, calendar: calendar)
        let rung = ledger().bookings.filter { $0.fireDate <= now && HourlyMute.dayKey($0.fireDate, calendar: calendar) == today }
        return rung.sorted { $0.fireDate < $1.fireDate }.last.flatMap { lines()[$0.identifier] }
    }
}

/// speaks-first: the Morning on the iPhone with no Mac (AmikaCore MorningLocal, tested): her line for today when one
/// rang, else the fixed line with the time, and the next event when the person let her read the calendar. Built on
/// the phone, shown at once. With a Bridge set up the Mac's morning is the Watch's (MomentsWatch). Sleep: not read on
/// the iPhone here (the Watch reads it). Shown in the morning window, or once her line has rung today.
struct MorningHomeCard: View {
    @Bindable var model: PhoneModel
    @Environment(\.amikaPalette) private var palette

    var body: some View {
        let now = Date()
        let herLine = SpeaksFirstPhone.todaysLine(now: now)
        let morning = MomentPolicy.inMorningWindow(MomentConditions(now: now, calendar: .current, settings: model.settings))
        if model.apiKey.isEmpty, herLine != nil || morning, !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") {
            let source = EventKitCalendarSource()
            let events = source.access == .granted ? source.events(from: now, to: now.addingTimeInterval(CalendarContext.horizon)) : []
            AmikaCard {
                AmikaSectionHeader(title: "Morning", symbol: "sun.max")
                Text(MorningLocal.text(now: now, calendar: .current, clock: HourClock.preferred(), settings: model.settings,
                                       herLine: herLine, sleepMinutes: nil, events: events))
                    .amikaFont(AmikaType.phoneBody)
                    .foregroundStyle(palette.colors.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("morningHomeText")
            }
        }
    }
}

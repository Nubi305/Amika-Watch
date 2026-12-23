// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AVFoundation
import Foundation
import SwiftUI
import UserNotifications
import WatchConnectivity
import WatchKit
import AmikaCore

/// The Watch's hourly (spec 4.4, 16.3; docs/HOURLY.md section 2): a local notification at each :00 (system tap and
/// chime: watchOS has no custom notification sounds), the line as its text, the actions Open Digest / Snooze 1h /
/// Mute Today, and her voice when the user taps it. A background refresh at about :45 reports charging to the
/// iPhone, asks for the digest, re-plans and always schedules the next refresh before it completes.
/// What to schedule is decided by AmikaCore `HourlyRuntime` + `HourlyPolicy` (tested on Linux); this file only
/// talks to UserNotifications, WatchKit and WatchConnectivity.
@MainActor
final class HourlyScheduler: NSObject {
    static let shared = HourlyScheduler()
    static let refreshIdentifier = "amika-hourly-refresh"
    /// Hours planned ahead. M3's plan allows 64; 12 leaves room for the other categories, and it is re-planned at
    /// every wake anyway.
    static let hoursAhead = 12

    private static let muteKey = "amika.hourlyMute"
    private static let runsKey = "amika.hourlyRefreshRuns"
    private static let newsKey = "amika.hourlyDigestNewsAt"
    private let center = UNUserNotificationCenter.current()
    /// The system voice with her mouth on it (Shared/MouthSpeech.swift): she lip-syncs and nods as she says the hour.
    private let speech = MouthSpeech()
    private(set) var mute: HourlyMute?
    private(set) var lastPlan: [HourlyNotification] = []
    /// Set by the view model: shows the Digest screen (Open Digest action).
    var onOpenDigest: (@MainActor () -> Void)?
    /// Set by the view model: what the plan is built from.
    var inputs: (@MainActor () -> (settings: AmikaSettings, digest: HourlyDigestInfo?))?
    /// Set by the view model: true while a Talk turn is in progress (its audio session must not be touched).
    var isTalking: (@MainActor () -> Bool)?
    /// The re-plan in progress: runs are chained, so an older one never re-adds an hour a newer one removed (review 5).
    private var replanTask: Task<Void, Never>?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.muteKey) {
            mute = try? JSONDecoder().decode(HourlyMute.self, from: data)
        }
    }

    /// Call at launch, before the first scene: the delegate must be set to receive the action taps.
    func configure() {
        center.delegate = self
        let actions = HourlyNotificationAction.allCases.map { action in
            UNNotificationAction(identifier: action.rawValue, title: action.title,
                                 options: action.opensApp ? [.foreground] : action == .muteToday ? [.destructive] : [])
        }
        // One call for every Watch category (a second call replaces the first). Her line from the iPhone gets Talk,
        // which opens the app listening (watch-alive step 2, WristTap); everywhere step 4 adds Yes, Later and Done.
        let talk = UNNotificationAction(identifier: WristTap.talkAction, title: WristTap.talkTitle, options: [.foreground])
        let hers = [UNNotificationCategory(identifier: HourlyNotification.categoryIdentifier, actions: actions, intentIdentifiers: []),
                    UNNotificationCategory(identifier: SpeaksFirstPlan.categoryIdentifier, actions: [talk], intentIdentifiers: [])]
        center.setNotificationCategories(Set(hers + WatchSurfaces.categories))
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true  // else batteryState reads .unknown (1d)
        #if DEBUG
        uiTestMouth()
        #endif
        NotificationCenter.default.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { @Sendable _ in
            Task { @MainActor in await HourlyScheduler.shared.replan() }  // spec 16.7: travel moves the hours
        }
    }

    func requestPermission() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    // MARK: plan (M3's HourlyNotificationPlan; clips from HourlyRuntime)

    /// When the digest last brought news (wrist part 1): the first hourly after it is the full one, later ones light.
    var digestNewsAt: Date? { UserDefaults.standard.object(forKey: Self.newsKey) as? Date }

    func noteDigest(previousSummary: String?, new push: DigestPush, now: Date = Date()) {
        let at = HourlyDigestInfo.newsAt(previousSummary: previousSummary, summary: push.summary,
                                         needsReplyCount: push.needsReplyCount, previousNewsAt: digestNewsAt, now: now)
        UserDefaults.standard.set(at, forKey: Self.newsKey)
    }

    /// Rebuilds the next hours' notifications. Silent hours get none; old ones of ours are removed.
    /// Called from many places (digest, settings, clips, zone change, actions, wakes): one run at a time, in order.
    func replan(now: Date? = nil) async {
        let previous = replanTask
        let task = Task { @MainActor in
            await previous?.value
            await self.replanNow(now: now ?? Date())
        }
        replanTask = task
        await task.value
    }

    private func replanNow(now: Date) async {
        guard let inputs = inputs?() else { return }
        let calendar = Calendar.current
        let planned = HourlyNotificationPlan.notifications(after: now, hours: Self.hoursAhead, calendar: calendar,
                                                           clock: HourClock.preferred(), settings: inputs.settings, mute: mute,
                                                           digest: inputs.digest)
        // Wrist part 1: on the charger (= off the wrist) the iPhone has every hour; the Watch withdraws its own, so
        // exactly one device rings. Its report says which hours it kept (bookedThrough).
        let notes = HourlyRuntime.watchNotifications(planned, charging: Self.charging, now: now)
        lastPlan = notes
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: HourlyRuntime.staleIdentifiers(
            pending: pending, keep: notes.map(\.identifier), phone: false))
        let clips = HourlyVoiceClips.shared.clips
        for note in notes {
            try? await center.add(Self.request(for: note, clips: clips, calendar: calendar))
        }
        HourlyVoiceClips.shared.cleanUp(now: now, plannedHours: notes.map(\.fireDate))
    }

    static func request(for note: HourlyNotification, clips: [HourlyClipMeta], calendar: Calendar) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = note.title
        content.body = HourlyRuntime.body(for: note, clips: clips)
        // watchOS: never her clip here (no custom notification sounds, docs/HOURLY.md 1a): the system tap + chime.
        // Kept although spec 19.2 says no chimes: whether a sound-less notification still taps is undocumented, and
        // the tap is criterion 2 (docs/VOICE.md 2b; check on a device).
        // Nothing new this hour (wrist part 1): no chime, the light tap is the system's (not measured on a device).
        let sound = HourlyRuntime.sound(for: note, speaks: false, clips: clips, customSounds: false)
        content.sound = sound == .silent ? nil : .default
        content.categoryIdentifier = note.categoryIdentifier
        content.threadIdentifier = note.threadIdentifier
        content.interruptionLevel = .active  // Time Sensitive needs a paid account (docs/HOURLY.md 1e)
        content.userInfo = ["hour_start": note.fireDate.timeIntervalSince1970, "greeting": note.greeting]
        // Calendar components with no zone: the system reads them in the zone of the moment, so after travel the
        // pending ones still ring at :00 local even before the next re-plan (spec 16.7).
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: note.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger)
    }

    // MARK: background refresh (spec 2.4, 4.4 step 8; M3's BackgroundRefreshPlanner)

    /// A wake (about 4 an hour with Amika on the face). Everything here must finish in a few seconds (1c).
    func backgroundRefresh(now: Date = Date()) async {
        recordRun(now)
        scheduleNextRefresh(now: now)  // first, so a task cut short still leaves the next one booked
        await replan(now: now)
        // After the re-plan, so the report names the hours the Watch now has booked (wrist part 1). The iPhone answers
        // with a fresh digest and the next clip (no digest request needed here).
        reportWatchState()
    }

    func scheduleNextRefresh(now: Date = Date()) {
        let date = BackgroundRefreshPlanner.nextRefresh(after: now, device: .watch,
                                                        lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                                        recentRuns: recentRuns(), calendar: .current)
        WKApplication.shared().scheduleBackgroundRefresh(withPreferredDate: date,
                                                         userInfo: Self.refreshIdentifier as NSString) { @Sendable _ in }
    }

    private func recentRuns() -> [Date] {
        (UserDefaults.standard.array(forKey: Self.runsKey) as? [Double] ?? []).map(Date.init(timeIntervalSince1970:))
    }

    private func recordRun(_ now: Date) {
        let kept = recentRuns().filter { now.timeIntervalSince($0) < 3600 } + [now]
        UserDefaults.standard.set(kept.map(\.timeIntervalSince1970), forKey: Self.runsKey)
    }

    /// Charging = off the wrist (the only public sign, 1d): the iPhone then speaks the hour (criterion 8). Also carries
    /// Snooze / Mute Today, so the iPhone's own hours obey them (review B3). sendMessage reaches the iPhone app only
    /// while the Watch side is reachable (not measured from a background wake); otherwise transferUserInfo, which is
    /// delivered when the iPhone app next runs.
    static var charging: Bool {
        let device = WKInterfaceDevice.current()
        return device.batteryState == .charging || device.batteryState == .full
    }

    func reportWatchState() {
        let device = WKInterfaceDevice.current()
        let level = device.batteryLevel >= 0 ? Double(device.batteryLevel) : nil
        let state = WatchStateReport(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970, charging: Self.charging,
                                     batteryLevel: level, mute: mute, bookedThrough: HourlyRuntime.bookedThrough(lastPlan))
        let report = state.dictionary()
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        if session.isReachable {
            // The handler runs on WatchConnectivity's queue, so it is built outside the main actor (AmikaLog.sendFailed).
            session.sendMessage(report, replyHandler: nil, errorHandler: AmikaLog.sendFailed("watch_state (queued instead)") { _ in
                WCSession.default.transferUserInfo(state.dictionary())
            })
        } else {
            session.transferUserInfo(report)
        }
    }

    // MARK: her voice on tap

    /// The user tapped the hourly (`arrived: false`) or it arrived with the app open (`arrived: true`): her clip in
    /// her voice, else the system voice reads the line. Only when the hour's policy lets her speak (voice off,
    /// haptics only, VoiceOver, workout...; on arrival also Snooze / Mute), and never over a Talk turn (review 1).
    func speak(hour: Date, text: String, arrived: Bool) {
        let settings = inputs?().settings ?? AmikaSettings()
        let conditions = DeviceConditions(lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                          voiceOverRunning: WKAccessibilityIsVoiceOverRunning())
        // Haptics Only (spec 18.9; docs/VOICE.md): the app plays the pattern itself when the hourly arrives with it open.
        if arrived {
            HourVoice.shared.playHapticsOnly(hour: hour, settings: settings, mute: mute, conditions: conditions,
                                             needsReply: inputs?().digest?.alertingCount ?? 0)  // D-59: known senders only
        }
        guard HourlyRuntime.speaksAt(hour, calendar: .current, settings: settings, mute: arrived ? mute : nil,
                                     conditions: conditions),
              isTalking?() != true else { return }
        // Spec 23.5 (watch-screens): at 5% battery the hourly is text and a haptic, no voice.
        guard !LowBattery.textOnly(batteryLevel: DeviceState.batteryLevel) else { return }
        // Voice at :00 (docs/VOICE.md): Companion Mode or the smart alarm may have said this hour already.
        guard HourlyRuntime.shouldSpeak(hour: hour, onArrival: arrived, spokenHours: HourVoice.shared.spokenHours) else { return }
        HourVoice.shared.markSpoken(hour)
        // Arriving with the app open in an hour a Watch route was to speak: the Lab has its line (review N8).
        if arrived {
            let planned = CompanionMode.shared.route(for: hour).route
            // Which voice it is in: the clip's (hers or stock), else the system voice (docs/briefs/own-voice.md).
            if planned.playedByTheWatch {
                HourVoice.shared.recordSpoken(hour: hour, route: planned,
                                              voice: HourlyRuntime.voiceLabel(for: hour, in: HourlyVoiceClips.shared.clips))
            }
        }
        // watch-real: the clip plays once the session is set (off the main thread); if it cannot, the system voice.
        let speed = settings.voiceSpeed
        if HourlyVoiceClips.shared.play(hour: hour, orElse: { [weak self] in self?.speakWithSystemVoice(text, speed: speed) }) { return }
        speakWithSystemVoice(text, speed: speed)
    }

    private func speakWithSystemVoice(_ text: String, speed: VoiceSpeed) {
        // The system voice into an open wake mic: deaf until the synthesizer says the line is over (the delegate
        // below), for at most the cap.
        AlwaysListeningEngine.shared.ownVoice(until: Date().timeIntervalSince1970 + AlwaysListeningPolicy().ownVoiceMax,
                                              source: .systemVoice)
        speech.delegate = self
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = SystemVoice.englishIfReady  // never looked up on main (SystemVoice)
        utterance.rate = speed.speechRate
        speech.speak(utterance)
    }

    // MARK: actions (spec 16.3, M3's HourlyNotificationAction)

    func handle(action identifier: String, hour: Date, text: String, greeting: Bool = false) async {
        // The morning greeting hourly opened: that is the morning, no moment sheet on top today (wrist part 1).
        if greeting && identifier != HourlyNotificationAction.snooze1h.rawValue
            && identifier != HourlyNotificationAction.muteToday.rawValue {
            MomentsWatch.shared.greetingOpened()
        }
        if identifier == UNNotificationDefaultActionIdentifier {
            speak(hour: hour, text: text, arrived: false)
            return
        }
        guard let action = HourlyNotificationAction(rawValue: identifier) else { return }
        if action == .openDigest { onOpenDigest?() }
        let new = HourlyNotificationPlan.apply(action, now: Date(), calendar: .current, mute: mute)
        if new != mute {
            mute = new
            if let data = try? JSONEncoder().encode(new) { UserDefaults.standard.set(data, forKey: Self.muteKey) }
            reportWatchState()  // the iPhone's own hours obey it too (review B3)
            SmartAlarmChain.shared.recheck()  // voice at :00: a muted or snoozed hour is disarmed before its alarm
        }
        await replan()
    }
}

extension HourlyScheduler {
    /// For the app's Delete All (review 12): pending hourlies (they carry the line), clips, mute and wake history.
    func wipe() async {
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: HourlyRuntime.staleIdentifiers(pending: pending, keep: [], phone: false))
        HourlyVoiceClips.shared.wipe()
        mute = nil
        lastPlan = []
        UserDefaults.standard.removeObject(forKey: Self.muteKey)
        UserDefaults.standard.removeObject(forKey: Self.runsKey)
        UserDefaults.standard.removeObject(forKey: Self.newsKey)
    }
}

extension HourlyScheduler: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let content = response.notification.request.content
        if content.categoryIdentifier == WatchQuickReply.reminderCategory {
            // everywhere step 4: Done ends her reminder, Later books it again in an hour
            let action = response.actionIdentifier
            let text = content.userInfo[WatchQuickReply.textKey] as? String  // a String crosses to the main actor; content can't
            let done = UncheckedCompletion(completionHandler)
            Task { @MainActor in
                WatchSurfaces.answered(action, text: text)
                done.call()
            }
            return
        }
        // She tapped their wrist and they tapped back (watch-alive step 2): open listening. The turn's words go to the
        // iPhone over watch-link's acked messages, as any Talk.
        if WristTap.route(category: content.categoryIdentifier, action: response.actionIdentifier) == .talk {
            let done = UncheckedCompletion(completionHandler)
            Task { @MainActor in
                IntentInbox.shared.requestTalk()
                done.call()
            }
            return
        }
        guard content.categoryIdentifier == HourlyNotification.categoryIdentifier else {
            // Heart: a tapped notification with a moment link (amika://moment/bedtime, the wind-down mirrored from the
            // iPhone) opens the moment (AmikaCore MomentLink). Anything else: nothing to do here.
            guard let url = MomentLink.url(fromUserInfo: content.userInfo), MomentLink.kind(for: url) != nil else {
                completionHandler(); return
            }
            let done = UncheckedCompletion(completionHandler)
            Task { @MainActor in
                MomentsWatch.shared.open(url)
                done.call()
            }
            return
        }
        let hour = Date(timeIntervalSince1970: content.userInfo["hour_start"] as? Double ?? Date().timeIntervalSince1970)
        let action = response.actionIdentifier
        let text = content.body
        let greeting = content.userInfo["greeting"] as? Bool ?? false
        // Completion only once the action is applied (Snooze / Mute re-plan before the app is suspended, review 3).
        let done = UncheckedCompletion(completionHandler)
        Task { @MainActor in
            await HourlyScheduler.shared.handle(action: action, hour: hour, text: text, greeting: greeting)
            done.call()
        }
    }

    /// The hour arrives while the app is open: show it and let her say it right away.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let content = notification.request.content
        if content.categoryIdentifier == WatchQuickReply.reminderCategory || content.categoryIdentifier == WatchQuickReply.category {
            Task { @MainActor in WatchSurfaces.nudgeHaptic() }  // everywhere step 4: her nudge's own tap, in front
            completionHandler([.banner, .sound])  // review-57 SHOULD 6: its sound stays, as before
            return
        }
        guard content.categoryIdentifier == HourlyNotification.categoryIdentifier else { completionHandler([.banner, .sound]); return }
        let hour = Date(timeIntervalSince1970: content.userInfo["hour_start"] as? Double ?? Date().timeIntervalSince1970)
        let text = content.body
        let greeting = content.userInfo["greeting"] as? Bool ?? false
        Task { @MainActor in
            if greeting { MomentsWatch.shared.greetingOpened() }  // she greets on screen: no second sheet (wrist part 1)
            HourlyScheduler.shared.speak(hour: hour, text: text, arrived: true)
        }
        completionHandler([.banner])
    }
}

/// The delegate's completion handler, carried into the main-actor task that finishes the action.
private struct UncheckedCompletion: @unchecked Sendable {
    // isolation: holds the framework's own completion handler as given, never a literal from @MainActor code
    let call: () -> Void
    init(_ call: @escaping () -> Void) { self.call = call }
}

/// The planned hours, for the user and for the UI test (`-AmikaUITest -AmikaHourlyList`, fixed clock).
struct HourlyScheduleView: View {
    let slots: [HourlySlot]

    var body: some View {
        // Twelve rows at most: a plain (non-lazy) stack, so every row exists for VoiceOver and the UI test at once.
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(slots.enumerated()), id: \.offset) { index, slot in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(slot.hourLabel).font(.headline)
                        Text(slot.notification?.body ?? "Silent: \(slot.silentReason)").font(.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("hourlySlot-\(index)")
                }
            }
        }
        .navigationTitle("Hourly")
    }

    /// A fixed afternoon in New York with a fresh digest: 4pm-10pm notify, 11pm-6am silent (quiet hours), 7am again.
    static func uiTestSlots() -> [HourlySlot] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 15, minute: 45))!
        let digest = HourlyDigestInfo(summary: "You have 2 that need you: Sarah about dinner, Mike about code review.",
                                      needsReplyCount: 2, receivedAt: now)
        return HourlyNotificationPlan.plan(after: now, hours: 12, calendar: calendar, clock: .twelve, settings: AmikaSettings(),
                                           mute: nil, digest: digest)
    }
}

#if DEBUG
extension HourlyScheduler {
    /// UI tests (mouth-everywhere): `-AmikaUITestMouthHourlyClip <seconds>` plays a made-up hourly clip, and
    /// `-AmikaUITestMouthSystemVoice <seconds>` has this hourly's system voice read a made-up line, after `<seconds>`.
    fileprivate func uiTestMouth() {
        let args = ProcessInfo.processInfo.arguments
        func delay(_ name: String) -> TimeInterval? {
            guard let i = args.firstIndex(of: name) else { return nil }
            return i + 1 < args.count ? TimeInterval(args[i + 1]) ?? 4 : 4
        }
        if let seconds = delay("-AmikaUITestMouthHourlyClip") { HourlyVoiceClips.uiTestPlayMadeUpClip(after: seconds) }
        if let seconds = delay("-AmikaUITestMouthSystemVoice") {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(seconds))
                guard let self else { return }
                self.speech.delegate = self
                let utterance = AVSpeechUtterance(string: MadeUpSpeech.uiTestLine)
                utterance.voice = SystemVoice.englishIfReady
                self.speech.speak(utterance)
                AmikaLog.app.notice("MOUTH-PROOF watch system voice asked to speak")
            }
        }
    }
}
#endif

extension HourlyScheduler: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in AlwaysListeningEngine.shared.ownVoice(until: nil, source: .systemVoice) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in AlwaysListeningEngine.shared.ownVoice(until: nil, source: .systemVoice) }
    }
}

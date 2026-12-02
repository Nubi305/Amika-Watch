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
    private let center = UNUserNotificationCenter.current()
    private let speech = AVSpeechSynthesizer()
    private(set) var mute: HourlyMute?
    private(set) var lastPlan: [HourlyNotification] = []
    /// Set by the view model: shows the Digest screen (Open Digest action).
    var onOpenDigest: (@MainActor () -> Void)?
    /// Set by the view model: what the plan is built from.
    var inputs: (@MainActor () -> (settings: AmikaSettings, digest: HourlyDigestInfo?))?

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
        center.setNotificationCategories([UNNotificationCategory(identifier: HourlyNotification.categoryIdentifier,
                                                                 actions: actions, intentIdentifiers: [])])
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true  // else batteryState reads .unknown (1d)
        NotificationCenter.default.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { _ in
            Task { @MainActor in await HourlyScheduler.shared.replan() }  // spec 16.7: travel moves the hours
        }
    }

    func requestPermission() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    // MARK: plan (M3's HourlyNotificationPlan; clips from HourlyRuntime)

    /// Rebuilds the next hours' notifications. Silent hours get none; old ones of ours are removed.
    func replan(now: Date = Date()) async {
        guard let inputs = inputs?() else { return }
        let calendar = Calendar.current
        let notes = HourlyNotificationPlan.notifications(after: now, hours: Self.hoursAhead, calendar: calendar,
                                                         clock: HourClock.preferred(), settings: inputs.settings, mute: mute,
                                                         digest: inputs.digest)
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
        let sound = HourlyRuntime.sound(for: note, speaks: false, clips: clips, customSounds: false)
        content.sound = sound == .silent ? nil : .default
        content.categoryIdentifier = note.categoryIdentifier
        content.threadIdentifier = note.threadIdentifier
        content.interruptionLevel = .active  // Time Sensitive needs a paid account (docs/HOURLY.md 1e)
        content.userInfo = ["hour_start": note.fireDate.timeIntervalSince1970]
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
        reportWatchState()
        requestDigest()
        await replan(now: now)
    }

    func scheduleNextRefresh(now: Date = Date()) {
        let date = BackgroundRefreshPlanner.nextRefresh(after: now, device: .watch,
                                                        lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                                        recentRuns: recentRuns(), calendar: .current)
        WKApplication.shared().scheduleBackgroundRefresh(withPreferredDate: date,
                                                         userInfo: Self.refreshIdentifier as NSString) { _ in }
    }

    private func recentRuns() -> [Date] {
        (UserDefaults.standard.array(forKey: Self.runsKey) as? [Double] ?? []).map(Date.init(timeIntervalSince1970:))
    }

    private func recordRun(_ now: Date) {
        let kept = recentRuns().filter { now.timeIntervalSince($0) < 3600 } + [now]
        UserDefaults.standard.set(kept.map(\.timeIntervalSince1970), forKey: Self.runsKey)
    }

    /// Charging = off the wrist (the only public sign, 1d): the iPhone then speaks the hour (criterion 8).
    /// sendMessage wakes the iPhone app; without a link it is queued with transferUserInfo.
    func reportWatchState() {
        let device = WKInterfaceDevice.current()
        let charging = device.batteryState == .charging || device.batteryState == .full
        let level = device.batteryLevel >= 0 ? Double(device.batteryLevel) : nil
        let report = WatchStateReport(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970, charging: charging,
                                      batteryLevel: level).dictionary()
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        if session.isReachable {
            session.sendMessage(report, replyHandler: nil) { _ in WCSession.default.transferUserInfo(report) }
        } else {
            session.transferUserInfo(report)
        }
    }

    private func requestDigest() {
        WatchConnectivityManager.shared.sendOrQueue(.digestRequest(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970))
    }

    // MARK: her voice on tap

    /// The user tapped the hourly (or it arrived with the app open): her clip, else the system voice reads the line.
    func speak(hour: Date, text: String) {
        let settings = inputs?().settings ?? AmikaSettings()
        guard settings.voice else { return }
        if HourlyVoiceClips.shared.play(hour: hour) { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = settings.voiceSpeed.speechRate
        speech.speak(utterance)
    }

    // MARK: actions (spec 16.3, M3's HourlyNotificationAction)

    func handle(action identifier: String, hour: Date, text: String) async {
        if identifier == UNNotificationDefaultActionIdentifier {
            speak(hour: hour, text: text)
            return
        }
        guard let action = HourlyNotificationAction(rawValue: identifier) else { return }
        if action == .openDigest { onOpenDigest?() }
        let new = HourlyNotificationPlan.apply(action, now: Date(), calendar: .current, mute: mute)
        if new != mute {
            mute = new
            if let data = try? JSONEncoder().encode(new) { UserDefaults.standard.set(data, forKey: Self.muteKey) }
        }
        await replan()
    }
}

extension HourlyScheduler: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let content = response.notification.request.content
        guard content.categoryIdentifier == HourlyNotification.categoryIdentifier else { completionHandler(); return }
        let hour = Date(timeIntervalSince1970: content.userInfo["hour_start"] as? Double ?? Date().timeIntervalSince1970)
        let action = response.actionIdentifier
        let text = content.body
        Task { @MainActor in await HourlyScheduler.shared.handle(action: action, hour: hour, text: text) }
        completionHandler()
    }

    /// The hour arrives while the app is open: show it and let her say it right away.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let content = notification.request.content
        guard content.categoryIdentifier == HourlyNotification.categoryIdentifier else { completionHandler([.banner, .sound]); return }
        let hour = Date(timeIntervalSince1970: content.userInfo["hour_start"] as? Double ?? Date().timeIntervalSince1970)
        let text = content.body
        Task { @MainActor in HourlyScheduler.shared.speak(hour: hour, text: text) }
        completionHandler([.banner])
    }
}

/// The planned hours, for the user and for the UI test (`-AmikaUITest -AmikaHourlyList`, fixed clock).
struct HourlyScheduleView: View {
    let slots: [HourlySlot]

    var body: some View {
        List {
            ForEach(Array(slots.enumerated()), id: \.offset) { index, slot in
                VStack(alignment: .leading, spacing: 2) {
                    Text(slot.hourLabel).font(.headline)
                    Text(slot.notification?.body ?? "Silent: \(slot.silentReason)").font(.footnote).lineLimit(3)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("hourlySlot-\(index)")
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

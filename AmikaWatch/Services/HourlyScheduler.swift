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

    enum Action {
        static let openDigest = "amika-hourly-open-digest"
        static let snooze = "amika-hourly-snooze-1h"
        static let muteToday = "amika-hourly-mute-today"
    }

    private static let muteKey = "amika.hourlyMute"
    private let center = UNUserNotificationCenter.current()
    private let speech = AVSpeechSynthesizer()
    private(set) var mute: HourlyMute?
    private(set) var lastPlan: [HourlySlot] = []
    /// Set by the view model: shows the Digest screen (Open Digest action).
    var onOpenDigest: (@MainActor () -> Void)?
    /// Set by the view model: what the plan is built from.
    var inputs: (@MainActor () -> (settings: AmikaSettings, digest: HourlyDigestSnapshot?))?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: Self.muteKey) {
            mute = try? JSONDecoder().decode(HourlyMute.self, from: data)
        }
    }

    /// Call at launch, before the first scene: the delegate must be set to receive the action taps.
    func configure() {
        center.delegate = self
        let open = UNNotificationAction(identifier: Action.openDigest, title: "Open Digest", options: [.foreground])
        let snooze = UNNotificationAction(identifier: Action.snooze, title: "Snooze 1h", options: [])
        let mute = UNNotificationAction(identifier: Action.muteToday, title: "Mute Today", options: [.destructive])
        center.setNotificationCategories([UNNotificationCategory(identifier: HourlyRuntime.categoryIdentifier,
                                                                 actions: [open, snooze, mute], intentIdentifiers: [])])
        WKInterfaceDevice.current().isBatteryMonitoringEnabled = true  // else batteryState reads .unknown (1d)
        NotificationCenter.default.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { _ in
            Task { @MainActor in await HourlyScheduler.shared.replan() }  // spec 16.7: travel moves the hours
        }
    }

    func requestPermission() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    // MARK: plan

    /// Rebuilds the next hours' notifications. Silent hours get none; old ones of ours are removed.
    func replan(now: Date = Date()) async {
        guard let inputs = inputs?() else { return }
        let calendar = Calendar.current
        let plan = HourlyRuntime.plan(now: now, calendar: calendar, clock: HourClock.preferred(), settings: inputs.settings,
                                      mute: mute, conditions: Self.conditions(), digest: inputs.digest,
                                      clips: HourlyVoiceClips.shared.clips, customSounds: false)
        lastPlan = plan
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: HourlyRuntime.staleIdentifiers(pending: pending, plan: plan))
        for slot in plan {
            try? await center.add(Self.request(for: slot, calendar: calendar))
        }
        HourlyVoiceClips.shared.cleanUp(now: now, plannedHours: plan.map(\.fireDate))
    }

    static func request(for slot: HourlySlot, calendar: Calendar) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "Amika"
        content.body = slot.body
        content.sound = slot.sound == .silent ? nil : .default  // the system tap + chime (no custom sound on watchOS)
        content.categoryIdentifier = HourlyRuntime.categoryIdentifier
        content.threadIdentifier = HourlyRuntime.threadIdentifier
        content.interruptionLevel = .active  // Time Sensitive needs a paid account (docs/HOURLY.md 1e)
        content.userInfo = ["hour_start": slot.fireDate.timeIntervalSince1970]
        // Calendar components with no zone: the system reads them in the zone of the moment, so after travel the
        // pending ones still ring at :00 local even before the next re-plan (spec 16.7).
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: slot.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return UNNotificationRequest(identifier: slot.identifier, content: content, trigger: trigger)
    }

    /// What watchOS lets an app know. Focus, Theater Mode and Water Lock have no public read API: the system holds
    /// notifications back in those modes itself.
    static func conditions() -> DeviceConditions {
        DeviceConditions(lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                         voiceOverRunning: WKAccessibilityIsVoiceOverRunning())
    }

    // MARK: background refresh (spec 2.4, 4.4 step 8)

    /// The wake at about :45. Everything here must finish in a few seconds (docs/HOURLY.md 1c).
    func backgroundRefresh() async {
        scheduleNextRefresh()  // first, so a task cut short still leaves the next one booked
        reportWatchState()
        requestDigest()
        await replan()
    }

    func scheduleNextRefresh(now: Date = Date()) {
        let date = HourlyRuntime.nextRefresh(after: now, calendar: .current)
        WKApplication.shared().scheduleBackgroundRefresh(withPreferredDate: date,
                                                         userInfo: Self.refreshIdentifier as NSString) { _ in }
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
        guard inputs?().settings.voice ?? true else { return }
        if HourlyVoiceClips.shared.play(hour: hour) { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = inputs?().settings.voiceSpeed.speechRate ?? VoiceSpeed.normal.speechRate
        speech.speak(utterance)
    }

    // MARK: actions (spec 16.3, V15_DESIGN section 9)

    func handle(action: String, hour: Date, text: String) async {
        switch action {
        case Action.snooze:
            setMute(HourlyRuntime.snooze(from: hour, now: Date()))
        case Action.muteToday:
            setMute(HourlyRuntime.muteToday(now: Date(), calendar: .current))
        case Action.openDigest:
            onOpenDigest?()
        case UNNotificationDefaultActionIdentifier:
            speak(hour: hour, text: text)
        default:
            return
        }
        await replan()
    }

    private func setMute(_ new: HourlyMute) {
        mute = mute.map { HourlyMute.latest($0, new) } ?? new
        if let data = try? JSONEncoder().encode(mute) { UserDefaults.standard.set(data, forKey: Self.muteKey) }
    }
}

extension HourlyScheduler: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let content = response.notification.request.content
        guard content.categoryIdentifier == HourlyRuntime.categoryIdentifier else { completionHandler(); return }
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
        guard content.categoryIdentifier == HourlyRuntime.categoryIdentifier else { completionHandler([.banner, .sound]); return }
        let hour = Date(timeIntervalSince1970: content.userInfo["hour_start"] as? Double ?? Date().timeIntervalSince1970)
        let text = content.body
        Task { @MainActor in HourlyScheduler.shared.speak(hour: hour, text: text) }
        completionHandler([.banner])
    }
}

/// The scheduled hours, for the user (Settings) and for the UI test (`-AmikaUITest -AmikaHourlyList`, fixed clock).
struct HourlyScheduleView: View {
    let slots: [HourlySlot]

    var body: some View {
        List {
            if slots.isEmpty {
                Text("No hourly taps scheduled (quiet hours, snoozed or off)").accessibilityIdentifier("hourlyEmpty")
            }
            ForEach(Array(slots.enumerated()), id: \.element.identifier) { index, slot in
                VStack(alignment: .leading, spacing: 2) {
                    Text(TimeText.spoken(slot.fireDate, calendar: .current, clock: HourClock.preferred())).font(.headline)
                    Text(slot.body).font(.footnote).lineLimit(3)
                    Text(slot.action.speak ? "Tap + voice on tap" : "Tap only (\(slot.action.reason))")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("hourlySlot-\(index)")
            }
        }
        .navigationTitle("Hourly")
    }

    /// A fixed afternoon in New York with a fresh digest: 16:00 to 22:00 speak, then quiet hours until 7:00.
    static func uiTestSlots() -> [HourlySlot] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 15, minute: 45))!
        let digest = HourlyDigestSnapshot(digestId: "ui", needsReply: 2,
                                          summary: "You have 2 that need you: Sarah about dinner, Mike about code review.",
                                          fetchedAt: now)
        return HourlyRuntime.plan(now: now, calendar: calendar, clock: .twelve, settings: AmikaSettings(), mute: nil,
                                  conditions: DeviceConditions(), digest: digest, clips: [], customSounds: false)
    }
}

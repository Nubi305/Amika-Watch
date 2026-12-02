// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Device behaviour is not measured.
import SwiftUI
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

    var body: some View {
        Section {
            Toggle("Morning greeting", isOn: $model.settings.momentMorning)
                .accessibilityIdentifier("momentMorningToggle")
            Toggle("Heart check-in", isOn: $model.settings.momentStress)
                .accessibilityIdentifier("momentStressToggle")
            Toggle("Bedtime wind-down", isOn: $model.settings.momentBedtime)
                .accessibilityIdentifier("momentBedtimeToggle")
        } header: {
            Text("Moments")
        } footer: {
            Text(MomentText.limitFooter)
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
        let center = UNUserNotificationCenter.current()
        guard let notice = BedtimeSchedule.notice(settings: settings, device: .phone(paired: paired, watchAppInstalled: installed)) else {
            center.removePendingNotificationRequests(withIdentifiers: [BedtimeNotice.identifier])
            return
        }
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
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
        center.add(UNNotificationRequest(identifier: BedtimeNotice.identifier, content: content, trigger: trigger))
    }
}

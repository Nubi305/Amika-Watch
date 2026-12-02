// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI. Device behaviour is not measured.
import UIKit
import UserNotifications
import AmikaCore

/// The Watch thread screen's Mark Done and Open on iPhone (spec 4.1 ThreadDetailView): a relay, nothing more.
/// `thread_action` from the Watch is carried out here and answered with one `thread_action_result`.
/// The decisions and texts are AmikaCore ThreadActionRelay's (tested).
@MainActor
enum WatchThreadRelay {
    /// PhoneModel's relay hands over what it does not handle itself. True when it was a thread action.
    @discardableResult
    static func handle(_ message: WCMessage, model: PhoneModel) -> Bool {
        guard case .threadAction(let ask) = message else { return false }
        Task {
            let result = await ThreadActionRelay.answer(ask, now: Date().timeIntervalSince1970, markDone: { request in
                try await model.client().markDone(request)
            }, open: {
                await open(ask)
            })
            if ask.action == .markDone, result.success { await model.refreshDigest(force: true) }  // pushes the new digest
            PhoneConnectivityManager.shared.sendOrQueue(.threadActionResult(result))
        }
        return true
    }

    /// Selects the Digest tab. With the app in the background a notification leads there (no sender, no text:
    /// the lock screen learns nothing). No custom sound (spec 19.2).
    private static func open(_ ask: ThreadActionAsk) async {
        AppNavigator.shared.open(ThreadActionRelay.openDeepLink)
        guard UIApplication.shared.applicationState != .active else { return }
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .badge])) ?? false
        guard granted else { return }
        let content = UNMutableNotificationContent()
        content.title = ThreadActionRelay.openNotificationTitle
        content.body = ThreadActionRelay.openNotificationBody
        content.threadIdentifier = "amika-open-thread"
        content.userInfo = ["deep_link": ThreadActionRelay.openDeepLink]
        // PhoneModel's Delete All removes every delivered notification, this one included.
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: ThreadActionRelay.openNotificationIdentifierPrefix + ask.id, content: content, trigger: nil))
    }
}

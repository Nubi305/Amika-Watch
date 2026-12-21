// She taps your wrist (docs/briefs/watch-alive.md step 2). Her line, booked on the iPhone after the one proactive gate
// (D-27809), arrives on the Watch as a notification of category SpeaksFirstPlan.categoryIdentifier; this draws it as her
// face and her words. A tap on it, or its Talk button, opens the app listening (HourlyScheduler's delegate, WristTap.route):
// the person's own act on her own notification, never a link (D-447). What it shows is AmikaCore WristTap's (tested on
// Linux); the check-in after a flagged turn is only ever its fixed line (R-2200). NOT MEASURED on a real Watch.
import SwiftUI
import UserNotifications
import WatchKit
import AmikaCore

/// Her face and her line, on the notification's long look.
struct WristTapView: View {
    let card: WristTap.Card

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                AmikaAvatar(state: card.state, size: 72)
                Text(card.line)
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("wristTapLine")
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// The long look for her line (AmikaWatchApp's WKNotificationScene).
final class WristTapController: WKUserNotificationHostingController<WristTapView> {
    private var card = WristTap.card(body: "", kind: nil)

    override var body: WristTapView { WristTapView(card: card) }

    override func didReceive(_ notification: UNNotification) {
        let content = notification.request.content
        card = WristTap.card(body: content.body, kind: content.userInfo["kind"] as? String)
    }
}

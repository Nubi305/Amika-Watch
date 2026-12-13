// Wrist part 4 (docs/briefs/wrist.md): "Remind me at 4pm to stretch" -> one local notification at 16:00. The iPhone
// gets the reminder with her reply (the Bridge's `reminder` field) and hands it to the Watch (reminder_set), or books
// it itself when no Watch app is there (AmikaCore ReminderPlan.device): one device, one alert.
// Checked here: the plan and the message, in AmikaCore tests. Not measured: the alert on a real Watch.
import Foundation
import UserNotifications
import AmikaCore

enum ReminderBooking {
    /// Books the reminder on this device. The id is the reminder's, so a second copy replaces the first.
    static func book(_ push: ReminderPush, now: Date = Date()) {
        guard let note = ReminderPlan.notification(for: push, now: now) else { return }
        book(note)
        AmikaLog.app.info("reminder booked")
    }

    /// Wrist part 5: the 21:00 summary from the digest just received, booked (its words refreshed) or removed.
    static func evening(eveningAt: TimeInterval?, text: String?, settings: AmikaSettings, now: Date = Date()) {
        switch EveningSummaryPlan.action(eveningAt: eveningAt, text: text, now: now, settings: settings) {
        case .book(let note): book(note)
        case .remove: UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [EveningSummaryPlan.identifier])
        }
    }

    /// One notification at its time; the same id replaces what was booked.
    static func book(_ note: ReminderNotification) {
        let (content, trigger) = request(note)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger)) { @Sendable _ in }
    }

    /// Round 28 (PhoneHands): booked and iOS's own answer awaited: true when it took it, false on its error.
    /// needs-you: `tag` gives a hands reminder its category (Done, Later (1 hour)) and the item's id in user info.
    static func bookWaiting(_ note: ReminderNotification, tag: (category: String, userInfo: [String: String])? = nil) async -> Bool {
        do {
            let (content, trigger) = request(note, tag: tag)
            try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    static func request(_ note: ReminderNotification, tag: (category: String, userInfo: [String: String])? = nil)
        -> (UNMutableNotificationContent, UNCalendarNotificationTrigger) {
        let content = UNMutableNotificationContent()
        content.title = note.title
        content.body = note.body
        content.sound = .default
        content.threadIdentifier = ReminderPlan.threadIdentifier
        content.interruptionLevel = .active
        // Ways in: a tap opens the reminder's place (AmikaCore AmikaLinks.booked, read by NotificationRouter).
        var info = [NotificationRouter.deepLinkKey: AmikaLinks.booked(identifier: note.identifier).string]
        if let tag {
            content.categoryIdentifier = tag.category
            info.merge(tag.userInfo) { old, _ in old }
        }
        content.userInfo = info
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: note.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return (content, trigger)
    }

    /// Delete All: the pending reminders carry his words.
    static func wipe() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ReminderPlan.ours(pending) + [EveningSummaryPlan.identifier])
    }
}

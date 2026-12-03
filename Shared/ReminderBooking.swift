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
        let content = UNMutableNotificationContent()
        content.title = note.title
        content.body = note.body
        content.sound = .default
        content.threadIdentifier = ReminderPlan.threadIdentifier
        content.interruptionLevel = .active
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: note.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: note.identifier, content: content, trigger: trigger)) { @Sendable _ in }
        AmikaLog.app.info("reminder booked")
    }

    /// Delete All: the pending reminders carry his words.
    static func wipe() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ReminderPlan.ours(pending))
    }
}

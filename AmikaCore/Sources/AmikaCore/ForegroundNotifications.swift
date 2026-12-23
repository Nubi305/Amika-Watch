import Foundation

/// Which of the iPhone's own notifications are shown and sounded while the app is open (the delegate's willPresent).
/// A notification the person booked or one of hers must not vanish because the app happens to be in front: the hourly,
/// Amika's alerts, the bedtime wind-down, a reminder, the 21:00 summary and her first words show as when it is closed.
/// Others (the Watch's Look request, action failures) keep the old default: not shown, the app is in front.
public enum ForegroundNotifications {
    public static func shows(identifier: String, category: String, thread: String) -> Bool {
        category == HourlyNotification.categoryIdentifier
            || identifier.hasPrefix(AlertNotificationContent.identifierPrefix)
            || BedtimeNotice.allIdentifiers.contains(identifier)  // heart (D-62): the iPhone's own wind-down
            || identifier.hasPrefix(ReminderPlan.prefix) || thread == ReminderPlan.threadIdentifier  // wrist part 4
            || identifier == EveningSummaryPlan.identifier  // wrist part 5
            || identifier.hasPrefix(SpeaksFirstPlan.identifierPrefix)  // speaks-first
            || category == HerMessages.notificationCategory  // her-messages: a contact's alert, a reply she holds
            || category == HerMessages.heldCategory || category == HerMessages.dueCategory  // her-messages step 3
            || identifier.hasPrefix(Habits.prefix) || identifier.hasPrefix(Birthdays.prefix)  // round 3
    }
}

import Foundation

// awake-2 step 6 (ruling D-27853, from the person's own iPhone: a reminder came due with Amika open and in front, and
// only a banner without its words showed): when a reminder they asked for comes due with the app open, she says it
// in Chat as a line of hers ("It's 11:20. This is a test."), spoken when her voice is on, and it stays in Chat. With
// the app closed, a tap on its banner opens her on that line.
//
// Care: the words are theirs and were screened when the reminder was set (a flagged turn books nothing, D-138), and a
// reminder they set still rings in a care episode. Her line here has no flourish in any case; in a care episode it
// is shown and not spoken aloud.

public enum ReminderSaid {
    public static let prefix = "reminder-said-"
    /// A reminder that rang longer ago than this is not said on a tap: it is old news (it stays in Needs you).
    public static let fresh: TimeInterval = 12 * 3600
    /// A notification is shown a moment before or after its time.
    public static let slack: TimeInterval = 5

    /// The Chat line's id: once for each ring of each reminder.
    public static func chatId(_ booking: HandsBooking) -> String { prefix + booking.id + "-" + String(Int(booking.fireAt)) }

    /// Her line: the time as she says it, then their words as a sentence, or the deed.
    /// "It's 11:20. This is a test." · "It's 5. Time to call your mom." · "It's noon. Here's your reminder."
    public static func line(text: String, fireAt: Date, timeZone: TimeZone) -> String {
        let now = "It's \(HerReminder.spokenTime(fireAt, timeZone: timeZone))."
        guard let (words, deed) = HerReminder.what(text) else { return "\(now) Here's your reminder." }
        if deed { return "\(now) Time to \(words)." }
        return "\(now) \(words.prefix(1).uppercased() + words.dropFirst())."
    }

    /// Whether she says `booking` now: a reminder (not an alarm or a timer, which keep their own sound and screen)
    /// that has come due, and not long ago.
    public static func says(_ booking: HandsBooking, now: Date) -> Bool {
        let t = now.timeIntervalSince1970
        return booking.kind == .reminder && booking.fireAt <= t + slack && t - booking.fireAt < fresh
    }

    /// The reminder a notification is for: its first ring only (a persistent reminder's "Still waiting" follow-ups
    /// are not said again in Chat).
    public static func booking(notification identifier: String, in ledger: HandsLedger, now: Date) -> HandsBooking? {
        (ledger.items + ledger.fired(now: now)).first { $0.kind == .reminder && $0.notificationId == identifier }
    }

    /// The reminder a tap opened (NotificationRouter .reminderOpened: NeedsYouList.reminderId).
    public static func booking(item: String, in ledger: HandsLedger, now: Date) -> HandsBooking? {
        (ledger.items + ledger.fired(now: now)).first { $0.kind == .reminder && NeedsYouList.reminderId($0) == item }
    }
}

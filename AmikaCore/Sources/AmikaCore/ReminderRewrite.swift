import Foundation

// Review 52, MUST 1: writing a pending reminder again (a care episode began, the Lock Screen switch changed) must never
// delete the reminder the person set. A rewrite books her new line under the reminder's other id (each reminder has
// two: `notificationId` and `rewriteNotificationId`), and the one pending before goes only once iOS has confirmed the
// new one. Refused, or no answer in time: the new one is withdrawn (by its own id only) and the one they set stays,
// as the ledger says. A fresh booking keeps its own path (withdrawn on no answer, D-26826).

/// The notification center as a rewrite sees it (the app's is UNUserNotificationCenter; tests use a fake).
public protocol ReminderRewriteCenter: Sendable {
    /// The ids pending now.
    func pendingIds() async -> Set<String>
    /// Books `note`: true once iOS took it, false when it refused, nil when it did not answer in time. A booking
    /// iOS takes after nil is withdrawn by the center itself, by its own id.
    func book(_ note: ReminderNotification) async -> Bool?
    func remove(_ ids: [String]) async
}

public extension HandsBooking {
    /// The other id a reminder's notification may be pending under after a rewrite.
    var rewriteNotificationId: String { notificationId + "-b" }
}

public enum ReminderRewrite {
    public enum Outcome: Sendable, Equatable {
        /// The new line is pending under `new`; `old` was removed after iOS confirmed it.
        case replaced(old: String, new: String)
        /// Not confirmed: the one pending before (`kept`) stays, untouched.
        case kept(String)
        /// Nothing of it was pending (it rang, or it was taken back): nothing is booked here.
        case notPending
    }

    /// Writes `booking`'s pending notification again as `note` (its words, its time).
    public static func run(_ booking: HandsBooking, note: ReminderNotification, center: some ReminderRewriteCenter) async -> Outcome {
        let ids = [booking.notificationId, booking.rewriteNotificationId]
        let pending = await center.pendingIds()
        guard let old = ids.first(where: pending.contains) else { return .notPending }
        let new = old == ids[0] ? ids[1] : ids[0]
        var replacement = note
        replacement.identifier = new
        guard await center.book(replacement) == true else {
            await center.remove([new])  // only the new one; the reminder they set stays
            return .kept(old)
        }
        await center.remove([old])
        return .replaced(old: old, new: new)
    }
}

import Foundation

// docs/briefs/awake-2.md step 5: the leave nudge's two answers, on the Lock Screen and on the Watch's mirror of it
// (the iPhone's notification, its category in NotificationCatalog and its route in NotificationRouter: the path
// habits' Done uses). Neither opens the app.
//
// "On my way": nothing more is said about that event: what is pending for it is withdrawn and no later wake plans it
// again (LeaveAway.plan keeps the answer until the event starts).
// "10 more minutes": she says it once more ten minutes from the tap, and no wake moves that; when the event starts
// before then, nothing more is said (a nudge after the start only nags).
//
// A changed event (another start or title: another key) is another event: it is planned afresh.

public enum LeaveAnswer: String, Codable, Sendable, Equatable, CaseIterable {
    case onMyWay, tenMore
}

public enum LeaveNotification {
    public static let category = "amika-leave"
    public static let onMyWayAction = "amika-leave.on-my-way"
    public static let tenMoreAction = "amika-leave.ten-more"
    /// The nudge's key (LeaveTime.key), in the notification's user info.
    public static let keyKey = "leave_key"

    /// The notification's buttons, in order: (action id, title, answer).
    public static let buttons: [(String, String, LeaveAnswer)] = [
        (onMyWayAction, "On my way", .onMyWay),
        (tenMoreAction, "10 more minutes", .tenMore),
    ]

    public static func answer(action: String) -> LeaveAnswer? { buttons.first { $0.0 == action }?.2 }
}

public enum LeaveAnswers {
    /// "10 more minutes".
    public static let more: TimeInterval = 10 * 60

    public struct Outcome: Sendable, Equatable {
        /// What the app keeps now.
        public var kept: [LeaveNudge]
        /// Pending notifications to withdraw.
        public var cancel: [String] = []
        /// The one more nudge to book, under the same identifier.
        public var book: LeaveNudge? = nil
    }

    /// What an answer does to what is booked. An unknown key, or an event already begun: nothing.
    public static func apply(_ answer: LeaveAnswer, key: String, booked: [LeaveNudge], now: Date) -> Outcome {
        guard let i = booked.firstIndex(where: { $0.key == key }), booked[i].start > now else { return Outcome(kept: booked) }
        var kept = booked
        var nudge = kept[i]
        nudge.answer = answer
        switch answer {
        case .onMyWay:
            kept[i] = nudge
            return Outcome(kept: kept, cancel: [nudge.identifier])
        case .tenMore:
            let again = now.addingTimeInterval(more)
            guard again < nudge.start else {
                kept[i] = nudge
                return Outcome(kept: kept, cancel: [nudge.identifier])
            }
            nudge.fireAt = again
            kept[i] = nudge
            return Outcome(kept: kept, book: nudge)
        }
    }

    /// Her line ten minutes on: "Time to go: "dentist" is at 3."
    public static func line(_ n: LeaveNudge, timeZone: TimeZone, hideWords: Bool = false, care: CareSubjects = .none) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let at = MorningDay.time(n.start, cal)
        guard !hideWords, let title = OutsideWords.plan(n.title, care: care) else { return "Time to go, to be there by \(at)." }
        return "Time to go: \(title) is at \(at)."
    }

    public static func notification(_ n: LeaveNudge, timeZone: TimeZone, hideWords: Bool = false,
                                    care: CareSubjects = .none) -> ReminderNotification {
        ReminderNotification(identifier: n.identifier, fireDate: n.fireAt, title: HerReminder.title,
                             body: line(n, timeZone: timeZone, hideWords: hideWords, care: care), interruption: .timeSensitive)
    }
}

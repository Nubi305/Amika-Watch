import Foundation

// Reminders that land (docs/research/REPO_SWEEP_2026-12.md idea #3; the idea from Open Habit, MIT, rebuilt here,
// R-017). Each reminder has a strength, read from the person's own words when they set it; plain words give gentle.
//
// - gentle: her notification with Done and the snoozes (remind-me item 1). The default.
// - firm: a Live Activity countdown on the Lock Screen from `firmLead` before it is due ("with a countdown").
// - urgent: an AlarmKit alarm that rings through Silent and Focus. Only when they ask for one ("make it an alarm",
//   "ring even if I'm on silent"); never chosen for them.
// - persistent: her notification again every `every` until they mark it done, at most `maxFollowUps` times
//   ("keep reminding me until I do").
// The strength words are taken out of what she is to remind them of, so "call Sam and keep reminding me" reminds them
// to "call Sam".

public enum ReminderStrength: String, Codable, Sendable, CaseIterable {
    case gentle, firm, urgent, persistent

    /// A firm reminder's countdown starts this long before it is due.
    public static let firmLead: TimeInterval = 15 * 60
    /// A Live Activity lasts at most this long on iOS: a firm reminder further off starts its countdown when the app is
    /// next in front within reach (or rings gentle).
    public static let liveActivityReach: TimeInterval = 8 * 3600
    /// A persistent reminder comes back this often by default, and never more or less often than the bounds.
    public static let every: TimeInterval = 10 * 60
    public static let everyBounds: ClosedRange<TimeInterval> = (5 * 60)...(30 * 60)
    /// At most this many follow-ups after the first ring.
    public static let maxFollowUps = 6

    static let urgentWords = PyRe(#"(?:,|\band\b|\bbut\b)?\s*(?:(?:please )?make it (?:an|a real|a loud) alarm|as an alarm|like an alarm|with an alarm|(?:an )?alarm[- ]strength|ring (?:it )?(?:out )?loud(?:ly)?|(?:even )?(?:if|when|though) (?:i'?m|i am|my phone'?s|my phone is) (?:on )?(?:silent|do not disturb|in a focus)|through (?:silent|do not disturb|my focus|focus))\b"#)
    static let persistentWords = PyRe(#"(?:,|\band\b)?\s*(?:keep (?:on )?(?:reminding|bugging|nagging) me|nag me|don'?t (?:let me forget|stop reminding me)|(?:keep|go on) at me|remind me (?:again and again|every (?:few|\d+) minutes))(?: (?:about it|until (?:i (?:do|did|have done|'?ve done) (?:it|that)|it'?s done|i say (?:it'?s )?done|i mark it done)))?\b"#)
    static let firmWords = PyRe(#"(?:,|\band\b)?\s*(?:with a count ?down|show (?:me )?a count ?down|count (?:it )?down(?: for me)?|on my lock screen)\b"#)
    static let everyWords = PyRe(#"every (\d+) minutes"#)

    /// The strength their words ask for, and their words without it.
    public static func read(_ text: String) -> (strength: ReminderStrength, text: String) {
        var words = text
        var found = ReminderStrength.gentle
        for (strength, re) in [(ReminderStrength.urgent, urgentWords), (.persistent, persistentWords), (.firm, firmWords)] {
            let lower = words.lowercased()
            guard let m = re.search(lower) else { continue }
            if found == .gentle { found = strength }
            words = (words as NSString).replacingCharacters(in: NSRange(location: m.start(), length: m.end() - m.start()), with: "")
        }
        let tidy = words.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
        return (found, tidy)
    }

    /// How often a persistent reminder comes back: their "every N minutes" within the bounds, else the default.
    public static func every(in text: String) -> TimeInterval {
        guard let n = everyWords.search(text.lowercased())?.group(1).flatMap(Double.init) else { return every }
        return min(max(n * 60, everyBounds.lowerBound), everyBounds.upperBound)
    }

    /// A persistent reminder's follow-up times after it first rings at `fireAt`.
    public static func followUps(fireAt: TimeInterval, every: TimeInterval = every, cap: Int = maxFollowUps) -> [TimeInterval] {
        let step = min(max(every, everyBounds.lowerBound), everyBounds.upperBound)
        return (1...max(cap, 1)).map { fireAt + Double($0) * step }
    }

    /// A follow-up's notification identifier (under the reminder's, so a Done takes them all back).
    public static func followUpId(_ notificationId: String, _ n: Int) -> String { notificationId + "-again\(n)" }
    public static func followUpIds(_ notificationId: String, cap: Int = maxFollowUps) -> [String] {
        (1...max(cap, 1)).map { followUpId(notificationId, $0) }
    }

    /// When a firm reminder's countdown starts, or nil when it is due too far off for a Live Activity now (it starts when
    /// the app is next in front within reach) or already due.
    public static func countdownStart(fireAt: Date, now: Date) -> Date? {
        guard fireAt > now, fireAt.timeIntervalSince(now) <= liveActivityReach else { return nil }
        return max(now, fireAt.addingTimeInterval(-firmLead))
    }

    /// What she adds to her "Okay" so they know how it will land (gentle: nothing).
    public var confirmation: String? {
        switch self {
        case .gentle: nil
        case .firm: "You'll see a countdown on your Lock Screen before it."
        case .urgent: "It'll ring like an alarm, even on silent."
        case .persistent: "I'll keep reminding you until you mark it done."
        }
    }
}

public extension HandsBooking {
    /// Rings through AlarmKit (Silent and Focus) rather than a notification: alarms and timers, and a reminder they
    /// asked to be alarm-strength.
    var rings: Bool { kind != .reminder || strength == .urgent }

    /// A persistent reminder's follow-up notification ids (none for the rest).
    var followUpIds: [String] {
        kind == .reminder && strength == .persistent ? ReminderStrength.followUpIds(notificationId) : []
    }

    /// Its follow-ups under either id a rewrite may have left each (ReminderRewrite): what a Done or a cancel removes.
    var followUpIdsEither: [String] { followUpIds.flatMap { [$0, ReminderRewrite.other($0)] } }

    /// Every notification id the booking may have pending or delivered: its own and its follow-ups, each under either
    /// id a rewrite may have left it (ReminderRewrite).
    var allNotificationIds: [String] {
        (kind == .reminder ? [notificationId, rewriteNotificationId] : [notificationId]) + followUpIdsEither
    }

    /// A persistent reminder's follow-ups: the same notification again at each follow-up time, each under its own id,
    /// "Still waiting: " before her line. None for the rest.
    func followUps(of note: ReminderNotification) -> [ReminderNotification] {
        guard kind == .reminder, strength == .persistent else { return [] }
        let times = ReminderStrength.followUps(fireAt: fireAt, every: every ?? ReminderStrength.every)
        return times.enumerated().map { i, t in
            var again = note
            again.identifier = ReminderStrength.followUpId(notificationId, i + 1)
            again.fireDate = Date(timeIntervalSince1970: t)
            again.body = "Still waiting: " + note.body
            return again
        }
    }
}

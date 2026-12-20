import Foundation

// docs/briefs/wrist.md: what the wrist does by itself. Part 3 here (Companion Mode started by itself in the
// morning); reminders and the 21:00 summary below it.

/// Opt-in "Start Companion Mode when I first open the app in the morning" (part 3). watchOS starts a workout session
/// only from the app in front, so "by itself" means: the first time the app comes to the front after quiet hours end,
/// it starts as if Start were tapped. Once per morning: a stop later that day (a guard, or the user's Stop) is not
/// undone by the next open, so "a stop never restarts by itself" still holds within a day.
public enum CompanionAutoStart {
    /// UserDefaults key of the last automatic start (a time, nothing else).
    public static let lastKey = "amika.companion.autoStartedAt"

    /// Start now? `canStart`: Companion Mode is ready (not running, nothing stops it: CompanionGuard).
    public static func shouldStart(now: Date, calendar: Calendar, settings: AmikaSettings, canStart: Bool,
                                   lastAutoStart: Date?) -> Bool {
        guard settings.companionAutoStart, settings.companionMode, canStart,
              !settings.quietHours.contains(now, calendar: calendar) else { return false }
        let morning = morningStart(before: now, calendar: calendar, quietHours: settings.quietHours)
        return lastAutoStart.map { $0 < morning } ?? true
    }

    /// When the current "morning" began: the latest end of quiet hours at or before `now`, or the start of today when
    /// quiet hours are off.
    public static func morningStart(before now: Date, calendar: Calendar, quietHours: QuietHours) -> Date {
        let today = calendar.startOfDay(for: now)
        guard quietHours.enabled, quietHours.start != quietHours.end else { return today }
        let end = calendar.date(bySettingHour: quietHours.end.hour, minute: quietHours.end.minute, second: 0, of: now) ?? today
        return end <= now ? end : calendar.date(byAdding: .day, value: -1, to: end) ?? end
    }
}

// MARK: - reminders (part 4)

/// The `reminder` field of the Bridge's /talk reply and of the stream's `done` (bridge/reminders.py): "Remind me at 4pm
/// to stretch" -> `{id, at: "16:00", day: "2026-12-01", fire_at: "2026-12-01T16:00:00-05:00", text: "stretch"}`.
public struct TalkReminder: Codable, Sendable, Equatable {
    public var id: String
    public var at: String
    public var day: String
    public var fireAt: String
    public var text: String

    enum CodingKeys: String, CodingKey { case id, at, day, fireAt = "fire_at", text }

    public init(id: String, at: String, day: String, fireAt: String, text: String) {
        self.id = id
        self.at = at
        self.day = day
        self.fireAt = fireAt
        self.text = text
    }

    /// The instant to ring (the offset in `fire_at` makes it absolute). nil when unreadable.
    public var fireDate: Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: fireAt)
    }

    /// What goes to the Watch. nil when the time is unreadable.
    public func push(now: Date) -> ReminderPush? {
        fireDate.map { ReminderPush(id: id, fireAt: $0.timeIntervalSince1970, text: text, timestamp: now.timeIntervalSince1970) }
    }
}

/// iPhone -> Watch: book this reminder (WCMessage `reminder_set`), sent now or queued while the Watch is away. A second copy
/// (the id is the notification's) replaces the first, so it rings once.
public struct ReminderPush: Sendable, Equatable {
    public static let type = "reminder_set"
    public var id: String
    public var fireAt: TimeInterval
    public var text: String
    public var timestamp: TimeInterval

    public init(id: String, fireAt: TimeInterval, text: String, timestamp: TimeInterval) {
        self.id = id
        self.fireAt = fireAt
        self.text = String(text.prefix(ReminderPlan.maxText))
        self.timestamp = timestamp
    }

    var fields: [String: Any] { ["id": id, "fire_at": fireAt, "text": text, "timestamp": timestamp] }

    init?(_ d: [String: Any]) {
        let r = Reader(d)
        guard let id = r.string("id"), !id.isEmpty, let fireAt = r.double("fire_at") else { return nil }
        self.init(id: id, fireAt: fireAt, text: r.string("text") ?? "", timestamp: r.double("timestamp") ?? 0)
    }
}

/// One reminder as a local notification.
public struct ReminderNotification: Sendable, Equatable {
    public var identifier: String
    public var fireDate: Date
    public var title: String
    public var body: String
    /// remind-me: what they booked is time-sensitive (never critical); the rest stays active.
    public var interruption: NotificationInterruption = .active

    /// research idea #7: the app books her recaps and dates with it (the proactive gate gives the level).
    public init(identifier: String, fireDate: Date, title: String, body: String, interruption: NotificationInterruption = .active) {
        (self.identifier, self.fireDate, self.title, self.body, self.interruption) = (identifier, fireDate, title, body, interruption)
    }
}

public enum ReminderDevice: String, Sendable, Equatable { case watch, phone }

/// Where and how a reminder rings: exactly one device, one notification at its time (docs/briefs/wrist.md part 4).
public enum ReminderPlan {
    public static let prefix = "amika-reminder-"
    public static let maxText = 120
    public static let threadIdentifier = "amika-reminder"

    /// The Watch when it is there (its own notification on the wrist); else the iPhone. Never both: an iPhone
    /// notification would also be mirrored to the Watch.
    public static func device(watchPaired: Bool, watchAppInstalled: Bool) -> ReminderDevice {
        watchPaired && watchAppInstalled ? .watch : .phone
    }

    /// The notification, or nil when its time has passed (a copy that arrived late, after the hour).
    public static func notification(for push: ReminderPush, now: Date) -> ReminderNotification? {
        let date = Date(timeIntervalSince1970: push.fireAt)
        guard date > now else { return nil }
        let text = push.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return ReminderNotification(identifier: prefix + push.id, fireDate: date, title: "Amika",
                                    body: text.isEmpty || text == "your reminder" ? "Here's your reminder." : "Reminder: \(text)")
    }

    /// Ours among pending notification ids (Delete All removes them).
    public static func ours(_ pending: [String]) -> [String] { pending.filter { $0.hasPrefix(prefix) } }
}

// MARK: - the 21:00 summary (part 5)

/// The `evening` field of the digest (bridge/scheduler.py evening_summary): the next summary and its words.
public struct EveningSummary: Codable, Sendable, Equatable {
    public var at: String
    public var fireAt: String
    public var text: String

    enum CodingKeys: String, CodingKey { case at, fireAt = "fire_at", text }

    public init(at: String, fireAt: String, text: String) {
        self.at = at
        self.fireAt = fireAt
        self.text = text
    }

    public var fireDate: Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: fireAt)
    }
}

/// The summary booked ahead as one local notification (a free Apple ID has no push): one fixed id, so each digest
/// replaces it with fresher words, and a digest with none removes it (the user turned it off).
public enum EveningSummaryPlan {
    public static let identifier = "amika-evening-summary"

    public enum Action: Sendable, Equatable {
        case book(ReminderNotification)
        case remove
    }

    /// What to do with the digest held now. A time already past moves on a day at a time (the summary is daily), so
    /// a digest that has not changed since yesterday still books tonight's. Quiet hours: nothing rings then.
    public static func action(eveningAt: TimeInterval?, text: String?, now: Date, settings: AmikaSettings,
                              calendar: Calendar = .current) -> Action {
        guard let eveningAt, let text, !text.isEmpty else { return .remove }
        var date = Date(timeIntervalSince1970: eveningAt)
        for _ in 0..<400 where date <= now {
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { return .remove }
            date = next
        }
        guard date > now, !settings.quietHours.contains(date, calendar: calendar) else { return .remove }
        return .book(ReminderNotification(identifier: identifier, fireDate: date, title: "Amika", body: String(text.prefix(200))))
    }
}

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

import Foundation

// her-morning step 4 (docs/briefs/her-morning.md): she comes to the Lock Screen at a time they chose, with no server: a
// Live Activity iOS starts at that time (iOS 26). Off until they turn it on. It passes the one proactive gate (counted
// in the day's budget, held in quiet hours and in a care episode) as every line she starts. This says when and with what
// words; the app asks iOS for it (AmikaPhone/Services/PhoneLockVisit.swift) and AmikaWidgets draws it.
// Not measured on a device: iOS starting it, and its alert.
public enum LockVisit {
    public static let switchKey = "amika.visit.on"
    /// Minutes after midnight, local.
    public static let minutesKey = "amika.visit.minutes"
    public static let defaultMinutes = 8 * 60
    public static let switchTitle = "She comes to your Lock Screen"
    public static let timeTitle = "At"
    public static let footer = "Once a day she shows up on your Lock Screen with your day, and iOS alerts you. Open Amika at least "
        + "once a day so she can plan the next one. In quiet hours she waits until they end."
    public static let alertBody = "Your day is ready."
    public static let identifierPrefix = "amika-visit-"
    /// She leaves the Lock Screen's front place this long after she came (iOS ends every one at 8 hours).
    public static let stays: TimeInterval = 4 * 3600

    /// The next time she comes after `now`: always within a day, so what she says was read within a day.
    public static func next(minutes: Int, after now: Date, calendar: Calendar) -> Date? {
        let m = min(max(minutes, 0), 24 * 60 - 1)
        return calendar.nextDate(after: now, matching: DateComponents(hour: m / 60, minute: m % 60, second: 0), matchingPolicy: .nextTime)
    }

    public static func identifier(_ date: Date, calendar: Calendar) -> String { identifierPrefix + HourlyMute.dayKey(date, calendar: calendar) }

    public static func item(at date: Date, text: String, calendar: Calendar) -> ProactiveItem {
        ProactiveItem(id: identifier(date, calendar: calendar), kind: .visit, topic: "visit", text: text, at: date)
    }

    /// The latest she may come when the gate holds her: the end of her day's stay, never the next day.
    public static func latest(_ date: Date, calendar: Calendar) -> Date {
        min(date.addingTimeInterval(stays), calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? date)
    }

    /// Whether the visit waiting for `start` still stands: not in their quiet hours as they are now, and at the time they
    /// chose, or moved past quiet hours from it. If not, it is scheduled anew.
    public static func stands(_ start: Date, minutes: Int, quiet: QuietHours, calendar: Calendar) -> Bool {
        guard !quiet.contains(start, calendar: calendar),
              let due = next(minutes: minutes, after: start.addingTimeInterval(-stays - 1), calendar: calendar), due <= start else { return false }
        return start == due || (quiet.contains(due, calendar: calendar) && start <= latest(due, calendar: calendar))
    }

    /// A Focus takes back only a visit this near. One further off stands: tonight's Sleep Focus says nothing of tomorrow
    /// morning, and only the app in front can schedule another.
    public static let focusReach: TimeInterval = 4 * 3600

    /// Whether the Focus on at `now` holds the visit due at `start`.
    public static func held(by focus: FocusVoice, start: Date, now: Date) -> Bool {
        !focus.allows(.visit) && start.timeIntervalSince(now) < focusReach
    }

    /// Her words there: the greeting for the hour and the day after it; `hide`: only that the day is ready.
    public static func words(_ facts: MorningDayFacts, at date: Date, calendar: Calendar, hide: Bool, fahrenheit: Bool) -> String {
        guard !hide else { return alertBody }
        let greeting = MorningTrigger.wakes(at: date, calendar: calendar) ? "Good morning." : "Hi."
        return MorningDay.line(greeting, facts: facts, ring: date, timeZone: calendar.timeZone, careEpisode: false, fahrenheit: fahrenheit)
    }
}

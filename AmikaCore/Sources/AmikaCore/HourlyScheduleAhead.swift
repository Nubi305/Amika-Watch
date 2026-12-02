import Foundation

extension HourlySchedule {
    /// Like `nextHours`, and it also never gives again the clock hour `date` is in. `nextHours` drops the repeated
    /// hour of a fall-back night only within one call: called at 1:30am EDT it starts with 1am EST (seen on Linux),
    /// so a plan made during the first 1am would announce 1am twice (spec 16.7, docs/DECISIONS.md D-15).
    /// The complication timeline, the hourly notification plan and Snooze use this one.
    public static func hoursAhead(after date: Date, count: Int = 24, calendar: Calendar) -> [Date] {
        func label(_ d: Date) -> DateComponents { calendar.dateComponents([.year, .month, .day, .hour], from: d) }
        let current = label(date)
        return Array(nextHours(after: date, count: count + 1, calendar: calendar).filter { label($0) != current }.prefix(count))
    }
}

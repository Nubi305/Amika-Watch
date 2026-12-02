import Foundation

// When to ask the system for the next background refresh (spec 2.4, 4.4 step 8, 16.3, 18.5, 18.6, 21.4).
// The system decides the real timing; the app only asks, and must always have the next one asked for before it
// finishes the current one ("Always schedule next task before finishing current one", spec 2.4).

public enum RefreshDevice: String, Sendable, CaseIterable {
    /// WKApplicationRefreshBackgroundTask: about 4 an hour with the complication on the active face (spec 2.4).
    case watch
    /// BGAppRefreshTask: every 30 minutes (spec 18.6).
    case phone
}

public enum BackgroundRefreshPlanner {
    /// Refreshes to ask for per hour.
    /// Watch: 4, or 1 in Low Power (spec 16.3). iPhone: 2 (every 30 min), or 1 in Low Power or on cellular
    /// (spec 21.4: "On cellular, digest fetch = 1/hour").
    public static func perHour(device: RefreshDevice, lowPower: Bool, cellular: Bool = false) -> Int {
        switch device {
        case .watch: HourlyPolicy.refreshesPerHour(conditions: DeviceConditions(lowPower: lowPower))
        case .phone: lowPower || cellular ? 1 : 2
        }
    }

    /// The minutes past the hour (local time) refreshes are asked for: one is always :00, so the hourly digest is
    /// fetched at the top of the hour. 4 -> [0, 15, 30, 45], 2 -> [0, 30], 1 -> [0].
    public static func slotMinutes(perHour: Int) -> [Int] {
        let n = min(max(perHour, 1), 60)
        return (0..<n).map { $0 * 60 / n }
    }

    /// The date to pass as `preferredDate` now. Always later than `now`; never more than `perHour` in any rolling
    /// hour, counting the refreshes that really ran (`recentRuns`, which the system may have bunched up).
    public static func nextRefresh(after now: Date, device: RefreshDevice, lowPower: Bool, cellular: Bool = false,
                                   recentRuns: [Date] = [], calendar: Calendar) -> Date {
        let perHour = perHour(device: device, lowPower: lowPower, cellular: cellular)
        let inWindow = recentRuns.filter { $0 <= now && now.timeIntervalSince($0) < 3600 }.sorted()
        var earliest = now
        if inWindow.count >= perHour {
            // The oldest run that must leave the window before another one fits.
            earliest = max(now, inWindow[inWindow.count - perHour].addingTimeInterval(3600))
        }
        return nextSlot(atOrAfter: earliest, strictlyAfter: now, minutes: slotMinutes(perHour: perHour), calendar: calendar)
    }

    /// The next `count` preferred dates, as if each refresh ran exactly when asked.
    public static func upcoming(after now: Date, count: Int, device: RefreshDevice, lowPower: Bool, cellular: Bool = false,
                                calendar: Calendar) -> [Date] {
        var runs: [Date] = []
        var cursor = now
        for _ in 0..<max(count, 0) {
            let next = nextRefresh(after: cursor, device: device, lowPower: lowPower, cellular: cellular,
                                   recentRuns: runs, calendar: calendar)
            runs.append(next)
            cursor = next
        }
        return runs
    }

    /// Walks the local clock hours from `earliest` (each hour as the calendar's real interval, so the repeated hour of
    /// a fall-back night is walked too, and the missing one of spring forward is not) and returns the first slot that
    /// is at or after `earliest` and strictly after `now`.
    static func nextSlot(atOrAfter earliest: Date, strictlyAfter now: Date, minutes: [Int], calendar: Calendar) -> Date {
        var hour = calendar.dateInterval(of: .hour, for: earliest)
        for _ in 0..<4 {
            guard let interval = hour else { break }
            for minute in minutes {
                let slot = interval.start.addingTimeInterval(TimeInterval(minute * 60))
                if slot >= earliest, slot > now, slot < interval.end { return slot }
            }
            hour = calendar.dateInterval(of: .hour, for: interval.end)
        }
        return max(now, earliest).addingTimeInterval(3600)
    }
}

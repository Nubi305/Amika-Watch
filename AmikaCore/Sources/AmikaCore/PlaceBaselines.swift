import Foundation

// docs/briefs/awake-2.md step 3: home and work, learned from visits. iOS's visits (MoveWakes, when the person
// switched it on) say where they stayed and for how long. A place slept at on 3 of the last 14 nights is home; another
// place spent 3 of the last 14 weekdays at is work. Kept on the device only (PrivateFiles.whereabouts, D-009): for at
// most `limit` places, the nights and weekdays that count, each as a day; a short stop is never kept, so this is not
// a trail of where they go. Shown in Settings with "This is not home", "This is not work" and "Forget"; Delete All
// removes the file.
//
// With Precise Location off for Amika (the default: NSLocationDefaultAccuracyReduced) iOS gives visits rounded to a
// few kilometres: a home and a work that near each other read as one place, and then only home is learned.

/// A place they stay at, as she learned it. No name: she never looks one up for it.
public struct LearnedPlace: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var latitude: Double
    public var longitude: Double
    /// The mornings (local days) after a night slept here.
    public var nights: [String] = []
    /// Hours here between 09:00 and 17:00, by weekday (local day).
    public var dayHours: [String: Double] = [:]
    /// "This is not home" / "This is not work": never offered as that again.
    public var notHome = false
    public var notWork = false
    public var lastSeen: Date
}

public struct PlaceBaselines: Codable, Sendable, Equatable {
    public var places: [LearnedPlace] = []
    public var next = 1
    public init() {}

    /// A visit this close to a learned place is that place.
    public static let same: Double = 400
    /// Places kept at most.
    public static let limit = 6
    /// Days looked back on, and days a count is kept.
    public static let window = 14
    public static let keptDays = 21
    /// A night: at least this much of 01:00 to 05:00. A workday: at least this much of 09:00 to 17:00, Monday to Friday.
    public static let nightHours: Double = 3
    public static let workHours: Double = 3
    /// Nights for home, weekdays for work, within `window`.
    public static let needed = 3
    /// A place not stayed at for this long is forgotten.
    public static let forgetAfter: TimeInterval = 30 * 86_400

    private static func overlap(_ a: Date, _ b: Date, _ from: Date, _ to: Date) -> Double {
        max(0, min(b, to).timeIntervalSince(max(a, from))) / 3600
    }

    /// A finished visit (iOS gives both times once they have left). Only a stay that covers a night or an hour of a
    /// weekday's working hours is kept; anything else changes nothing.
    public mutating func visited(latitude: Double, longitude: Double, arrived: Date, left: Date, calendar: Calendar) {
        guard latitude.isFinite, longitude.isFinite, abs(latitude) <= 90, abs(longitude) <= 180,
              left > arrived, left.timeIntervalSince(arrived) <= 7 * 86_400 else { return }
        var nights: [String] = []
        var hours: [String: Double] = [:]
        var day = calendar.startOfDay(for: arrived)
        while day < left {
            func clock(_ hour: Int) -> Date { calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day }
            let key = HourlyMute.dayKey(day, calendar: calendar)
            if Self.overlap(arrived, left, clock(1), clock(5)) >= Self.nightHours { nights.append(key) }
            let weekday = calendar.component(.weekday, from: day)
            if (2...6).contains(weekday) {
                let h = Self.overlap(arrived, left, clock(9), clock(17))
                if h > 0 { hours[key] = h }
            }
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = nextDay
        }
        guard !nights.isEmpty || hours.values.reduce(0, +) >= 1 else { return }
        var at = places.firstIndex { KnownPlace.metres(($0.latitude, $0.longitude), (latitude, longitude)) <= Self.same }
        if at == nil {
            places.append(LearnedPlace(id: "p\(next)", latitude: latitude, longitude: longitude, lastSeen: left))
            next += 1
            at = places.count - 1
        }
        guard let i = at else { return }
        places[i].nights = Array(Set(places[i].nights + nights)).sorted()
        for (key, h) in hours { places[i].dayHours[key] = min(8, (places[i].dayHours[key] ?? 0) + h) }
        places[i].lastSeen = max(places[i].lastSeen, left)
        tidy(now: left, calendar: calendar)
    }

    /// Old days and places long not stayed at go; over the limit, the places with the fewest days go first.
    public mutating func tidy(now: Date, calendar: Calendar) {
        let oldest = HourlyMute.dayKey(calendar.date(byAdding: .day, value: -Self.keptDays, to: now) ?? now, calendar: calendar)
        for i in places.indices {
            places[i].nights.removeAll { $0 < oldest }
            places[i].dayHours = places[i].dayHours.filter { $0.key >= oldest }
        }
        places.removeAll { now.timeIntervalSince($0.lastSeen) > Self.forgetAfter || ($0.nights.isEmpty && $0.dayHours.isEmpty && !$0.notHome && !$0.notWork) }
        if places.count > Self.limit {
            let keep = places.sorted { ($0.nights.count + $0.dayHours.count, $0.lastSeen) > ($1.nights.count + $1.dayHours.count, $1.lastSeen) }
                .prefix(Self.limit).map(\.id)
            places.removeAll { !keep.contains($0.id) }
        }
    }

    private func since(_ now: Date, _ calendar: Calendar) -> String {
        HourlyMute.dayKey(calendar.date(byAdding: .day, value: -Self.window, to: now) ?? now, calendar: calendar)
    }

    public func nights(_ p: LearnedPlace, now: Date, calendar: Calendar) -> Int {
        let from = since(now, calendar)
        return p.nights.filter { $0 > from }.count
    }

    public func workdays(_ p: LearnedPlace, now: Date, calendar: Calendar) -> Int {
        let from = since(now, calendar)
        return p.dayHours.filter { $0.key > from && $0.value >= Self.workHours }.count
    }

    /// Home: the place with the most nights of the last 14, at least 3, that they have not said is not home.
    public func home(now: Date, calendar: Calendar) -> LearnedPlace? {
        places.filter { !$0.notHome }.map { ($0, nights($0, now: now, calendar: calendar)) }.filter { $0.1 >= Self.needed }
            .max { ($0.1, $1.0.id) < ($1.1, $0.0.id) }?.0
    }

    /// Work: another place, with the most weekdays of the last 14, at least 3, that they have not said is not work.
    public func work(now: Date, calendar: Calendar) -> LearnedPlace? {
        let homeId = home(now: now, calendar: calendar)?.id
        return places.filter { !$0.notWork && $0.id != homeId }.map { ($0, workdays($0, now: now, calendar: calendar)) }
            .filter { $0.1 >= Self.needed }.max { ($0.1, $1.0.id) < ($1.1, $0.0.id) }?.0
    }

    public mutating func notHome(_ id: String) { for i in places.indices where places[i].id == id { places[i].notHome = true } }
    public mutating func notWork(_ id: String) { for i in places.indices where places[i].id == id { places[i].notWork = true } }
    /// "Forget": the place and its days go (stayed at again, it is learned again from nothing).
    public mutating func forget(_ id: String) { places.removeAll { $0.id == id } }

    /// Settings' lines: what she learned and from what, never where.
    public static func homeLine(nights: Int) -> String { "Home: where you slept on \(nights) of the last \(window) nights." }
    public static func workLine(days: Int) -> String { "Work: where you spent \(days) of the last \(window) weekdays." }
    public static let nothingYet = "Nothing learned yet. It takes a few nights, and a few weekdays, with \"\(MoveWakes.title)\" on."
    public static let coarse = "With Precise Location off for Amika, a home and a work that are near each other read as one place."
}

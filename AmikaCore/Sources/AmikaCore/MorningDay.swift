import Foundation

// docs/briefs/remind-me.md item 2: their morning, in one line. Speaks-first's morning line (one a day, its switch, never
// in quiet hours: SpeaksFirstPlan) gets the day's few facts after it, rule-built, never a second line:
//   - today's first two events and how many more;
//   - reminders due today;
//   - the first routine still to come today (her-morning);
//   - the weather only when it changes plans: rain, below 0 °C, above 32 °C;
//   - list items they asked to be reminded of.
// It adds 0 tokens to her prompt (it is never in it), stays under 30 words spoken in all, and in a care episode adds
// nothing (the brief's extras pause; the line itself is speaks-first's). A tool that is off gives nil for its facts
// here, and asks iOS for nothing (the app reads only what is on).

/// The day's weather as the morning needs it: the forecast's numbers only.
public struct MorningWeather: Codable, Sendable, Equatable {
    /// WMO weather code of the day (Open-Meteo `daily.weather_code`).
    public var code: Int
    public var minC: Double
    public var maxC: Double
    /// Highest chance of rain in the day, 0 to 100.
    public var rainChance: Int?

    public init(code: Int, minC: Double, maxC: Double, rainChance: Int? = nil) {
        self.code = code
        self.minC = minC
        self.maxC = maxC
        self.rainChance = rainChance
    }
}

/// What the morning may say, read only from the tools that are on (nil: off, or nothing read).
public struct MorningDayFacts: Sendable, Equatable {
    public var events: [CalendarEvent]?
    public var reminders: [HandsBooking]?
    public var weather: MorningWeather?
    public var remember: [String]?
    /// her-morning: the routines that run today (`DayRoutineSource`).
    public var routines: [DayRoutine]?
    /// What is sore for them (her memory): named in none of it.
    public var care: CareSubjects

    public init(events: [CalendarEvent]? = nil, reminders: [HandsBooking]? = nil, weather: MorningWeather? = nil,
                remember: [String]? = nil, routines: [DayRoutine]? = nil, care: CareSubjects = .none) {
        self.care = care
        self.routines = routines
        self.events = events
        self.reminders = reminders
        self.weather = weather
        self.remember = remember
    }
}

public enum MorningDay {
    /// The whole line, spoken: her morning line and the day after it.
    public static let maxWords = 29
    static let rainCodes: Set<Int> = [51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99]
    static let snowCodes: Set<Int> = [71, 73, 75, 77, 85, 86]
    public static let rainLikely = 50
    public static let cold = 0.0
    public static let hot = 32.0

    static func words(_ s: String) -> Int { s.split(whereSeparator: { $0.isWhitespace }).count }

    /// The weather's part, or nil when the day's weather changes nothing. `fahrenheit`: the heat said in °F.
    public static func weather(_ w: MorningWeather?, fahrenheit: Bool = false) -> String? {
        guard let w else { return nil }
        if snowCodes.contains(w.code) { return "Snow's likely, so wrap up." }
        if w.maxC > hot { return "It gets hot, up to \(WholeNumber.of(fahrenheit ? w.maxC * 9 / 5 + 32 : w.maxC)) degrees." }
        if w.minC < cold { return "It drops below freezing." }
        if rainCodes.contains(w.code) || (w.rainChance ?? 0) >= rainLikely { return "Rain's likely, so take a coat." }
        return nil
    }

    /// "3" or "3:30" (no am/pm: the day is in front of them), or "noon".
    static func time(_ d: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.hour, .minute], from: d)
        let h = c.hour ?? 0, m = c.minute ?? 0
        if h == 12 && m == 0 { return "noon" }
        let h12 = h % 12 == 0 ? 12 : h % 12
        return m == 0 ? "\(h12)" : "\(h12):\(String(format: "%02d", m))"
    }

    /// Today's events, `limit` named: "Today: 'Dentist' at 3 and 'Book club' at 7, and 2 more." Only everyday plans are
    /// named (OutsideWords.plan), the others counted; with none to name, the first is "something at 10".
    static func events(_ events: [CalendarEvent]?, on day: Date, cal: Calendar, limit: Int, care: CareSubjects) -> String? {
        guard let events else { return nil }
        let today = events.filter { cal.isDate($0.start, inSameDayAs: day) || ($0.isAllDay && $0.start <= day && $0.ends > day) }
            .sorted { ($0.isAllDay ? 0 : 1, $0.start) < ($1.isAllDay ? 0 : 1, $1.start) }
        guard !today.isEmpty, limit > 0 else { return nil }
        func at(_ e: CalendarEvent, _ words: String) -> String { e.isAllDay ? "\(words) all day" : "\(words) at \(time(e.start, cal))" }
        var named = Array(today.compactMap { e in OutsideWords.plan(e.title, care: care).map { e.isAllDay ? $0 : at(e, $0) } }.prefix(limit))
        if named.isEmpty { named = [at(today[0], OutsideWords.something)] }
        let more = today.count - named.count
        let list = named.count == 2 ? "\(named[0]) and \(named[1])" : named[0]
        return "Today: \(list)" + (more > 0 ? ", and \(more) more." : ".")
    }

    /// Reminders that ring today after the morning: "1 reminder today." / "3 reminders today."
    static func reminders(_ r: [HandsBooking]?, on day: Date, after ring: Date, cal: Calendar) -> String? {
        guard let r else { return nil }
        let due = r.filter { $0.kind == .reminder && $0.fireAt >= ring.timeIntervalSince1970
            && cal.isDate(Date(timeIntervalSince1970: $0.fireAt), inSameDayAs: day) }
        guard !due.isEmpty else { return nil }
        return due.count == 1 ? "1 reminder today." : "\(due.count) reminders today."
    }

    /// The first routine after the morning: "'Gym' at 6." ("Something at 6." when its name isn't one to say)
    static func routine(_ r: [DayRoutine]?, on day: Date, after ring: Date, cal: Calendar, care: CareSubjects) -> String? {
        let next = (r ?? []).compactMap { r in r.at.map { (r.name, $0) } }
            .filter { $0.1 >= ring && cal.isDate($0.1, inSameDayAs: day) }.min { $0.1 < $1.1 }
        guard let next else { return nil }
        return "\(OutsideWords.own(next.0, care: care) ?? "Something") at \(time(next.1, cal))."
    }

    /// "Don't forget 'gym' and 'dentist'.", or a count when no item is an everyday one: "Don't forget the 3 things on your list."
    static func remember(_ items: [String]?, limit: Int, care: CareSubjects) -> String? {
        let named = (items ?? []).compactMap { OutsideWords.own($0, care: care) }.prefix(limit)
        guard let items, !items.isEmpty else { return nil }
        if named.isEmpty { return items.count == 1 ? "Don't forget the thing on your list." : "Don't forget the \(items.count) things on your list." }
        return "Don't forget " + (named.count == 2 ? "\(named[0]) and \(named[1])" : named[0]) + "."
    }

    /// The day after her morning line, or nil (nothing to say, or a care episode). `line`: her morning line as booked
    /// (its words count toward the limit). `ring`: when it rings, in `timeZone`.
    public static func extras(after line: String, facts: MorningDayFacts, ring: Date, timeZone: TimeZone, careEpisode: Bool,
                              fahrenheit: Bool = false) -> String? {
        guard !careEpisode else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let budget = maxWords - words(line)
        // the fullest first, then less, until it fits: two events, then one, then none; list items two, then one
        for eventCount in [2, 1, 0] {
            for rememberCount in [2, 1, 0] {
                let parts = [events(facts.events, on: ring, cal: cal, limit: eventCount, care: facts.care),
                             reminders(facts.reminders, on: ring, after: ring, cal: cal),
                             routine(facts.routines, on: ring, after: ring, cal: cal, care: facts.care),
                             weather(facts.weather, fahrenheit: fahrenheit),
                             remember(facts.remember, limit: rememberCount, care: facts.care)].compactMap { $0 }
                let said = parts.joined(separator: " ")
                if said.isEmpty { return nil }
                if words(said) <= budget { return said }
            }
        }
        return nil
    }

    /// Her morning line with the day after it (the line alone when there is nothing to add).
    public static func line(_ line: String, facts: MorningDayFacts, ring: Date, timeZone: TimeZone, careEpisode: Bool,
                            fahrenheit: Bool = false) -> String {
        guard let more = extras(after: line, facts: facts, ring: ring, timeZone: timeZone, careEpisode: careEpisode,
                                fahrenheit: fahrenheit) else { return line }
        return line + " " + more
    }
}

extension MorningDay {
    /// The day `iso` ("2026-12-03") from an Open-Meteo answer asked in °C (HandsWeather.url, fahrenheit false): its
    /// code, low, high and chance of rain; nil when the answer has no such day or no code and temperatures for it.
    public static func weather(forecast data: Data, day iso: String) -> MorningWeather? {
        guard let day = HandsWeather.forecast(data)?.days.first(where: { $0.date == iso }), let code = day.code,
              let low = day.low, let high = day.high else { return nil }
        return MorningWeather(code: code, minC: low, maxC: high, rainChance: day.chance)
    }
}

import Foundation

// docs/briefs/errands.md step 3: "what's the weather tomorrow", "will it rain this afternoon", "do I need an
// umbrella". The iPhone asks Open-Meteo itself (free, no account, no key; data CC BY 4.0, credited in PRIVACY.md and
// docs/CONTEXT.md). The only thing that leaves the phone is the location, rounded to two decimals (about 1 km) by
// WeatherLocationRequest, and only once iOS allows it. Nothing of the person, their words or their memory is sent.
// A closed grammar (D-431/D-434): the whole utterance is one of the forms below, with an optional lead ("hey Amika,",
// "can you tell me") and a tail made only of day words (today, tonight, tomorrow, a weekday, a part of the day).
// "What's the weather in Paris" is not one of them: she says she checks only where the person is. Open-Meteo's answer
// is data: only numbers and WMO codes are read from it, never its text.

/// What a weather question asks, and for when.
public struct WeatherAsk: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case general, rain, snow, umbrella, temperature }
    public var kind: Kind
    /// Days after today (0 to 6).
    public var day: Int
    /// "morning", "afternoon", "evening", or nil for the whole day.
    public var part: String?
    /// "right now", "is it raining": the current weather only.
    public var now: Bool

    public init(kind: Kind, day: Int = 0, part: String? = nil, now: Bool = false) {
        self.kind = kind
        self.day = day
        self.part = part
        self.now = now
    }
}

public enum HandsWeather {
    // Her lines when the weather cannot be read. One plain sentence each, never a loop (the brief's bar).
    public static let locationDenied = "I can't check the weather without your location; you can allow it for Amika in Settings."
    public static let noLocation = "I couldn't get your location just now."
    public static let unavailable = "I couldn't reach the weather service just now."
    public static let elsewhere = "I can only check the weather where you are."
    public static let tooFar = "I can see the weather only a week ahead."

    /// Open-Meteo's forecast endpoint (bridge/weather.py asks the same one).
    public static let base = "https://api.open-meteo.com/v1/forecast"
    /// "light rain at 3pm" only when it is more likely than not (bridge/weather.py's RAIN_CHANCE).
    static let likely = 50

    static let lead = #"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?(?:tell me|check|give me|look up|get me)\s+(?:if\s+|whether\s+)?|(?:tell me|check|give me|gimme|get me|let me know|lmk)\s+(?:if\s+|whether\s+)?)?"#
    /// The tail: day words only.
    static let tailWord = "today|tonight|tomorrow|this|next|on|for|in|the|morning|afternoon|evening|night|later|right|now|outside|out|there|here|like|looking|lookin|around|my|area|monday|tuesday|wednesday|thursday|friday|saturday|sunday"
    static let tail = #"((?:\s+(?:"# + tailWord + #"))*)\s*(?:please)?\s*$"#

    static let forms: [(WeatherAsk.Kind, String)] = [
        (.general, #"(?:(?:what's|what is|whats|how's|how is|hows)\s+the\s+(?:weather|forecast)(?:\s+(?:going to|gonna)\s+be|\s+be)?|(?:the\s+)?(?:weather|forecast|whether)(?:\s+report)?)"#),
        (.rain, #"(?:(?:is it|will it|it'll|it will|is it going to|is it gonna|it's going to|it's gonna|its gonna|are we going to get|will there be|is there going to be|is there any)\s+(?:be\s+)?(?:rain|raining|rainy|showers|storms?|thunderstorms?|a storm)|(?:any|what's the|what is the|is there a)\s+chance of\s+(?:rain|showers|storms?))"#),
        (.snow, #"(?:(?:is it|will it|it'll|it will|is it going to|is it gonna|it's going to|it's gonna|its gonna|are we going to get|will there be|is there going to be|is there any)\s+(?:be\s+)?(?:snow|snowing|snowy)|(?:any|what's the|what is the|is there a)\s+chance of\s+snow)"#),
        (.umbrella, #"(?:(?:do|will|would)\s+i\s+need|should\s+i\s+(?:take|bring|grab|carry)|do\s+i\s+have\s+to\s+(?:take|bring))\s+(?:an?|my|the)\s+(?:umbrella|brolly)"#),
        (.temperature, #"(?:how\s+(?:hot|cold|warm|chilly)\s+(?:is it|will it be|is it going to be|is it gonna be|it is)|(?:what's|what is|whats)\s+the\s+(?:temperature|temp|high|low)|(?:do|will)\s+i\s+need\s+(?:a|my)\s+(?:coat|jacket|sweater)|should\s+i\s+(?:wear|take|bring)\s+(?:a|my)\s+(?:coat|jacket|sweater))"#),
    ]
    static let compiled: [(WeatherAsk.Kind, HandsPattern)] = forms.map { ($0.0, HandsPattern(lead + $0.1 + tail)) }
    /// The same forms with a place after them: "what's the weather in Paris", "will it rain in Lisbon tomorrow".
    static let placed: [HandsPattern] = forms.map { HandsPattern(lead + $0.1 + #"\s+(?:in|at|for)\s+[a-z][a-z .'-]{1,40}$"#) }
    static var allPatternsCompile: Bool {
        (forms.map { lead + $0.1 + tail } + forms.map { lead + $0.1 + #"\s+(?:in|at|for)\s+[a-z][a-z .'-]{1,40}$"# })
            .allSatisfy(HandsPattern.compiles)
    }

    enum Read: Equatable {
        case ask(WeatherAsk)
        case elsewhere
        case tooFar
    }

    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text).lowercased()
        while let last = s.last, "?.!".contains(last) { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    /// True when the whole utterance is a weather question of the grammar (or one about another place).
    public static func asks(_ text: String) -> Bool { read(text, clock: HandsClock(now: Date(), timeZone: .current)) != nil }

    static func read(_ text: String, clock: HandsClock) -> Read? {
        let s = said(text)
        for (kind, pattern) in compiled {
            guard let m = pattern.search(s) else { continue }
            let words = (m.group(1) ?? "").split(separator: " ").map(String.init)
            // Real tasks round 8: "weather for tomorrow", "forecast for monday": "for" and a day ask, even bare.
            let forDay = words.first == "for" && words.contains(where: dayWords.contains)
            if kind == .general, bare(s), !forDay, !(text.contains("?") && words.contains(where: dayWords.contains)) { return nil }
            // "is it raining", "is it snowing": the sky right now.
            let present = (kind == .rain || kind == .snow) && presentTense.matches(s)
            return when(kind, words, present: present, clock: clock)
        }
        // Another place: a name after "in", "at" or "for", capitalized as a place is ("in Paris", not "in your heart").
        if let i = placed.firstIndex(where: { $0.matches(s) }), !(forms[i].0 == .general && bare(s)), placeName?.firstMatch(
            in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil {
            return .elsewhere
        }
        return nil
    }

    static let dayWords: Set<String> = ["today", "tonight", "tomorrow", "monday", "tuesday", "wednesday", "thursday",
                                        "friday", "saturday", "sunday", "morning", "afternoon", "evening", "now"]
    static let leadPattern = HandsPattern(#"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you|tell me|check|give me|gimme|get me)\b"#)
    static func hasLead(_ s: String) -> Bool { leadPattern.matches(s) }
    /// A bare "weather" or "forecast", with no question word and no lead: "the weather today" is talk unless asked
    /// with a question mark; "the weather in Jamaica" is talk.
    static func bare(_ s: String) -> Bool { !s.hasPrefix("what") && !s.hasPrefix("how") && !hasLead(s) }
    /// Case matters here: a place's name starts with a capital.
    nonisolated(unsafe) static let placeName = try? NSRegularExpression(pattern: #"\s(?:in|at|for)\s+(?!I\b)[A-Z]"#)

    /// The kind of a weather ask, for a follow-up that moves only its day (HandsSlot).
    static func kind(_ text: String, clock: HandsClock) -> WeatherAsk.Kind? {
        if case .ask(let ask)? = read(text, clock: clock) { return ask.kind }
        return nil
    }

    /// The same ask for another day, in the grammar's own words: nothing of theirs is kept.
    static func asked(_ kind: WeatherAsk.Kind) -> String {
        switch kind {
        case .general: "what's the weather"
        case .rain: "will it rain"
        case .snow: "will it snow"
        case .umbrella: "do i need an umbrella"
        case .temperature: "what's the temperature"
        }
    }

    static let presentTense = HandsPattern(#"\bis it (?:raining|snowing)\b"#)
    static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    static func when(_ kind: WeatherAsk.Kind, _ words: [String], present: Bool, clock: HandsClock) -> Read {
        var ask = WeatherAsk(kind: kind)
        if words.contains("tomorrow") { ask.day = 1 }
        if words.contains("tonight") || words.contains("night") { ask.part = "evening" }
        for part in ["morning", "afternoon", "evening"] where words.contains(part) { ask.part = part }
        if let name = words.first(where: weekdays.contains), let target = weekdays.firstIndex(of: name) {
            let today = clock.calendar.component(.weekday, from: clock.now) - 1
            let ahead = (target - today + 7) % 7
            // The coming one, as the calendar read does; "next" with today's name is a week out, past what she sees.
            ask.day = ahead == 0 && words.contains("next") ? 7 : ahead
        }
        if ask.day > 6 { return .tooFar }
        let dated = words.contains { dayWords.contains($0) && $0 != "now" }
        ask.now = !dated && (words.contains("now") || present)
        return .ask(ask)
    }

    // MARK: the request

    /// The forecast request for the person's place: the location rounded to two decimals, and nothing else of theirs.
    public static func url(latitude: Double, longitude: Double, fahrenheit: Bool) -> URL? {
        let place = WeatherLocationRequest(latitude: latitude, longitude: longitude)
        var parts = URLComponents(string: base)
        parts?.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.2f", place.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code"),
            URLQueryItem(name: "hourly", value: "temperature_2m,weather_code,precipitation_probability"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "7"),
            URLQueryItem(name: "temperature_unit", value: fahrenheit ? "fahrenheit" : "celsius"),
        ]
        return parts?.url
    }

    // MARK: the answer

    /// WMO weather interpretation codes, as Open-Meteo documents them (bridge/weather.py's table).
    static let wmo: [Int: String] = [
        0: "clear", 1: "mainly clear", 2: "partly cloudy", 3: "overcast", 45: "fog", 48: "freezing fog",
        51: "light drizzle", 53: "drizzle", 55: "heavy drizzle", 56: "freezing drizzle", 57: "heavy freezing drizzle",
        61: "light rain", 63: "rain", 65: "heavy rain", 66: "freezing rain", 67: "heavy freezing rain",
        71: "light snow", 73: "snow", 75: "heavy snow", 77: "snow grains",
        80: "light showers", 81: "showers", 82: "heavy showers", 85: "light snow showers", 86: "heavy snow showers",
        95: "a thunderstorm", 96: "a thunderstorm with hail", 99: "a thunderstorm with heavy hail",
    ]
    static let snowCodes: Set<Int> = [71, 73, 75, 77, 85, 86]
    static func wet(_ code: Int) -> Bool { code >= 51 && wmo[code] != nil }
    static func rain(_ code: Int) -> Bool { wet(code) && !snowCodes.contains(code) }

    struct Hour { let day: String; let hour: Int; let temp: Double?; let code: Int?; let chance: Int? }
    struct Day { let date: String; let code: Int?; let high: Double?; let low: Double?; let chance: Int? }
    struct Forecast {
        let nowDay: String
        let nowHour: Int
        let nowTemp: Double
        let nowCode: Int
        let hours: [Hour]
        let days: [Day]
    }

    /// Open-Meteo's answer, as far as she reads it: numbers, codes and its own ISO times. Anything else is ignored;
    /// a string where a number belongs makes the whole answer unreadable.
    struct Wire: Decodable {
        struct Current: Decodable { let time: String; let temperature_2m: Double; let weather_code: Int }
        struct Hourly: Decodable {
            let time: [String]
            let temperature_2m: [Double?]?
            let weather_code: [Int?]?
            let precipitation_probability: [Int?]?
        }
        struct Daily: Decodable {
            let time: [String]
            let weather_code: [Int?]?
            let temperature_2m_max: [Double?]?
            let temperature_2m_min: [Double?]?
            let precipitation_probability_max: [Int?]?
        }
        let current: Current
        let hourly: Hourly
        let daily: Daily
    }

    static func forecast(_ data: Data) -> Forecast? {
        guard let w = try? JSONDecoder().decode(Wire.self, from: data), w.current.time.count >= 13,
              let nowHour = Int(w.current.time.dropFirst(11).prefix(2)), w.current.temperature_2m.isFinite else { return nil }
        func at<T>(_ list: [T?]?, _ i: Int) -> T? { list.flatMap { i < $0.count ? $0[i] : nil } }
        var hours: [Hour] = []
        for (i, t) in w.hourly.time.enumerated() {
            guard t.count >= 13, let h = Int(t.dropFirst(11).prefix(2)) else { continue }
            hours.append(Hour(day: String(t.prefix(10)), hour: h, temp: at(w.hourly.temperature_2m, i),
                              code: at(w.hourly.weather_code, i), chance: at(w.hourly.precipitation_probability, i)))
        }
        var days: [Day] = []
        for (i, d) in w.daily.time.enumerated() where d.count == 10 {
            days.append(Day(date: d, code: at(w.daily.weather_code, i), high: at(w.daily.temperature_2m_max, i),
                            low: at(w.daily.temperature_2m_min, i), chance: at(w.daily.precipitation_probability_max, i)))
        }
        guard !days.isEmpty else { return nil }
        return Forecast(nowDay: String(w.current.time.prefix(10)), nowHour: nowHour, nowTemp: w.current.temperature_2m,
                        nowCode: w.current.weather_code, hours: hours, days: days)
    }

    static let partHours: [String: (Int, Int)] = ["morning": (6, 12), "afternoon": (12, 17), "evening": (17, 24)]

    static func hourText(_ h: Int) -> String { "\(h % 12 == 0 ? 12 : h % 12)\(h < 12 ? "am" : "pm")" }
    static func deg(_ t: Double) -> String {
        let n = WholeNumber.of(t)
        return n == 1 || n == -1 ? "\(n) degree" : "\(n) degrees"
    }
    static func whole(_ t: Double) -> Int { WholeNumber.of(t) }

    static func weekdayName(_ date: String) -> String? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: date) else { return nil }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        let names = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        return names[c.component(.weekday, from: d) - 1]
    }

    /// How she names the span: "today", "this afternoon", "tomorrow morning", "on Friday", "on Friday evening".
    static func label(_ ask: WeatherAsk, date: String) -> String {
        let part = ask.part
        switch ask.day {
        case 0: return part.map { $0 == "evening" ? "tonight" : "this \($0)" } ?? "today"
        case 1: return part.map { "tomorrow \($0)" } ?? "tomorrow"
        default:
            let name = weekdayName(date) ?? "that day"
            return part.map { "on \(name) \($0)" } ?? "on \(name)"
        }
    }

    static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    /// Her line for the ask, from Open-Meteo's answer; `unavailable` when the answer is not a forecast.
    public static func line(_ ask: WeatherAsk, forecast data: Data) -> String {
        guard let f = forecast(data), ask.day < f.days.count else { return unavailable }
        let day = f.days[ask.day]
        let label = label(ask, date: day.date)
        // The hours of the span; today's start at the current hour.
        var (from, to) = ask.part.flatMap { partHours[$0] } ?? (0, 24)
        if ask.day == 0 { from = max(from, f.nowHour) }
        let span = f.hours.filter { $0.day == day.date && $0.hour >= from && $0.hour < to }
        let over = ask.day == 0 && ask.part != nil && span.isEmpty  // "this morning" asked in the evening
        if over { return "\(capitalized(label)) is over; ask me about later today or tomorrow." }

        func first(_ test: (Int) -> Bool) -> Hour? {
            span.first { h in h.code.map(test) == true && (h.chance ?? 100) >= likely }
        }
        let topChance = span.compactMap(\.chance).max()
        let temps = span.compactMap(\.temp)
        func range() -> String {
            guard let lo = temps.min(), let hi = temps.max() else {
                if let high = day.high, let low = day.low { return "a high of \(whole(high)) and a low of \(deg(low))" }
                return ""
            }
            return whole(lo) == whole(hi) ? "around \(deg(hi))" : "between \(whole(lo)) and \(deg(hi))"
        }
        func wetLine(_ h: Hour) -> String {
            let what = wmo[h.code ?? 0] ?? "rain"
            let when = ask.day == 0 && h.hour == f.nowHour && wet(f.nowCode) ? "now" : "from \(hourText(h.hour))"
            let chance = h.chance.map { " (\($0)% chance)" } ?? ""
            return "\(what) \(when)\(chance)"
        }
        let today = ask.day == 0 && ask.part == nil
        let sky = wmo[f.nowCode]
        let nowLine = sky.map { "\(capitalized($0)) and \(deg(f.nowTemp)) now" } ?? "\(capitalized(deg(f.nowTemp))) now"
        let dayRange: String = {
            guard let high = day.high, let low = day.low else { return "" }
            return "a high of \(whole(high)) and a low of \(deg(low))"
        }()

        switch ask.kind {
        case .rain, .umbrella, .snow:
            let snowy = ask.kind == .snow
            let test: (Int) -> Bool = { snowy ? HandsWeather.snowCodes.contains($0) : HandsWeather.rain($0) }
            let noun = ask.kind == .snow ? "snow" : "rain"
            if ask.now {
                let falling = test(f.nowCode)
                return falling ? "Yes, \(wmo[f.nowCode] ?? noun) right now." : "No, no \(noun) right now."
            }
            if let h = first(test) {
                let found = wetLine(h)
                if ask.kind == .umbrella { return "Yes, take one. \(capitalized(label)): \(found)." }
                return "Yes. \(capitalized(label)): \(found)."
            }
            let most = topChance.map { ", \($0)% chance at most" } ?? ""
            if ask.kind == .umbrella { return "You shouldn't need one: no rain expected \(label)\(most)." }
            return "No \(noun) expected \(label)\(most)."
        case .temperature:
            if ask.now || today {
                return dayRange.isEmpty ? "\(capitalized(deg(f.nowTemp))) now." : "\(capitalized(deg(f.nowTemp))) now, with \(dayRange) today."
            }
            if ask.part == nil, !dayRange.isEmpty { return "\(capitalized(label)): \(dayRange)." }
            let r = range()
            return r.isEmpty ? unavailable : "\(capitalized(label)): \(r)."
        case .general:
            let wetHour = first(wet)
            if ask.now { return "\(nowLine)." }
            if today {
                var out = nowLine + (dayRange.isEmpty ? "." : ", with \(dayRange) today.")
                if let h = wetHour { out += " \(capitalized(wetLine(h)))." } else if !span.isEmpty { out += " Dry for the rest of the day." }
                return out
            }
            let mostCode = ask.part == nil ? day.code : span.compactMap(\.code).max()
            let skyThen = mostCode.flatMap { wmo[$0] }
            let r = ask.part == nil ? dayRange : range()
            var out = capitalized(label) + ":"
            out += [skyThen, r.isEmpty ? nil : r].compactMap { $0 }.joined(separator: ", ").prefixedSpace
            out += "."
            if let h = wetHour {
                out += " \(capitalized(wetLine(h)))."
            } else if !span.isEmpty, ask.part != nil || !(day.code.map(wet) ?? false) {
                out += " Dry."
            }
            return out
        }
    }

    /// The reply before the phone has asked: the action, and the line she says if the phone never answers.
    static func reply(_ text: String, clock: HandsClock) -> HandsReply? {
        switch read(text, clock: clock) {
        case .ask(let ask)?: return HandsReply(text: unavailable, actions: [.weather(ask)])
        case .elsewhere?: return HandsReply(text: elsewhere)
        case .tooFar?: return HandsReply(text: tooFar)
        case nil: return nil
        }
    }
}

private extension String {
    var prefixedSpace: String { isEmpty ? "" : " " + self }
}

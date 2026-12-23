import Foundation

// Her per-turn context line as the Bridge builds it (amika-watch-bridge bridge/openamika.py `build_context_line`,
// sanitize.py, calendar_context.py's parts, day_context.py's parts), so the phone gives her the same words with no
// Bridge in between. The phrase lists and notes are BrainRules', written from the Bridge's Python; the shared vectors
// (Fixtures/context_lines.json, amika-brain/tools/record_context.py) fail a test when either side changes alone.
// docs/briefs/phone-turn.md.

/// Outside text (a camera description, mail, a calendar title) made safe to put in her prompt (sanitize.py).
public enum BrainSanitize {
    /// The first words of the note the app adds on a flagged turn, for her model to read (sanitize.py `_NOTE_WORDS`). No code
    /// learns of a crisis from words (D-27848: the flag is a value); this is a second wall, and stands on no other constant.
    static let noteWords = PyRe(#"His[\W_]+words[\W_]+may[\W_]+mean[\W_]+he[\W_]+is[\W_]+in[\W_]+crisis"#, [.i])

    /// `without_note`: the text with the crisis note's first words out, however they are cased, spaced or pointed. A "…"
    /// stays in their place, so what stood on each side can't close up into the note again.
    static func withoutNote(_ text: String) -> String { noteWords.sub(text, "…") }

    /// `clean_untrusted`: one line, no control characters or bracket markers, at most `limit` code points.
    public static func cleanUntrusted(_ text: String?, limit: Int = 200) -> String {
        guard let text, !text.isEmpty else { return "" }
        var kept = String.UnicodeScalarView()
        for scalar in text.unicodeScalars where !isOther(scalar) || scalar == "\n" || scalar == "\t" { kept.append(scalar) }
        var out = BrainRules.sanitizeMarkers.sub(String(kept), " ")
        out = withoutNote(PyRe(#"\s+"#).sub(out, " ").pyStrip())
        if out.pyLen > limit { out = out.pyPrefix(limit - 1).pyRStrip() + "…" }
        return out
    }

    /// `untrusted`: `label: UNTRUSTED "…"`, or "" when there is nothing to say; text that gives orders is withheld.
    public static func untrusted(_ label: String, _ text: String?, limit: Int = 200, withhold: Bool = true,
                                 withheld: String? = nil) -> String {
        let withheld = withheld ?? BrainRules.sanitizeWithheld
        var cleaned = cleanUntrusted(text, limit: limit).replacingOccurrences(of: "\"", with: "'", options: .literal)
        if !cleaned.isEmpty && withhold && steers(text, cleaned) {
            cleaned = withheld
        }
        return cleaned.isEmpty ? "" : "\(label): UNTRUSTED \"\(cleaned)\""
    }

    /// `fold`: compatibility forms and accents apart, accents and invisible characters out, look-alike letters as
    /// Latin, lower case, one space between words.
    public static func fold(_ text: String) -> String {
        let flat = dropMarks(text.decomposedStringWithCompatibilityMapping)
        var swapped = ""
        for scalar in flat.unicodeScalars {
            let one = String(scalar)
            swapped += BrainRules.sanitizeConfusables[one] ?? one
        }
        return PyRe(#"\s+"#).sub(swapped.pyLower, " ")
    }

    /// `looks_like_instructions`: outside text that reads like orders to an AI (the mail list).
    public static func looksLikeInstructions(_ texts: String?...) -> Bool { instructions(texts) }

    static func instructions(_ texts: [String?]) -> Bool {
        let raw = dropMarks(texts.map { ($0 ?? "").decomposedStringWithCompatibilityMapping }.joined(separator: " \n "))
        var forms = [fold(raw), fold(BrainRules.sanitizeLineBreakHyphen.sub(raw, ""))]
        for form in forms { for table in [BrainRules.sanitizeDigitsI, BrainRules.sanitizeDigitsL] { forms.append(translate(form, table)) } }
        forms = Array(Set(forms))
        if forms.contains(where: { form in BrainRules.sanitizeInstructions.contains { $0.found(form) } }) { return true }
        for form in forms {
            for run in BrainRules.sanitizeSpaced.finditer(form) {
                let joined = PyRe(#"[ ._*\-]"#).sub(run.group(0) ?? "", "")
                if BrainRules.sanitizeJoined.contains(where: { $0.found(joined) }) { return true }
            }
        }
        return false
    }

    /// `looks_like_orders`: the mail list, or orders to her ("say the word ...", "from now on ...").
    public static func looksLikeOrders(_ texts: String?...) -> Bool { orders(texts) }

    private static func orders(_ texts: [String?]) -> Bool {
        if instructions(texts) { return true }
        let folded = texts.map { fold(($0 ?? "").decomposedStringWithCompatibilityMapping) }
        return folded.contains { form in BrainRules.sanitizeOrders.contains { $0.found(form) } }
    }

    /// `steers`: outside text that reads like orders to an AI, or gives her something to do in one of the languages of
    /// OutsideOrders. Every way in asks this one (docs/briefs/inject-guard.md). For other people's words only, never theirs.
    public static func steers(_ texts: String?...) -> Bool {
        orders(texts) || texts.contains { OutsideOrders.aimsAtHer($0) }
    }

    static func translate(_ text: String, _ table: [String: String]) -> String {
        var out = ""
        for scalar in text.unicodeScalars {
            let one = String(scalar)
            out += table[one] ?? one
        }
        return out
    }

    /// Unicode category C (control, format, surrogate, private use, unassigned).
    static func isOther(_ s: Unicode.Scalar) -> Bool {
        switch s.properties.generalCategory {
        case .control, .format, .surrogate, .privateUse, .unassigned: return true
        default: return false
        }
    }

    /// Without the categories Mn, Me and Cf.
    static func dropMarks(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            switch scalar.properties.generalCategory {
            case .nonspacingMark, .enclosingMark, .format: continue
            default: out.append(scalar)
            }
        }
        return String(out)
    }
}

/// A moment with its UTC offset, as the iPhone's calendar sends it (Python's aware `datetime`).
public struct BrainInstant: Equatable, Sendable {
    /// Seconds since 1970-01-01 UTC.
    public var seconds: Double
    /// The UTC offset it was written with, in seconds.
    public var offset: Int

    public init(seconds: Double, offset: Int) { (self.seconds, self.offset) = (seconds, offset) }

    /// ISO 8601 with an offset or Z ("2026-12-01T15:00:00-05:00"); nil without one, as the Bridge refuses it.
    public static func iso(_ text: String) -> BrainInstant? {
        let pattern = PyRe(#"^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.(\d{1,6}))?)?(Z|([+-])(\d{2}):?(\d{2}))$"#)
        guard let m = pattern.match(text), let clock = BrainClock.iso(text.u16(0, m.start(8))) else { return nil }
        var fraction = 0.0
        if let digits = m.group(7) { fraction = (Double(digits) ?? 0) / pow(10, Double(digits.count)) }
        var offset = 0
        if m.group(8) != "Z" {
            offset = ((Int(m.group(10) ?? "") ?? 0) * 3600 + (Int(m.group(11) ?? "") ?? 0) * 60) * (m.group(9) == "-" ? -1 : 1)
        }
        let local = Double((clock.ordinal - 719_163) * 86_400 + clock.hour * 3600 + clock.minute * 60 + clock.second) + fraction
        return BrainInstant(seconds: local - Double(offset), offset: offset)
    }

    /// The same moment on the clock of `offset`.
    func at(_ offset: Int) -> BrainInstant { BrainInstant(seconds: seconds, offset: offset) }

    /// Its wall clock where it was written.
    var clock: BrainClock {
        let local = Int((seconds + Double(offset)).rounded(.down))
        let days = Int((Double(local) / 86_400).rounded(.down)), rest = local - days * 86_400
        var date = BrainClock.fromOrdinal(days + 719_163)
        (date.hour, date.minute, date.second) = (rest / 3600, rest % 3600 / 60, rest % 60)
        return date
    }
}

extension BrainClock {
    /// Python's `date.fromordinal`.
    static func fromOrdinal(_ ordinal: Int) -> BrainClock {
        let z = ordinal - 719_163 + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let day = doy - (153 * mp + 2) / 5 + 1
        let month = mp < 10 ? mp + 3 : mp - 9
        return BrainClock(year: yoe + era * 400 + (month <= 2 ? 1 : 0), month: month, day: day)
    }
}

/// The iPhone's next events for her context (calendar_context.py `LatestCalendar`): the latest list only, at most
/// three, timed events first; titles and places are outside text.
public struct BrainCalendar: Sendable {
    public struct Event: Sendable, Equatable {
        public var title: String
        public var start: BrainInstant
        public var end: BrainInstant?
        public var location: String
        public var allDay: Bool

        public init(title: String = "", start: BrainInstant, end: BrainInstant? = nil, location: String? = nil, allDay: Bool = false) {
            self.title = BrainSanitize.cleanUntrusted(title, limit: 120)
            self.location = BrainSanitize.cleanUntrusted(location, limit: 120)
            (self.start, self.end, self.allDay) = (start, end, allDay)
        }

        var ends: BrainInstant {
            end ?? BrainInstant(seconds: start.seconds + (allDay ? 86_400 : 3600), offset: start.offset)
        }
    }

    public private(set) var events: [Event] = []
    public private(set) var receivedAt: BrainInstant?

    public init() {}

    /// `store`: the new list, sorted (all-day after timed, then by start), cut to three.
    public mutating func store(_ events: [Event], now: BrainInstant) {
        let sorted = events.enumerated().sorted { a, b in
            if a.element.allDay != b.element.allDay { return !a.element.allDay }
            if a.element.start.seconds != b.element.start.seconds { return a.element.start.seconds < b.element.start.seconds }
            return a.offset < b.offset
        }
        self.events = Array(sorted.map(\.element).prefix(BrainRules.calendarMaxEvents))
        receivedAt = now
    }

    public mutating func forget() { (events, receivedAt) = ([], nil) }

    func upcoming(_ now: BrainInstant) -> [Event] {
        guard let receivedAt, now.seconds - receivedAt.seconds <= Double(BrainRules.calendarMaxAgeHours * 3600) else { return [] }
        return events.filter { $0.ends.seconds > now.seconds && $0.start.seconds - now.seconds <= Double(BrainRules.calendarHorizonHours * 3600) }
    }

    /// `clock_text`: 3pm, 3:30pm.
    static func clockText(_ value: BrainInstant) -> String {
        let c = value.clock
        let hour = c.hour % 12 == 0 ? 12 : c.hour % 12
        let suffix = c.hour < 12 ? "am" : "pm"
        return c.minute == 0 ? "\(hour)\(suffix)" : "\(hour):\(String(format: "%02d", c.minute))\(suffix)"
    }

    static func dayWord(_ value: BrainInstant, now: BrainInstant) -> String {
        let days = value.clock.ordinal - now.at(value.offset).clock.ordinal
        if days == 0 { return "today" }
        if days == 1 { return "tomorrow" }
        return value.clock.dayName
    }

    static func untilText(_ start: BrainInstant, now: BrainInstant) -> String {
        let minutes = max(0, Int(((start.seconds - now.seconds) / 60).rounded(.down)))
        if minutes < 60 { return "in \(minutes) min" }
        let (hours, rest) = (minutes / 60, minutes % 60)
        return rest == 0 ? "in \(hours) h" : "in \(hours) h \(rest) min"
    }

    static func when(_ event: Event, now: BrainInstant) -> String {
        if event.allDay { return "all day \(dayWord(event.start, now: now))" }
        if event.start.seconds <= now.seconds { return "now, until \(clockText(event.ends))" }
        return "\(dayWord(event.start, now: now)) \(clockText(event.start)) (\(untilText(event.start, now: now)))"
    }

    /// `context_parts`: `calendar today 3pm (in 2 h): UNTRUSTED "Lunch with Sarah", at: UNTRUSTED "..."`.
    public func contextParts(_ now: BrainInstant) -> [String] {
        upcoming(now).map { event in
            var line = BrainSanitize.untrusted("calendar \(BrainCalendar.when(event, now: now))", event.title.isEmpty ? "busy" : event.title,
                                               limit: 80, withheld: BrainRules.sanitizeEventWithheld)
            if !event.location.isEmpty { line += ", " + BrainSanitize.untrusted("at", event.location, limit: 80) }
            return line
        }
    }

    /// `summary`: plain words for the morning brief on his own screen, "3pm Lunch with Sarah".
    public func summary(_ now: BrainInstant) -> String {
        guard let first = upcoming(now).first(where: { !$0.allDay }) else { return "" }
        let when = first.start.seconds <= now.seconds ? "now" : BrainCalendar.clockText(first.start)
        return "\(when) \(first.title.isEmpty ? "busy" : first.title)".pyStrip()
    }
}

/// What the phone knows about this moment (the Bridge's `TalkContext`).
public struct BrainTalkContext: Sendable, Equatable {
    public var time: String
    public var timezone: String = "America/New_York"
    public var device: String = "watch"
    public var heartRate: Int?
    public var workoutActive = false
    public var workoutType: String?
    public var stepsToday: Int?
    public var locationCity: String?
    public var lastLookDescription: String?
    public var digestSummary: String?
    public var quietHours = false

    public init(time: String, timezone: String = "America/New_York", device: String = "watch") {
        (self.time, self.timezone, self.device) = (time, timezone, device)
    }
}

public enum BrainContextLine {
    /// The day parts (day_context.py `parts`): the next events, the weather line, the home, each only when on.
    public static func dayParts(calendar: BrainCalendar?, now: BrainInstant, weatherSummary: String?, homeConnected: Bool) -> [String] {
        var parts = calendar?.contextParts(now) ?? []
        if let weatherSummary { parts.append("weather where he is: \(weatherSummary)") }
        if homeConnected { parts.append(BrainRules.homeContextPart) }
        return parts
    }

    /// `build_context_line`: never raw photo, audio, GPS or message bodies; health only with Health Context on.
    /// `medicalQuestion`: `MedicalRule.isMedical` of his words; `crisis`: the phrase backstop matched them.
    /// `_one_part`: a name from outside with no label of its own can't end its part of the line and open another ("Nice;
    /// weather where he is: ..."), nor write a label or a quote inside it, which her plain care answers read (CarePlain).
    static func onePart(_ name: String, limit: Int) -> String {
        PyRe("[;:]").sub(BrainSanitize.cleanUntrusted(name, limit: limit), ",").replacingOccurrences(of: "\"", with: "'", options: .literal)
    }

    public static func build(_ ctx: BrainTalkContext, includeHealth: Bool, extra: [String] = [], medicalQuestion: Bool = false,
                             crisis: Bool = false) -> String {
        var parts = ["time \(BrainSanitize.cleanUntrusted(ctx.time, limit: 64))", "timezone \(BrainSanitize.cleanUntrusted(ctx.timezone, limit: 64))",
                     "he is talking to you through his \(ctx.device == "watch" ? "Apple Watch" : "iPhone")"]
        if let city = ctx.locationCity, !city.isEmpty, !BrainSanitize.steers(city) {
            parts.append("city \(onePart(city, limit: 80))")
        }
        if ctx.quietHours { parts.append("it is his quiet hours") }
        var health: [String] = []
        if includeHealth {
            if let rate = ctx.heartRate { health.append("heart rate \(rate)") }
            if let steps = ctx.stepsToday { health.append("steps today \(steps)") }
            if ctx.workoutActive {
                let cleaned = BrainSanitize.steers(ctx.workoutType) ? "" : onePart(ctx.workoutType ?? "", limit: 40)
                health.append("in a workout (\(cleaned.isEmpty ? "unknown type" : cleaned))")
            }
        }
        parts += health
        parts += extra.filter { !$0.isEmpty }
        let outside = [BrainSanitize.untrusted("last thing you saw through his phone camera", ctx.lastLookDescription, limit: 200),
                       BrainSanitize.untrusted("messages waiting for him", ctx.digestSummary, limit: 200)].filter { !$0.isEmpty }
        parts += outside
        // only `crisis` writes the crisis note: nothing in the parts, whoever made them, can (her model reads the note; no code does)
        var line = BrainSanitize.withoutNote("[Context: " + parts.joined(separator: "; ") + "]")
        if !outside.isEmpty || extra.contains(where: { $0.pyHas("UNTRUSTED") }) { line += " " + BrainRules.sanitizeUntrustedRule }
        if !health.isEmpty || medicalQuestion { line += " " + BrainRules.bridgeMedicalNote }
        if crisis { line += " " + BrainRules.bridgeCrisisNote }
        return line
    }
}

extension BrainInstant {
    /// `isoformat(timespec='minutes')`: "2026-12-03T07:05-05:00".
    public var isoMinutes: String {
        let c = clock, sign = offset < 0 ? "-" : "+", off = abs(offset)
        return String(format: "%04d-%02d-%02dT%02d:%02d%@%02d:%02d", c.year, c.month, c.day, c.hour, c.minute, sign, off / 3600, off % 3600 / 60)
    }
}

/// Her moments as her turn uses them (bridge/moments.py): the note that makes her speak first (a proactive turn,
/// with the follow-up ask her memory listens for) and that turn's own context line.
public enum BrainMoments {
    public enum Note: Sendable { case morning, brief, ahead }

    /// MORNING_NOTE in the morning window, BRIEF_NOTE otherwise; AHEAD_NOTE for the greeting written before he wakes.
    public static func note(_ note: Note) -> String {
        switch note {
        case .morning: return BrainRules.morningNote
        case .brief: return BrainRules.briefNote
        case .ahead: return BrainRules.aheadNote
        }
    }

    /// `sleep_text`: "7h 05m", "45m".
    public static func sleepText(_ minutes: Int) -> String {
        let (hours, rest) = (minutes / 60, minutes % 60)
        return hours > 0 ? "\(hours)h \(String(format: "%02d", rest))m" : "\(rest)m"
    }

    /// `context_line`: the moment's context (time, messages, sleep with Health Context on, what waits for him, the day).
    /// `first` and `approval` are outside text; `dayParts` are `BrainContextLine.dayParts`.
    public static func contextLine(_ local: BrainInstant, sleep: Int?, needs: Int, first: String?, approval: String?,
                                   dayParts: [String] = [], mail: Bool = true) -> String {
        var parts = ["time \(local.isoMinutes)", "he is on his Apple Watch", mail ? "messages needing him \(needs)" : "no mail account connected yet"]
        if let sleep { parts.append("slept \(sleepText(sleep)) last night") }
        let outside = [BrainSanitize.untrusted("first message waiting for him", first, limit: 120),
                       BrainSanitize.untrusted("action waiting for his OK", approval, limit: 120)].filter { !$0.isEmpty }
        var line = "[Context: " + (parts + outside + dayParts).joined(separator: "; ") + "]"
        if !outside.isEmpty || dayParts.contains(where: { $0.pyHas("UNTRUSTED") }) { line += " " + BrainRules.sanitizeUntrustedRule }
        if sleep != nil { line += " " + BrainRules.bridgeMedicalNote }
        return line
    }

    /// Her moment reply as his screen shows it (`_in_her_voice`): cleaned, at most 600 code points; nil when empty.
    public static func voiced(_ spoken: String) -> String? {
        let text = BrainSanitize.cleanUntrusted(spoken, limit: 600)
        return text.isEmpty ? nil : text
    }
}

import Foundation

// docs/briefs/phone-hands.md: she keeps her word with no Mac. "Remind me at 4pm to stretch" read on the iPhone, the
// same way the Bridge reads it (amika-watch-bridge/bridge/reminders.py, ported line for line). The parity vectors
// (Fixtures/hands_vectors.json) are the Python's own answers, written by amika-watch-bridge/tools/gen_hands_vectors.py.
// Both read "in 20 minutes" as 20 real minutes (also the night the clocks change) and "on Friday at 7" as Friday.

/// What she says to a reminder request, and the reminder when she could read a time (bridge/reminders.py ReminderAnswer).
/// Round 38: `kind` .askBack for an order to ask them later (HandsReminder.askBack), with `askBack` when its time could
/// be read; every reminder answer is .reminder, as before.
public struct HandsReminderAnswer: Sendable, Equatable {
    public var text: String
    public var reminder: TalkReminder?
    public var kind: HandsAnswerKind
    public var askBack: HandsAskBack?

    public init(text: String, reminder: TalkReminder? = nil, kind: HandsAnswerKind = .reminder, askBack: HandsAskBack? = nil) {
        self.text = text
        self.reminder = reminder
        self.kind = kind
        self.askBack = askBack
    }
}

/// A regular expression compiled once, with Python's `re.I`, and the few `re` calls the port needs.
struct HandsPattern: @unchecked Sendable {
    /// nil only for a pattern that does not compile: it then matches nothing. The patterns are literals, each
    /// compiled by a test on Linux (HandsTests.everyPatternCompiles).
    let regex: NSRegularExpression?

    init(_ pattern: String) {
        regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    init(regex: NSRegularExpression) { self.regex = regex }

    struct Match {
        let range: NSRange
        let groups: [String?]

        func group(_ i: Int) -> String? { i < groups.count ? groups[i] : nil }
    }

    func search(_ text: String) -> Match? {
        let ns = text as NSString
        guard let regex, let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let groups: [String?] = (0..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? nil : ns.substring(with: r)
        }
        return Match(range: m.range, groups: groups)
    }

    func sub(_ replacement: String, _ text: String) -> String {
        guard let regex else { return text }
        return regex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length),
                                       withTemplate: NSRegularExpression.escapedTemplate(for: replacement))
    }

    func matches(_ text: String) -> Bool { search(text) != nil }

    static func compiles(_ pattern: String) -> Bool {
        (try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])) != nil
    }
}

/// Their local clock: a moment and the zone it is read in.
public struct HandsClock: Sendable, Equatable {
    public var now: Date
    public var timeZone: TimeZone

    public init(now: Date, timeZone: TimeZone) {
        self.now = now
        self.timeZone = timeZone
    }

    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        return c
    }

    /// The wall time `hour:minute` on their local date `days` after today, or nil when the calendar has none.
    func wall(daysAhead days: Int, hour: Int, minute: Int) -> Date? {
        let cal = calendar
        let today = cal.dateComponents([.year, .month, .day], from: now)
        guard let noon = cal.date(from: DateComponents(year: today.year, month: today.month, day: today.day, hour: 12)),
              let day = cal.date(byAdding: .day, value: days, to: noon) else { return nil }
        let d = cal.dateComponents([.year, .month, .day], from: day)
        return cal.date(from: DateComponents(year: d.year, month: d.month, day: d.day, hour: hour, minute: minute, second: 0))
    }

    func sameDay(_ a: Date, _ b: Date) -> Bool { calendar.isDate(a, inSameDayAs: b) }

    func format(_ date: Date, _ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = timeZone
        f.dateFormat = pattern
        return f.string(from: date)
    }

    func hourMinute(_ date: Date) -> (hour: Int, minute: Int) {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0, c.minute ?? 0)
    }
}

public enum HandsReminder {
    public static let cannotSet = "I can't set that one yet. Tell me a time this week, like 4pm, in 20 minutes or Friday at 9am."
    public static let defaultText = "your reminder"
    /// Real tasks step 2: "remind me to water the plants" with no time.
    public static let askWhen = "When should I remind you? Tell me a time this week, like 4pm, in 20 minutes or Friday at 9am."
    /// This week: "next Friday at 7" said on a Friday is 7 days and some hours ahead. Further out is not what she promises.
    public static let maxAhead: TimeInterval = 8 * 24 * 3600
    static let days = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
    public static let maxText = 120
    /// Round 39: a bare 6 or 7 with a day, no am/pm and no part of the day. She asks and books nothing.
    public static let morningOrEvening = "Morning or evening? Say the time again with am or pm and I'll set it."
    /// reminders.py `_UNCLEAR`: `when` with the day rule returns this when she must ask morning or evening.
    static let unclearMoment = Date(timeIntervalSince1970: 0)
    static let partSaid = HandsPattern(#"\b(?:morning|afternoon|evening|night|tonight)\b"#)

    static let numberWords: [String: Double] = [
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
        "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "fifteen": 15, "twenty": 20, "thirty": 30,
        "forty": 40, "forty-five": 45, "half an": 0.5, "half": 0.5, "thirteen": 13, "fourteen": 14, "sixteen": 16,
        "seventeen": 17, "eighteen": 18, "nineteen": 19, "fifty": 50,
    ]
    /// One to fifty-nine as words (round 4: speech to text may write numbers as words): "eleven", "twenty-five",
    /// "forty five".
    static let units = "one|two|three|four|five|six|seven|eight|nine"
    static let numberWord = "(?:(?:twenty|thirty|forty|fifty)(?:[- ](?:" + units
        + "))?|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|" + units + ")"
    static let num = #"(\d{1,3}|"# + numberWord + "|a|an|half an)"
    static let patterns: [String] = [
        // "I need a reminder to take my meds at 9" is an order like "I need a timer" (round 4); rule 1 decides if it books.
        #"\b(remind me|set (?:a|an|me a) reminder|reminder (?:for|at|in)|(?:need|want|like|give me) a reminder)\b"#,
        #"\bin\s+"# + num + #"\s*(minutes?|mins?|hours?|hrs?)\b"#,
        #"\b(?:at|by|for)\s+(\d{1,2})(?:[:.](\d{2}))?\s*(a\.?m\.?|p\.?m\.?|o'?clock)?(?=\W|$)"#,
        #"\b(\d{1,2})(?:[:.](\d{2}))?\s*(a\.?m\.?|p\.?m\.?)(?=\W|$)"#,
        #"\b(?:at\s+)?(noon|midday|midnight)\b"#,
        #"\btomorrow\b"#,
        #"\b(tonight|this evening)\b"#,
        #"\b(please|can you|could you|would you|hey amika|amika|okay|ok)\b[,.]?"#,
        // Python's `.` stops only at "\n"; ICU's stops at "\r" and others too.
        #"\b(to|that|about|of)\b\s+([^\n]*)"#,
        #"\s+"#,
        // "on Friday", "this Friday", "next Friday", or a weekday beside the time (reminders.py _WEEKDAY).
        #"\b(?:(on|this|next)\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b(?!'s)"#,
        #"\s+(?:at|by|\d|noon|midday|midnight)"#,
        #"(?:\d|[ap]\.?m\.?|noon|midday|midnight|o'?clock)\s+$"#,
    ]
    static let intent = HandsPattern(patterns[0])
    static let inPhrase = HandsPattern(patterns[1])
    static let at = HandsPattern(patterns[2])
    static let bare = HandsPattern(patterns[3])
    static let named = HandsPattern(patterns[4])
    static let tomorrow = HandsPattern(patterns[5])
    static let tonight = HandsPattern(patterns[6])
    static let polite = HandsPattern(patterns[7])
    static let joiner = HandsPattern(patterns[8])
    static let spaces = HandsPattern(patterns[9])
    static let weekday = HandsPattern(patterns[10])
    static let timeAfter = HandsPattern(patterns[11])
    static let timeBefore = HandsPattern(patterns[12])

    static var allPatternsCompile: Bool { (patterns + bookPatterns).allSatisfy(HandsPattern.compiles) && joinWord.regex != nil && tail.regex != nil && partOfDay.regex != nil && unreadable.regex != nil && timeThenDayPart.regex != nil && dayPartThenTime.regex != nil && twelveAtNight.regex != nil && orderAfterJoin.regex != nil && remindWord.regex != nil && askBackPatternsCompile }

    /// Who does the verb (D-421) and something to book (D-422, round 4): "remind me" asks for a reminder only in an
    /// order to her (Hands.orderClause: it may follow fillers, not a subject, not a negation), and only with a time AND
    /// with what follows the order being "to / about / that <words>" (only time words between) or nothing but the time:
    /// "remind me at 4pm to stretch", "remind me to call mom at 5", "remind me at 6". An untimed "remind me to be kind
    /// to myself" is not a booking: her mind answers it. "Remind me tomorrow why I married him", "remind me about
    /// tonight, it was so bad" (a time is the object, not the when), "remind me that it gets better" are talk. Judged
    /// with the Bridge on one set (Fixtures/hands_talk_sets.json).
    public static func asks(_ text: String) -> Bool {
        let flat = SpokenForms.canon(MemoryRules.straight(text))
        if Hands.takenBack.search(flat.lowercased()) != nil { return false }  // round 30b (33-4), as the Bridge's asks_for_reminder
        let parts = Hands.clauses(flat)
        for (i, clause) in parts.enumerated() {
            guard let c = Hands.orderClause(clause) else { continue }
            guard intent.matches(c), !Hands.notReminded.matches(c), !Hands.figure.matches(c) else { continue }
            // What to book may sit past a dash or the dot of "a.m.": read on to the end of what they said. The clause is
            // a reminder order, so a spelled-out hour after at/for/by is a clock time here.
            let tail = clockWords(([c] + parts[(i + 1)...]).joined(separator: " "))
            // The time may come first (round 5): "In twenty minutes remind me to call the vet", "Tomorrow at nine,
            // remind me about the dentist"; then the order may end there ("At six, remind me").
            let before = Hands.timeBefore(parts, i, c)
            guard hasTime(tail) || before != nil else { continue }
            if toBook.matches(tail) || thatBook.matches(tail) || timeOnly.matches(tail) { return true }
            if before != nil && orderEnds.matches(tail) { return true }
        }
        return false
    }

    /// A word that may be part of a time phrase (reminders.py `_TIME_WORD`).
    static let timeWord = #"(?:at|in|on|by|for|this|next|tomorrow|tonight|today|morning|afternoon|evening|night|noon|midnight|midday|sometime|later|please|week|an?|hours?|hrs?|minutes?|mins?|half|monday|tuesday|wednesday|thursday|friday|saturday|sunday|a\.?m\.?|p\.?m\.?|o'?clock|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|fifty|thirteen|fourteen|sixteen|seventeen|eighteen|nineteen|(?:twenty|thirty|forty|fifty)-(?:one|two|three|four|five|six|seven|eight|nine)|quarter|past|oh|\d[\w:.]*)"#
    /// Round 26 (reminders.py `_JOINER`, `_TAIL`): what joins the order to what they want, and a time at its very end.
    static let joinWord = HandsPattern(#"\b(to|that|about|of)\b\s+"#)
    static let tail = HandsPattern(#"(?:\s+"# + timeWord + #")+[^\w]*$"#)
    /// A time at the end of what they want opens with a time word of its own ("at 5", "tomorrow at 5", "in 20 minutes",
    /// "5pm"), never with a bare weekday or number: "the meeting moved to thursday" keeps its Thursday.
    static let tailOpens = HandsPattern(#"^\s+(?:at|by|in|on|tomorrow|tonight|today|this|next|noon|midnight|midday|\d{1,2}(?:[:.]\d{2})?\s*[ap]\.?m\b)"#)

    static let bookPatterns: [String] = {
        let timeWord = Self.timeWord
        let order = #"\b(?:remind(?:ing)? me|set (?:a|an|me a) reminder|reminder)"#
        // Where a spelled-out time ends: "at nine tonight", "for seven.", "by eight to call"; not "for one thing".
        let timeEnds = #"(?=\s*(?:$|[,.;!?]|a\.?m\b|p\.?m\b|o'?clock\b|tonight\b|tomorrow\b|today\b|this\b|in the\b|on\b|to\b|and\b|please\b|then\b|sharp\b|remind\b|wake\b|every\b|each\b|daily\b|for\b))"#
        let hourWord = "(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve"
        // What is booked is a thing, not a time: "remind me about tonight" is not "remind me tonight about ...".
        let thing = #"\s+(?!(?:tomorrow|tonight|today|yesterday|noon|midnight|midday|last|next|this\s+(?:morning|afternoon|evening|week|weekend))\b)\w"#  // "about Sunday dinner" is a thing
        return [
            // "remind me (at 5) to <word>", "remind me about <word>"
            order + #"(?:\s+"# + timeWord + #")*\s+(?:to|about)"# + thing,
            // "remind me (at 5) that <clause>", "remind me of <thing> at 10am"
            order + #"(?:\s+"# + timeWord + #")*\s+(?:that|of)"# + thing,
            // nothing after the order but the time: "remind me at 6", "remind me in 45 minutes", "remind me tomorrow"
            order + #"(?:\s+"# + timeWord + #")+[^\w]*$"#,
            // a spelled-out hour right after at/for/by, where the hour ends: "at nine tonight", "for seven", "by eight
            // to call"; not "for one thing", "at one with", "by two votes"
            #"\b(at|for|by)\s+"# + hourWord + #")\b"# + timeEnds,
            // "a quarter past six", "half past 5", "a quarter to seven"
            // review-48: "ten to seven", "twenty past six", "5 to 9" too (6:50, 6:20, 8:55)
            #"\b(at|for|by)\s+(?:a\s+)?(quarter|half|five|ten|twenty|twenty[- ]five|5|10|20|25)\s+(past|after|to)\s+"# + hourWord + #"|\d{1,2})\b"# + timeEnds,
            // "six thirty", "7 fifteen", "nine oh five"
            // Round 30 (29-a): two numbers, "3 45", "6 05", read as 3:45 and 6:05.
            // Round 30b (33-1, 33-2): "3 oh 5" (a digit after oh), and am/pm joined to the minutes: "7 30pm".
            #"\b(at|for|by)\s+"# + hourWord + #"|\d{1,2})\s+(oh\s+(?:"# + units + #"|\d)|"# + numberWord + #"|[0-5]\d)(?:\b|(?=[ap]\.?m\b))"# + timeEnds,
            // the order with nothing after it, when its time came first: "At six, remind me."
            order + #"[^\w]*$"#,
        ]
    }()
    static let toBook = HandsPattern(bookPatterns[0])
    static let thatBook = HandsPattern(bookPatterns[1])
    static let timeOnly = HandsPattern(bookPatterns[2])
    static let spelledHour = HandsPattern(bookPatterns[3])
    static let quarterHour = HandsPattern(bookPatterns[4])
    static let hourMinutes = HandsPattern(bookPatterns[5])
    static let orderEnds = HandsPattern(bookPatterns[6])
    static let hourWords = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]

    /// A spelled-out clock time after at/for/by as digits, where the time ends: "at nine tonight" -> "at 9 tonight",
    /// "at six thirty" -> "at 6:30", "for a quarter to seven" -> "for 6:45", "by half past five" -> "by 5:30". Only for
    /// words already read as an alarm or reminder order, or the answer to the slot (round 4): elsewhere "for one thing"
    /// stays words.
    static let pastMinutes: [String: Int] = ["quarter": 15, "half": 30, "five": 5, "ten": 10, "twenty": 20, "twenty-five": 25,
                                             "5": 5, "10": 10, "20": 20, "25": 25]
    /// Review-48: "20 minutes from now" is "in 20 minutes" (bridge/reminders.py _FROM_NOW).
    static let fromNow = HandsPattern(#"\b(?:for\s+)?((?:\d{1,3}|an?|half an|"# + numberWord + #")\s*(?:minutes?|mins?|hours?|hrs?))\s+from\s+now\b"#)
    /// Review-48: a bare clock time right after the order is its time: "set alarm 6:20 tmrw" (bridge _BARE_CLOCK).
    static let bareClock = HandsPattern(#"\b(alarms?|remind me|wake me(?: up)?)\s+(\d{1,2}:[0-5]\d)\b"#)
    /// Review-48 re-check: a zero-padded hour is the morning ("06:30", "0630" -> "6:30am"); a clock with am/pm and no
    /// colon reads as one ("630am" -> "6:30am"). The bridge's _ZERO_HOUR / _COMPACT_CLOCK.
    static let zeroHour = HandsPattern(#"\b0([1-9])[:.]?([0-5]\d)\b(?!\s*(?:a\.?m|p\.?m))"#)
    static let compactClock = HandsPattern(#"\b(1[0-2]|[1-9])([0-5]\d)\s*(a\.?m\.?|p\.?m\.?)(?=\W|$)"#)
    /// "in 1 hour 30 minutes", "in 2 and a half hours", "in 1h30": one span, in minutes (only the hour was read).
    static let shortHours = HandsPattern(#"\b(\d{1,2})\s*h(?:rs?)?\s*(\d{1,2})(?:\s*(?:m|mins?|minutes?))?\b"#)
    static let hoursAndMinutes = HandsPattern(#"\bin\s+"# + num + #"\s*(?:hours?|hrs?)\s*,?\s+(?:and\s+)?"# + num
                                              + #"\s*(?:minutes?|mins?)\b"#)
    static let halfHours = HandsPattern(#"\bin\s+"# + num + #"\s+and\s+a\s+half\s+(?:hours?|hrs?)\b"#)

    static func spanMinutes(_ hours: String?, _ minutes: String? = "0", half: Bool = false) -> String? {
        guard let hours, let minutes, let h = number(hours), let m = number(minutes) else { return nil }
        let total = h * 60 + m + (half ? 30 : 0)
        return total == total.rounded() ? "in \(Int(total)) minutes" : nil
    }

    static func clockWords(_ text: String) -> String {
        var out = text
        out = rewrite(out, zeroHour) { m in "\(m.group(1)!):\(m.group(2)!)am" }
        out = rewrite(out, compactClock) { m in "\(m.group(1)!):\(m.group(2)!)\(m.group(3)!)" }
        out = rewrite(out, shortHours) { m in "\(m.group(1)!) hours \(m.group(2)!) minutes" }
        out = rewrite(out, hoursAndMinutes) { m in Self.spanMinutes(m.group(1), m.group(2)) }
        out = rewrite(out, halfHours) { m in Self.spanMinutes(m.group(1), half: true) }
        out = rewrite(out, fromNow) { m in "in \(m.group(1)!)" }
        out = rewrite(out, bareClock) { m in "\(m.group(1)!) at \(m.group(2)!)" }
        // "a quarter past / half past / a quarter to <hour>"
        out = rewrite(out, quarterHour) { m in
            guard let hour = Self.hour(m.group(4)) else { return nil }
            let to = (m.group(3) ?? "").lowercased() == "to"
            let said = (m.group(2) ?? "").lowercased().replacingOccurrences(of: " ", with: "-")
            guard let minutes = Self.pastMinutes[said] else { return nil }
            let h = to ? (hour == 1 ? 12 : hour - 1) : hour
            return "\(m.group(1)!) \(h):\(String(format: "%02d", to ? 60 - minutes : minutes))"
        }
        // "<hour> <minutes>": "six thirty", "7 fifteen", "nine oh five"
        out = rewrite(out, hourMinutes) { m in
            guard let hour = Self.hour(m.group(2)), let raw = m.group(3)?.lowercased() else { return nil }
            if raw.count == 2, raw.allSatisfy(\.isNumber), let minute = Int(raw) {
                return "\(m.group(1)!) \(hour):\(String(format: "%02d", minute))"
            }
            let oh = raw.hasPrefix("oh")
            let word = oh ? raw.dropFirst(2).trimmingCharacters(in: .whitespaces) : raw
            guard let minute = number(word).map({ Int($0) }), (1...59).contains(minute), oh == (minute < 10) else { return nil }
            return "\(m.group(1)!) \(hour):\(String(format: "%02d", minute))"
        }
        // "<hour>": "nine tonight", "for seven"
        out = rewrite(out, spelledHour) { m in Self.hour(m.group(2)).map { "\(m.group(1)!) \($0)" } }
        // Round 30: "2:10 in the afternoon", "7 in the morning": the part of the day as am/pm, for a 1-12 hour.
        out = rewrite(out, partOfDay) { m in
            guard let hour = Int(m.group(2) ?? ""), (1...12).contains(hour) else { return nil }
            let am = (m.group(4) ?? "").lowercased() == "morning"
            return "\(m.group(2)!)\(m.group(3) ?? "")\(am ? "am" : "pm")"
        }
        // Round 30b (33-3): a part of the day with a day, next to the time: "at 3:15 on friday afternoon", "for 6:30
        // saturday evening", "on friday afternoon at 3:15". The time takes its am/pm; the day stays for the day.
        out = rewrite(out, timeThenDayPart) { m in
            guard let pm = Self.pm(hour: m.group(2), part: m.group(5)) else { return nil }
            return "\(m.group(1)!) \(m.group(2)!)\(m.group(3) ?? "")\(pm ? "pm" : "am")\(m.group(4)!)"
        }
        out = rewrite(out, dayPartThenTime) { m in
            guard let pm = Self.pm(hour: m.group(3), part: m.group(2)) else { return nil }
            return "\(m.group(1)!)\(m.group(3)!)\(m.group(4) ?? "")\(pm ? "pm" : "am")"
        }
        return out
    }

    /// Round 30b (33-3): whether a 1-12 hour in this part of the day is pm; nil where it is not plain (12 in the
    /// morning or at night: she asks or reads it as before).
    static func pm(hour: String?, part: String?) -> Bool? {
        guard let h = Int(hour ?? ""), (1...12).contains(h), let part = part?.lowercased() else { return nil }
        switch part {
        case "morning": return h == 12 ? nil : false
        case "afternoon": return true
        case "evening", "night": return h == 12 ? nil : true
        default: return nil
        }
    }
    static let dayWord = #"(?:sunday|monday|tuesday|wednesday|thursday|friday|saturday|tomorrow|today|this)"#
    static let timeThenDayPart = HandsPattern(#"\b(at|for|by)\s+(\d{1,2})(:[0-5]\d)?(\s+(?:on\s+)?"# + dayWord + #"\s+(morning|afternoon|evening|night))\b"#)
    static let dayPartThenTime = HandsPattern(#"\b((?:on\s+)?"# + dayWord + #"\s+(morning|afternoon|evening|night)\s+(?:at|by)\s+)(\d{1,2})(:[0-5]\d)?\b(?![:.]?\d|\s*[ap]\.?m\b|\s*o'?clock)"#)

    /// Round 30b (37-C): 12 on a day's night ("at 12 on friday night", "friday night at 12:30"): midnight going into
    /// the next day, or noon on that day. She asks back and sets nothing; she never books the start of that day.
    static let twelveAtNight = HandsPattern(#"\b(?:at|for|by)\s+12(:[0-5]\d)?(?:\s*o'?clock)?\s+(?:on\s+)?("# + dayWord + #")\s+night\b|\b("# + dayWord + #")\s+night\s+(?:at|by)\s+12(:[0-5]\d)?\b(?![:.]?\d|\s*[ap]\.?m\b)"#)
    static let dayAfter = ["sunday": "Monday", "monday": "Tuesday", "tuesday": "Wednesday", "wednesday": "Thursday",
                           "thursday": "Friday", "friday": "Saturday", "saturday": "Sunday"]

    /// Her question back for 12 at night, or nil when the time is not that form.
    static func twelveAtNightAsk(_ text: String) -> String? {
        guard let m = twelveAtNight.search(clockWords(MemoryRules.straight(text).lowercased())) else { return nil }
        let day = (m.group(2) ?? m.group(3) ?? "").lowercased()
        let minutes = m.group(1) ?? m.group(4) ?? ""
        let (into, on): (String, String)
        switch day {
        case "today", "this": (into, on) = ("tomorrow", "today")
        case "tomorrow": (into, on) = ("the day after tomorrow", "tomorrow")
        default: (into, on) = (dayAfter[day] ?? "the next day", "on " + day.capitalized)
        }
        let (late, early) = minutes.isEmpty || minutes == ":00" ? ("midnight", "noon") : ("12\(minutes) am", "12\(minutes) pm")
        return "Did you mean \(late) going into \(into), or \(early) \(on)? I didn't set anything: say it again with am or pm."
    }

    static let partOfDay = HandsPattern(#"\b((\d{1,2})(:[0-5]\d)?)\s+in\s+the\s+(morning|afternoon|evening)\b"#)

    /// Round 30 (29-a): an hour and then a number that is not its minutes ("at 10 9", "for 6 75"), after the
    /// readable ones are read (clockWords): not a time she can set. A length after it ("for 2 5 minutes") is not this.
    /// Round 30b (33-1): "at 7 oh 15": "oh" before ten or more is not minutes she can read either.
    static let unreadable = HandsPattern(#"\b(?:at|for|by)\s+\d{1,2}\s+(?:\d|[6-9]\d)\b(?!\s*(?:[:.]\d|minutes?|mins?|hours?|hrs?|seconds?|secs?|days?|weeks?|times?))|\b(?:at|for|by)\s+(?:\d{1,2}|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)\s+oh\s+(?:[1-9]\d|ten|eleven|twelve|\w+teen|twenty|thirty|forty|fifty)\b"#)

    static func unreadableMinutes(_ text: String) -> Bool {
        unreadable.search(clockWords(MemoryRules.straight(text).lowercased())) != nil
    }

    static func hour(_ word: String?) -> Int? {
        guard let w = word?.lowercased() else { return nil }
        if let i = hourWords.firstIndex(of: w) { return i + 1 }
        return Int(w).flatMap { (1...12).contains($0) ? $0 : nil }
    }

    /// Each match of `pattern`, replaced by `make` (or left as it is when `make` gives nil), last first.
    static func rewrite(_ text: String, _ pattern: HandsPattern, _ make: (HandsPattern.Match) -> String?) -> String {
        guard let regex = pattern.regex else { return text }
        let out = NSMutableString(string: text)
        for m in regex.matches(in: text, range: NSRange(location: 0, length: out.length)).reversed() {
            let groups: [String?] = (0..<m.numberOfRanges).map { i in
                m.range(at: i).location == NSNotFound ? nil : out.substring(with: m.range(at: i))
            }
            if let new = make(HandsPattern.Match(range: m.range, groups: groups)) { out.replaceCharacters(in: m.range, with: new) }
        }
        return out as String
    }

    /// A clock time or a day: "at 7", "6:30am", "noon", "tomorrow", "tonight", "on Friday", "in 20 minutes".
    static func hasTime(_ text: String) -> Bool {
        [at, bare, named, tomorrow, tonight, weekday, inPhrase].contains { $0.matches(text) }
    }

    static func number(_ word: String) -> Double? {
        let w = word.lowercased()
        if !w.isEmpty, w.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(w) { return Double(n) }
        if let n = numberWords[w] { return n }
        let parts = w.replacingOccurrences(of: " ", with: "-").split(separator: "-").map(String.init)  // "twenty-five", "forty five"
        guard parts.count == 2, let tens = numberWords[parts[0]], [20, 30, 40, 50].contains(tens),
              let unit = numberWords[parts[1]], (1...9).contains(unit) else { return nil }
        return tens + unit
    }

    static func cut(_ text: String, _ range: NSRange) -> String {
        let ns = text as NSString
        return ns.substring(to: range.location) + " " + ns.substring(from: range.location + range.length)
    }

    /// reminders.py `_clock`: the next such wall time after now, today or tomorrow (or on the day asked for).
    static func clock(hour: Int, minute: Int, suffix: String, on clock: HandsClock, dayOffset: Int?, evening: Bool) -> Date? {
        let suffix = suffix.lowercased().replacingOccurrences(of: ".", with: "")
        guard minute <= 59, hour <= 23 else { return nil }
        let candidates: [Int]
        if suffix == "am" || suffix == "pm" {
            guard (1...12).contains(hour) else { return nil }
            candidates = [hour % 12 + (suffix == "pm" ? 12 : 0)]
        } else if hour > 12 || hour == 0 {
            candidates = [hour]
        } else if evening {
            candidates = [hour % 12 + 12]
        } else {
            candidates = [hour % 12, hour % 12 + 12]  // "at 4": the next 4 o'clock, morning or afternoon
        }
        var options: [Date] = []
        for days in dayOffset.map({ [$0] }) ?? [0, 1] {
            for h in candidates {
                if let moment = clock.wall(daysAhead: days, hour: h, minute: minute), moment > clock.now { options.append(moment) }
            }
        }
        return options.min()
    }

    /// reminders.py `_day_words`: the first weekday that names the day of the reminder (with on/this/next, or beside
    /// the time), as (its range, its prefix, its day); nil when none does.
    static func dayWords(_ text: String) -> (range: NSRange, prefix: String, day: String)? {
        guard let regex = weekday.regex else { return nil }
        let ns = text as NSString
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let prefix = m.range(at: 1).location == NSNotFound ? "" : ns.substring(with: m.range(at: 1))
            let end = m.range.location + m.range.length
            let after = timeAfter.regex?.firstMatch(in: text, options: [.anchored], range: NSRange(location: end, length: ns.length - end)) != nil
            let before = timeBefore.matches(ns.substring(to: m.range.location))
            if !prefix.isEmpty || after || before { return (m.range, prefix, ns.substring(with: m.range(at: 2))) }
        }
        return nil
    }

    /// reminders.py `_weekday`: days from today to the weekday ("next" on that very day: a week on).
    static func daysAhead(to day: String, prefix: String, clock: HandsClock) -> Int {
        let target = days.firstIndex(of: day.lowercased()) ?? 0
        let today = (clock.calendar.component(.weekday, from: clock.now) + 5) % 7  // Python: Monday is 0
        let ahead = ((target - today) % 7 + 7) % 7
        return ahead == 0 && prefix.lowercased() == "next" ? 7 : ahead
    }

    /// reminders.py `_day_hour` (round 39, reminders and ask-backs, not alarms): with a day said and a bare clock with
    /// no am/pm and no part of the day, 1-5 and 12 are pm (12 is noon), 8-11 am, 6-7 "?" (she asks); otherwise the
    /// suffix as said.
    static func dayHour(_ hour: Int, suffix: String, dayOffset: Int?, evening: Bool, said: String) -> String {
        if !suffix.isEmpty || dayOffset == nil || evening || partSaid.matches(said) { return suffix }
        if (6...7).contains(hour) { return "?" }
        if (1...5).contains(hour) || hour == 12 { return "pm" }
        if (8...11).contains(hour) { return "am" }
        return suffix
    }

    /// reminders.py `_when`: the time asked for and the text with the time words taken out. `dayRule`: round 39's
    /// reading of a bare clock with a day (`dayHour`); `unclearMoment` when she must ask.
    static func when(_ text: String, _ clock: HandsClock, dayRule: Bool = false) -> (Date?, String) {
        let said = text
        var text = text
        let day = tomorrow.matches(text) ? nil : dayWords(text)
        if let day { text = cut(text, day.range) }
        var dayOffset: Int? = tomorrow.matches(text) ? 1 : day.map { daysAhead(to: $0.day, prefix: $0.prefix, clock: clock) }
        let evening = tonight.matches(text)
        if dayOffset == nil && evening { dayOffset = 0 }
        let rest = tomorrow.sub(" ", tonight.sub(" ", text))
        if let found = inPhrase.search(rest) {
            guard let amount = found.group(1).flatMap(number), amount > 0 else { return (nil, rest) }
            let minutes = amount * ((found.group(2) ?? "").lowercased().hasPrefix("h") ? 60 : 1)
            return (clock.now.addingTimeInterval(minutes * 60), cut(rest, found.range))
        }
        if let found = named.search(rest) {
            let noon = (found.group(1) ?? "").lowercased() != "midnight"
            let moment = Self.clock(hour: 12, minute: 0, suffix: noon ? "pm" : "am", on: clock, dayOffset: dayOffset, evening: false)
            return (moment, cut(rest, found.range))
        }
        if let found = at.search(rest) ?? bare.search(rest) {
            var suffix = found.group(3) ?? ""
            if suffix.lowercased().contains("clock") { suffix = "" }
            guard let hour = found.group(1).flatMap({ Int($0) }) else { return (nil, rest) }
            if dayRule {
                suffix = dayHour(hour, suffix: suffix, dayOffset: dayOffset, evening: evening, said: said)
                if suffix == "?" { return (unclearMoment, cut(rest, found.range)) }
            }
            let minute = found.group(2).flatMap { Int($0) } ?? 0
            let moment = Self.clock(hour: hour, minute: minute, suffix: suffix, on: clock, dayOffset: dayOffset, evening: evening)
            return (moment, cut(rest, found.range))
        }
        return (nil, rest)
    }

    /// reminders.py `_when_slotted` (round 26): the time comes from the time slot only, before what they want to be
    /// reminded of or at its very end ("to call mom at 5"). A time word inside what ("about the noon meeting") stays in
    /// it and is never the time. Two times in the slot, or none there: no time (she asks).
    static func whenSlotted(_ text: String, _ clock: HandsClock, dayRule: Bool = false) -> (Date?, String) {
        let ns = text as NSString
        let from = intent.search(text).map { $0.range.location + $0.range.length } ?? 0
        guard let regex = joinWord.regex,
              let j = regex.firstMatch(in: text, range: NSRange(location: from, length: ns.length - from)) else { return when(text, clock, dayRule: dayRule) }
        let head = ns.substring(to: j.range.location)
        let joined = ns.substring(with: j.range)
        let what = " " + ns.substring(from: j.range.location + j.range.length)
        var tailText = ""
        var whatText = String(what.dropFirst())
        let w = what as NSString
        var range: NSRange? = tail.search(what)?.range
        // Not opening with a time word: drop its first word and try what is left of it.
        while let r = range, !tailOpens.matches(w.substring(with: r)) {
            let first = (w.substring(with: r) as NSString).range(of: #"^\s+\S+"#, options: .regularExpression)
            let start = r.location + (first.location == NSNotFound ? r.length : first.length)
            guard start < w.length, let regex = tail.regex,
                  let next = regex.firstMatch(in: what, range: NSRange(location: start, length: w.length - start)) else { range = nil; break }
            range = next.range
        }
        if let r = range {
            let found = w.substring(with: r)
            if hasTime(found) {
                tailText = found
                whatText = w.substring(to: r.location)
            }
        }
        let (moment, slotRest) = when(head + " " + tailText, clock, dayRule: dayRule)
        let rest = slotRest + " " + joined + whatText
        if moment != nil, [at, bare, named, inPhrase].contains(where: { $0.matches(slotRest) }) { return (nil, rest) }
        return (moment, rest)
    }

    /// reminders.py `_what`: what to be reminded of and the word that joins it ("to", or "about" for "about"/"of").
    static func what(_ rest: String) -> (joiner: String, what: String) {
        let words = polite.sub(" ", intent.sub(" ", rest))
        let match = joiner.search(words)
        let joinWord = (match?.group(1) ?? "").lowercased()
        let joiner = joinWord == "about" || joinWord == "of" ? "about" : "to"
        let raw = match.flatMap { $0.group(2) } ?? words
        let what = spaces.sub(" ", raw).trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?"))
        let cut = String(String.UnicodeScalarView(what.unicodeScalars.prefix(maxText)))
        return (joiner, cut.isEmpty ? defaultText : cut)
    }

    /// "4pm", "9:30am": the Bridge's and TimeText's words.
    static func spoken(hour: Int, minute: Int) -> String {
        let h = hour % 12 == 0 ? 12 : hour % 12
        let suffix = hour < 12 ? "am" : "pm"
        return minute == 0 ? "\(h)\(suffix)" : "\(h):\(String(format: "%02d", minute))\(suffix)"
    }

    /// Their words, turned to hers: "call my mom" -> "call your mom".
    static func you(_ what: String) -> String {
        let swaps = ["my": "your", "me": "you", "i": "you", "i'm": "you're", "myself": "yourself", "mine": "yours"]
        return what.split(separator: " ", omittingEmptySubsequences: false)
            .map { swaps[$0.lowercased()] ?? String($0) }.joined(separator: " ")
    }

    /// nil when the turn is not a reminder request. Otherwise her line, and the reminder when the time could be read
    /// and is within the next 48 hours. `id` names the notification (a new UUID per request).
    public static func answer(_ text: String, clock: HandsClock, id: String = UUID().uuidString) -> HandsReminderAnswer? {
        guard asks(text) else { return nil }
        let text = ownClause(SpokenForms.canon(text))  // "remnd me tmrw…" reads as "remind me tomorrow…", as the Bridge's answer
        let (moment, rest) = whenSlotted(clockWords(text), clock, dayRule: true)
        if moment == unclearMoment { return HandsReminderAnswer(text: morningOrEvening) }
        guard let moment, moment > clock.now, moment.timeIntervalSince(clock.now) <= maxAhead else {
            return HandsReminderAnswer(text: cannotSet)
        }
        let (joiner, what) = what(rest)
        let reminder = TalkReminder(id: id, at: clock.format(moment, "HH:mm"), day: clock.format(moment, "yyyy-MM-dd"),
                                    fireAt: clock.format(moment, "yyyy-MM-dd'T'HH:mm:ssxxxxx"), text: what)
        let (h, m) = clock.hourMinute(moment)
        var when = "at \(spoken(hour: h, minute: m))"
        let cal = clock.calendar
        switch cal.dateComponents([.day], from: cal.startOfDay(for: clock.now), to: cal.startOfDay(for: moment)).day ?? 0 {
        case 1: when = "tomorrow \(when)"
        case 2...: when = "on \(clock.format(moment, "EEEE")) \(when)"
        default: break
        }
        let line = what == defaultText ? "Okay. I'll remind you \(when)." : "Okay. I'll remind you \(when) \(joiner) \(you(what))."
        return HandsReminderAnswer(text: line, reminder: reminder)
    }

    /// Real tasks round 3: "add milk to the list and remind me at five to pick up the kids": the order is read from its
    /// own clause when what comes before it holds no time and no other reminder (bridge/reminders.py own_clause), or when
    /// its own clause carries its own time after an alarm or timer: "set an alarm for 6:10am and remind me at 9 tomorrow".
    static let orderAfterJoin = HandsPattern(
        #"(?:\s*,)?\s+(?:and then|and also|and|then|also|plus)\s+(?=(?:(?:please|can you|could you|would you|will you|just)\s+)*remind me\b)"#)
    static let remindWord = HandsPattern(#"\bremind"#)
    static let clockOrder = HandsPattern(#"\b(?:alarms?|timers?|wake me)\b"#)

    /// Review-48: "remind me at 5 to call mom and set an alarm at 6am": an alarm or timer order after the reminder is
    /// its own order, so the reminder is read from the clause before it (bridge/reminders.py _CLOCK_AFTER_JOIN).
    static let clockAfterJoin = HandsPattern(
        #"(?:\s*,)?\s+(?:and then|and also|and|then|also|plus)\s+(?=(?:(?:please|can you|could you|would you|will you|just)\s+)*(?:(?:set|start|make)\s+(?:an?\s+|my\s+|the\s+|another\s+)?(?:[\w:]+[\s-]+){0,2}?(?:alarms?|timers?)|wake me)\b)"#)

    static func ownClause(_ said: String) -> String {
        var text = SpokenForms.oneSpace(said)
        if let after = clockAfterJoin.search(text) {
            let head = (text as NSString).substring(to: after.range.location)
            if remindWord.matches(head), hasTime(clockWords(head)) { text = head }
        }
        guard let m = orderAfterJoin.search(text) else { return text }
        let ns = text as NSString
        let head = ns.substring(to: m.range.location)
        let tail = ns.substring(from: m.range.location + m.range.length)
        guard !remindWord.matches(head), !hasTime(clockWords(head)) || (clockOrder.matches(head) && hasTime(clockWords(tail))) else { return text }
        return tail
    }

    /// What they asked to be reminded of, whatever the time words say (also on the "I can't set that one" path).
    public static func askedFor(_ text: String) -> String {
        what(whenSlotted(text, HandsClock(now: Date(), timeZone: TimeZone(secondsFromGMT: 0) ?? .current)).1).what
    }
}

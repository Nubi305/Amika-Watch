import Foundation

// ask-right step 4: two ways a time is said that the rules read wrong (a wrong ring is worse than a miss).
// - A clock said as two numbers with am or pm, "9 30 am": the rules took the hour and left "30 am" in the title.
// - A day name cut short, "fri": the rules dropped it and rang tomorrow.
// Both are read here, before the rules, and only where they are a time: never inside a message or a list item.

enum HandsSaidTimes {
    static let spokenClock = HandsPattern(#"\b(\d{1,2})\s([0-5]\d)\s?(am|pm|a\.m\.|p\.m\.)(?![\w.])"#)
    /// "9 30 am" is "9:30am". The same time, in the form the rules read.
    static func plain(_ text: String) -> String {
        guard let m = spokenClock.search(text), let h = m.group(1).flatMap(Int.init), h >= 1, h <= 12 else { return text }
        guard let regex = spokenClock.regex else { return text }
        return regex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length), withTemplate: "$1:$2$3")
    }

    static let short = "(mon|tues?|weds?|thurs?|fri|sat|sun)"
    static let clockish = #"\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.)?"#
    static let part = "(?:morning|afternoon|evening|night)"
    /// A short day beside a clock time or a part of the day, or after "on / this / for" at the turn's end.
    static let beside = HandsPattern(#"\b"# + short + #"\b(?=,?\s+(?:at\s+)?(?:"# + clockish + #"\b|"# + part + #"\b))"#)
    static let after = HandsPattern(#"(?<=\d|am|pm|m\.)(,?\s+(?:on\s+|this\s+)?)"# + short + #"\b(?!\s*[a-z])"#)
    static let atEnd = HandsPattern(#"(\b(?:on|this|for)\s+)"# + short + #"(?=\W*$)"#)
    static var allPatternsCompile: Bool { [spokenClock, beside, after, atEnd, named, twoDaysOn].allSatisfy { $0.regex != nil } }
    static let full = ["mon": "monday", "tue": "tuesday", "wed": "wednesday", "thu": "thursday", "fri": "friday", "sat": "saturday", "sun": "sunday"]

    static func swap(_ p: HandsPattern, group: Int, in text: String) -> String {
        guard let regex = p.regex else { return text }
        var out = text
        let ns = text as NSString
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).reversed() {
            let r = m.range(at: group)
            guard r.location != NSNotFound, let day = full[String(ns.substring(with: r).lowercased().prefix(3))] else { continue }
            out = (out as NSString).replacingCharacters(in: r, with: day)
        }
        return out
    }

    /// The short day names that are part of a time, in full. Only for a turn the rules read as an alarm, a reminder,
    /// a calendar read or add, or the weather: a message's words and a list's items are never touched. In a
    /// reminder or an add (which carry free words) only at the turn's end, where the when is.
    static func days(_ text: String, intent: HandsIntent) -> String {
        switch intent {
        case .alarm, .cancelAlarm, .calendar, .weather:
            return swap(atEnd, group: 2, in: swap(after, group: 2, in: swap(beside, group: 1, in: text)))
        case .reminder, .calendarAdd:
            // Their words are kept as said: the day is spelled out only where the rules then read it as the day.
            // Where the full name would land in the reminder's thing or the event's title ("call sun at 5pm"), the
            // turn is left as they said it.
            let tail = HandsPattern(#"\b"# + short + #"\b(?=,?\s+(?:at\s+)?"# + clockish + #"\W*$)"#)
            let swapped = swap(atEnd, group: 2, in: swap(tail, group: 1, in: text))
            guard swapped != text else { return text }
            let kept = intent == .reminder ? HandsReminder.askedFor(swapped) : (HandsCalendarAdd.parts(swapped).map { title(of: $0.rest) } ?? swapped)
            let before = text.lowercased()
            return full.values.contains { kept.lowercased().contains($0) && !before.contains($0) } ? text : swapped
        default:
            return text
        }
    }

    /// Step 5: words that are the order itself or its when, never a thing to be reminded of. "set a reminder for
    /// tomorrow at 9am" leaves "for", "i want a reminder at 6 this evening" leaves "i": the reminder has no words yet.
    static let orderOnly: Set<String> = ["i", "i'd", "we", "want", "need", "would", "like", "can", "could", "will", "you", "please", "just", "set",
        "put", "make", "create", "add", "get", "have", "give", "me", "a", "an", "another", "new", "quick", "one", "reminder", "remind", "in", "for", "up",
        "the", "this", "afternoon", "evening", "morning", "tonight", "today", "later", "night", "at", "on", "by"]
    /// What a reminder order is for, or the default when the leftover words are only the order's own and no
    /// "to / about / that" joins them to the order.
    static func thing(of order: String) -> String {
        // read as HandsReminder.answer reads it (the spoken clock first), whatever the day
        let clock = HandsClock(now: Date(timeIntervalSince1970: 0), timeZone: TimeZone(secondsFromGMT: 0) ?? .current)
        let rest = HandsReminder.whenSlotted(HandsReminder.clockWords(HandsReminder.ownClause(SpokenForms.canon(order))), clock, dayRule: true).1
        let what = HandsReminder.what(rest).what
        guard what != HandsReminder.defaultText else { return what }
        let words = what.lowercased().split(whereSeparator: { !($0.isLetter || $0 == "'") }).map(String.init)
        guard !words.isEmpty, words.allSatisfy(orderOnly.contains) else { return what }
        let low = SpokenForms.oneSpace(order).lowercased()
        for join in ["to", "about", "that", "of"] where low.contains(" \(join) \(what.lowercased())") { return what }
        return HandsReminder.defaultText
    }

    /// An add order's rest with its when cut off the end: what stays is the title's words.
    static func title(of rest: String) -> String {
        HandsPattern(#"(?:\s+(?:on|this|for|at))?\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|today|tomorrow|tonight)(?:\s+(?:at\s+)?"# + clockish + #")?\W*$"#).sub("", rest)
    }

    // MARK: the day they named is the day she rings

    static let named = HandsPattern(#"\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tues?|weds?|thurs?|fri|sat|sun)\b"#)
    static let asName = HandsPattern(#"\b(?:named|called|labell?ed|label|titled)\s+\w+"#)
    static let twoDaysOn = HandsPattern(#"\bday\s+after\s+tomorrow\b"#)
    public static let whichDay = "I couldn't tell which day you meant, so I set nothing. Say the day and the time, like Friday at 6am."

    /// The weekdays their words name (1 Sunday … 7 Saturday), outside `skip` (a reminder's own words).
    static func weekdays(in text: String, skip: String = "") -> Set<Int> {
        var s = text.lowercased()
        if !skip.isEmpty { s = s.replacingOccurrences(of: skip.lowercased(), with: " ") }
        // A weekday that is the alarm's name ("alarm at 9pm named friday") is no day (HandsRound24Tests).
        s = asName.sub(" ", s)
        guard let regex = named.regex else { return [] }
        let ns = s as NSString
        let order = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
        return Set(regex.matches(in: s, range: NSRange(location: 0, length: ns.length)).compactMap {
            order.firstIndex(of: String(ns.substring(with: $0.range).prefix(3))).map { $0 + 1 }
        })
    }

    /// A booking's reply, checked against the day they said: one weekday named and another booked, or a day the
    /// rules cannot keep ("the day after tomorrow") booked as some other, is not booked: she asks which day.
    static func checked(_ reply: HandsReply, said: String, clock: HandsClock) -> HandsReply {
        guard case .book(let b)? = reply.actions.first, reply.actions.count == 1, b.kind != .timer else { return reply }
        let skip = b.kind == .reminder && b.text != HandsReminder.defaultText ? b.text : ""
        var words = said.lowercased()
        if !skip.isEmpty { words = words.replacingOccurrences(of: skip.lowercased(), with: " ") }
        if twoDaysOn.matches(words) {
            let cal = clock.calendar
            let days = cal.dateComponents([.day], from: cal.startOfDay(for: clock.now), to: cal.startOfDay(for: Date(timeIntervalSince1970: b.fireAt))).day ?? 0
            if days != 2 { return HandsReply(text: whichDay) }
        }
        let want = weekdays(in: said, skip: skip)
        guard want.count == 1, let day = want.first else { return reply }
        func weekday(_ r: HandsReply) -> Int? {
            guard case .book(let n)? = r.actions.first else { return nil }
            return clock.calendar.component(.weekday, from: Date(timeIntervalSince1970: n.fireAt))
        }
        if weekday(reply) == day { return reply }
        // The rules lost the day ("an alarm monday morning at 6", "alarm for friday, 6am"): read again from its parts,
        // the clock they said (am or pm said, or the morning or the evening) and the day; else she asks.
        // Only when they said one number: with two ("alarm friday for the 2 of us at 6") which is the hour is a guess.
        if b.kind == .alarm, HandsReminder.findAll(HandsPattern(#"\d+"#), words.replacingOccurrences(of: ":", with: "")).count == 1, let m = HandsPattern(#"\b(\d{1,2}(?::\d{2})?)\s*(am|pm|a\.m\.|p\.m\.)?(?![\w:])"#).search(words), let time = m.group(1) {
            let half = m.group(2).map { $0.hasPrefix("p") ? "pm" : "am" }
                ?? (words.contains("morning") ? "am" : words.contains("evening") || words.contains("afternoon") || words.contains("night") ? "pm" : nil)
            let names = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
            if let half {
                let again = HandsTimer.alarm("set an alarm for \(time)\(half) on \(names[day - 1])", clock: clock, id: b.id)
                if weekday(again) == day { return again }
            }
        }
        return HandsReply(text: whichDay)
    }
}

// ask-right step 5 (the lead, 2026-12-23 18:00): an hour said bare ("at 6": no am or pm, no "morning", "tonight" or
// the like) whose nearest reading falls in the night (midnight to before 7) is not booked silently for a reminder:
// she asks which half of the day, and their next turn ("evening", "6pm", "in the morning") books it. An alarm for
// such an hour is the morning: booked, and its line says the time with am, as before. A calendar add always asks
// before it adds, with the time said.
extension HandsSaidTimes {
    /// Any word that says which half of the day they mean.
    static let halfSaid = HandsPattern(#"\b(?:am|pm|a\.m\.?|p\.m\.?|morning|afternoon|evening|tonight|night|noon|midday|midnight|lunch|lunchtime|dinner|dinnertime|breakfast|bedtime|sunrise|sunset|dawn|dusk)\b|\d\s*(?:am|pm)\b"#)
    /// "at 6", "for 6:30", "by 7": a clock with no half. Never a length ("for 6 minutes") or a count ("for 6 people").
    static let bareAt = HandsPattern(#"\b(at|for|by|around)\s+(\d{1,2})(?::(\d{2}))?(?![\d:])(?!\s*(?:am|pm|a\.m|p\.m|o'?clock\s+(?:in|at)|minutes?|mins?|hours?|hrs?|seconds?|secs?|days?|weeks?|months?|years?|people|of\b|percent|%|[a-z]*\s+(?:minutes?|hours?)))"#)
    static let halfAnswer = HandsPattern(#"^\W*(?:(?:oh|um|uh|sorry|i\s+meant?|i\s+mean|make\s+it|the|at)\s+)*(?:(\d{1,2})(?::\d{2})?\s*)?(?:(?:in|at)\s+(?:the\s+)?)?(morning|am|a\.m\.?|evening|afternoon|pm|p\.m\.?|tonight|night|noon|midday|midnight)(?:\s+please)?(?:,\s*[a-z' ]{1,24})?\W*$"#)
    static var halfPatternsCompile: Bool { [halfSaid, bareAt, halfAnswer].allSatisfy { $0.regex != nil } }
    /// Her line for a reminder, with the thing joined as they joined it: "to call your mom" when they said "to",
    /// "about the rent" as the rules have it, and after a colon for "that <clause>" or a bare noun.
    static func saidBack(_ line: String, thing: String, said: String) -> String {
        let tail = " to \(HandsReminder.you(thing))."
        guard thing != HandsReminder.defaultText, line.hasSuffix(tail) else { return line }
        let low = SpokenForms.oneSpace(SpokenForms.canon(said)).lowercased()
        if low.contains(" to \(thing.lowercased())") || low.hasPrefix("to \(thing.lowercased())") { return line }
        return String(line.dropLast(tail.count)) + ": \(HandsReminder.you(thing))."
    }
    /// The night's hours: a reminder is not set in them on a guess.
    static let nightEnds = 7

    /// The hour they said bare, as said ("6", "6:30"), or nil when a half of the day is said anywhere in the turn.
    static func bareHour(_ said: String) -> (hour: Int, shown: String)? {
        let low = HandsReminder.clockWords(SpokenForms.canon(said)).lowercased()
        guard !halfSaid.matches(low), let m = bareAt.search(low), let h = m.group(2).flatMap({ Int($0) }), (1...12).contains(h) else { return nil }
        return (h, m.group(3).map { "\(h):\($0)" } ?? "\(h)")
    }
    public static func halfQuestion(_ shown: String) -> String {
        shown == "12" ? "12 noon or 12 midnight?" : "\(shown) in the morning or \(shown) in the evening?"
    }
    /// A reminder booked in the night from a bare hour is not booked: she asks which half they mean.
    static func whichHalf(_ reply: HandsReply, said: String, clock: HandsClock) -> HandsReply {
        guard case .book(let b)? = reply.actions.first, b.kind == .reminder, let bare = bareHour(said) else { return reply }
        let hour = clock.calendar.component(.hour, from: Date(timeIntervalSince1970: b.fireAt))
        guard hour < nightEnds, hour % 12 == bare.hour % 12 else { return reply }
        return HandsReply(text: halfQuestion(bare.shown))
    }
    /// Their answer to the question, put into the order: "remind me to call mom at 6" and "evening" is "… at 6pm".
    static func withHalf(_ order: String, answer: String) -> String? {
        let low = HandsReminder.clockWords(SpokenForms.canon(order))
        guard let bare = bareHour(order), let m = halfAnswer.search(HandsReminder.clockWords(SpokenForms.canon(answer)).lowercased()), let word = m.group(2),
              let regex = bareAt.regex, let at = regex.firstMatch(in: low.lowercased(), range: NSRange(location: 0, length: (low as NSString).length)) else { return nil }
        if let n = m.group(1).flatMap({ Int($0) }), n != bare.hour { return nil }
        let pm = ["evening", "afternoon", "pm", "p.m", "p.m.", "tonight", "night", "noon", "midday"].contains(word)
        if bare.hour == 12, !["noon", "midday", "midnight", "am", "pm"].contains(word) { return nil }
        if bare.hour != 12, ["noon", "midday", "midnight"].contains(word) { return nil }
        let ns = low as NSString
        return ns.replacingCharacters(in: at.range, with: ns.substring(with: at.range) + (pm ? "pm" : "am"))
    }
}

// ask-right step 4: a timer's name the rules dropped, and a correction booked as a second one.
enum HandsSaidFix {
    /// Words that are the order itself, never a timer's name.
    static let orderWords: Set<String> = ["set", "start", "put", "give", "me", "run", "make", "begin", "do", "create", "get", "have", "need", "want",
        "i", "a", "an", "the", "my", "another", "new", "timer", "countdown", "clock", "for", "of", "on", "to", "at", "please", "can", "you", "could",
        "would", "will", "hey", "ok", "okay", "amika", "thanks", "thank", "lasting", "that's", "thats", "is", "with", "going", "one", "it", "now",
        "up", "and", "quickly", "quick", "again", "too", "also", "more", "just", "here", "starting", "from", "right", "there", "so", "actually",
        "oh", "um", "uh", "alright", "id", "i'd", "like", "lemme", "let", "gimme", "we", "pls", "plz", "instead", "long", "minute", "minutes", "in"]
    static let lengthSaid = HandsPattern(HandsSaidOrders.length)
    static let word = HandsPattern(#"[a-z][a-z']*"#)
    static let corrects = HandsPattern(#"\binstead\W*$"#)
    static var allPatternsCompile: Bool { [lengthSaid, word, corrects, aLength, afterLength, joinTail].allSatisfy { $0.regex != nil } && HandsSaidTimes.halfPatternsCompile }

    // Step 5 (the outside judge): "start a 3 minute timer for the tea and a 25 minute one for the oven" set one timer
    // of 28 minutes. Two lengths that are no parts of one length are two timers: both are set, or she asks.
    static let aLength = HandsPattern(#"(\d+(?:\.\d+)?)\s*-?\s*(hours?|hrs?|minutes?|mins?|seconds?|secs?)\b(?:\s+and\s+a\s+half)?"#)
    static let afterLength = HandsPattern(#"^\s*(?:(?:timers?|one|countdown)\b\s*)?(?:(?:for|on)\s+(?:the\s+|my\s+)?([a-z]+)\s*)?$"#)
    static let joinTail = HandsPattern(#"(?:[,;]|\s+and|\s+then|\s+plus)?(?:\s+also)?(?:\s+(?:set|start))?(?:\s+(?:an?|another|one))*\W*$"#)
    public static let oneAtATime = "That sounded like two timers. Say them one at a time, like a 3 minute tea timer."
    static func rank(_ unit: String) -> Int { unit.hasPrefix("h") ? 3 : unit.hasPrefix("m") ? 2 : 1 }

    /// The lengths said, when they are more than the parts of one ("1 hour and 30 minutes" is one length: each unit
    /// smaller than the one before).
    static func lengths(_ said: String) -> [(range: NSRange, text: String)]? {
        let low = SpokenForms.canon(said).lowercased()
        guard let regex = aLength.regex else { return nil }
        let ns = low as NSString
        let all = regex.matches(in: low, range: NSRange(location: 0, length: ns.length))
        guard all.count >= 2 else { return nil }
        let ranks = all.map { rank(ns.substring(with: $0.range(at: 2))) }
        // parts of one length stand together ("1 hour and 30 minutes"), each unit smaller than the one before
        let apart = zip(all, all.dropFirst()).map { a, b -> Bool in
            let from = a.range.location + a.range.length
            let gap = ns.substring(with: NSRange(location: from, length: b.range.location - from)).trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
            return !(gap.isEmpty || gap == "and")
        }
        guard zip(ranks, ranks.dropFirst()).contains(where: { $1 >= $0 }) || apart.contains(true) else { return nil }
        return all.map { ($0.range, ns.substring(with: $0.range)) }
    }
    /// Two timers said in one turn, as two orders the rules read, or nil when the turn is not plainly two.
    static func twoTimers(_ said: String) -> (first: String, second: String)? {
        let low = SpokenForms.canon(said).lowercased()
        guard let ls = lengths(said), ls.count == 2 else { return nil }
        let ns = low as NSString
        let head = ns.substring(to: ls[0].range.location)
        let endA = ls[0].range.location + ls[0].range.length
        var between = ns.substring(with: NSRange(location: endA, length: ls[1].range.location - endA))
        // a name said before its length ("pasta timer 9 minutes, sauce timer 20 minutes"): the one word that is not
        // the order's own, with "timer" after it. Any other word there and the turn is not plainly two timers.
        func nameBefore(_ words: String) -> (name: String?, ok: Bool) {
            let left = HandsReminder.findAll(word, words).filter { !orderWords.contains($0) && !["two", "timers", "both", "couple", "then", "plus", "also", "other"].contains($0) }
            if left.isEmpty { return (nil, true) }
            guard left.count == 1, words.range(of: "\\b\(left[0])\\s+(?:timer|countdown)\\b", options: .regularExpression) != nil else { return (nil, false) }
            return (left[0], true)
        }
        let first = nameBefore(head)
        guard first.ok else { return nil }
        var second: String?
        if let r = between.range(of: #"(?:,|\band\b|\bthen\b|\bplus\b)[^,]*$"#, options: .regularExpression) {
            let lead = nameBefore(String(between[r]))
            if lead.ok, let name = lead.name {
                second = name
                between = String(between[..<r.lowerBound])
            }
        }
        // the second is its own timer only when they say so: "two timers", "another", "one", "timer", or its name
        let marked = second != nil || [head, between, ns.substring(from: ls[1].range.location + ls[1].range.length)].contains {
            $0.range(of: #"\b(?:two|both|couple|timers|another|one|timer|countdown)\b"#, options: .regularExpression) != nil && $0 != head
                || $0 == head && $0.range(of: #"\b(?:two|both|couple|timers)\b"#, options: .regularExpression) != nil
        }
        guard marked else { return nil }
        between = " " + between.trimmingCharacters(in: .whitespaces)
        if between.hasSuffix(" for") { between = String(between.dropLast(4)) }
        between = joinTail.sub("", between)
        let tail = ns.substring(from: ls[1].range.location + ls[1].range.length).trimmingCharacters(in: CharacterSet(charactersIn: " .!,"))
        func order(_ length: String, _ after: String, _ before: String?) -> String? {
            guard let m = afterLength.search(after) else { return nil }
            let said = m.group(1).flatMap { $0.isEmpty ? nil : $0 }
            if said != nil, before != nil { return nil }
            guard let name = said ?? before else { return "set a timer for \(length)" }
            return orderWords.contains(name) ? nil : "set a \(name) timer for \(length)"
        }
        guard let a = order(ls[0].text, between, first.name), let b = order(ls[1].text, tail, second) else { return nil }
        return (a, b)
    }

    /// A timer booked with no name when exactly one word of theirs is neither the order nor the length
    /// ("start a timer 40 minutes laundry"): that word is its name. More than one such word: left as booked.
    static func named(_ reply: HandsReply, said: String, clock: HandsClock, id: String) -> HandsReply {
        guard case .book(let b)? = reply.actions.first, reply.actions.count == 1, b.kind == .timer, b.name == nil else { return reply }
        let low = said.lowercased()
        guard let length = lengthSaid.search(low)?.group(1) else { return reply }
        let rest = low.replacingOccurrences(of: length, with: " ")
        let left = HandsReminder.findAll(word, rest).filter { !orderWords.contains($0) }
        guard left.count == 1, let name = left.first, name.count >= 3 else { return reply }
        let again = HandsTimer.timer("set a \(name) timer for \(length)", clock: clock, id: id)
        if case .book(let n)? = again.actions.first, n.name == name, n.lasts == b.lasts { return again }
        return reply
    }
}

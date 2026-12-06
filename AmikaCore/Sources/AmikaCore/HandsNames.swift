import Foundation

// D-422 round 6: what he calls a timer or an alarm ("the pasta timer", "an alarm for the gym", "an alarm called school
// run"), kept with it, shown in her line and her list, and used to cancel it; a clock time in words before the noun
// ("my seven a.m. alarm", "the six thirty alarm"); and his answer to "Which one should I cancel?".
enum HandsNames {
    static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    /// Words that describe a timer or an alarm, or say when, rather than name it.
    static let notNames: Set<String> = Set([
        "a", "an", "the", "my", "our", "your", "his", "her", "this", "that", "these", "those", "new", "another", "other",
        "quick", "first", "second", "third", "last", "next", "old", "same", "usual", "normal", "regular", "one", "ones",
        "wake-up", "wakeup", "wake", "morning", "afternoon", "evening", "night", "nightly", "early", "earlier", "late",
        "later", "daily", "every", "each", "repeating", "recurring", "am", "pm", "a.m.", "p.m.", "a.m", "p.m", "o'clock",
        "half", "quarter", "past", "to", "noon", "midnight", "midday", "tomorrow", "tonight", "today", "minute",
        "minutes", "hour", "hours", "seconds", "min", "mins", "sec", "secs", "hr", "hrs", "it", "me", "now", "please",
        "up", "off", "on", "and", "all", "both", "any", "some", "short", "long", "little", "big", "few",
        "set", "running", "current", "ringing", "alarm", "alarms", "timer", "timers", "reminder", "reminders",
    ] + weekdays + weekdays.map { $0 + "'s" } + ["tomorrow's", "today's", "tonight's"])

    static func isName(_ phrase: String) -> String? {
        let words = phrase.lowercased().split(separator: " ").map(String.init)
        guard !words.isEmpty, words.count <= 3 else { return nil }
        for w in words {
            if notNames.contains(w) || w.first?.isNumber == true || HandsReminder.number(w) != nil
                || HandsReminder.hourWords.contains(w) { return nil }
        }
        return words.joined(separator: " ")
    }

    static let patterns: [String] = [
        // 0: "an alarm called school run", "a timer named pasta"
        #"\b(?:called|named|labell?ed)\s+["'“]?([a-z][\w'-]*(?:\s+[a-z][\w'-]*){0,2}?)["'”]?(?=\s+(?:for|at|in|on|to|tomorrow|tonight|please|and)\b|\s*[.,;!?]|\s*$)"#,
        // 1: "the pasta timer", "my gym alarm", "the school run alarm"
        #"\b(?:a|an|the|my|our|your|that|this)\s+([a-z][\w'-]*(?:\s+[a-z][\w'-]*)?)\s+(?:timer|alarm)s?\b"#,
        // 2: "a timer for the eggs", "an alarm for school at 7", "the alarm for my run"
        #"\b(?:timer|alarm)s?\s+for\s+(?:the\s+|my\s+)?([a-z][\w'-]*(?:\s+[a-z][\w'-]*)?)(?=\s*(?:$|[,.;!?]|\b(?:at|in|on|tomorrow|tonight|for|please|by|off|and)\b))"#,
        // 3: a clock time in words right before the noun: "my seven a.m. alarm", "the six thirty alarm", "the quarter
        // past six alarm", "the 7 am one". Group 1 the word before, 2 the time, 3 am / pm / o'clock.
        #"\b(the|my|your|that|this|our)\s+((?:a\s+)?(?:quarter|half)\s+(?:past|after|to)\s+(?:"# + hours + #"|\d{1,2})|(?:"#
            + hours + #"|\d{1,2})(?:\s+(?:oh\s+(?:"# + HandsReminder.units + ")|" + HandsReminder.numberWord + #"))?)(\s*(?:a\.?\s?m\b\.?|p\.?\s?m\b\.?|o'?clock\b))?(?=\s+(?:alarms?|reminders?|one)\b)"#,
        // 4: "morning" / "evening" / "night" before the noun: which half of the day
        #"\b(morning|wake-?up|early|afternoon|evening|night|nightly|bedtime)\s+(?:alarm|reminder)s?\b"#,
        // 5: a day named: "the Tuesday one", "tomorrow's alarm", "the alarm on Friday"
        #"\b(sunday|monday|tuesday|wednesday|thursday|friday|saturday|tomorrow|today|tonight)(?:'s)?\b"#,
    ]
    static let hours = "one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve"
    static let called = HandsPattern(patterns[0])
    static let before = HandsPattern(patterns[1])
    static let forWhat = HandsPattern(patterns[2])
    static let timeBeforeNoun = HandsPattern(patterns[3])
    static let partOfDay = HandsPattern(patterns[4])
    static let dayNamed = HandsPattern(patterns[5])

    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    /// The name he gave a timer or an alarm, or nil.
    static func name(in text: String) -> String? {
        let flat = spelledBeforeNoun(text.replacingOccurrences(of: "\u{2019}", with: "'"))
        for pattern in [called, before, forWhat] {
            if let m = pattern.search(flat), let phrase = m.group(1), let name = isName(phrase) { return name }
        }
        return nil
    }

    /// A clock time in words before the noun, as digits: "my seven a.m. alarm" -> "my 7am alarm", "the six thirty
    /// alarm" -> "the 6:30 alarm", "the quarter past six one" -> "the 6:15 one".
    static func spelledBeforeNoun(_ text: String) -> String {
        HandsReminder.rewrite(text, timeBeforeNoun) { m in
            guard let word = m.group(1), let time = m.group(2) else { return nil }
            let read = HandsReminder.clockWords("at " + time)
            guard read.hasPrefix("at ") else { return nil }
            var digits = String(read.dropFirst(3))
            guard digits.first?.isNumber == true, digits.allSatisfy({ $0.isNumber || $0 == ":" }) else { return nil }
            let suffix = (m.group(3) ?? "").lowercased().filter { $0.isLetter }
            if suffix.hasPrefix("a") { digits += "am" } else if suffix.hasPrefix("p") { digits += "pm" } else if !digits.contains(":") { digits += ":00" }
            return "\(word) \(digits)"
        }
    }

    /// "morning alarm": the hours of the day it means (wake-up and early: the morning).
    static func hours(ofPartIn text: String) -> ClosedRange<Int>? {
        switch partOfDay.search(text)?.group(1)?.lowercased() {
        case "morning", "wake-up", "wakeup", "early": return 0...11
        case "afternoon": return 12...17
        case "evening", "night", "nightly", "bedtime": return 17...23
        default: return nil
        }
    }

    /// The day he named, as days from today, or nil.
    static func daysAhead(in text: String, clock: HandsClock) -> Int? {
        guard let word = dayNamed.search(text)?.group(1)?.lowercased() else { return nil }
        switch word {
        case "today", "tonight": return 0
        case "tomorrow": return 1
        default:
            guard let target = weekdays.firstIndex(of: word) else { return nil }
            let today = clock.calendar.component(.weekday, from: clock.now) - 1
            return (target - today + 7) % 7
        }
    }

    /// His answer to "Which one should I cancel?": the cancel it asks for, or nil (never mind, or anything else).
    static func which(_ said: String, kind: HandsBooking.Kind) -> String? {
        var flat = said.replacingOccurrences(of: "\u{2019}", with: "'").lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        flat = flat.replacingOccurrences(of: #"^(?:(?:um|uh|ok|okay|so|oh|hmm|well|er|just)\W+)+"#, with: "", options: .regularExpression)
        flat = flat.replacingOccurrences(of: #"\W+(?:please|thanks|thank you)$"#, with: "", options: .regularExpression)
        let noun = kind.rawValue
        // "both" stays "both": two of what she listed, or she asks again (HandsTimer.cancel, round 18-a).
        if flat.range(of: #"^(?:cancel )?(?:both|both of them|both (?:the |my )?\w+s)$"#, options: .regularExpression) != nil {
            return "cancel both my \(noun)s"
        }
        if flat.range(of: #"^(?:all|everything|the lot|all of them|all (?:the |my )?\w+s|cancel (?:them all|all of them))$"#,
                      options: .regularExpression) != nil {
            return "cancel all my \(noun)s"
        }
        if let r = flat.range(of: #"^(?:the )?(?:first|second|third|fourth|fifth|last)(?: one)?$"#, options: .regularExpression) {
            let word = String(flat[r]).replacingOccurrences(of: #"^(?:the )|(?: one)$"#, with: "", options: .regularExpression)
            return "cancel the \(word) \(noun)"
        }
        if let r = flat.range(of: #"^(?:the |that |my )?one (?:at|for|on|from|about|to|called) (.{1,30})$"#, options: .regularExpression) {
            let rest = String(flat[r]).replacingOccurrences(of: #"^(?:the |that |my )?one "#, with: "", options: .regularExpression)
            return "cancel the \(noun) \(rest)"
        }
        if let r = flat.range(of: #"^(?:the |that |my )?(.{1,30}?) one$"#, options: .regularExpression) {
            let what = String(flat[r]).replacingOccurrences(of: #"^(?:the |that |my )?"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #" one$"#, with: "", options: .regularExpression)
            guard !["which", "this", "that", "neither", "either", "no", "any"].contains(what) else { return nil }
            return "cancel the \(what) \(noun)"
        }
        if flat.range(of: #"^(?:the |my )?(?:\d{1,2}(?::\d{2})?\s*(?:[ap]\.?m\.?)?|(?:sunday|monday|tuesday|wednesday|thursday|friday|saturday|tomorrow|today|tonight)(?:'s)?)$"#,
                      options: .regularExpression) != nil {
            let what = flat.replacingOccurrences(of: #"^(?:the |my )"#, with: "", options: .regularExpression)
            return "cancel the \(what) \(noun)"
        }
        return nil
    }
}

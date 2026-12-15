import Foundation

// D-422 round 6: what they call a timer or an alarm ("the pasta timer", "an alarm for the gym", "an alarm called school
// run"), kept with it, shown in her line and her list, and used to cancel it; a clock time in words before the noun
// ("my seven a.m. alarm", "the six thirty alarm"); and their answer to "Which one should I cancel?".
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

    /// Words that describe the booking, not name it, when they open the words before the noun: "a new pasta timer" is
    /// named pasta (round 26).
    static let describing: Set<String> = ["new", "another", "quick", "short", "little", "big", "other", "extra"]

    static func isName(_ phrase: String) -> String? {
        var words = phrase.lowercased().split(separator: " ").map(String.init)
        while words.count > 1, let f = words.first, describing.contains(f) { words.removeFirst() }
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
        #"\b(?:a|an|the|my|our|your|that|this)\s+([a-z][\w'-]*(?:\s+[a-z][\w'-]*){0,2})\s+(?:timer|alarm)s?\b"#,
        // 2: "a timer for the eggs", "an alarm for school at 7", "the alarm for my run"
        #"\b(?:timer|alarm)s?\s+for\s+(?:the\s+|my\s+)?([a-z][\w'-]*(?:\s+[a-z][\w'-]*)?)(?=\s*(?:$|[,.;!?]|\b(?:at|in|on|tomorrow|tonight|for|please|by|off|and)\b))"#,
        // 3: a clock time in words right before the noun: "my seven a.m. alarm", "the six thirty alarm", "the quarter
        // past six alarm", "the 7 am one". Group 1 the word before, 2 the time, 3 am / pm / o'clock.
        #"\b(the|my|your|that|this|our)\s+((?:a\s+)?(?:quarter|half)\s+(?:past|after|to)\s+(?:"# + hours + #"|\d{1,2})|(?:"#
            + hours + #"|\d{1,2})(?:\s+(?:oh\s+(?:"# + HandsReminder.units + ")|" + HandsReminder.numberWord + #"))?)(\s*(?:a\.?\s?m\b\.?|p\.?\s?m\b\.?|o'?clock\b))?(?=\s+(?:alarms?|reminders?|one)\b)"#,
        // 4: "morning" / "evening" / "night" before the noun: which half of the day
        #"\b(morning|wake-?up|early|afternoon|evening|night|nightly|bedtime)\s+(?:alarm|reminder)s?\b|\b(?:sunday|monday|tuesday|wednesday|thursday|friday|saturday|tomorrow|today)(?:'s)?\s+(morning|afternoon|evening|night)\b"#,
        // 5: a day named: "the Tuesday one", "tomorrow's alarm", "the alarm on Friday"
        #"\b(sunday|monday|tuesday|wednesday|thursday|friday|saturday|tomorrow|today|tonight)(?:'s)?\b"#,
        // 6: the name after the time or duration (round 18): "an alarm for 6:30pm for yoga", "a timer for 10 minutes
        // for the pasta", "wake me at six for the gym".
        #"\b(?:timers?|alarms?|wake me(?: up)?)\s+(?:for|at|in)\s+[\w:.' ]{1,25}?\s+for\s+(?:the\s+|my\s+)?([a-z][\w'-]*(?:\s+[a-z][\w'-]*)?)\W*(?:please\W*)?$"#,
        // 7: the name between a duration and the noun: "a fifteen minute egg timer", "a 10-minute pasta timer".
        #"\b(?:\d+|"# + HandsReminder.numberWord + #")[\s-]+(?:minutes?|mins?|hours?|hrs?|seconds?|secs?)\s+([a-z][\w'-]*(?:\s+[a-z][\w'-]*)?)\s+timers?\b"#,
    ]
    static let hours = "one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve"
    static let called = HandsPattern(patterns[0])
    static let before = HandsPattern(patterns[1])
    static let forWhat = HandsPattern(patterns[2])
    static let timeBeforeNoun = HandsPattern(patterns[3])
    static let partOfDay = HandsPattern(patterns[4])
    static let dayNamed = HandsPattern(patterns[5])
    static let forAfterTime = HandsPattern(patterns[6])
    static let afterDuration = HandsPattern(patterns[7])

    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    /// Round 18: a wake-up said another way, as "wake me up ...": "get me up at seven", "I need a wake-up at six",
    /// "set a wake-up for five", "wake-up at five please", "waking me at five tomorrow". Only when the whole of it is
    /// the wake-up and time words from a closed list ("waking me at five is cruel" stays talk). nil otherwise.
    static let wakeOpen = HandsPattern(#"^\W*(?:(?:hey|ok|okay|so|um|uh|oh|amika|please|just)\W+)*(?:(?:can|could|would|will) you\s+)?(?:please\s+)?(?:get me up|waking me(?: up)?|(?:i need|i want|i'd like|set|give me|book|make|put in|schedule)\s+(?:me\s+)?(?:a|an|my)\s+wake-?\s?up(?:\s+(?:call|alarm))?|(?:a|my)\s+wake-?\s?up(?:\s+(?:call|alarm))?|wake-?\s?up(?:\s+(?:call|alarm))?)\s+(?:at|for|by|around)\s+"#)
    static let wakeWords: Set<String> = Set(["at", "for", "by", "around", "tomorrow", "tonight", "today", "please", "thanks", "thank",
        "you", "morning", "in", "the", "every", "each", "day", "weekday", "weekdays", "on", "am", "pm", "a.m", "p.m", "a.m.", "p.m.",
        "o'clock", "oclock", "half", "past", "quarter", "to", "oh", "a", "sharp", "daily", "weekends", "evening", "night",
        "thirty", "fifteen", "forty", "forty-five", "twenty", "ten", "five", "fifty", "forty five", "and"]
        + HandsReminder.hourWords + weekdays)
    static func wakeOrder(_ text: String) -> String? {
        let flat = MemoryRules.straight(text)
        guard let m = wakeOpen.search(flat) else { return nil }
        let rest = (flat as NSString).substring(from: m.range.location + m.range.length)
        let atWord = (flat as NSString).substring(with: m.range).lowercased()
            .range(of: #"(at|for|by|around)\s+$"#, options: .regularExpression).map { String(flat.lowercased()[$0]) } ?? "at "
        for w in rest.lowercased().split(whereSeparator: { $0 == " " || $0 == "," }) {
            let word = w.trimmingCharacters(in: CharacterSet(charactersIn: ".!?"))
            if word.isEmpty || wakeWords.contains(word) || word.first?.isNumber == true { continue }
            return nil
        }
        return "wake me up " + atWord.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "for", with: "at")
            .replacingOccurrences(of: "around", with: "at") + " " + rest
    }

    /// Round 24-a: a name given by a label word ("called", "named", "labelled") or in double quotes, and their words
    /// without it. A word in name position is never read as the time or the day: "an alarm called seven for 6:30am" is
    /// the seven alarm at 6:30am. A name that starts with a time or day word runs through such words ("called noon
    /// friday", "labelled tomorrow morning"); one that starts with another word stops at the first ("called gym
    /// tomorrow at 6" is the gym alarm tomorrow). It ends at a joining word or a stop; at most 3 words.
    /// Round 26: also "call it", "name it", "label it" after the order ("set an alarm for 6am and call it gym").
    static let labelOpen = HandsPattern(#"\b(?:(?:call|name|label|title)\s+(?:it|that)|called|named|label(?:l?ed)?|titled)\s+"#)
    static let quoted = HandsPattern(#""([^"]{1,40})""#)
    static let nameEnds: Set<String> = ["for", "at", "in", "on", "by", "to", "and", "please", "with", "from", "starting", "every",
                                        "each", "that", "which", "so", "because", "but", "then", "thanks", "thank"]
    static let timeWords: Set<String> = Set(["noon", "midnight", "midday", "tomorrow", "tonight", "today", "morning", "afternoon",
        "evening", "night", "half", "quarter", "past", "o'clock", "oclock", "am", "pm", "a.m.", "p.m.", "thirty", "fifteen",
        "forty", "forty-five", "twenty", "fifty", "minute", "minutes", "hour", "hours", "second", "seconds", "min", "mins",
        "an", "a", "oh", "tomorrow's", "tonight's", "today's"] + HandsReminder.hourWords + weekdays + weekdays.map { $0 + "'s" })
    static func timeWord(_ w: String) -> Bool {
        timeWords.contains(w) || w.first?.isNumber == true || HandsReminder.number(w) != nil
    }

    static func tidy(_ s: String) -> String {
        s.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+([,.!?])"#, with: "$1", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }

    /// What is left of a labelled order when the name is taken out is only the order with nothing to book: "set an
    /// alarm", "start a timer", "alarm please". She asks the time (round 24-a).
    static let bareLeft: Set<String> = ["set", "make", "start", "create", "new", "a", "an", "the", "my", "please", "can", "could",
                                        "would", "will", "you", "me", "put", "on", "give", "i", "want", "need", "hey", "ok", "okay",
                                        "amika", "just", "for", "up"]
    static func bareKind(_ rest: String) -> HandsBooking.Kind? {
        let w = rest.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
        let nouns = w.filter { $0 == "alarm" || $0 == "timer" }
        guard nouns.count == 1, w.allSatisfy({ bareLeft.contains($0) || $0 == nouns[0] }) else { return nil }
        return nouns[0] == "alarm" ? .alarm : .timer
    }

    static func labelled(_ text: String) -> (name: String, rest: String)? {
        let flat = MemoryRules.straight(text)
        let ns = flat as NSString
        if let m = labelOpen.search(flat) {
            let after = m.range.location + m.range.length
            let tail = ns.substring(from: after)
            if let q = quoted.search(tail), q.range.location == 0, let inner = q.group(1) {
                let name = inner.trimmingCharacters(in: .whitespaces).lowercased()
                guard !name.isEmpty else { return nil }
                return (name, tidy(ns.replacingCharacters(in: NSRange(location: m.range.location, length: m.range.length + q.range.length), with: " ")))
            }
            // Words, each with where it ends in `tail`.
            var words: [(String, Int)] = []
            let scanner = tail as NSString
            var i = 0
            while i < scanner.length, words.count < 6 {
                while i < scanner.length, scanner.character(at: i) == 32 { i += 1 }
                let start = i
                while i < scanner.length, let u = UnicodeScalar(scanner.character(at: i)),
                      CharacterSet.alphanumerics.contains(u) || u == "'" || u == "-" || u == ":" { i += 1 }
                guard i > start else { break }
                words.append((scanner.substring(with: NSRange(location: start, length: i - start)).lowercased(), i))
                if i < scanner.length, scanner.character(at: i) != 32 { break }  // a comma or a stop ends it
            }
            // Round 28: an article opening the name is not part of it ("named the morning dog walk" is "morning dog walk").
            if words.count > 1, ["the", "a", "an"].contains(words[0].0) { words.removeFirst() }
            guard let first = words.first, !nameEnds.contains(first.0) else { return nil }
            // A name that starts with a time word runs through time words and then ordinary ones ("morning run"); an
            // ordinary one stops at the first time word ("gym" in "gym tomorrow").
            var timeRun = timeWord(first.0)
            var taken = 1
            while taken < min(words.count, 4) {
                let w = words[taken].0
                // Round 26: "in"/"on" inside a name when one plain word follows and ends what they said ("called bread
                // in oven"); with anything after it, or a time word, it ends the name as before.
                if (w == "in" || w == "on"), taken + 2 <= 3, taken + 1 < words.count, words.count == taken + 2 {
                    let next = words[taken + 1]
                    let rest = scanner.substring(from: next.1).trimmingCharacters(in: CharacterSet(charactersIn: " .!?"))
                    if rest.isEmpty, !timeWord(next.0), !nameEnds.contains(next.0),
                       !["the", "my", "your", "this", "that"].contains(next.0) {
                        taken += 2
                        break
                    }
                }
                if nameEnds.contains(w) || (!timeRun && timeWord(w)) { break }
                if timeRun && !timeWord(w) { timeRun = false }
                taken += 1
            }
            // Round 28: never a name cut short. When what follows the words taken is not a word that ends a name (a
            // joining word, a time, the end), the name runs on past what she can keep: no name is read.
            if taken < words.count, taken == 4, !nameEnds.contains(words[taken].0), !timeWord(words[taken].0) { return nil }
            let name = words[..<taken].map(\.0).joined(separator: " ")
            let end = words[taken - 1].1
            return (name, tidy(ns.replacingCharacters(in: NSRange(location: m.range.location, length: m.range.length + end), with: " ")))
        }
        if let q = quoted.search(flat), let inner = q.group(1) {
            let name = inner.trimmingCharacters(in: .whitespaces).lowercased()
            guard !name.isEmpty else { return nil }
            return (name, tidy(ns.replacingCharacters(in: q.range, with: " ")))
        }
        return nil
    }

    /// Round 26: a reminder they named rather than said what of ("set a reminder for 5pm labelled pills"): the same order
    /// with the name as what to be reminded about, or nil when that is no reminder order either. Swift only: the
    /// Bridge's reminders.py does not read it (not measured there).
    static func labelledReminder(_ text: String) -> String? {
        guard !HandsReminder.asks(text), let l = labelled(text) else { return nil }
        let order = "\(l.rest) about \(l.name)"
        return HandsReminder.asks(order) ? order : nil
    }

    static let weekdayName = HandsPattern(#"\b(?:a|an|my|the)\s+(sunday|monday|tuesday|wednesday|thursday|friday|saturday)\s+alarm\s+(?:for|on)\s+(?:next\s+|this\s+)?(sunday|monday|tuesday|wednesday|thursday|friday|saturday)\b"#)

    /// The name they gave a timer or an alarm, or nil.
    static func name(in text: String) -> String? {
        let flat = spelledBeforeNoun(MemoryRules.straight(text))
        for pattern in [called, forAfterTime, afterDuration, before, forWhat] {
            if let m = pattern.search(flat), let phrase = m.group(1), let name = isName(phrase) { return name }
        }
        // Round 28: a weekday right before "alarm" names it when another weekday, after "for" / "on", is its day: "a
        // friday alarm for thursday at 8am" is the friday alarm on Thursday. One weekday alone is the day, never a name.
        if let m = weekdayName.search(flat.lowercased()), let named = m.group(1), let day = m.group(2), named != day { return named }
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
        switch part(in: text) {
        case "morning", "wake-up", "wakeup", "early": return 0...11
        case "afternoon": return 12...17
        case "evening", "night", "nightly", "bedtime": return 17...23
        default: return nil
        }
    }

    /// "morning" in "my morning alarm" or "Thursday morning", or nil.
    static func part(in text: String) -> String? {
        guard let m = partOfDay.search(text) else { return nil }
        return (m.group(1) ?? m.group(2))?.lowercased()
    }

    /// The day they named, as days from today, or nil.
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
}

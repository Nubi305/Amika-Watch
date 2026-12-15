import Foundation

// Round 40 (the lead): their next turn after "Morning or evening?" (round 39), read whole in a closed grammar (D-434):
// a time of day, an am/pm, or a clock with one, between closed openers and tails (D-431) and at most one closed reason
// clause ("evening, once I'm off work"). The lead's rulings on the stranger set: a typo of a part word (edit distance 1,
// words of 5+ letters, part words only) reads as it; a full clock with am/pm that differs from the pending one books
// that clock on the pending day; a bare number that differs books nothing; "Evening. 7pm." books when the two agree.
// Ported line for line from bridge/reminders.py `with_part` and `part_asks_again`; the parity vectors
// (Fixtures/hands_vectors.json, `parts`) are the Python's own answers. HandsSlot holds the order for one turn (on the
// iPhone); speaks-first does the same for an ask-back.

extension HandsReminder {
    public static let partAgain = "I haven't set it yet. Morning or evening?"
    static let partTargets = ["morning", "evening", "afternoon", "tonight"]
    static let partHours = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
                            "nine": 9, "ten": 10, "eleven": 11, "twelve": 12]
    static let partHW = #"(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)"#
    static let partMinutes = ["oh five": 5, "ten": 10, "fifteen": 15, "twenty": 20, "thirty": 30, "forty": 40,
                              "forty five": 45, "fifty": 50]
    static let partRelativeMinutes = ["five": 5, "ten": 10, "quarter": 15, "twenty": 20, "twenty five": 25, "half": 30]
    static let partTypoWord = HandsPattern(#"\b[a-z]{5,}\b"#)
    static let partOne = HandsPattern(#"\b(morning|evening|night|afternoon)\s+one\b"#)
    static let partRelative = HandsPattern(#"\b(?:a\s+)?(quarter|half|five|ten|twenty(?:[- ]five)?)\s+(past|after|to|till)\s+(\d{1,2}|"#
        + partHW + #")\b"#)
    static let partHourMinutes = HandsPattern(#"\b("# + partHW + #")\s+(oh\s+five|forty[- ]five|fifteen|thirty|twenty|forty|fifty|ten)\b"#)
    static let partHourWord = HandsPattern(#"\b("# + partHW + #")\b"#)
    static let partSpaced = HandsPattern(#"\b(\d{1,2})[.\s]([0-5]\d)(?!\d)"#)
    static let partOpen = #"(?:(?:oh|um|uh|ah|well|so|ok|okay|yeah|yes|no|sorry|oops|apologies|my bad|right|make it|let's say"#
        + #"|lets say|i mean|i said)\b[\s,.!]*)*"#
    static let partTail = #"(?:[\s,.!]*(?:please|pls|plz|thanks|thank you|thx|ty|cheers|sorry|i mean|then|yes|yeah|ok|okay)"#
        + #"(?![a-z']))*"#
    static let partClause = #"(?:[\s,.;-]+(?:once|when|after|before|as soon as|since|because|'cause|cause|so|while)\s+"#
        + #"[a-z']+(?:\s+[a-z']+){0,11})"#
    static let partDay = #"(?:(?:the\s+)?(?:morning|evening|night|afternoon))"#
    static let partIn = #"(?:in\s+the\s+(?:morning|evening|afternoon)|at\s+night|tonight)"#
    static let partAmPm = #"(?:a\.?m\.?|p\.?m\.?)"#
    static let partClock = #"(?:at\s+)?\d{1,2}(?::[0-5]\d)?"#
    static let partAttached = partClock + #"\s*(?:o'?clock\s*)?(?:"# + partAmPm + "|" + partIn + ")"
    static let partSep = #"[\s,.;:!-]+"#
    static let partAnswer = HandsPattern(#"^[\s,.!]*"# + partOpen + "(?:" + partAmPm + "|" + partDay + "|" + partIn + "|"
        + partAttached + "|(?:" + partDay + "|" + partIn + ")" + partSep + partClock + #"(?:\s*(?:o'?clock\s*)?"# + partAmPm
        + ")?" + "|" + partAttached + partSep + "(?:" + partDay + "|" + partIn + "))"
        + partTail + "(" + partClause + partTail + #")?[\s,.!?]*$"#)
    /// The lead's ruling on the second stranger set: a move to a full clock with am/pm, wrapped in a correction ("move
    /// it to 8pm", "8pm instead", "actually 8 pm"): closed openers and tails for that form only (B), nothing left over.
    static let partBOpen = #"^[\s,.!]*(?:(?:oh|um|uh|ah|well|so|ok|okay|yeah|yes|no|sorry|oops|apologies|my bad|right|i mean|i said|make it"#
        + #"|move it to|change it to|switch it to|actually|let's say|lets say|let's do|lets do)\b[\s,.!]*)*"#
    static let partBTail = #"(?:[\s,.!]*(?:please|pls|plz|thanks|thank you|thx|ty|cheers|sorry|i mean|then|yes|yeah|ok|okay|instead|sharp"#
        + #"|on the dot|exactly)(?![a-z']))*[\s,.!?]*$"#
    static let partBAnswer = HandsPattern(partBOpen + partAttached + partBTail)
    static let partClockSaid = HandsPattern(#"(?<![\d:])(\d{1,2})(?::([0-5]\d))?(?![\d:])"#)
    static let partAttachedSaid = HandsPattern(#"\d(?::[0-5]\d)?\s*(?:o'?clock\s*)?(?:"# + partAmPm + "|" + partIn + ")")
    static let partAm = HandsPattern(#"(?<![a-z])(?:a\.?m\b\.?|morning)"#)
    static let partPm = HandsPattern(#"(?<![a-z])(?:p\.?m\b\.?|evening|night|afternoon|tonight)"#)
    static let partClauseWord = HandsPattern(#"[a-z']+"#)
    /// A reason clause never carries a negation, a cancel or correction word, another day, part of the day or clock.
    static let partClauseNot: Set<String> = Set([
        "not", "no", "nope", "never", "nothing", "cancel", "forget", "mind", "actually", "instead", "wait", "rather",
        "change", "stop", "scratch", "delete", "undo", "wrong", "mean", "meant", "today", "tomorrow", "tonight",
        "yesterday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "week", "weekend",
        "next", "day", "days", "morning", "evening", "afternoon", "night", "noon", "midnight", "pm", "o'clock", "oclock",
        "hour", "hours", "minute", "minutes", "half", "quarter", "thirteen", "fourteen", "fifteen", "sixteen",
        "seventeen", "eighteen", "nineteen", "twenty", "thirty", "forty", "fifty"]).union(partHours.keys)
    /// Their turn carries a part of the day or a clock (round 40's one re-ask).
    static let partCarries = HandsPattern(#"(?<![a-z])(?:morning|evening|afternoon|night|tonight|a\.?m\b|p\.?m\b|o'?clock)"#
        + #"|(?:\b(?:at|around|about|by)\s+|^)\d{1,2}(?::[0-5]\d)?(?!\d)|\d{1,2}:[0-5]\d"#)
    static let partOpenAt = HandsPattern(#"^[\s,.!]*"# + partOpen)
    /// Only an answer-shaped turn is asked again: 7 words at most, not a question ("how was your morning?" is talk).
    static let partTurnWord = HandsPattern(#"[a-z0-9:']+"#)
    /// A turn that opens with a part of the day or a clock is answer-shaped at any length.
    static let partLeads = HandsPattern(#"^(?:the\s+|in\s+the\s+|at\s+)?(?:morning|evening|afternoon|night|tonight|\d)"#)
    /// A closed cancel phrase: the slot empties, nothing is booked, no re-ask; their turn goes to her mind.
    static let partCancel = HandsPattern(#"(?<![a-z'])(?:never\s*mind|cancel|forget\s+it|scratch\s+that|don'?t\s+bother"#
        + #"|don'?t\s+remind\s+me)(?![a-z'])"#)
    static let partQuestion: Set<String> = ["what", "what's", "how", "how's", "why", "when", "where", "who", "is", "are",
                                            "was", "were", "do", "does", "did", "can", "could", "would", "will", "should"]

    static var partPatternsCompile: Bool {
        [partTypoWord, partOne, partRelative, partHourMinutes, partHourWord, partSpaced, partAnswer, partClockSaid,
         partAttachedSaid, partAm, partPm, partClauseWord, partCarries, partOpenAt, partTurnWord, partBAnswer, partLeads, partCancel].allSatisfy { $0.regex != nil }
    }

    /// Edit distance at most 1 (one letter added, dropped or changed).
    static func oneOff(_ word: String, _ target: String) -> Bool {
        let w = Array(word), t = Array(target)
        if w == t || abs(w.count - t.count) > 1 { return w == t }
        if w.count == t.count { return zip(w, t).filter { $0 != $1 }.count == 1 }
        let (short, long) = w.count < t.count ? (w, t) : (t, w)
        return (0..<long.count).contains { i in Array(long[..<i] + long[(i + 1)...]) == short }
    }

    /// Python's re.sub with a function: every match of the original text, replaced from the end.
    static func partSub(_ p: HandsPattern, _ text: String, _ f: ([String?]) -> String) -> String {
        guard let regex = p.regex else { return text }
        let out = NSMutableString(string: text)
        let ns = text as NSString
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).reversed() {
            let groups: [String?] = (0..<m.numberOfRanges).map { i in
                let r = m.range(at: i)
                return r.location == NSNotFound ? nil : ns.substring(with: r)
            }
            out.replaceCharacters(in: m.range, with: f(groups))
        }
        return out as String
    }

    static func partRelativeClock(_ g: [String?]) -> String {
        let whole = g[0] ?? ""
        guard let key = g[1]?.replacingOccurrences(of: "-", with: " "), var minutes = partRelativeMinutes[key],
              let way = g[2], let h = g[3], var hour = partHours[h] ?? Int(h) else { return whole }
        if !(1...12).contains(hour) || (minutes == 30 && (way == "to" || way == "till")) { return whole }
        if way == "to" || way == "till" { (hour, minutes) = ((hour + 10) % 12 + 1, 60 - minutes) }
        return "\(hour):" + String(format: "%02d", minutes)
    }

    /// Their answer, lower case, with a part word's typo read as it and its clock as digits ("quarter past 7" -> 7:15).
    static func partSaid(_ said: String) -> String {
        var s = said.replacingOccurrences(of: "\u{2019}", with: "'").lowercased()
        s = partSub(partTypoWord, s) { g in let w = g[0] ?? ""; return partTargets.first { oneOff(w, $0) } ?? w }
        s = partSub(partOne, s) { $0[1] ?? "" }
        s = partSub(partRelative, s, partRelativeClock)
        s = partSub(partHourMinutes, s) { g in
            let key = (g[2] ?? "").replacingOccurrences(of: #"[-\s]+"#, with: " ", options: .regularExpression)
            return "\(partHours[g[1] ?? ""] ?? 0):" + String(format: "%02d", partMinutes[key] ?? 0)
        }
        s = partSub(partHourWord, s) { g in String(partHours[g[1] ?? ""] ?? 0) }
        return partSub(partSpaced, s) { g in "\(g[1] ?? ""):\(g[2] ?? "")" }
    }

    /// Round 40: the order she asked "Morning or evening?" about, completed with their answer: its bare 6 or 7 o'clock
    /// given the am or pm they said, or the full clock with am/pm they said instead. nil when their turn is not wholly
    /// that answer, says both, or names another clock with no am/pm.
    public static func withPart(order: String, said: String) -> String? {
        let s = partSaid(said)
        let sn = s as NSString
        let whole = NSRange(location: 0, length: sn.length)
        let m = partAnswer.regex?.firstMatch(in: s, range: whole)
        guard m != nil || partBAnswer.matches(s) else { return nil }
        var core = s
        if let m, m.range(at: 1).location != NSNotFound {
            let clause = sn.substring(with: m.range(at: 1))
            let words = partClauseWordsOf(clause)
            if words.contains(where: { partClauseNot.contains($0) || $0.hasSuffix("n't") }) || CrisisBackstop.matches(clause) {
                return nil
            }
            core = sn.substring(to: m.range(at: 1).location)
        }
        let am = partAm.matches(core), pm = partPm.matches(core)
        guard am != pm else { return nil }
        let cw = clockWords(order)
        guard let regex = at.regex else { return nil }
        let ns = cw as NSString
        for found in regex.matches(in: cw, range: NSRange(location: 0, length: ns.length)) {
            func group(_ i: Int) -> String? {
                let r = found.range(at: i)
                return r.location == NSNotFound ? nil : ns.substring(with: r)
            }
            let suffix = (group(3) ?? "").lowercased()
            if !suffix.isEmpty && !suffix.contains("clock") { continue }
            guard let hour = group(1).flatMap({ Int($0) }) else { continue }
            let minute = group(2).flatMap { Int($0) } ?? 0
            guard hour == 6 || hour == 7 else { continue }
            var clock = group(1)! + (group(2).map { ":\($0)" } ?? "")
            if let saidClock = partClockSaid.search(core), let h = saidClock.group(1).flatMap({ Int($0) }) {
                let saidMinute = saidClock.group(2)
                if h == hour && (saidMinute == nil || Int(saidMinute!) == minute) {
                } else if partAttachedSaid.matches(core) && (1...12).contains(h) {
                    clock = "\(h)" + (saidMinute.flatMap { $0 != "00" ? ":\($0)" : nil } ?? "")
                } else {
                    return nil
                }
            }
            let word = ns.substring(with: found.range).split(whereSeparator: \.isWhitespace).first.map(String.init) ?? "at"
            return ns.substring(to: found.range.location) + "\(word) \(clock)\(am ? "am" : "pm")"
                + ns.substring(from: found.range.location + found.range.length)
        }
        return nil
    }

    static func partClauseWordsOf(_ clause: String) -> [String] { partWordsOf(clause, partClauseWord) }

    static func partWordsOf(_ clause: String, _ p: HandsPattern) -> [String] {
        guard let regex = p.regex else { return [] }
        let ns = clause as NSString
        return regex.matches(in: clause, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }

    /// Round 40: their turn after "Morning or evening?" carries a closed cancel phrase ("never mind", "cancel", "forget
    /// it", "scratch that", "don't bother", "don't remind me"); a bare "no" is not one ("no, evening" is an answer).
    public static func partCancels(_ said: String) -> Bool {
        partCancel.matches(said.replacingOccurrences(of: "\u{2019}", with: "'").lowercased())
    }

    /// Round 40: their turn after "Morning or evening?" did not complete the order but carries a part of the day or a
    /// clock: she asks once more (`partAgain`). Only an answer-shaped turn (not a question; 7 words at most unless it
    /// opens with a part of the day or a clock); never on a cancel phrase or the backstop's words. The iPhone decides it
    /// only after the turn's crisis screen (HandsSlot.askAgain).
    public static func partAsksAgain(_ said: String) -> Bool {
        let s = partSaid(said)
        if partCancels(said) { return false }
        let open = partOpenAt.search(s).map { $0.range.length } ?? 0
        let rest = (s as NSString).substring(from: open)
        let words = partWordsOf(rest, partTurnWord)
        guard let first = words.first, !rest.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?"),
              !partQuestion.contains(first) else { return false }
        if words.count > 7 && !partLeads.matches(rest) { return false }
        return partCarries.matches(rest) && !CrisisBackstop.matches(said)
    }

    /// Round 40: the turn is an order she will answer "Morning or evening?" (round 39's day rule on a bare 6 or 7),
    /// read as Hands.reply reads it: HandsSlot holds it for their next turn. Clock-free: the day rule needs no date.
    static func asksPart(_ text: String, now: Date) -> Bool {
        guard twelveAtNightAsk(text) == nil, !unreadableMinutes(text) else { return false }
        let clock = HandsClock(now: now, timeZone: .current)
        return answer(HandsNames.labelledReminder(text) ?? text, clock: clock, id: "")?.text == morningOrEvening
    }
}

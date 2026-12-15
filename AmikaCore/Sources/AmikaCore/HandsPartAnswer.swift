import Foundation

// Round 40 (the lead): their next turn after "Morning or evening?" (round 39), read whole in a closed grammar (D-434):
// only a time of day, an am/pm, or the same clock with one. Ported line for line from bridge/reminders.py `with_part`;
// the parity vectors (Fixtures/hands_vectors.json, `parts`) are the Python's own answers. HandsSlot holds the order for
// one turn (on the iPhone); speaks-first does the same for an ask-back.

extension HandsReminder {
    static let partOpen = #"(?:(?:oh|um|uh|ah|well|so|ok|okay|yeah|yes|sorry|right|make it|i mean|i said)\b[\s,.!]*)*"#
    static let partTail = #"(?:[\s,.!]*(?:please|thanks|thank you|i mean|then|yes|yeah|ok|okay)\b)*[\s,.!?]*"#
    static let partDay = #"(?:(?:the\s+)?(?:morning|evening|night|afternoon)(?:\s+one)?)"#
    static let partIn = #"(?:in\s+the\s+(?:morning|evening|afternoon)|at\s+night|tonight)"#
    static let partAmPm = #"(?:a\.?m\.?|p\.?m\.?)"#
    static let partClock = #"(?:at\s+)?(?:\d{1,2}|six|seven)(?:[:.][0-5]\d|\s+thirty)?"#
    static let partAnswer = HandsPattern(#"^[\s,.!]*"# + partOpen + "(?:" + partAmPm + "|" + partDay + "|" + partIn
        + "|" + partClock + #"\s*(?:"# + partAmPm + #"|(?:o'?clock\s+)?"# + partIn + ")"
        + "|(?:" + partDay + "|" + partIn + #")[\s,]+"# + partClock + ")" + partTail + "$")
    static let partClockSaid = HandsPattern(#"(?<![\w:.])(\d{1,2}|six|seven)(?:[:.]([0-5]\d)|\s+(thirty))?(?![\d:.])"#)
    static let partAm = HandsPattern(#"(?<![a-z])(?:a\.?m\b\.?|morning)"#)
    static let partPm = HandsPattern(#"(?<![a-z])(?:p\.?m\b\.?|evening|night|afternoon|tonight)"#)
    static let partHour = ["six": 6, "seven": 7]

    static var partPatternsCompile: Bool {
        [partAnswer, partClockSaid, partAm, partPm].allSatisfy { $0.regex != nil }
    }

    /// Round 40: the order she asked "Morning or evening?" about, completed with their answer: its bare 6 or 7 o'clock
    /// given the am or pm they said. nil when their turn is not wholly that answer, says both, or names another clock.
    public static func withPart(order: String, said: String) -> String? {
        let said = said.replacingOccurrences(of: "\u{2019}", with: "'")
        guard partAnswer.matches(said) else { return nil }
        let am = partAm.matches(said), pm = partPm.matches(said)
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
            if let saidClock = partClockSaid.search(said), let h = saidClock.group(1) {
                let saidHour = partHour[h.lowercased()] ?? Int(h) ?? -1
                let saidMinute = saidClock.group(3) != nil ? 30 : (saidClock.group(2).flatMap { Int($0) } ?? minute)
                if saidHour != hour || saidMinute != minute { return nil }
            }
            let clock = group(1)! + (group(2).map { ":\($0)" } ?? "")
            let word = ns.substring(with: found.range).split(whereSeparator: \.isWhitespace).first.map(String.init) ?? "at"
            return ns.substring(to: found.range.location) + "\(word) \(clock)\(am ? "am" : "pm")"
                + ns.substring(from: found.range.location + found.range.length)
        }
        return nil
    }

    /// Round 40: the turn is an order she will answer "Morning or evening?" (round 39's day rule on a bare 6 or 7),
    /// read as Hands.reply reads it: HandsSlot holds it for their next turn. Clock-free: the day rule needs no date.
    static func asksPart(_ text: String, now: Date) -> Bool {
        guard twelveAtNightAsk(text) == nil, !unreadableMinutes(text) else { return false }
        let clock = HandsClock(now: now, timeZone: .current)
        return answer(HandsNames.labelledReminder(text) ?? text, clock: clock, id: "")?.text == morningOrEvening
    }
}

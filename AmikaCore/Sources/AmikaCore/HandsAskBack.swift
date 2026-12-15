import Foundation

// Round 38 (the lead): a second kind in the reader of orders with a time, an order to her to ask them later ("ask me
// tomorrow how the interview went", "check in with me tonight"). Read only here; speaks-first books it (its slot, its
// frame, its cancel) and turns the stated time into its ring time. Ported line for line from bridge/reminders.py
// `ask_back` and `ask_back_taken_back`; the parity vectors (Fixtures/hands_vectors.json, `ask_backs`) are the Python's
// own answers and the made-up set (Fixtures/hands_ask_back_set.json) is read by both sides.

/// Which kind of order HandsReminderAnswer answers.
public enum HandsAnswerKind: String, Sendable, Equatable {
    case reminder
    case askBack
}

/// An order to ask them later, as they stated it (bridge/reminders.py AskBack). `thing`: their words exactly as typed (nil:
/// a plain check-in). `at`: set only for a clock time or "in 2 hours"; a day alone, "tonight" or a day with a part of
/// it leave the hour to speaks-first, which also adds its 2 hours when `after` ("after my appointment on Friday").
public struct HandsAskBack: Sendable, Equatable {
    public var thing: String?
    public var day: String  // "2026-12-02", their local date
    public var at: String?  // "17:00", their local clock
    public var tonight: Bool
    public var after: Bool
    public var part: String?  // morning | afternoon | evening | night

    public init(thing: String?, day: String, at: String?, tonight: Bool, after: Bool, part: String?) {
        self.thing = thing
        self.day = day
        self.at = at
        self.tonight = tonight
        self.after = after
        self.part = part
    }
}

/// A later turn taking a booked ask-back back ("don't ask me about the interview", "never mind the check-in"): their
/// thing as typed, or nil for all of them. speaks-first matches it to what it booked.
public struct HandsAskBackTakenBack: Sendable, Equatable {
    public var thing: String?
}

extension HandsReminder {
    public static let askBackCannot = "I can't set that check-in yet. Tell me when this week, like tomorrow, Friday at 5 or in 2 hours."

    static let hourWord = "(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)"
    static let numNC = #"(?:\d{1,3}|"# + numberWord + "|a|an|half an)"
    static let clockText = #"(?:\d{1,2}(?:[:.][0-5]\d)?|"# + hourWord + #"(?:[\s-](?:oh[\s-])?"# + numberWord + ")?"
        + #"|(?:half|quarter)\s+past\s+(?:\d{1,2}|"# + hourWord + #")|quarter\s+to\s+(?:\d{1,2}|"# + hourWord + "))"
    static let partWord = "(?:morning|afternoon|evening|night)"
    static let askClock = #"(?:at|by|around|after)\s+(?:"# + clockText + #"(?:\s*(?:a\.?m\.?|p\.?m\.?|o'?clock))?|noon|midday|midnight)"#
        + #"|\d{1,2}(?:[:.][0-5]\d)?\s*(?:a\.?m\.?|p\.?m\.?)"#
        + #"|in\s+"# + numNC + #"\s*(?:minutes?|mins?|hours?|hrs?)"#
    static let askDay = #"(?:tomorrow|today|tonight|this\s+(?:evening|afternoon|morning))(?:\s+"# + partWord + ")?"
        + #"|(?:(?:on|this|next)\s+)?(?:"# + days.joined(separator: "|") + #")(?:\s+"# + partWord + ")?"
        + #"|in\s+the\s+(?:morning|afternoon|evening)"#
    /// A when she cannot keep this week: she says so ("couldn't set") rather than leave it to talk.
    static let askUnset = #"next\s+(?:week|month)|in\s+(?:\d{1,3}|"# + numberWord + #"|a|a\s+few|a\s+couple\s+of)\s+(?:days?|weeks?|months?)"#
    static let askChunk = "(?:" + askClock + "|" + askDay + "|" + askUnset + ")"
    static let askOpener = "(?:hey|hi|ok|okay|so|and|then|also|just|amika|um|uh|oh|well|now|alright|right|please)"
    static let askPolite = "(?:can you|could you|would you|will you|i want you to|i'd like you to|i would like you to|i need you to)"
    static let askAfter = #"(after\s+(?:[\w']+\s+){0,3}?[\w']+)\s+(?="# + askChunk + #"(?![\w']))"#
    /// "okay" ends their thing ("if the test went okay"); only a tag after a comma ("..., okay?") is taken off (round 39 a).
    static let askTailWord = "(?:please|thanks|thank you|for me|amika|then|too|anymore|any more|after all)"
    static let askQuestionWord = #"(?:how|if|whether|what|why|when|who|where|which)\b"#

    static let askOrder = HandsPattern(#"\b(ask me|check in with me|check on me|follow up with me|ask(?=\s+how\b))(?![\w'])"#)
    static let askLead = HandsPattern(#"^\W*(?:"# + askOpener + #"\b\W*)*(?:"# + askAfter + #")?(?:"# + askChunk + #"(?![\w'])\W*)*"#
        + #"(?:"# + askOpener + #"\b\W*)*(?:"# + askPolite + #"\b\W*)?(?:(?:please|just)\b\W*)?$"#)
    static let askTimeOnly = HandsPattern(#"^\W*(?:"# + askOpener + #"\b\W*)*(?:"# + askAfter + #")?(?:"# + askChunk + #"(?![\w'])\W*)+$"#)
    static let askBoundary = HandsPattern(#"[.!?;,]+(?:\s+|$)|\s[-–—]+\s|\s+(?:and|so|but|then)\s+"#)
    static let askStop = HandsPattern(#"(?<![ap]\.m)[.!?;](?=\s|$)|\s[-–—]+\s"#
        + #"|,\s*(?=(?:i|i'm|i've|i'll|i'd|it|it's|that|that's|because|cause|cos|since|but)\b)"#)
    static let askEdgeLead = HandsPattern(#"^[\s,]*(?:(?:(?:and|or)\s+)?("# + askChunk + #")|please)(?![\w'])"#)
    static let askEdgeTrail = HandsPattern(#"(?:(?<![\w'])(?:("# + askChunk + ")|" + askTailWord + #")|,\s*(?:okay|ok))[\s,.!?]*$"#)
    /// Round 39 (e): an after-phrase first, then its day or clock: "ask me after my appointment on Friday how it went".
    static let askAfterFirst = HandsPattern(#"^\s*(after\s+(?:(?!"# + askQuestionWord + #")[\w']+\s+){0,3}?(?!"# + askQuestionWord
        + #")[\w']+)\s+(?="# + askChunk + #"(?![\w']))"#)
    /// Round 39 (c, d): what may follow a take-back order: nothing, a when, "about <X>" or "how <X>".
    static let askTakeThing = HandsPattern(#"^(?:about|how)\b"#)
    static let askChunkAnywhere = HandsPattern(#"(?<![\w'])"# + askChunk + #"(?![\w'])"#)
    static let askClockOnly = HandsPattern("^(?:" + askClock + ")$")
    static let askUnsetOnly = HandsPattern("^(?:" + askUnset + ")$")
    static let askPart = HandsPattern(#"\b(morning|afternoon|evening|night)\b"#)
    static let askThingAfter = HandsPattern(#"(?:^|\s)after\s+(?:[\w']+\s+){0,3}[\w']+$"#)
    /// "at 10 9", "at 7 oh 15": minutes she cannot read (the same pattern as `unreadable`).
    static let askUnreadable = unreadable
    static let askVerb = ["ask me": "ask you", "ask": "ask you", "check in with me": "check in with you",
                          "check on me": "check on you", "follow up with me": "follow up with you"]
    static let askTakeOrder = HandsPattern(#"^\W*(?:(?:"# + askOpener + #"|actually|no|oh)\b\W*)*(?:don't|do not|no need to|you don't need to"#
        + #"|you do not need to|you don't have to|you do not have to)\s+(?:ask me|check in with me|check on me"#
        + #"|follow up with me)(?![\w'])"#)
    static let askTakeNoun = HandsPattern(#"^\W*(?:(?:"# + askOpener + #"|actually|no|oh)\b\W*)*(?:never ?mind|forget(?: about)?|cancel|skip|scrap"#
        + #"|drop)\s+(?:the|my|that|this|tomorrow's|tonight's|today's)\s+(?:check-?ins?|check ins?|follow-?ups?"#
        + #"|follow ups?|ask-?backs?)(?![\w'])"#)

    static var askBackPatternsCompile: Bool {
        [askOrder, askLead, askTimeOnly, askBoundary, askStop, askEdgeLead, askEdgeTrail, askChunkAnywhere, askClockOnly,
         askUnsetOnly, askPart, askThingAfter, askTakeOrder, askTakeNoun, askAfterFirst, askTakeThing].allSatisfy { $0.regex != nil }
    }

    // Python's re.findall and re.split for patterns with no group of their own; NSString offsets throughout.
    static func findAll(_ p: HandsPattern, _ text: String) -> [String] {
        guard let regex = p.regex else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }

    static func split(_ p: HandsPattern, _ text: String) -> [String] {
        guard let regex = p.regex else { return [text] }
        let ns = text as NSString
        var out: [String] = []
        var start = 0
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            out.append(ns.substring(with: NSRange(location: start, length: m.range.location - start)))
            start = m.range.location + m.range.length
        }
        out.append(ns.substring(from: start))
        return out
    }

    /// What follows the order, its times taken off either end: (thing, times before it, times after it). A time at the
    /// end of a kind already said (a clock, or a day) is part of the thing: "ask me tomorrow how I did today".
    static func askEdges(_ text: String, before: [String] = []) -> (thing: String, lead: [String], trail: [String]) {
        var rest = text
        var lead: [String] = []
        var trail: [String] = []
        while let m = askEdgeLead.search(rest) {
            if let chunk = m.group(1) { lead.append(chunk) }
            rest = (rest as NSString).substring(from: m.range.location + m.range.length)
        }
        var said = Set((before + lead).map { askClockOnly.matches($0) })
        while let m = askEdgeTrail.search(rest) {
            if let chunk = m.group(1) {
                let kind = askClockOnly.matches(chunk)
                if said.contains(kind) { break }
                said.insert(kind)
                trail.insert(chunk, at: 0)
            }
            rest = (rest as NSString).substring(to: m.range.location)
        }
        return (rest.trimmingCharacters(in: CharacterSet(charactersIn: " ,.!?\t")), lead, trail)
    }

    /// The order to her and the times said before it in its clause or the clause before: (order, its end, times,
    /// after phrase).
    static func askOrderFound(_ flat: String) -> (order: String, end: Int, times: [String], after: String?)? {
        guard let regex = askOrder.regex else { return nil }
        let ns = flat as NSString
        for m in regex.matches(in: flat, range: NSRange(location: 0, length: ns.length)) {
            let parts = split(askBoundary, ns.substring(to: m.range.location))
            let last = parts[parts.count - 1]
            guard let lead = askLead.search(last) else { continue }
            var after = lead.group(1)
            func afterCut(_ s: String, _ phrase: String?) -> String {
                guard let phrase else { return s }
                let r = (s as NSString).range(of: phrase)
                return r.location == NSNotFound ? s : (s as NSString).substring(from: r.location + r.length)
            }
            var times = findAll(askChunkAnywhere, afterCut(last, after))
            if times.isEmpty, parts.count > 1, let pre = askTimeOnly.search(parts[parts.count - 2]) {
                after = pre.group(1)
                times = findAll(askChunkAnywhere, afterCut(parts[parts.count - 2], after))
            }
            return (ns.substring(with: m.range(at: 1)), m.range.location + m.range.length, times, after)
        }
        return nil
    }

    /// nil when the turn is not an order to ask them later (talk, or a reminder). Otherwise her line, and `askBack`
    /// when its time could be read; with a time she cannot keep this week, her "can't set" line of its own kind.
    public static func askBack(_ text: String, clock: HandsClock) -> HandsReminderAnswer? {
        let flat = text.replacingOccurrences(of: "\u{2019}", with: "'")
        if Hands.takenBack.search(flat.lowercased()) != nil || asks(flat) { return nil }
        guard let found = askOrderFound(flat) else { return nil }
        var rest = (flat as NSString).substring(from: found.end)
        if let stop = askStop.search(rest) { rest = (rest as NSString).substring(to: stop.range.location) }
        if found.order.lowercased() == "ask" {  // "ask how ...": the thing starts at "how"
            rest = " " + String(rest.drop { $0 == " " || $0 == "\t" || $0 == "\n" })
        }
        var afterPhrase = found.after
        if afterPhrase == nil, askEdgeLead.search(rest) == nil, let first = askAfterFirst.search(rest) {
            afterPhrase = first.group(1)
            rest = (rest as NSString).substring(from: first.range.location + first.range.length)
        }
        let edges = askEdges(rest, before: found.times)
        var thing: String? = edges.thing
        // Round 39 (b): "<thing> after my <event> on <day>": the after-phrase is the when, not the thing.
        if !edges.trail.isEmpty, let inner = askThingAfter.search(edges.thing) {
            let ns = edges.thing as NSString
            let head = ns.substring(to: inner.range.location).trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
            if !head.isEmpty {
                afterPhrase = afterPhrase ?? ns.substring(from: inner.range.location).trimmingCharacters(in: .whitespaces)
                thing = head
            }
        }
        let times = found.times + edges.lead + edges.trail
        guard !times.isEmpty else { return nil }
        let cannot = HandsReminderAnswer(text: askBackCannot, kind: .askBack)
        if askUnreadable.search(clockWords((flat as NSString).substring(from: found.end).lowercased())) != nil { return cannot }
        if times.contains(where: { askUnsetOnly.matches($0) }) { return cannot }
        let clocks = times.filter { askClockOnly.matches($0) }
        let dayWords = times.filter { !askClockOnly.matches($0) }
        if clocks.count > 1 || dayWords.count > 1 { return cannot }
        let t = thing ?? ""
        var after = afterPhrase != nil || (!t.isEmpty && (t.lowercased().hasPrefix("after ") || askThingAfter.matches(t)))
        if let c = clocks.first, HandsPattern(#"^after\b"#).matches(c) { after = true }
        let said = times.map { HandsPattern(#"^(?:around|after)\b"#).sub("at", $0) }.joined(separator: " ")
        let cw = clockWords(said)
        let lower = cw.lowercased()
        let tonight = self.tonight.matches(lower) && !HandsPattern(#"\b(?:tomorrow|today|this\s+(?:morning|afternoon))\b"#).matches(lower)
        var part = tonight ? nil : askPart.search(lower)?.group(1)?.lowercased()
        if HandsPattern(#"\btonight\b"#).matches(lower) { part = nil }
        var offset: Int?
        if tomorrow.matches(lower) {
            offset = 1
        } else if let w = weekday.search(lower) {
            offset = daysAhead(to: w.group(2) ?? "", prefix: w.group(1) ?? "", clock: clock)
        } else if HandsPattern(#"\b(?:today|tonight|this)\b"#).matches(lower) {
            offset = 0
        }
        let cal = clock.calendar
        let today = cal.startOfDay(for: clock.now)
        let day: String
        let at: String?
        let ahead: Int
        var moment: Date?
        if !clocks.isEmpty {
            let found = when(cw, clock, dayRule: true).0
            if found == unclearMoment { return HandsReminderAnswer(text: morningOrEvening, kind: .askBack) }
            guard let m = found, m > clock.now, m.timeIntervalSince(clock.now) <= maxAhead else { return cannot }
            moment = m
            day = clock.format(m, "yyyy-MM-dd")
            at = clock.format(m, "HH:mm")
            ahead = cal.dateComponents([.day], from: today, to: cal.startOfDay(for: m)).day ?? 0
        } else {
            if offset == nil {  // "in the morning": this one, or tomorrow's once it has gone
                let ends = ["morning": 12, "afternoon": 17, "evening": 21]
                offset = clock.hourMinute(clock.now).hour < (ends[part ?? ""] ?? 24) ? 0 : 1
            }
            ahead = offset ?? 0
            day = clock.format(cal.date(byAdding: .day, value: ahead, to: today) ?? today, "yyyy-MM-dd")
            at = nil
        }
        if thing?.isEmpty ?? true { thing = afterPhrase }
        let verb = askVerb[found.order.lowercased()] ?? "ask you"
        var whenWords: String
        if let moment, at != nil {
            let (h, mi) = clock.hourMinute(moment)
            whenWords = "at \(spoken(hour: h, minute: mi))"
            if ahead == 1 { whenWords = "tomorrow \(whenWords)" } else if ahead > 1 { whenWords = "on \(clock.format(moment, "EEEE")) \(whenWords)" }
        } else if tonight {
            whenWords = "tonight"
        } else if ahead == 0 {
            whenWords = part == nil ? "today" : (part == "night" ? "tonight" : "this \(part!)")
        } else {
            let name = clock.format(cal.date(byAdding: .day, value: ahead, to: today) ?? today, "EEEE")
            whenWords = (ahead == 1 ? "tomorrow" : "on \(name)") + (part.map { " \($0)" } ?? "")
        }
        let line: String
        if let thing, !thing.isEmpty {
            line = thing.lowercased().hasPrefix("after ") ? "Okay. I'll \(verb) \(you(thing)) \(whenWords)."
                : "Okay. I'll \(verb) \(whenWords) \(you(thing))."
        } else {
            line = "Okay. I'll \(verb) \(whenWords)."
        }
        let stated = HandsAskBack(thing: (thing?.isEmpty ?? true) ? nil : thing, day: day, at: at, tonight: tonight,
                                  after: after, part: part)
        return HandsReminderAnswer(text: line, kind: .askBack, askBack: stated)
    }

    /// A later order taking a booked ask-back back, read whole (D-434): "don't ask me about the interview" (its thing as
    /// typed), "never mind the check-in", "don't check in with me tomorrow" (no thing). nil for anything else.
    public static func askBackTakenBack(_ text: String) -> HandsAskBackTakenBack? {
        let flat = text.replacingOccurrences(of: "\u{2019}", with: "'").trimmingCharacters(in: .whitespacesAndNewlines)
        let ns = flat as NSString
        if let stop = askStop.search(flat),
           !ns.substring(from: stop.range.location + stop.range.length).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return nil  // more than one sentence: not this closed form
        }
        let byOrder = askTakeOrder.search(flat)
        guard let m = byOrder ?? askTakeNoun.search(flat) else { return nil }
        let thing = askEdges(ns.substring(from: m.range.location + m.range.length)).thing
        if byOrder == nil && !thing.isEmpty { return nil }
        // "don't ask me why ...", "don't ask me, ask Sam": talk, or a redirect, not a take-back.
        if !thing.isEmpty && !askTakeThing.matches(thing) { return nil }
        return HandsAskBackTakenBack(thing: thing.isEmpty ? nil : thing)
    }
}

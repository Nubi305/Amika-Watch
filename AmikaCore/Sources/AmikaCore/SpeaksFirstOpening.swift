import Foundation

// speaks-first, round 3 (the lead's ruling after phone-eval's rerun): the code decides, her words only dress it. What
// she may open with is one thing of his from her memory, read through a closed list of his own positive frames (D-431),
// and its relation to the ring day from a closed set. The line is a fixed, tone-neutral form in her voice with the
// thing's own words slotted in. No model text reaches a first word of hers: nothing is made up by construction, the
// rest is what her memory holds. Made-up words only in this file's comments and its tests.

/// How the thing stands to the day the line rings.
public enum SpeaksFirstRelation: String, Sendable, Equatable, CaseIterable {
    /// It is on the ring day: she thinks of him (a morning), or asks how it went (an evening, if its time has passed).
    case onTheDay = "on_the_day"
    /// It was the day before: she asks how it went, if he has not told her.
    case dayAfter = "day_after"
    /// An undated thing of his still going on, due by her memory's rules: she asks how it is going.
    case open
}

/// A thing of his her memory holds: a fact or thread (one key), its words, its day, when he said it.
public struct SpeaksFirstSource: Sendable, Equatable {
    public var key: String
    public var text: String
    public var eventOn: String?
    public var at: Double

    public init(key: String, text: String, eventOn: String?, at: Double) {
        (self.key, self.text, self.eventOn, self.at) = (key, text, eventOn, at)
    }
}

/// One talk turn of his (his words and when).
public struct SpeaksFirstHeard: Sendable, Equatable {
    public var text: String
    public var at: Double

    public init(text: String, at: Double) { (self.text, self.at) = (text, at) }
}

/// What the code chose: the thing, how it stands, and the line.
public struct SpeaksFirstPick: Sendable, Equatable {
    public var source: SpeaksFirstSource
    public var thing: String
    public var relation: SpeaksFirstRelation
    public var line: String
    /// The line asks him something (once per thing, ever); a morning on the day only thinks of him.
    public var asks: Bool
}

public enum SpeaksFirstOpening {
    // MARK: his frames (closed)

    /// What may come before a frame: a joining word, a when phrase.
    static let lead = #"^(?:(?:so|and|oh|well|also|just so you know),?\s+)?(?:(?:on \w+|this \w+|next \w+|tomorrow|today|tonight),?\s+)?"#
    /// His own positive frames, first person, and the third-person mirror her mind stores. Group 1 is what follows.
    static let frames: [NSRegularExpression] = [
        lead + #"(?:i have|i've got|i have got|ive got) (?:a|an|my) (.+)$"#,
        lead + #"(?:i'm|i am|im) (?:having|taking|sitting|starting) (?:(?:a|an|my|the) )?(.+)$"#,
        lead + #"my (.+?) (?:is|'s) (?:on|today|tomorrow|tonight|this|next|coming)\b.*$"#,
        lead + #"(?:he has|he's got|he has got) (?:a|an|his) (.+)$"#,
        lead + #"(?:he's|he is) (?:having|taking|sitting|starting) (?:(?:a|an|his|the) )?(.+)$"#,
        lead + #"his (.+?) (?:is|'s) (?:on|today|tomorrow|tonight|this|next|coming)\b.*$"#,
    ].map { SpeaksFirstGate.re($0) }

    /// THING ends at the first of these (a day, a preposition, a plan verb, a joining word, a pronoun or verb).
    static let stopAt: Set<String> = Set("""
        today tomorrow tonight yesterday morning afternoon evening night weekend week month year monday tuesday wednesday \
        thursday friday saturday sunday this next last on at in with for to from by about after before during of planned \
        coming booked scheduled lined arranged set and but or so that which who because if when where i he she it you we \
        they is are was were will be been being soon later then there here my his her their our your up
        """.split(separator: " ").map(String.init))

    /// Another person in it, or "we": not his own thing alone (v1 opens with none of these).
    static let others = SpeaksFirstGate.re(#"\b(?:we|we're|we've|we'll|our|us|she|she's|her|hers|they|they're|their|them)\b"#)
    static let possessive = SpeaksFirstGate.re(#"\b(?!(?:it|that|he|she|there|what|let|here|who|where|how|i|one)'s\b)[a-z]+'s\b(?!\s+(?:on|today|tomorrow|tonight|this|next|coming)\b)"#)
    static let relations = SpeaksFirstGate.re(#"\b(?:"# + MemoryRules.relation + #")s?\b"#)
    /// Grief and loss: code never opens these (her care rules leave them to him).
    static let grief = SpeaksFirstGate.re(#"\b(?:funeral|memorial|burial|wake|vigil|cremation|passed away|died|death|loss|grave)\b"#)

    /// THING from his words, or nil: a frame of his own, a cut of 1–4 lowercase words with a topic stem, and nothing
    /// in the whole text of another person (a name memory holds, a relation word, "<x>'s", she/they/we) or of grief or
    /// distress.
    public static func thing(_ text: String, people: [String] = []) -> String? {
        let clean = text.replacingOccurrences(of: "’", with: "'")
        if SpeaksFirstGate.found(others, clean) || SpeaksFirstGate.found(possessive, clean)
            || SpeaksFirstGate.found(relations, clean) || SpeaksFirstGate.found(grief, clean)
            || MemoryRules.distress.test(clean) { return nil }
        let lower = clean.lowercased()
        for name in people where !name.isEmpty {
            if SpeaksFirstGate.found(SpeaksFirstGate.re(#"\b"# + NSRegularExpression.escapedPattern(for: name.lowercased()) + #"\b"#), lower) {
                return nil
            }
        }
        for sentence in SpeaksFirstGate.sentences(clean) {
            let s = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
            let range = NSRange(s.startIndex..., in: s)
            for frame in frames {
                guard let m = frame.firstMatch(in: s, range: range), let r = Range(m.range(at: 1), in: s) else { continue }
                return cut(String(s[r]))
            }
        }
        return nil
    }

    /// 1–4 words up to a stop word or punctuation; a capitalised word or a digit in them: none (a name, a time).
    static func cut(_ rest: String) -> String? {
        var words: [String] = []
        for token in rest.split(whereSeparator: { $0 == " " }) {
            var word = String(token)
            var ends = false
            while let last = word.last, !(last.isLetter || last == "'" || last == "-") { word.removeLast(); ends = true }
            if word.isEmpty { break }
            if stopAt.contains(word.lowercased()) { break }
            if word.first?.isUppercase == true || word.contains(where: \.isNumber) { return nil }
            guard word.allSatisfy({ $0.isLetter || $0 == "-" || $0 == "'" }) else { return nil }
            words.append(word)
            if ends || words.count == 4 { break }
        }
        let thing = words.joined(separator: " ")
        guard !words.isEmpty, words.count <= 4, !MemoryRules.topic(thing).isEmpty else { return nil }
        return thing
    }

    // MARK: forms (closed, tone-neutral)

    static let forms: [SpeaksFirstKind: [SpeaksFirstRelation: [String]]] = [
        .morning: [
            .onTheDay: ["Good morning. Thinking of you today, with your THING.", "Morning. I'm thinking of you and your THING today."],
            .dayAfter: ["Good morning. How did your THING go?", "Good morning. How was your THING?"],
            .open: ["Good morning. How's your THING going?", "Morning. How is your THING going?"],
        ],
        .followUp: [
            .onTheDay: ["How did your THING go today?", "How was your THING today?"],
            .dayAfter: ["How did your THING go?", "How was your THING?"],
            .open: ["How's your THING going?", "How is your THING going?"],
        ],
    ]

    public static func line(_ kind: SpeaksFirstKind, _ relation: SpeaksFirstRelation, thing: String, seed: Int) -> String? {
        guard let options = forms[kind]?[relation], !options.isEmpty else { return nil }
        let form = options[((seed % options.count) + options.count) % options.count]
        return form.replacingOccurrences(of: "THING", with: thing)
    }

    // MARK: told, moved, the clock

    /// He moved or called it off: no line about it.
    static let moved = SpeaksFirstGate.re(#"\b(?:moved|cancell?ed|called off|postponed|rescheduled|pushed back|put off|not happening|isn'?t happening|won'?t happen|fell through|is off)\b"#)
    /// He told how it went (the first talk turn of his on or after its day).
    static let outcome = SpeaksFirstGate.re(#"\b(?:it went|it was|went (?:well|great|fine|okay|ok|alright|badly|really|so|pretty|terribly|smoothly|better|worse)|i got (?:it|the|in)|they (?:offered|hired|said yes|said no|picked|took)|i (?:passed|failed|won|lost|nailed it|made it|bombed)|didn'?t get (?:it|the|in)|got through it|all done|it'?s over|it'?s done|survived)\b"#)

    static func iso(_ at: Double, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: at))
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func shares(_ a: String, _ b: String) -> Bool { !MemoryRules.topic(a).intersection(MemoryRules.topic(b)).isEmpty }

    /// From when his words can tell it: its day, or the day after he said it (undated).
    static func start(_ source: SpeaksFirstSource, _ calendar: Calendar) -> String {
        if let on = source.eventOn, !on.isEmpty { return on }
        return MemoryDay.fromISO(iso(source.at, calendar)).map { $0.adding(days: 1).iso } ?? iso(source.at, calendar)
    }

    /// He told it: a talk turn of his on or after its start with one of its topic stems, or the first talk turn on or
    /// after its start with a closed outcome form. A false "told" only costs an ask: this leans that way.
    public static func told(_ source: SpeaksFirstSource, heard: [SpeaksFirstHeard], calendar: Calendar) -> Bool {
        let from = start(source, calendar)
        let after = heard.filter { $0.at > source.at && iso($0.at, calendar) >= from && !$0.text.isEmpty }.sorted { $0.at < $1.at }
        if after.contains(where: { shares($0.text, source.text) }) { return true }
        return after.first.map { SpeaksFirstGate.found(outcome, $0.text) } ?? false
    }

    /// He moved or called it off since he said it (a turn of his with a move word and one of its topic stems).
    public static func calledOff(_ source: SpeaksFirstSource, heard: [SpeaksFirstHeard]) -> Bool {
        heard.contains { $0.at > source.at && SpeaksFirstGate.found(moved, $0.text) && shares($0.text, source.text) }
    }

    /// The hour (0–24, fractional) his words put it at, `.some(nil)` when they give none, nil when they give one that
    /// is not clear (an evening, a bare "at 7"): the evening then asks nothing about it today.
    static func hour(_ text: String) -> Double?? {
        let t = text.lowercased()
        func m(_ p: String) -> [String]? {
            let re = SpeaksFirstGate.re(p)
            guard let r = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
            return (0..<r.numberOfRanges).map { Range(r.range(at: $0), in: t).map { String(t[$0]) } ?? "" }
        }
        if m(#"\b(?:tonight|this evening|in the evening|evening|dinner|after work|night)\b"#) != nil { return nil }
        if let g = m(#"\bat (\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)"#), let h = Double(g[1]) {
            let minutes = Double(g[2]) ?? 0
            let pm = g[3].hasPrefix("p")
            let hour = h == 12 ? (pm ? 12 : 0) : (pm ? h + 12 : h)
            return .some(hour + minutes / 60)
        }
        if let g = m(#"\bat (\d{1,2}):(\d{2})\b"#), let h = Double(g[1]), h >= 13 { return .some(h + (Double(g[2]) ?? 0) / 60) }
        if m(#"\d"#) != nil { return nil }  // a number we cannot read as a clear time
        if m(#"\b(?:noon|midday|lunch|lunchtime)\b"#) != nil { return .some(12) }
        if m(#"\bafternoon\b"#) != nil { return .some(15) }
        if m(#"\b(?:this morning|in the morning|morning|breakfast)\b"#) != nil { return .some(9) }
        return .some(nil)
    }

    /// The evening asks how it went today only when it gives no time, or its time is at least 2 h before the slot.
    public static func doneBy(_ text: String, slotHour: Double) -> Bool {
        guard let given = hour(text) else { return false }
        guard let h = given else { return true }
        return h + 2 <= slotHour
    }

    // MARK: the pick

    /// The one opener for a line of `kind` ringing at `ring`, or nil (then no line of hers). `dated`: facts and threads
    /// of his with a day; `open`: her memory's due undated thread; `asked`: things already asked (once each, ever).
    public static func pick(kind: SpeaksFirstKind, ring: Date, calendar: Calendar, dated: [SpeaksFirstSource],
                            open: SpeaksFirstSource?, heard: [SpeaksFirstHeard], asked: Set<String>, people: [String] = [],
                            seed: Int = 0) -> SpeaksFirstPick? {
        guard kind == .morning || kind == .followUp, let day = MemoryDay.fromISO(iso(ring.timeIntervalSince1970, calendar)) else { return nil }
        let parts = calendar.dateComponents([.hour, .minute], from: ring)
        let slotHour = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
        var seen = Set<String>()
        var candidates: [(SpeaksFirstRelation, SpeaksFirstSource)] = []
        let newest = dated.sorted { $0.at > $1.at }
        for (relation, on) in [(SpeaksFirstRelation.onTheDay, day.iso), (.dayAfter, day.adding(days: -1).iso)] {
            for s in newest where s.eventOn == on && !seen.contains(s.key) { seen.insert(s.key); candidates.append((relation, s)) }
        }
        if let open, open.eventOn == nil || open.eventOn == "", !seen.contains(open.key) { candidates.append((.open, open)) }
        for (relation, source) in candidates {
            let asks = !(kind == .morning && relation == .onTheDay)
            if asks && asked.contains(source.key) { continue }
            if kind == .followUp && relation == .onTheDay && !doneBy(source.text, slotHour: slotHour) { continue }
            if calledOff(source, heard: heard) || told(source, heard: heard, calendar: calendar) { continue }
            guard let thing = thing(source.text, people: people), let line = line(kind, relation, thing: thing, seed: seed) else { continue }
            return SpeaksFirstPick(source: source, thing: thing, relation: relation, line: line, asks: asks)
        }
        return nil
    }

    /// A pending line about `about` (said on `aboutOn`, if dated) goes when his new words tell it or call it off.
    public static func undone(about: String, aboutOn: String?, by words: String, at: Date, calendar: Calendar) -> Bool {
        if SpeaksFirstGate.found(moved, words) && shares(words, about) { return true }
        if let on = aboutOn, !on.isEmpty, iso(at.timeIntervalSince1970, calendar) < on { return false }
        return shares(words, about) || SpeaksFirstGate.found(outcome, words)
    }
}

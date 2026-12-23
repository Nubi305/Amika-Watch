import Foundation

// speaks-first, round 3 (the lead's ruling after phone-eval's rerun): the code decides, her words only dress it. What
// she may open with is one thing of theirs from her memory, read through a closed list of their own positive frames (D-431),
// and its relation to the ring day from a closed set. The line is a fixed, tone-neutral form in her voice with the
// thing's own words slotted in. No model text reaches a first word of hers: nothing is made up by construction, the
// rest is what her memory holds. Made-up words only in this file's comments and its tests.

/// How the thing stands to the day the line rings.
public enum SpeaksFirstRelation: String, Sendable, Equatable, CaseIterable {
    /// It is on the ring day: she thinks of them (a morning), or asks how it went (an evening, if its time has passed).
    case onTheDay = "on_the_day"
    /// It was the day before: she asks how it went, if they have not told her.
    case dayAfter = "day_after"
    /// An undated thing of theirs still going on, due by her memory's rules: she asks how it is going.
    case open
}

/// A thing of theirs her memory holds: a fact or thread (one key), its words, its day, when they said it.
public struct SpeaksFirstSource: Sendable, Equatable {
    public var key: String
    public var text: String
    public var eventOn: String?
    public var at: Double
    /// A row the learn call drew (round 4, the lead): never opened alone ("his" there is not to be trusted), read
    /// only to see whether the rows agree on its day.
    public var learned: Bool

    public init(key: String, text: String, eventOn: String?, at: Double, learned: Bool = false) {
        (self.key, self.text, self.eventOn, self.at, self.learned) = (key, text, eventOn, at, learned)
    }
}

/// One talk turn of theirs (their words and when), or a fact her memory holds (`key`; `said`: a row of their own words,
/// not one the learn call drew).
public struct SpeaksFirstHeard: Sendable, Equatable {
    public var text: String
    public var at: Double
    public var key: String?
    public var said: Bool

    public init(text: String, at: Double, key: String? = nil, said: Bool = false) {
        (self.text, self.at, self.key, self.said) = (text, at, key, said)
    }
}

/// What the code chose: the thing, how it stands, and the line.
public struct SpeaksFirstPick: Sendable, Equatable {
    public var source: SpeaksFirstSource
    public var thing: String
    public var relation: SpeaksFirstRelation
    public var line: String
    /// The line asks them something (once per thing, ever); a morning on the day only thinks of them.
    public var asks: Bool
    /// Whose it is was clear (a frame of theirs, or "my <relation>'s"): "your THING"; a row with no owner word: "the THING".
    public var owned: Bool = true
}

public enum SpeaksFirstOpening {
    // MARK: their frames (closed)

    /// What may come before a frame: a joining word, a when phrase.
    static let lead = #"^(?:(?:so|and|oh|well|also|just so you know),?\s+)?(?:(?:on \w+|this \w+|next \w+|tomorrow|today|tonight),?\s+)?"#
    /// Their own positive frames, first person, and the third-person mirror her mind stores. Group 1 is what follows.
    static let frames: [NSRegularExpression] = [
        lead + #"(?:i have|i've got|i have got|ive got) (?:a|an|my) (.+)$"#,
        lead + #"(?:i'm|i am|im) (?:having|taking|sitting|starting) (?:(?:a|an|my|the) )?(.+)$"#,
        lead + #"my (.+?) (?:is|'s) (?:on|today|tomorrow|tonight|this|next|coming)\b.*$"#,
        lead + #"(?:he has|he's got|he has got) (?:a|an|his) (.+)$"#,
        lead + #"(?:he's|he is) (?:having|taking|sitting|starting) (?:(?:a|an|his|the) )?(.+)$"#,
        lead + #"his (.+?) (?:is|'s) (?:on|today|tomorrow|tonight|this|next|coming)\b.*$"#,
        // Round 4 (phone-eval's table of the rows her memory really holds): their words cut, often with no subject.
        lead + #"(?:i |i've |ive |i have )?(?:got|have got) (?:a|an|my) (.+)$"#,
        lead + #"(?:i'm |im |i am )?(?:having|doing|taking|sitting|starting|attending) (?:(?:a|an|my|the) )?(.+)$"#,
        lead + #"my (.+?)(?:'s)? (?:on|today|tomorrow|tonight|this|next|coming)\b.*$"#,
        lead + #"his (.+?)(?:'s)? (?:on|today|tomorrow|tonight|this|next|coming)\b.*$"#,
        // Round 6: "have a job interview tomorrow" (no subject, as her memory keeps their words).
        lead + #"have (?:a|an|my) (.+)$"#,
        // Round 5: "going to the county fair sunday" (a verb after it stays silent: "going to see …" cuts nothing).
        lead + #"(?:i'm |im |i am )?going to (?:a|an|the|my) (.+)$"#,
        // Review-69 round 4: "I have book club on Friday", with no "a" of its own; never "I have to", "I have had".
        lead + #"(?:i have|i've got|i have got|ive got) (?!(?:a|an|my|the|to|had|been|got|no|not|never|always|just|already|some|any|his|her|their|\w+ed)\b)(.+)$"#,
    ].map { SpeaksFirstGate.re($0) }
    /// A dated row with no owner word at all ("interview on tuesday", "dentist appointment tomorrow"): the thing is its
    /// first words, up to the day. Only for a row her memory dated (round 4); a pronoun, a name or a verb first: none.
    static let bare = SpeaksFirstGate.re(#"^(?:(my)\s+|(?:a|an|the)\s+)?([a-z0-9][a-z0-9' -]*?)\s+(?:(?:is|'s)\s+)?(?:again\s+)?(?:on|at|this|next|today|tomorrow|tonight|monday|tuesday|wednesday|thursday|friday|saturday|sunday|in)\b.*$"#)

    /// Round 4: the one frame for another's thing, "my <relation>'s THING" (and the mirror "his <relation>'s"), the
    /// relation from her memory's closed list (MemoryRules.relation). Names stay out (D-431). Group 1: the relation,
    /// group 2: what follows.
    static let relationFrame = SpeaksFirstGate.re(lead + #"(?:my|his) ("# + MemoryRules.relation + #")'s (.+)$"#)

    /// THING ends at the first of these (a day, a preposition, a plan verb, a joining word, a pronoun or verb).
    static let stopAt: Set<String> = Set("""
        today tomorrow tonight yesterday monday tuesday wednesday \
        thursday friday saturday sunday this next last on at in with for to from by about after before during of as till until again starts off ahead back nothing something anything everything maybe planned \
        coming booked scheduled lined arranged set and but or so that which who because if when where i he she it you we \
        they is are was were will be been being soon later then there here my his her their our your up
        """.split(separator: " ").map(String.init))

    /// Round 7: a span's end ("until 9", "till tomorrow", "til noon") after a state: "on|off|in <one or two words>
    /// (mode)", or a state verb (set, keep, leave, stay, put, mute, silence, pause) earlier in the clause. By shape,
    /// never by device names.
    static let windowed = SpeaksFirstGate.re(#"(?:\b(?:on|off|in)\s+(?!(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|today|tomorrow|tonight|the|my|a|an)\b)(?:[a-z'-]+\s+){0,2}?(?:mode\s+)?|\b(?:set|sets|setting|keep|keeps|keeping|kept|leave|leaving|left|stay|stays|staying|stayed|put|putting|mute|muted|muting|silence|silenced|pause|paused|pausing|turned|switched)\b[^,;.!?]*?)(?:until|till|til|'til|untill)\s+(?:\d|noon|midnight|morning|tonight|tomorrow|later|the morning|monday|tuesday|wednesday|thursday|friday|saturday|sunday|next|this|lunch|dinner|bed)"#)
    static let clauseBreak = SpeaksFirstGate.re(#"\s*(?:[,;.!?]+|\s-\s|—|\band\b|\bbut\b|\bthen\b|\bso\b)\s*"#)

    /// The row with its windowed clauses taken out (nil when nothing is left); unchanged when it has none.
    static func withoutWindows(_ text: String) -> String? {
        guard SpeaksFirstGate.found(windowed, text.lowercased()) else { return text }
        let ns = text as NSString
        var parts: [String] = [], last = 0
        for m in clauseBreak.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            parts.append(ns.substring(with: NSRange(location: last, length: m.range.location - last)))
            last = m.range.location + m.range.length
        }
        parts.append(ns.substring(from: last))
        let kept = parts.map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !SpeaksFirstGate.found(windowed, $0.lowercased()) }
        return kept.isEmpty ? nil : kept.joined(separator: ". ")
    }

    /// Round 6 (b): not an event of theirs, closed. A quiet window or a "no" in front, her channel, a feeling.
    static let nonEvent = SpeaksFirstGate.re(#"(?:^|[.!?]\s*)(?:no|not|never|nothing|don'?t|do not|dont|stop|quiet|usually|always|every)\b|\b(?:pings?|notifications?|messages?|texts?|alerts?|buzz(?:es|ing)?|reminders?|quiet hours?|quiet time|do not disturb|dnd|another day|thinking about|tbh|lol|ugh|kinda|honestly|busy|free|maybe|might|idk)\b"#)

    /// How they feel about it, anywhere in the turn (review-69): "Scan on wednesday. Really scared about it" is a hard
    /// thing, and no cheerful fixed line of hers opens it.
    static let feeling = SpeaksFirstGate.re(#"\b(?:dread(?:ing|ed|s)?|nervous|nerves|excited|scared|scary|afraid|frightened|petrified|terrified|terrifying|anxious|anxiety|panic(?:king|ked)?|freak(?:ing|ed) out|stress(?:ed|ing|ful)?|worr(?:y|ied|ies|ying)|upset|crying|cried|sad|looking forward|feel(?:ing|s)?|felt)\b"#)

    /// Another person in it, or "we": not their own thing alone (v1 opens with none of these).
    static let others = SpeaksFirstGate.re(#"\b(?:we|we're|we've|we'll|our|us|she|she's|her|hers|they|they're|their|them)\b"#)
    static let possessive = SpeaksFirstGate.re(#"\b(?!(?:it|that|he|she|there|what|let|here|who|where|how|i|one)'s\b)[a-z]+'s\b(?!\s+(?:on|today|tomorrow|tonight|this|next|coming)\b)"#)
    /// Round 5: a relation word inside a closed compound names no one ("parent teacher meeting").
    static let compounds = SpeaksFirstGate.re(#"\b(?:parents?'? teachers?|doctors?'?s? (?:appointment|surgery|office|visit))\b"#)
    static let relations = SpeaksFirstGate.re(#"\b(?:"# + MemoryRules.relation + #")s?\b"#)
    /// Grief and loss: code never opens these (her care rules leave those to them).
    static let grief = SpeaksFirstGate.re(#"\b(?:funeral|memorial|burial|wake|vigil|cremation|passed away|died|death|loss|grave)\b"#)

    /// Whether a fact of theirs is of a kind she may open the day with: an everyday plan of theirs for that very day
    /// (`dated`), or one they said they look forward to (PlainPlan's allow-list, on the whole sentence), that touches nothing
    /// sore. Any other fact waits until they raise it (`raised`).
    static func opensWith(_ text: String, dated: Bool, care: CareSubjects = .none) -> Bool {
        // Theirs by its grammar, the rule her hands answer by (review-69 round 4): "My brother has a driving test today"
        // is no plan of theirs.
        PlainPlan.opens(text, dated: dated) && !HandsOwn.anothersRow(text, names: []) && !care.touchesPlan(text)
    }

    /// Whether `words` (theirs, this turn) bring up `text`: the subject itself, the very word. A shared name, relation or
    /// describing word is not it ("Dad jokes" is no word on losing him), nor a verb ("hearing the rain", "my phone died").
    /// Someone of theirs in both does it only when their words are grave too. Distress: never.
    static func raised(_ text: String, by words: String) -> Bool {
        guard !MemoryRules.distress.test(text) else { return false }
        func all(_ s: String) -> Set<String> {
            let plain = s.replacingOccurrences(of: "’", with: "'")
            return Set(CareSubjects.words(plain.replacingOccurrences(of: hearingIt, with: " ", options: [.regularExpression, .caseInsensitive])))
        }
        let shared = all(text).intersection(all(words))
        let names = namesIn(text).union(namesIn(words))
        func someone(_ w: String) -> Bool { CareSubjects.relations.contains(w) || MemoryRules.givenNames.contains(w) || names.contains(w) }
        if shared.contains(where: { $0.count > 2 && !someone($0) && !noSubject.contains($0) && !MemoryRules.stems($0).isSubset(of: ordinaryDayWords) }) { return true }
        let grave = CareSubjects.found(in: text), said = CareSubjects.found(in: words)
        return grave.contains { g in said.contains { !$0.isDisjoint(with: g) } }
    }

    /// "hearing the rain": no hearing.
    private static let hearingIt = #"\b(?:hearing|meeting|seeing|reading) (?=the|you|it|her|him|them|from|about|my|a )"#
    /// Capitalised inside the text: names.
    private static func namesIn(_ text: String) -> Set<String> {
        Set(text.split(separator: " ").filter { $0.first?.isUppercase == true }.dropFirst(text.first?.isUppercase == true ? 1 : 0).flatMap { CareSubjects.words(String($0)) })
    }
    /// Words that describe or do, and name nothing.
    static let noSubject = Set("""
        the and but for with not was were are has had have been being that this these those there here they them their she her his him you your our its who what when where why how which while
        last first new old big little small long short good bad nice great best worst lovely happy sad hard easy whole same other another much many more most very really just only even still again always never ever maybe some any every each both all lot lots bit way
        lost lose losing loses died dies die dying dead passed passes killed broke break broken left leave leaving hurt hurts gone miss missed missing missing hate hates love loves loved like likes liked want wants wanted need needs hope hopes
        look looks looking looked keep keeps kept make makes making made take takes taking took give gave put puts let lets tell told ask asked talk talked talking hear heard play plays playing played work works working worked call called calls calling come comes coming came went goes start started starts stop stopped end ended ends done did does doing try tried trying use used find found bring brought buy bought pay paid run runs running walk walking eat eating ate drink sit sat stand live lives living lived stay stayed moved move moving change changed open opened close closed
        because about after before since until over under into out off down back again away around through without can could will would should must may might cannot also then than too not yes yeah okay please thanks thank sorry funny jokes joke empty full early late soon ago later
        one two three four five six seven eight nine ten hundred years year days weeks months hours hour minutes minute times thing things stuff someone something anything nothing everything everyone people person place home house room
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    /// Said in any greeting: these raise nothing.
    static let ordinaryDayWords = MemoryRules.stems("""
        good morning hello hey today tomorrow tonight yesterday day night week weekend month year time now early late monday tuesday wednesday
        thursday friday saturday sunday january february march april may june july august september october november december
        say said feel think know going thing really see seeing get got have been sleep slept wake woke up
        """)

    /// THING from their words, or nil: a frame of their own, a cut of 1–4 lowercase words with a topic stem, and nothing
    /// in the whole text of another person (a name memory holds, a relation word, "<x>'s", she/they/we) or of grief or
    /// distress.
    public static func thing(_ text: String, people: [String] = [], dated: Bool = false) -> String? {
        reading(text, people: people, dated: dated).flatMap { $0.thing.isEmpty ? nil : $0.thing }
    }

    /// The thing, and whether its owner was clear (round 4: a bare row names none). Round 5: thing "" when only a part
    /// of it could be cut: she then names its day, not it. Review-69: her line stands on a locked screen, so the same
    /// goes for any thing that is not on the one everyday list (`everyday`, PlainPlan).
    public static func reading(_ text: String, people: [String] = [], dated: Bool = false) -> (thing: String, owned: Bool)? {
        cutOut(text, people: people, dated: dated).map { ($0.thing.isEmpty || everyday($0.thing) ? $0.thing : "", $0.owned) }
    }

    /// The thing as it was cut from their words, everyday or not: never said as it is.
    static func cutOut(_ text: String, people: [String] = [], dated: Bool = false) -> (thing: String, owned: Bool)? {
        // Round 7 (the lead, 2): a state held for a span ("<a setting> on <a state> until <a time>") is no event: its
        // clause goes, and the rest of the row (a real event beside it) is read as before.
        guard let clean = withoutWindows(text.replacingOccurrences(of: "’", with: "'")) else { return nil }
        if SpeaksFirstGate.found(others, clean) || SpeaksFirstGate.found(grief, clean) || MemoryRules.distress.test(clean) { return nil }
        // Round 6 (the lead, b): a sentence with no dated event of theirs is never a thing: a quiet window they state
        // ("no pings before nine"), a "no"/"not"/"never" thing, her own channel (pings, messages). Read in the row's
        // first sentence. A feeling about it is read in all of it (review-69).
        if SpeaksFirstGate.found(feeling, clean) { return nil }
        if SpeaksFirstGate.found(nonEvent, SpeaksFirstGate.sentences(clean).first ?? clean) { return nil }
        if SpeaksFirstGate.found(spansDays, clean.lowercased()) { return nil }  // her-sense: over days, no one day is its
        let lower = clean.lowercased()
        for name in people where !name.isEmpty {
            if SpeaksFirstGate.found(SpeaksFirstGate.re(#"\b"# + NSRegularExpression.escapedPattern(for: name.lowercased()) + #"\b"#), lower) {
                return nil
            }
        }
        // Round 4: "my <relation>'s THING", the one frame for another's thing; one relation word, no other possessive.
        let sentences = SpeaksFirstGate.sentences(clean).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        if sentences.count == 1, let s = sentences.first, s.components(separatedBy: "'s ").count == 2,
           let m = relationFrame.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
           let r1 = Range(m.range(at: 1), in: s), let r2 = Range(m.range(at: 2), in: s) {
            let relation = String(s[r1]).lowercased()
            let rest = String(s[r2])
            let tail = rest.replacingOccurrences(of: #"\s+(?:is|'s)\s+(?:on|today|tomorrow|tonight|this|next|coming)\b.*$"#, with: "",
                                                 options: [.regularExpression, .caseInsensitive])
            // Another's thing is named whole or not at all (round 5).
            guard !SpeaksFirstGate.found(relations, tail), case .whole(let cut)? = cut(tail) else { return nil }
            return (relation + "'s " + cut, true)
        }
        if SpeaksFirstGate.found(possessive, clean)
            || SpeaksFirstGate.found(relations, clean.replacingOccurrences(of: compounds.pattern, with: "", options: [.regularExpression, .caseInsensitive])) {
            return nil
        }
        for sentence in sentences {
            let s = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
            let range = NSRange(s.startIndex..., in: s)
            for frame in frames {
                guard let m = frame.firstMatch(in: s, range: range), let r = Range(m.range(at: 1), in: s) else { continue }
                return cut(String(s[r])).map { ($0.named, true) }
            }
        }
        // The bare row: one sentence, dated by her memory, lowercase from its first word.
        // The first sentence of the row (an aside may follow: phone-eval's shape A, "<Thing> <weekday>. <aside>"; or
        // shape B, "<thing> again <weekday>."). A capital first word that her memory's given-names list holds may be
        // a name: none.
        let firstWord = sentences.first?.split(separator: " ").first.map { String($0).trimmingCharacters(in: .punctuationCharacters) } ?? ""
        if dated, let s = sentences.first, !firstWord.isEmpty,
           firstWord.first?.isLowercase == true || !MemoryRules.givenNames.contains(MemoryRules.folded(firstWord.lowercased())) {
            // her-sense: a capital there may be a name's ("Wimbledon final friday"): only a plain word is written small.
            if firstWord.first?.isUppercase == true, !plainFirst.contains(firstWord.lowercased()), written[firstWord.lowercased()] == nil,
               !["my", "a", "an", "the"].contains(firstWord.lowercased()) { return nil }
            let lowered = written.values.contains(firstWord) ? s : s.prefix(1).lowercased() + s.dropFirst()
            let range = NSRange(lowered.startIndex..., in: lowered)
            if let m = bare.firstMatch(in: lowered, range: range), let r = Range(m.range(at: 2), in: lowered) {
                // Round 5: "my first shift at the cafe friday": "my" says whose it is.
                // Round 6: the cut reads on past the day words' first match, so it knows what followed the thing.
                return cut(String(lowered[r.lowerBound...])).map { ($0.named, m.range(at: 1).location != NSNotFound) }
            }
        }
        return nil
    }

    /// Round 4: a verb inside means a clause, not a thing ("the plumber comes to …"): the cut stays silent. Closed.
    static let verbs: Set<String> = Set("""
        come comes came go goes went arrive arrives arrived arriving visited begin begins began started ended finished \
        happen happens happened fixed get gets got wanted made take takes took do does did have has had see sees saw say \
        says said ran met drove fly flies flew played opened closed moved can could would should must may might \
        shall will isn't aren't wasn't don't doesn't didn't won't can't going coming getting having doing seeing leaving \
        need needs left spent paid lost slept catching closes opens closed start starts buzzed buzzes runs works
        """.split(separator: " ").map(String.init))
    /// An ordinal keeps its head noun: "first exam", or "first of four exams" (the count is kept with it).
    static let ordinals: Set<String> = ["first", "second", "third", "fourth", "fifth", "sixth", "final", "last"]
    static let counts: Set<String> = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "several", "many"]
    /// Round 5 (the lead): a thing may not end in these either (a determiner, a bare adjective): it is not whole.
    static let determiners: Set<String> = ["a", "an", "the", "some", "any", "each", "every", "no", "another", "other"]
    static let adjectives: Set<String> = Set("""
        big small little new old proper annual early late huge important special usual regular quick long short real \
        whole main good bad full half proper first-ever only same overnight
        """.split(separator: " ").map(String.init)).subtracting(["overnight"])

    /// Round 5: no longer stop words (a "quiz night" is a thing), but never a thing first or after a quality word.
    static let timeNouns: Set<String> = ["night", "evening", "morning", "afternoon", "week", "weekend", "month", "year"]
    static let qualities: Set<String> = Set("""
        long rough quiet lovely busy whole late early good bad free slow quick short hard tough nice great same big \
        lazy chill relaxed hectic crazy mad full packed easy sleepless fun weird strange lonely
        """.split(separator: " ").map(String.init))
    /// Round 6: words that stand for a thing without naming it.
    static let dayStart: Set<String> = ["on", "at", "in", "today", "tomorrow", "tonight", "this", "next", "monday", "tuesday",
                                         "wednesday", "thursday", "friday", "saturday", "sunday"]
    static let fillers: Set<String> = ["one", "ones", "time", "thing", "things", "bit", "lot", "lots", "go", "stuff", "them", "it"]
    static let upNouns: Set<String> = ["follow", "check", "catch", "warm", "make", "clean", "sign", "line", "set", "build", "pick"]

    /// What the cut gives: the whole thing, a part of it (named only by its day, round 5), or nothing to say.
    enum Cut: Equatable {
        case whole(String), partial
        /// The thing's words, or "" for a part (her no-thing forms).
        var named: String { if case .whole(let t) = self { return t } else { return "" } }
    }

    /// A number in a thing ("year 11 prom", "10k run", "30th birthday party"); a time ("3pm", "7:30") is not one.
    static let number = SpeaksFirstGate.re(#"^\d{1,3}(?:k|st|nd|rd|th)?$"#)

    /// A noun phrase of 1–4 words (5 with "of") up to a stop word or punctuation. A capitalised word, a time, a verb
    /// inside: none (a name, a clause: she stays silent). Round 5 (the lead), by a closed test, the thing is whole only
    /// when it does not end in an ordinal, a count or number, "of", a determiner or a bare adjective, the words after
    /// it were not "of …", and it was not cut short: otherwise it is a part, and she names only its day.
    static func cut(_ rest: String) -> Cut? {
        var words: [String] = []
        var tokens = rest.split(whereSeparator: { $0 == " " }).map(String.init)[...]
        var ofTaken = false
        var short = false
        var next: String?
        while let token = tokens.popFirst() {
            var word = token
            var ends = false
            while let last = word.last, !(last.isLetter || last.isNumber || last == "'" || last == "-") { word.removeLast(); ends = true }
            if word.isEmpty { break }
            let lower = word.lowercased()
            // "first of four exams", "last day of school": "of" after a word goes on to what it is of (once).
            if lower == "of", !ofTaken, !words.isEmpty {
                ofTaken = true
                words.append(lower)
                if ends { break }
                continue
            }
            // "follow up", "check up": a closed list of nouns that take "up".
            let takesUp = lower == "up" && words.last.map { upNouns.contains($0.lowercased()) } == true
            // Round 5 (the lead's look-alike check): a time word first is a time, not a thing ("a night in").
            if words.isEmpty && timeNouns.contains(lower) { next = lower; break }
            if stopAt.contains(lower) && !takesUp && !(words.isEmpty && ordinals.contains(lower)) { next = lower; break }
            if verbs.contains(lower) { return nil }
            if word.first?.isUppercase == true, written[lower] == nil { return nil }
            // her-sense: a clause of theirs, or an object after its verb, is no name of a thing.
            if SpeaksFirstGate.found(contraction, lower) || (innerDeterminers.contains(lower) && !words.isEmpty && words.last != "of") { return nil }
            if word.contains(where: \.isNumber) {
                guard SpeaksFirstGate.found(number, lower) else { return nil }
            } else {
                guard word.allSatisfy({ $0.isLetter || $0 == "-" || $0 == "'" }) else { return nil }
            }
            if words.count == (ofTaken ? 5 : 4) { short = true; break }
            words.append(word)
            if ends { break }
        }
        // Round 6: "library is closed …": a predicate, not a thing.
        if let n = next, ["is", "are", "was", "were"].contains(n),
           !(tokens.first.map { dayStart.contains($0.lowercased().trimmingCharacters(in: .punctuationCharacters)) } ?? false) { return nil }
        // Round 6: an ordinal-led thing with a phrase after it ("first day at the new job", "final fitting for the
        // dress") is named only whole: its day instead.
        let ordinalLed = words.first.map { ordinals.contains($0.lowercased()) } ?? false
        if ordinalLed, let n = next, ["at", "for", "with", "before", "after", "in", "to", "from"].contains(n) { short = true }
        // The stop word met right after "of" ("start of my new job"): the "of" phrase is cut short.
        if let last = words.last, last == "of", next != nil { short = true }
        guard !words.isEmpty, !MemoryRules.topic(words.joined(separator: " ")).isEmpty
                || words.contains(where: { ordinals.contains($0.lowercased()) }) else { return nil }
        let last = words.last!.lowercased()
        // A time word last after a quality word is a stretch of time ("quiet evening", "long week"), not a thing.
        let stretch = words.count >= 2 && timeNouns.contains(last) && qualities.contains(words[words.count - 2].lowercased())
        // Round 6 (c): a number or an ordinal alone is never the thing: a head word must be there that is none of
        // them, nor a filler ("one", "time", "bit").
        let headless = words.allSatisfy { w in
            let l = w.lowercased()
            return l == "of" || ordinals.contains(l) || counts.contains(l) || SpeaksFirstGate.found(number, l) || determiners.contains(l)
                || adjectives.contains(l) || timeNouns.contains(l) || fillers.contains(l)
        }
        if headless { return nil }  // round 6 (c): no head word, no event: silent
        let whole = !fillers.contains(last) && !stretch && !short && next != "of" && next != "up" && next != "before" && next != "after" && last != "of" && !ordinals.contains(last) && !counts.contains(last)
            && !SpeaksFirstGate.found(number, last) && !determiners.contains(last) && !adjectives.contains(last)
        let thing = spelled(words)
        if whole, !names(words) { return nil }  // her-sense: only what happens on a day is ever named
        guard whole, !MemoryRules.topic(thing).isEmpty else { return .partial }
        return .whole(thing)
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

    /// Round 4: the forms for a thing whose owner the row does not say: no "your".
    static let unowned: [SpeaksFirstKind: [SpeaksFirstRelation: [String]]] = [
        .morning: [
            .onTheDay: ["Good morning. Thinking of you today, with the THING.", "Good morning. Thinking of you today, with the THING."],
            .dayAfter: ["Good morning. How did the THING go?", "Good morning. How was the THING?"],
            .open: ["Good morning. How's the THING going?", "Morning. How is the THING going?"],
        ],
        .followUp: [
            .onTheDay: ["How did the THING go today?", "How was the THING today?"],
            .dayAfter: ["How did the THING go?", "How was the THING?"],
            .open: ["How's the THING going?", "How is the THING going?"],
        ],
    ]

    /// Round 5 (the lead): the forms for a thing only a part of which could be cut: its day, never a part of it. An
    /// undated thing has no day to name: none.
    static let noThing: [SpeaksFirstKind: [SpeaksFirstRelation: [String]]] = [
        .morning: [
            .onTheDay: ["Good morning. Thinking of you today.", "Morning. Thinking of you today."],
            .dayAfter: ["Good morning. How did DAY go?", "Good morning. How was DAY?"],
        ],
        .followUp: [
            .onTheDay: ["How did today go?", "How was today?"],
            .dayAfter: ["How did DAY go?", "How was DAY?"],
        ],
    ]

    /// The line: a fixed form with the thing's words, or (thing "") a no-thing form with its weekday (`day`, an
    /// ISO date) in English.
    public static func line(_ kind: SpeaksFirstKind, _ relation: SpeaksFirstRelation, thing: String, seed: Int,
                            owned: Bool = true, day: String? = nil) -> String? {
        let table = thing.isEmpty ? noThing : (owned ? forms : unowned)
        guard let options = table[kind]?[relation], !options.isEmpty else { return nil }
        let form = options[((seed % options.count) + options.count) % options.count]
        if thing.isEmpty {
            guard !form.contains("DAY") else {
                guard let day, let name = weekday(day) else { return nil }
                return form.replacingOccurrences(of: "DAY", with: name)
            }
            return form
        }
        return form.replacingOccurrences(of: "THING", with: thing)
    }

    /// One of her no-thing forms, whole, with a weekday for DAY (the gate's check, round 5).
    public static func noThingLine(_ text: String) -> Bool {
        let days = "(?:Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday)"
        let forms = noThing.values.flatMap { $0.values.flatMap { $0 } }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return forms.contains { form in
            let pattern = "^" + NSRegularExpression.escapedPattern(for: form).replacingOccurrences(of: "DAY", with: days) + "$"
            return t.range(of: pattern, options: .regularExpression) != nil
        }
    }

    /// The English weekday of an ISO date (ordinal 1, 0001-01-01, was a Monday: never the phone's settings).
    static func weekday(_ iso: String) -> String? {
        guard let d = MemoryDay.fromISO(iso) else { return nil }
        return ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][(d.ordinal - 1) % 7]
    }

    /// Things that happen once on a day: never asked "how's it going" (round 4: the open relation).
    static let oneOff = SpeaksFirstGate.re(#"\b(?:surgery|operation|procedure|scan|appointment|test|exam|interview|date|party|wedding|recital|match|game|presentation)\b"#)

    // MARK: told, moved, the clock

    /// They moved or called it off: no line about it.
    static let moved = SpeaksFirstGate.re(#"\b(?:moved|moving it|cancell?ed|cancell?ing|cancel(?:led)? it|called (?:it )?off|calling (?:it )?off|postponed|postponing|postpone it|rescheduled|rescheduling|pushed (?:it )?back|put (?:it )?off|delayed|scrapped|not happening|isn'?t happening|won'?t happen|fell through|(?:is|'s|was|are|'re) off|no longer on|not on anymore|not on any more|off now)\b"#)
    /// Round 4: the same with no word of the thing, closed forms whose subject is the thing itself ("it's off", "it
    /// got cancelled", "they called it off", "that's been moved"): read in their first talk turn after it, and in any
    /// later turn of theirs up to its day. A false read only costs a line.
    static let movedBare = SpeaksFirstGate.re(#"\b(?:(?:it|that|this)(?:'s| is| was| has been|'s been| got| has| had)? (?:(?:been|got|now|just|all) )?(?:off|cancell?ed|called off|postponed|moved|rescheduled|pushed back|put off|delayed|scrapped|not happening)|(?:they|we|i|she|he)(?:'ve| have| had)? (?:cancell?ed|called off|postponed|moved|rescheduled|pushed back|put off|scrapped|delayed) (?:it|that)|(?:they|we|i|she|he) (?:called|pushed|put) (?:it|that) (?:off|back)|(?:had|have|need) to cancel|(?:it|that) fell through|(?:it|that) won'?t (?:happen|be happening)|(?:it|that) (?:is|'s) not (?:on|happening|going ahead)|(?:it|that) (?:isn'?t|wasn'?t) (?:on|happening|going ahead)|(?:it|that) won'?t go ahead|not going ahead)\b"#)
    /// They told how it went (the first talk turn of theirs on or after its day).
    static let outcome = SpeaksFirstGate.re(#"\b(?:it went|it was|went (?:well|great|fine|okay|ok|alright|badly|really|so|pretty|terribly|smoothly|better|worse)|i got (?:it|the|in)|they (?:offered|hired|said yes|said no|picked|took)|i (?:passed|failed|won|lost|nailed it|made it|bombed)|didn'?t get (?:it|the|in)|got through it|all done|it'?s over|it'?s done|survived)\b"#)

    static func iso(_ at: Double, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: at))
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func shares(_ a: String, _ b: String) -> Bool { !MemoryRules.topic(a).intersection(MemoryRules.topic(b)).isEmpty }

    /// From when their words can tell it: its day, or the day after they said it (undated).
    static func start(_ source: SpeaksFirstSource, _ calendar: Calendar) -> String {
        if let on = source.eventOn, !on.isEmpty { return on }
        return MemoryDay.fromISO(iso(source.at, calendar)).map { $0.adding(days: 1).iso } ?? iso(source.at, calendar)
    }

    /// Round 5 (the lead): their later words, which settle it: their talk turns after it, and the "said" rows of their own
    /// words her memory holds under other keys (never the learned ones), oldest first.
    static func later(_ source: SpeaksFirstSource, heard: [SpeaksFirstHeard], notes: [SpeaksFirstHeard]) -> [SpeaksFirstHeard] {
        (heard + notes.filter { $0.said && $0.key != source.key })
            .filter { $0.at > source.at && !$0.text.isEmpty }.sorted { $0.at < $1.at }
    }

    /// A closed called-off form, with or without a word of the thing.
    static func off(_ text: String) -> Bool { SpeaksFirstGate.found(moved, text) || SpeaksFirstGate.found(movedBare, text) }

    /// They told it: a later word of theirs on or after its start with one of its topic stems, or the first one on or
    /// after its start with a closed outcome form. A false "told" only costs an ask: this leans that way.
    public static func told(_ source: SpeaksFirstSource, heard: [SpeaksFirstHeard], notes: [SpeaksFirstHeard] = [],
                            calendar: Calendar) -> Bool {
        let from = start(source, calendar)
        let after = later(source, heard: heard, notes: notes).filter { iso($0.at, calendar) >= from }
        if after.contains(where: { shares($0.text, source.text) }) { return true }
        return after.first.map { SpeaksFirstGate.found(outcome, $0.text) } ?? false
    }

    /// They moved or called it off since they said it: its own words say so; a later word of theirs (or any fact her memory
    /// holds, in `notes`) with a move word and one of its topic stems; a closed form whose subject is the thing itself
    /// in their first later word, or in one up to its day. Round 5 (the lead): any later word of theirs that names it and
    /// holds a called-off form; and for an ask (`asks`), any later word of theirs with a called-off form at all.
    public static func calledOff(_ source: SpeaksFirstSource, heard: [SpeaksFirstHeard], notes: [SpeaksFirstHeard] = [],
                                 calendar: Calendar? = nil, asks: Bool = false) -> Bool {
        // her-sense: finished, or not theirs to do any more, is as closed as called off; a move to the very day her
        // memory now has it on closes nothing.
        func here(_ h: SpeaksFirstHeard) -> Bool { calendar.map { movedHere(h.text, at: h.at, source, $0) } ?? false }
        if off(source.text) && !here(SpeaksFirstHeard(text: source.text, at: source.at)) { return true }
        let notes = notes.filter { !here($0) }
        let told = later(source, heard: heard, notes: notes)
        if ends(source, later: told) { return true }
        let later = told.filter { !here($0) }
        if later.contains(where: { off($0.text) && (asks || shares($0.text, source.text)) }) { return true }
        // Review-69 round 4: the one rule for a later word that changes it, the same as her hands' (HandsMemoryDoubt.swift).
        if let calendar, HandsDoubt.casts(on: source.text, at: source.at, eventOn: source.eventOn, later: later, calendar: calendar) { return true }
        if notes.contains(where: { $0.at >= source.at && $0.key != source.key && SpeaksFirstGate.found(moved, $0.text) && shares($0.text, source.text) }) { return true }
        if let first = later.first, SpeaksFirstGate.found(movedBare, first.text) { return true }
        if let on = source.eventOn, !on.isEmpty, let calendar {
            return later.contains { iso($0.at, calendar) <= on && SpeaksFirstGate.found(movedBare, $0.text) }
        }
        return false
    }

    /// The hour (0–24, fractional) their words put it at, `.some(nil)` when they give none, nil when they give one that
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

    // MARK: round 7 (the lead): time sanity

    /// How long a thing with no end in their words is taken to last (the went-ask waits for its start plus this).
    public static let defaultLength: TimeInterval = 2 * 3600

    /// The hour their words put its start at, the latest plausible when they are not clear: a clear clock time; an
    /// evening word or a number we cannot read as a clock time: 21:00; noon 12, afternoon 15, morning 9; none: 12.
    static func startHour(_ text: String) -> Double {
        let t = text.lowercased().replacingOccurrences(of: "’", with: "'")
        func m(_ p: String) -> [String]? {
            let re = SpeaksFirstGate.re(p)
            guard let r = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
            return (0..<r.numberOfRanges).map { Range(r.range(at: $0), in: t).map { String(t[$0]) } ?? "" }
        }
        if let g = m(#"\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)"#), let h = Double(g[1]), h <= 12 {
            let pm = g[3].hasPrefix("p")
            return (h == 12 ? (pm ? 12 : 0) : (pm ? h + 12 : h)) + (Double(g[2]) ?? 0) / 60
        }
        if let g = m(#"\b(\d{1,2}):(\d{2})\b"#), let h = Double(g[1]), h >= 13, h <= 23 { return h + (Double(g[2]) ?? 0) / 60 }
        if m(#"\b(?:tonight|evening|night|dinner|after work|late)\b"#) != nil || m(#"\d"#) != nil { return 21 }
        if m(#"\b(?:noon|midday|lunch|lunchtime)\b"#) != nil { return 12 }
        if m(#"\bafternoon\b"#) != nil { return 15 }
        if m(#"\b(?:morning|breakfast)\b"#) != nil { return 9 }
        return 12
    }

    /// The day it starts on: its row's day, or what their words make of the day they said them ("tonight", "today",
    /// "tomorrow"), whichever is later (a row her memory dated a day early never makes it look over).
    static func startDay(_ source: SpeaksFirstSource, _ calendar: Calendar) -> MemoryDay? {
        let saidDay = MemoryDay.fromISO(iso(source.at, calendar))
        var days: [MemoryDay] = []
        if let on = source.eventOn, let d = MemoryDay.fromISO(on) { days.append(d) }
        let t = source.text.lowercased()
        if let said = saidDay {
            if SpeaksFirstGate.found(SpeaksFirstGate.re(#"\b(?:tonight|today|this (?:morning|afternoon|evening))\b"#), t) { days.append(said) }
            if SpeaksFirstGate.found(SpeaksFirstGate.re(#"\btomorrow\b"#), t) { days.append(said.adding(days: 1)) }
        }
        return days.max()
    }

    /// When it ends by their words: its start (day and hour, the latest plausible) plus `defaultLength`.
    public static func end(of source: SpeaksFirstSource, calendar: Calendar) -> Date? {
        guard let day = startDay(source, calendar), let midnight = calendar.date(from: DateComponents(
            year: Int(day.iso.prefix(4)), month: Int(day.iso.dropFirst(5).prefix(2)), day: Int(day.iso.suffix(2)))) else { return nil }
        return midnight.addingTimeInterval(startHour(source.text) * 3600 + defaultLength)
    }

    /// Round 7, the hard gate: she asks how a thing went only once it has ended, by its words, at the slot's time.
    public static func ended(_ source: SpeaksFirstSource, by ring: Date, calendar: Calendar) -> Bool {
        guard let end = end(of: source, calendar: calendar) else { return false }
        return end <= ring
    }

    // MARK: the pick

    /// The mark a morning line about a thing on its own day leaves among the asked keys: it is no ask (the morning after
    /// may still ask how it went), only that day's one line about it.
    static func thoughtOfMark(_ text: String, on: String) -> String { "morning|\(on)|\(text)" }
    static func thoughtOf(_ mark: String, on: String) -> String? {
        let head = "morning|\(on)|"
        return mark.hasPrefix(head) ? String(mark.dropFirst(head.count)) : nil
    }

    /// The one opener for a line of `kind` ringing at `ring`, or nil (then no line of hers). `dated`: facts and threads
    /// of theirs with a day; `open`: her memory's due undated thread; `asked`: things already asked (once each, ever).
    public static func pick(kind: SpeaksFirstKind, ring: Date, calendar: Calendar, dated: [SpeaksFirstSource],
                            open: SpeaksFirstSource?, heard: [SpeaksFirstHeard], asked: Set<String>, people: [String] = [],
                            notes: [SpeaksFirstHeard] = [], seed: Int = 0, care: CareSubjects = .none) -> SpeaksFirstPick? {
        guard kind == .morning || kind == .followUp, let day = MemoryDay.fromISO(iso(ring.timeIntervalSince1970, calendar)) else { return nil }
        let parts = calendar.dateComponents([.hour, .minute], from: ring)
        let slotHour = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
        var seen = Set<String>()
        var candidates: [(SpeaksFirstRelation, SpeaksFirstSource)] = []
        // Round 6 (the lead, a): the thing comes only from the row that carries the day, its own noun phrase: the
        // oldest row of theirs on that day (not a learned one) that tells of it. A later row about it (a shared topic stem)
        // adds no thing and replaces none; a later word with no event in it reads as no thing (b).
        let carriers = dated.filter { !$0.learned }.sorted { $0.at < $1.at }
        for (relation, on) in [(SpeaksFirstRelation.onTheDay, day.iso), (.dayAfter, day.adding(days: -1).iso)] {
            var told: [SpeaksFirstSource] = []
            for s in carriers where s.eventOn == on {
                defer { told.append(s) }
                if seen.contains(s.key) || told.contains(where: { shares($0.text, s.text) }) { continue }
                seen.insert(s.key)
                candidates.append((relation, s))
            }
        }
        // `open`: an undated thread of theirs her memory says is due (its ongoing kinds: a court case, a move, a job hunt),
        // never a one-off whose "how's it going" would misfit before it has happened.
        if let open, open.eventOn == nil || open.eventOn == "", !seen.contains(open.key), !SpeaksFirstGate.found(oneOff, open.text) {
            candidates.append((.open, open))
        }
        // Round 4: one ask per thing, ever, across both slots: a thing her memory holds twice (a thread and a fact, two
        // keys) is one thing when the day is the same and a topic stem is shared.
        let all = dated + (open.map { [$0] } ?? [])
        let askedThings = all.filter { asked.contains($0.key) }
        func same(_ a: SpeaksFirstSource, _ b: SpeaksFirstSource) -> Bool {
            a.key == b.key || ((a.eventOn ?? "") == (b.eventOn ?? "") && shares(a.text, b.text))
        }
        // Round 4 (the lead): the rows that hold a day disagree about this thing's day (rules, thread, learned): silent.
        func disputed(_ c: SpeaksFirstSource) -> Bool {
            dated.contains { $0.key != c.key && !($0.eventOn ?? "").isEmpty && $0.eventOn != c.eventOn && shares($0.text, c.text) }
        }
        for (relation, source) in candidates {
            if source.learned || disputed(source) { continue }
            // Review-69: her memory may hold one sentence of the turn; what they felt was in the next one.
            if heard.contains(where: { SpeaksFirstGate.found(feeling, $0.text.replacingOccurrences(of: "’", with: "'")) && $0.text.contains(source.text) }) { continue }
            // One line about one thing a day: the morning of its day thought of them with it, so this evening asks nothing.
            if kind == .followUp && relation == .onTheDay, let on = source.eventOn,
               asked.contains(where: { thoughtOf($0, on: on).map { shares($0, source.text) } ?? false }) { continue }
            let asks = !(kind == .morning && relation == .onTheDay)
            if asks && (asked.contains(source.key) || askedThings.contains(where: { same($0, source) })) { continue }
            if kind == .followUp && relation == .onTheDay && !doneBy(source.text, slotHour: slotHour) { continue }
            // Round 7: never "how did it go" before it has ended (a dated thing; an undated one asks how it is going).
            if asks && relation != .open && !ended(source, by: ring, calendar: calendar) { continue }
            if calledOff(source, heard: heard, notes: notes, calendar: calendar, asks: asks)
                || told(source, heard: heard, notes: notes, calendar: calendar) { continue }
            // her-sense: moved to a later hour of this day: asked only once that has passed too.
            if asks, let move = (heard + notes).filter({ $0.at >= source.at && movedHere($0.text, at: $0.at, source, calendar) && shares($0.text, source.text) })
                .max(by: { $0.at < $1.at }) {
                let there = SpeaksFirstSource(key: source.key, text: move.text, eventOn: source.eventOn, at: move.at)
                if !ended(there, by: ring, calendar: calendar) { continue }
            }
            guard var read = reading(source.text, people: people, dated: !(source.eventOn ?? "").isEmpty) else { continue }
            // review-67: she names it only when it is an everyday plan and nothing sore; any other is its day alone.
            if care.touchesPlan(source.text) { read.thing = "" }
            guard let line = line(kind, relation, thing: read.thing, seed: seed, owned: read.owned, day: source.eventOn) else { continue }
            return SpeaksFirstPick(source: source, thing: read.thing, relation: relation, line: line, asks: asks, owned: read.owned)
        }
        return nil
    }

    /// A pending line about `about` (said on `aboutOn`, if dated) goes when their new words tell it or call it off.
    public static func undone(about: String, aboutOn: String?, by words: String, at: Date, calendar: Calendar) -> Bool {
        // Round 5: any called-off form takes a pending line back (for a wish a false read only costs a line).
        if off(words) { return true }
        // her-sense: finished before its day, or not doing it after all.
        if SpeaksFirstGate.found(quit, words) || (SpeaksFirstGate.found(over, words) && shares(words, about)) { return true }
        if let on = aboutOn, !on.isEmpty, iso(at.timeIntervalSince1970, calendar) < on { return false }
        return shares(words, about) || SpeaksFirstGate.found(outcome, words)
    }
}

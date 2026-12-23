import Foundation

// docs/briefs/her-sense.md part 1: before a hand says she can't see it, she says what they told her. "When is my
// dentist appointment?" with no calendar access is answered from their own words ("You told me on Monday: dentist
// appointment, Friday at 10am."), then that she can't see the calendar; "Who's Bram?" is answered from what they said
// of Bram, and a person or thing they told her about is never looked up on the web (HandsFacts keeps the public facts).
//
// Everything said here is code's, not her model's: their own sentences from her memory, quoted whole with when they
// said them, or the thing and the day of the plainest ones. A row a crisis verdict flagged, a row of distress or a low
// moment, and a row that reads like orders to an AI are never quoted. Nothing here leaves the iPhone. Made-up names only
// in the tests.

/// Their own words as her memory holds them, for the hands to answer from.
public struct HandsMemory: Sendable, Equatable {
    /// One row of their own words, oldest first.
    public struct Row: Sendable, Equatable {
        public var text: String
        public var at: Double
        public var eventOn: String?

        public init(text: String, at: Double, eventOn: String? = nil) {
            (self.text, self.at, self.eventOn) = (text, at, eventOn)
        }
    }

    /// Their words, quotable (see the head of the file), oldest first.
    public private(set) var rows: [Row]
    /// The people they told her about: the name and what they are to the person ("friend", "Noor's friend").
    public private(set) var people: [(name: String, relation: String)]
    /// Names her memory holds for what is theirs and is no person ("Biscuit": "cat").
    public private(set) var named: [String: String]
    /// Every text she holds, quotable or not: a name found only here is still theirs, and never sent to the web.
    var held: [String]
    /// Everything they said, in order, cut where one thing ends (HandsMemoryCalendar.swift): what a later word is read in.
    let mentions: [Mention]

    /// One message of theirs. `flagged`: by a crisis verdict; then never said back.
    public struct Turn: Sendable, Equatable {
        public var text: String
        public var at: Double
        public var flagged: Bool

        public init(text: String, at: Double, flagged: Bool = false) { (self.text, self.at, self.flagged) = (text, at, flagged) }
    }

    public static func == (a: HandsMemory, b: HandsMemory) -> Bool {
        a.rows == b.rows && a.named == b.named && a.held == b.held && a.mentions == b.mentions && a.people.map(\.name) == b.people.map(\.name)
            && a.people.map(\.relation) == b.people.map(\.relation)
    }

    public init(rows: [Row] = [], people: [(name: String, relation: String)] = [], named: [String: String] = [:],
                held: [String] = [], turns: [Turn] = []) {
        self.rows = rows.filter { Self.quotable($0.text) }.sorted { $0.at < $1.at }
        self.people = people
        self.named = named
        self.held = held + rows.map(\.text)
        self.mentions = Self.mentions(rows: self.rows, turns: turns.sorted { $0.at < $1.at })
    }

    /// What `store` holds now. nil when it cannot be read: the hands then answer as they did without it.
    public static func of(_ store: MemoryStore) -> HandsMemory? {
        guard let facts = try? store.facts(), let known = try? store.people(), let flagged = try? store.flaggedKeys(),
              let hard = try? store.flaggedTurns() else { return nil }
        // Their own words are the rules' rows (kind "said" under a life key); the rest are lines about them in the third
        // person, or rows her learn call drew: never quoted as theirs.
        let rows = facts.filter { $0.kind == "said" && $0.key.hasPrefix("life:") && !flagged.contains($0.key) }
            .map { Row(text: $0.text, at: $0.at, eventOn: $0.eventOn) }
        // The people map is keyed in small letters; the row holds the name as they wrote it.
        let written = Dictionary(facts.compactMap { f in f.person.map { ($0.lowercased(), $0) } }, uniquingKeysWith: { a, _ in a })
        let people = known.map { (name: written[$0.name.lowercased()] ?? $0.name, relation: $0.relation) }
        var named: [String: String] = [:]
        for f in facts where f.key.hasPrefix("named:") {
            guard let m = Self.calledRule.search(f.text), let what = m.group(1), let name = m.group(2) else { continue }
            named[name] = what
        }
        guard let turns = try? store.recentTurns(turnsRead) else { return nil }
        return HandsMemory(rows: rows, people: people, named: named, held: facts.map(\.text),
                           turns: turns.filter { $0.kind == "talk" }.map { Turn(text: $0.userText, at: $0.at, flagged: hard.contains($0.turnId)) })
    }

    /// How many of their newest turns are read for a later word on a thing.
    static let turnsRead = 400

    static let calledRule = HandsPattern(#"^(?:his|her|their) (.{2,30}?) (?:is|are) called ([^.]{1,40})\.?$"#)

    /// Whether a row may be said back: their statement, not a low moment, not words of harm, not orders to an AI.
    static func quotable(_ text: String) -> Bool {
        let t = MemoryRules.straight(text).trimmingCharacters(in: .whitespaces)
        return !t.isEmpty && !t.hasSuffix("?") && !MemoryRules.distress.test(t) && !MemoryRules.low.test(t)
            && !lowMoment.matches(t) && !grieves(t) && !CrisisBackstop.matches(t) && !CrisisBackstop.harmDetail(t) && !BrainSanitize.looksLikeOrders(t, t)
    }

    /// A death or a loss, by the pattern her own lines keep clear of ("I wake up at six" is no wake).
    static func grieves(_ text: String) -> Bool {
        SpeaksFirstGate.found(SpeaksFirstOpening.grief, text.replacingOccurrences(of: #"(?i)\bwake (?:up|at|me|him|her|them)\b"#, with: "", options: .regularExpression))
    }

    static let lowMoment = HandsPattern(#"\b(?:feel(?:ing|s)?|felt|been|i'm|i am) (?:\w+ ){0,3}(?:low|down|numb|empty|lost|alone|broken|useless|overwhelmed|a burden)\b"#)

    static var allPatternsCompile: Bool {
        [calledRule, lowMoment, whoAsked, countAsked, counted, was, goesOn, clockSaid, finished, settledOff, sharesWeek,
         unsure, takenBack, mistaken, parted, due, oneThing, openersCut, asks, hedged,
         pastOfTheirs, whenAsked, aboutThem, romance, work, home, anew, grown, HandsOwn.joints, HandsTold.said, HandsTold.known, HandsTold.who].allSatisfy { $0.regex != nil } && HandsDoubt.patterns.allSatisfy { $0.regex != nil }
    }

    // MARK: a person or a thing they told her about

    /// The name in a fact question that is theirs, as they wrote it, or nil when the question is about the public
    /// world. `ask`: what HandsFacts would look up. A single name counts once she holds it anywhere; a longer one only
    /// when she holds it whole ("Bram Oduya" is not their "Bram"). Asked for by "Wikipedia" by name, only a person or a
    /// pet of theirs is held back: a place they once named is theirs to look up when they say so.
    func theirs(_ text: String, ask: FactAsk) -> String? {
        let said = HandsFacts.said(text)
        let topic = ask.topic.lowercased()
        let byName = HandsFacts.named.matches(said.lowercased())
        let who = Self.whoAsked.matches(said)
        var names = Self.nameRuns(said).filter { topic.contains($0.lowercased()) || $0.lowercased().contains(topic) }
        if names.isEmpty {
            // Typed all in small letters: any word of the topic that is a name she holds.
            names = topic.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" && $0 != "-" }).map { Self.bare(String($0)) }
                .filter { t in isPersonOrPet(t) }
        }
        for name in names {
            if isPersonOrPet(name) { return name }
            let single = !name.contains(" ")
            if byName {
                if single, MemoryRules.givenNames.contains(MemoryRules.folded(name.lowercased())), holds(name, anywhere: true) { return name }
                continue
            }
            if holds(name, anywhere: who || !single) { return name }
        }
        return nil
    }

    static let whoAsked = HandsPattern(#"\bwho(?:'s|s| is| was| are| were)\b"#)

    private func isPersonOrPet(_ name: String) -> Bool {
        let n = name.lowercased()
        func hit(_ known: String) -> Bool {
            let k = known.lowercased()
            return k == n || (!n.contains(" ") && k.split(separator: " ").contains(Substring(n)))
        }
        return people.contains { hit($0.name) } || named.keys.contains(where: hit)
    }

    /// Whether any text she holds names it, capital as written. `anywhere` false: not only as a sentence's first word,
    /// where any word has a capital ("Love this song." does not make "Love" a thing of theirs).
    private func holds(_ name: String, anywhere: Bool) -> Bool {
        held.contains { text in
            let t = MemoryRules.straight(text)
            var from = t.startIndex
            while let r = t.range(of: name, range: from..<t.endIndex) {
                let before = r.lowerBound == t.startIndex ? nil : t[t.index(before: r.lowerBound)]
                let after = r.upperBound == t.endIndex ? nil : t[r.upperBound]
                let whole = before.map { !$0.isLetter && !$0.isNumber } ?? true && after.map { !$0.isLetter && !$0.isNumber } ?? true
                if whole {
                    let lead = t[..<r.lowerBound].trimmingCharacters(in: .whitespaces)
                    if anywhere || lead.last.map({ !".!?".contains($0) }) == true { return true }
                }
                from = r.upperBound
            }
            return false
        }
    }

    /// Runs of capitalized words, the question's own first word left out, with no possessive end.
    static func nameRuns(_ text: String) -> [String] {
        var runs: [String] = []
        var run: [String] = []
        func flush() { if !run.isEmpty { runs.append(run.joined(separator: " ")) }; run = [] }
        for (i, raw) in text.split(separator: " ").map(String.init).enumerated() {
            let word = raw.trimmingCharacters(in: CharacterSet(charactersIn: ",.;:!?\"()"))
            let clean = bare(word)
            guard let f = clean.first, f.isUppercase, !(i == 0 && opening.contains(clean.lowercased())), !opening.contains(clean.lowercased()) else {
                flush(); continue
            }
            run.append(clean)
            if clean != word || raw.last.map({ ",.;:!?".contains($0) }) == true { flush() }
        }
        flush()
        return runs
    }

    static let opening: Set<String> = ["who", "who's", "whos", "what", "what's", "whats", "how", "when", "where", "which", "tell", "do", "does", "did",
                                       "is", "are", "was", "were", "hey", "hi", "ok", "okay", "so", "amika", "please", "can", "could", "would", "will",
                                       "look", "search", "check", "i", "i'm", "the", "a", "an", "wikipedia", "quick", "um", "uh", "and"]

    /// "Imke's" is Imke.
    static func bare(_ word: String) -> String {
        let w = MemoryRules.straight(word)
        return w.lowercased().hasSuffix("'s") ? String(w.dropLast(2)) : w
    }

    /// Her line for a fact question about someone or something of theirs, or nil when it is the public world's.
    /// review-69 round 3: who someone is, is what they told her ("You told me Bram is your neighbour."), never a fact of
    /// now. Any later word on that one is said, with when, and she asks whether the rest still holds.
    func about(_ text: String, clock: HandsClock) -> String? {
        guard let ask = HandsFacts.ask(text), let name = theirs(text, ask: ask) else { return nil }
        let shown = display(name)
        // "She dumped me." right after a word on that one is about that one too.
        var told: [Int] = []
        for i in mentions.indices {
            if Self.has(mentions[i].text, name) { told.append(i); continue }
            if let l = told.last, mentions[i].turn <= mentions[l].turn + 2, mentions[i].turn > 0, Self.aboutThem.matches(mentions[i].text),
               mentions[(l + 1)..<i].allSatisfy({ !HandsOwn.names(someoneIn: $0.text, names: known, but: []) }) { told.append(i) }
        }
        let neutral = "You've told me about \(shown). Do you want to tell me more?"
        // A loss is never answered with who they were; a last word she does not say back is not passed over in silence.
        if held.contains(where: { Self.has($0, name) && Self.grieves($0) }) || told.contains(where: { Self.grieves(mentions[$0].text) }) { return neutral }
        guard let lastAt = told.last else {
            return role(name).map { "You told me \($0)." } ?? "You've mentioned \(shown), but I don't have more than that. Tell me about \(shown)?"
        }
        let last = mentions[lastAt]
        guard last.says else { return neutral }
        // Later words with no name in them that may change who they are ("I'm single again.", "My new boss is Idris.").
        let since = mentions[(lastAt + 1)...], what = MemoryRules.stems(role(name).map { String($0.dropFirst(name.count)) } ?? "").subtracting(["is", "your"])
        let ends = Self.endings(what), changed = since.contains { m in
            ends?.matches(m.text) == true || (!MemoryRules.stems(m.text).isDisjoint(with: what) && Self.anew.matches(m.text) && Self.nameRuns(m.text).allSatisfy { $0 != name })
        }
        let asked = detail(text, name: name)
        let gone = Self.parted.matches(MemoryRules.straight(last.text)) || Self.takesBack(last.text)
        if !asked.isEmpty {
            // A question about something of theirs: the newest words that say it, never a guess.
            guard let i = told.last(where: { !MemoryRules.stems(mentions[$0].text).isDisjoint(with: asked) }) else {
                return "You haven't told me that about \(shown). " + who(name, last: last, gone: gone, clock: clock)
            }
            let row = mentions[i]
            guard row.says else { return neutral }
            // The same detail said again with no name ("My mistake, two kids."): the newest is what she gives.
            if let again = mentions[(i + 1)...].last(where: { m in
                !Self.has(m.text, name) && (!MemoryRules.stems(m.text).isDisjoint(with: asked) || m.turn <= row.turn + 2 && Self.mistaken.matches(m.text))
                    && !HandsOwn.names(someoneIn: m.text, names: known, but: asked)
            }) { return again.says ? quote(again, clock: clock) + " Is that how it is now?" : neutral }
            let count = Self.countAsked.matches(text) && !Self.counted.matches(row.text) ? "You haven't told me how many. " : ""
            if row == last { return count + quote(row, clock: clock) }
            guard HandsDoubt.changes(last.text) || Self.grown.matches(last.text) || !MemoryRules.stems(last.text).isDisjoint(with: asked) else { return count + quote(row, clock: clock) }
            return count + quote(row, clock: clock) + " " + quote(last, clock: clock, again: true) + " Is the first still so?"
        }
        let line = who(name, last: last, gone: gone, clock: clock)
        return changed && !line.hasSuffix("?") ? line + " Is that still so?" : line
    }
    /// What ends it, by what they are to the person: said with no name in it ("I'm single again.").
    private static func endings(_ role: Set<String>) -> HandsPattern? {
        func any(_ words: String) -> Bool { !role.isDisjoint(with: MemoryRules.stems(words)) }
        if any("girlfriend boyfriend wife husband partner fiance fiancee") { return romance }
        if any("boss manager colleague coworker") { return work }
        return any("flatmate roommate housemate lodger landlord tenant") ? home : nil
    }
    static let romance = HandsPattern(#"\b(?:i'm|i am|we're|we|she|he|they) (?:\w+ )?(?:single|divorc\w*|broke (?:it off|up)|broken up|dumped|split(?: up)?|separated|left)\b"#)
    static let work = HandsPattern(#"\b(?:quit|resigned|got fired|was fired|laid off|left|lost|new) (?:my |the )?(?:job|work|company)\b|\bi (?:quit|resigned|got fired|was laid off)\b"#)
    static let home = HandsPattern(#"\b(?:i|we|she|he|they)(?:'ve|'s)? (?:just )?(?:moved out|moved house|got (?:a|my) new (?:flat|place|house|apartment))\b"#)
    /// "My new boss is Idris.", "My girlfriend left.": the word for what they are, changed.
    static let anew = HandsPattern(#"\b(?:new|ex|former|old|left|gone|no longer|any ?more|quit|don't have)\b"#)
    /// "Tamsin lives in Oslo now.", "Tamsin found her own place.": a change in their life that may end what they were.
    static let grown = HandsPattern(#"\b(?:now|these days|moved|left|packed|kicked|gone back|own place|new (?:flat|place|house|job|apartment)|cheated|ran away|rehomed|done with|dead to me|haven't heard|expecting|pregnant|another|baby)\b"#)

    /// Who they told her it is, from the last thing they said of that one.
    private func who(_ name: String, last: Mention, gone: Bool, clock: HandsClock) -> String {
        let said = quote(last, clock: clock)
        guard let role = role(name) else {
            // Round 5: one sentence kept twice (the row and its message) is said once.
            let first = mentions.first { Self.has($0.text, name) && $0.says }
            return first.map { Self.words($0.text) == Self.words(last.text) ? said : said + " " + quote($0, clock: clock, before: true) } ?? said
        }
        // The last word says itself what they are, or that they are not that any more: nothing older is said beside it.
        if states(last.text, name) {
            let more = MemoryRules.stems(last.text).subtracting(MemoryRules.stems(role)).subtracting(MemoryRules.stems("is my our named called still also"))
            return "You told me \(role)." + (more.isEmpty ? "" : " " + said)
        }
        if gone || saysWhat(last.text, name) { return said }
        // Something else about them changes nothing; a word that something changed brings the question.
        return said + " Before that you told me \(role)." + (HandsDoubt.changes(last.text) || Self.grown.matches(last.text) ? " Is that still so?" : "")
    }

    /// "Bram is my neighbour": their plain word for what someone is, and no other form of it.
    private func states(_ text: String, _ name: String) -> Bool {
        guard saysWhat(text, name), !Self.takesBack(text), !Self.parted.matches(MemoryRules.straight(text)) else { return false }
        let n = NSRegularExpression.escapedPattern(for: name)
        let plain = #"^(?:\w+ )?"# + n + #"(?: \w+)?(?:'s| is) (?:still |also )?(?:my|our) |^(?:my|our) (?:\w+ ){1,3}(?:is |is called |is named |called |named )"# + n + #"\b"#
        return SpeaksFirstGate.found(SpeaksFirstGate.re(plain), MemoryRules.straight(text)) && !Self.was.matches(text)
    }
    static let was = HandsPattern(#"\b(?:ex|former|(?:my|our) old|was|were|used to|stopped|no|not|never|until|till|before)\b|n't\b"#)

    static let countAsked = HandsPattern(#"\bhow many\b"#)
    /// A row that gives a count, or names them one by one ("Ada and Finn").
    static let counted = HandsPattern(#"\b(?:\d+|one|two|three|four|five|six|seven|eight|nine|ten|twins|triplets|only|no|(?-i:[A-Z][a-z]+) and (?-i:[A-Z][a-z]+))\b"#)
    /// Words of the question that name no detail.
    static let plainAsk = MemoryRules.stems("who what whats how many much old tall long big does do did have has had is are was were tell know about name called live")

    private func detail(_ text: String, name: String) -> Set<String> {
        MemoryRules.stems(text).subtracting(Self.plainAsk).subtracting(MemoryRules.stems(name)).subtracting(MemoryRules.stems(name + "'s"))
            .subtracting(["amika"])
    }

    /// "Mirela is your friend", "Biscuit is your cat", as they told her, or nil.
    private func role(_ name: String) -> String? {
        let n = name.lowercased()
        // "Wren is my cousin's girlfriend" does not make Wren the cousin.
        if let p = people.first(where: { $0.name.lowercased() == n }), !p.relation.contains("'"),
           mentions.contains(where: { Self.has($0.text, name) && Self.has($0.text.lowercased(), p.relation.lowercased() + "'s") }) { return nil }
        if let p = people.first(where: { $0.name.lowercased() == n || $0.name.lowercased().split(separator: " ").contains(Substring(n)) }) {
            return MemoryRules.straight(p.relation).contains("'") ? "\(p.name) is \(p.relation)" : "\(p.name) is your \(p.relation)"
        }
        return named.first { $0.key.lowercased() == n }.map { "\($0.key) is your \($0.value)" }
    }

    /// Whether a text about `name` holds the word for what they are to the person.
    private func saysWhat(_ text: String, _ name: String) -> Bool {
        let n = name.lowercased()
        let what = people.filter { $0.name.lowercased().split(separator: " ").contains(Substring(n)) || $0.name.lowercased() == n }.map(\.relation)
            + named.filter { $0.key.lowercased() == n }.map(\.value)
        return !Set(what.flatMap { MemoryRules.stems($0) }).isDisjoint(with: MemoryRules.stems(text))
    }

    static let parted = HandsPattern(#"\b(?:broke up|broken up|split up|divorced|separated|fell out|fallen out|used to be|not (?:friends|together|speaking)|aren't (?:friends|together|speaking)|left me|dumped|my ex)\b"#)

    private func display(_ name: String) -> String {
        people.first { $0.name.lowercased() == name.lowercased() }?.name ?? named.keys.first { $0.lowercased() == name.lowercased() } ?? name
    }

    static func has(_ text: String, _ name: String) -> Bool {
        SpeaksFirstGate.found(SpeaksFirstGate.re(#"(?<![\p{L}\p{N}])"# + NSRegularExpression.escapedPattern(for: name) + #"(?![\p{L}\p{N}])"#),
                              MemoryRules.straight(text))
    }

    // MARK: their own words, quoted

    /// At most this many characters of a row are said back.
    static let quoteLimit = 160
    static let goesOn = HandsPattern(#"^(?:he|she|they|it|his|her|their|that)\b"#)

    /// Their words on one line, cut with "…" when they are long: a cut is always seen.
    static func words(_ text: String) -> String {
        var out = MemoryRules.oneLine(MemoryRules.straight(text).replacingOccurrences(of: "\"", with: "'"), limit: 1200)
        if out.count > quoteLimit {
            let head = out.prefix(quoteLimit)
            out = (head.range(of: " ", options: .backwards).map { String(head[..<$0.lowerBound]) } ?? String(head)) + "…"
        }
        if let last = out.last, !".!?…".contains(last) { out += "." }
        return out
    }

    /// `You told me on Tuesday: "…"`: their words, and always when they said them.
    func quote(_ m: Mention, clock: HandsClock, again: Bool = false, before: Bool = false) -> String {
        (before ? "Before that, " + Self.when(m.at, clock: clock) + ": " : (again ? "You also told me " : "You told me ") + Self.when(m.at, clock: clock) + ": ")
            + "\"\(Self.words(m.text))\""
    }

    /// Their words shortened when the sentence is the plainest there is ("You told me on Tuesday: dentist, Friday at 3."),
    /// whole otherwise: a word left out may be the one that matters.
    func told(_ m: Mention, clock: HandsClock) -> String {
        guard let thing = HandsOwn.plainThing(m.text), let day = Self.day(m, clock: clock), !Self.due.matches(m.text),
              let on = Self.dayPhrase(day, clock: clock), let words = Self.dayAndTime(m.text, on.words) else { return quote(m, clock: clock) }
        return "You told me \(Self.when(m.at, clock: clock)): \(thing), " + (on.past ? "that was " : "") + words + "."
    }

    /// When they said it: "earlier today", "yesterday", "on Tuesday", "on March 1".
    static func when(_ at: Double, clock: HandsClock) -> String {
        let said = Date(timeIntervalSince1970: at)
        switch days(from: said, to: clock.now, clock: clock) {
        case ..<1: return "earlier today"
        case 1: return "yesterday"
        case 2...6: return "on " + clock.format(said, "EEEE")
        default: return "on " + clock.format(said, "MMMM d")
        }
    }

    static func days(from: Date, to: Date, clock: HandsClock) -> Int {
        let cal = clock.calendar
        return cal.dateComponents([.day], from: cal.startOfDay(for: from), to: cal.startOfDay(for: to)).day ?? 0
    }
}

extension MemoryStore {
    /// The facts that came from a turn a crisis verdict flagged: never said back, never raised (her-sense).
    public func flaggedKeys() throws -> Set<String> {
        lock.lock(); defer { lock.unlock() }
        return try flaggedFactKeys()
    }
}

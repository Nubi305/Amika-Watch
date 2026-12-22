import Foundation

// docs/briefs/her-sense.md part 1: before a hand says she can't see it, she says what they told her. "When is my
// dentist appointment?" with no calendar access is answered from their own words ("You told me Friday at 10am."), then
// that she can't see the calendar; "Who's Bram?" is answered from what they said of Bram, and a person or thing they
// told her about is never looked up on the web (HandsFacts keeps the public facts).
//
// Everything said here is code's, not her model's: their own sentences from her memory, quoted whole, or the day and
// the clock time one of them gives. A row a crisis verdict flagged, a row of distress or a low moment, and a row that
// reads like orders to an AI are never quoted. Nothing here leaves the iPhone. Made-up names only in the tests.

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
    /// Turns of theirs that take something back or close it ("I don't have the dentist any more."), whether or not her
    /// memory made a row of them: read only to keep an old row from being told as if it still held, never quoted.
    var against: [Row]

    public static func == (a: HandsMemory, b: HandsMemory) -> Bool {
        a.rows == b.rows && a.named == b.named && a.held == b.held && a.against == b.against && a.people.map(\.name) == b.people.map(\.name)
            && a.people.map(\.relation) == b.people.map(\.relation)
    }

    public init(rows: [Row] = [], people: [(name: String, relation: String)] = [], named: [String: String] = [:],
                held: [String] = [], against: [Row] = []) {
        self.rows = rows.filter { Self.quotable($0.text) }.sorted { $0.at < $1.at }
        self.people = people
        self.named = named
        self.held = held + rows.map(\.text)
        self.against = against.filter { Self.takesBack($0.text) || Self.closes($0.text) || Self.mistaken.matches(MemoryRules.straight($0.text)) }
            .sorted { $0.at < $1.at }
    }

    /// What `store` holds now. nil when it cannot be read: the hands then answer as they did without it.
    public static func of(_ store: MemoryStore) -> HandsMemory? {
        guard let facts = try? store.facts(), let known = try? store.people(), let flagged = try? store.flaggedKeys() else { return nil }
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
                           against: turns.filter { $0.kind == "talk" }.map { Row(text: $0.userText, at: $0.at) })
    }

    /// How many of their newest turns are read for a taking back.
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
        [calledRule, lowMoment, whoAsked, countAsked, counted, relativeDay, goesOn, clockSaid, finished, settledOff, sharesWeek,
         anothers, unsure, takenBack, mistaken, parted, due, oneThing].allSatisfy { $0.regex != nil }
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
    func about(_ text: String, clock: HandsClock) -> String? {
        guard let ask = HandsFacts.ask(text), let name = theirs(text, ask: ask) else { return nil }
        var naming = rows.filter { Self.has($0.text, name) }
        // Taken back in a turn her memory made no row of: nothing said before it is told.
        if let gone = against.last(where: { Self.has($0.text, name) && noLonger($0.text, name) }) { naming.removeAll { $0.at < gone.at } }
        // Review-69: what they said before "Bram isn't my neighbour any more" is not told as if it still were.
        if let i = naming.lastIndex(where: { noLonger($0.text, name) }) { naming.removeSubrange(..<i) }
        let asked = detail(text, name: name)
        let intro = introduction(name)
        if !asked.isEmpty {
            // A question about something of theirs: the newest row that says it, never a guess.
            if let row = naming.last(where: { !MemoryRules.stems($0.text).isDisjoint(with: asked) }) {
                let said = quote(row, clock: clock, naming: name)
                guard Self.countAsked.matches(text), !Self.counted.matches(row.text) else { return said }
                return "You haven't told me how many. " + said
            }
            let known = [intro, naming.last.map { quote($0, clock: clock, naming: name) }].compactMap { $0 }
            return (["You haven't told me that about \(display(name))."] + known).joined(separator: " ")
        }
        var out = intro.map { [$0] } ?? []
        if let first = naming.first {
            out.append(quote(first, clock: clock, naming: name))
            if let last = naming.last, last != first { out.append(quote(last, clock: clock, naming: name, again: true)) }
        }
        return out.isEmpty ? "You've mentioned \(display(name)), but I don't have more than that. Tell me about \(display(name))?"
            : out.joined(separator: " ")
    }

    static let countAsked = HandsPattern(#"\bhow many\b"#)
    /// A row that gives a count, or names them one by one ("Ada and Finn").
    static let counted = HandsPattern(#"\b(?:\d+|one|two|three|four|five|six|seven|eight|nine|ten|twins|triplets|only|no|(?-i:[A-Z][a-z]+) and (?-i:[A-Z][a-z]+))\b"#)
    /// Words of the question that name no detail.
    static let plainAsk = MemoryRules.stems("who what whats how many much old tall long big does do did have has had is are was were tell know about name called live")

    private func detail(_ text: String, name: String) -> Set<String> {
        MemoryRules.stems(text).subtracting(Self.plainAsk).subtracting(MemoryRules.stems(name)).subtracting(MemoryRules.stems(name + "'s"))
            .subtracting(["amika"])
    }

    /// "Mirela is your friend.", "Biscuit is your cat.", or nil.
    private func introduction(_ name: String) -> String? {
        let n = name.lowercased()
        // The newest text that says what they are to the person decides; a death is never answered with "is your".
        let naming = held.filter { Self.has($0, name) }
        let restated = rows.last { Self.has($0.text, name) && saysWhat($0.text, name) && !noLonger($0.text, name) }?.at ?? -.infinity
        if against.contains(where: { $0.at > restated && Self.has($0.text, name) && noLonger($0.text, name) }) { return nil }
        if naming.contains(where: Self.grieves) || rows.last(where: { Self.has($0.text, name) && saysWhat($0.text, name) }).map({ noLonger($0.text, name) })
            ?? naming.contains(where: { noLonger($0, name) }) { return nil }
        if let p = people.first(where: { $0.name.lowercased() == n || $0.name.lowercased().split(separator: " ").contains(Substring(n)) }) {
            return MemoryRules.straight(p.relation).contains("'") ? "\(p.name) is \(p.relation)." : "\(p.name) is your \(p.relation)."
        }
        if let pet = named.first(where: { $0.key.lowercased() == n }) { return "\(pet.key) is your \(pet.value)." }
        return nil
    }

    /// Whether a text about `name` gives what they are to the person, or says they are not that any more.
    private func saysWhat(_ text: String, _ name: String) -> Bool {
        let what = Set((people.filter { $0.name.lowercased() == name.lowercased() }.map(\.relation) + named.filter { $0.key.lowercased() == name.lowercased() }.map(\.value))
            .flatMap { MemoryRules.stems($0) })
        return !what.isDisjoint(with: MemoryRules.stems(text)) || Self.parted.matches(MemoryRules.straight(text))
    }

    private func noLonger(_ text: String, _ name: String) -> Bool {
        let t = MemoryRules.straight(text)
        return Self.parted.matches(t) || (Self.takesBack(t) && saysWhat(t, name))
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
    /// Words whose meaning moves with the day they were said: the line then says when they said it.
    static let relativeDay = HandsPattern(#"\b(?:today|tonight|tomorrow|yesterday|this|next|last|now|soon|later|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b"#)
    static let goesOn = HandsPattern(#"^(?:he|she|they|it|his|her|their|that)\b"#)

    /// Their words, up to two sentences: from the one that names `naming` on, or from the start.
    static func words(_ text: String, naming: String? = nil) -> String {
        let all = MemoryRules.sentences(MemoryRules.straight(text).replacingOccurrences(of: "\"", with: "'"))
        var start = 0
        if let naming, let i = all.firstIndex(where: { has($0, naming) }) { start = i }
        var out = all.indices.contains(start) ? all[start] : ""
        if naming == nil || all.indices.contains(start + 1) && goesOn.matches(all[start + 1]), all.indices.contains(start + 1),
           out.count + all[start + 1].count < quoteLimit {
            out += " " + all[start + 1]
        }
        if out.count > quoteLimit {
            let head = out.prefix(quoteLimit)
            out = (head.range(of: " ", options: .backwards).map { String(head[..<$0.lowerBound]) } ?? String(head)) + "…"
        }
        if let last = out.last, !".!?…".contains(last) { out += "." }
        return out
    }

    /// `You told me: "…"`, with when they said it if their words lean on the day.
    func quote(_ row: Row, clock: HandsClock, naming: String? = nil, again: Bool = false) -> String {
        let words = Self.words(row.text, naming: naming)
        guard Self.relativeDay.matches(words) else { return (again ? "And you told me: " : "You told me: ") + "\"\(words)\"" }
        let when: String
        switch Self.days(from: Date(timeIntervalSince1970: row.at), to: clock.now, clock: clock) {
        case ..<1: when = "Earlier today"
        case 1: when = "Yesterday"
        case 2...6: when = "On " + clock.format(Date(timeIntervalSince1970: row.at), "EEEE")
        default: when = "On " + clock.format(Date(timeIntervalSince1970: row.at), "MMMM d")
        }
        return "\(when) you told me: \"\(words)\""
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

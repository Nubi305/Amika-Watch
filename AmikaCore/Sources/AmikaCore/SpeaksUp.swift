import Foundation

// speaks-up (docs/briefs/speaks-up.md, D-27851): she speaks first about what the person told her. This file is the pure
// part, tested on Linux: what she may speak about at a ring (`pick`), the frame her mind writes inside (`instruction`),
// the check every written line passes (`check`), and the fixed plain line that stands in when her line fails (`fixed`).
//
// What is different from the first attempt (D-2233, F-speaks-first-07, F-rules-01): no code cuts a "thing" out of the
// person's free talk. The thing is their kept sentence, whole: her mind reads it whole and writes one sentence; the check
// holds her sentence to their words (every content word of hers is theirs or a plain warm word); the fixed line quotes
// their sentence, or names only its day. Whether a later word of theirs changed the thing is asked of her mind as a
// one-word question (`standing`), after the closed word rules that exist: either one saying no keeps her silent.

/// What a first word of hers is about.
public enum SpeaksUpTopic: String, Codable, Sendable, CaseIterable {
    /// The morning of a dated thing they told her.
    case today
    /// The evening before one that weighs on them.
    case eve
    /// How it went, only after it has ended.
    case went
    /// Something they said they want, like or are learning, picked up again after some days.
    case interest
    /// A person of theirs with news.
    case person
    /// A light hello after two days without a word from them, once.
    case hello
}

/// What the code chose for a ring: the topic and their kept sentence. No words of hers yet.
public struct SpeaksUpPick: Sendable, Equatable {
    public var topic: SpeaksUpTopic
    /// Their kept sentence and its day; nil for a hello.
    public var source: SpeaksFirstSource?
    /// When the thing is another person's: their name as her memory holds it, or the relation ("sister").
    public var owner: String?
    /// A sore subject (CareSubjects, grief): named by its day only, never by its words, and never asked about.
    public var sore: Bool
    /// They were not sure of it themselves ("I might have…", "not sure yet"): never said as a fact. On its morning she
    /// asks, in a fixed line around their own sentence; nothing else of hers is about it.
    public var unsure = false
    /// The day words her line may hold for this ring ("today", "tomorrow", "yesterday", a weekday).
    public var dayWord: String

    public init(topic: SpeaksUpTopic, source: SpeaksFirstSource?, owner: String? = nil, sore: Bool = false, dayWord: String = "") {
        (self.topic, self.source, self.owner, self.sore, self.dayWord) = (topic, source, owner, sore, dayWord)
    }

    /// She asks (a question), or wishes (none).
    public var asks: Bool { topic == .went || topic == .interest || topic == .person }
}

/// What the ledger knows that the pick needs (SpeaksFirstLedger.speaksUp).
public struct SpeaksUpPast: Sendable, Equatable {
    /// Things asked about, ever (went, interest, person: once each).
    public var asked: Set<String> = []
    /// Per thing's key, the local days a line of hers about it rang or is booked.
    public var spoken: [String: [String]] = [:]
    /// The last word of theirs a hello was sent for.
    public var helloFor: Double?
    /// The local days a pick-up (interest, person) rang or is booked.
    public var pickUpDays: [String] = []
    /// Turns the crisis screen flagged, by time: nothing said near one is spoken of.
    public var flags: [Double] = []

    public init() {}
}

public enum SpeaksUp {
    /// Words of distress or a low line within this long before the ring: nothing of hers (the rule that exists, wider).
    public static let lowFor: TimeInterval = 72 * 3600
    /// A hello after this long without a word of theirs.
    public static let helloAfter: TimeInterval = 48 * 3600
    /// An interest is picked up again this many days after they last spoke of it; a person's news after this many.
    public static let interestAfterDays = 3
    public static let personAfterDays = 2
    /// A person's dated thing is asked about up to this many days after its day; how a thing of theirs went, up to 2.
    public static let personWithinDays = 7
    public static let wentWithinDays = 2
    /// Nothing said within this long of a flagged turn is spoken of.
    public static let flagWindow: TimeInterval = 30 * 60
    /// Said within `flagWindow` of a flagged turn: part of that talk, never hers to bring up.
    public static func nearFlag(_ at: Double, _ flags: [Double]) -> Bool { flags.contains { abs($0 - at) <= flagWindow } }
    /// Their sentence is quoted in a fixed line only up to this many characters.
    public static let quoteLimit = 84
    /// Her mind is asked for a line at most this many times before the fixed line stands in.
    public static let tries = 2

    static func re(_ p: String) -> NSRegularExpression { SpeaksFirstGate.re(p) }
    static func found(_ r: NSRegularExpression, _ t: String) -> Bool { SpeaksFirstGate.found(r, t.replacingOccurrences(of: "’", with: "'")) }

    // MARK: reading their sentence (closed lists; a miss costs a line, never a wrong one)

    /// It weighs on them: the evening before gets a line.
    static let feeling = re(#"\b(?:nervous|anxious|worried|worrying|scared|dreading|dread|terrified|stress(?:ed|ing)?|freaking|panicking|excited|can'?t wait|cannot wait|looking forward|big day|important|huge|finally|butterflies|hope i|wish me luck)\b"#)
    /// Something they want, like or are learning.
    static let interest = re(#"\b(?:i(?:'ve| have)? (?:just |recently |finally )?(?:started|taken up|took up|begun|got into|gotten into|picked up|joined) |i(?:'m| am)? (?:thinking (?:of|about)|planning (?:to|on)|hoping to|trying to (?:learn|get|read|write|cook|run|build|make|play|draw|paint)|learning|teaching myself|getting into|saving (?:up )?for|training for|working on)|i (?:want|wanna|would love|'d love|'d like|would like) to (?:learn|try|start|take up|pick up|get into|get back into|visit|read|write|run|build|make|see|travel|cook|play|grow|paint|draw|knit|bake|climb|swim|study)|i(?:'ve| have) (?:always wanted to|been (?:learning|meaning to|wanting to|getting into|practicing|practising|working on|reading|training for|teaching myself))|i (?:just |recently |finally )?(?:started|took up|picked up|signed up for|joined) |i (?:really |absolutely |just )?(?:love|like|enjoy|adore) |my (?:favou?rite|new hobby|goal|dream) |i(?:'m| am) (?:really |so |very |totally )?into )"#)
    /// Not one: a "don't", a thing of the past, a person loved (theirs, not a pastime).
    static let notInterest = re(#"\b(?:don'?t|do not|didn'?t|never|no longer|not anymore|not any more|used to|stopped|quit|gave up|hate|can'?t stand|i (?:really |just )?(?:love|like|adore) (?:you|him|her|them|my (?:"# + MemoryRules.relation + #")))\b"#)
    /// News of a person of theirs.
    static let news = re(#"\b(?:start(?:s|ed|ing)|got|gets|getting|just|moved|moving|is having|had|having|expecting|engaged|married|new job|promoted|graduat\w+|passed|won|opened|opening|bought|adopted|retir\w+|accepted|pregnant|born|begins?|began|launch\w*|first (?:day|week))\b"#)
    /// It runs over days: when it ends is not in their words, so "how did it go" is never asked.
    static let range = re(#"\b(?:all week|all weekend|whole week|the week|for (?:a|two|three|four|five|six|a few|a couple of|several|\d+) (?:days?|weeks?|nights?)|until|till|through|thru|from \w+ to \w+|\w+day to \w+day|\w+day (?:-|–|—) ?\w+day|week ?long|over the weekend|this week|next week|every day)\b"#)
    static let firstPerson: Set<String> = ["i", "i'm", "im", "i've", "i'll", "i'd", "we", "we're", "we've", "we'll", "we'd"]
    static let leads: Set<String> = ["so", "oh", "and", "also", "well", "btw", "anyway", "ok", "okay", "hey", "apparently", "today", "tomorrow", "tonight", "yeah"]
    static let relationWords: Set<String> = Set(MemoryRules.relation.replacingOccurrences(of: "\\ ", with: "_").split(separator: "|").map { String($0).replacingOccurrences(of: "_", with: " ") })
    static let relationAdjectives: Set<String> = ["little", "big", "older", "younger", "old", "new", "lovely", "best", "dear", "good", "close"]

    static func tokens(_ text: String) -> [String] {
        text.lowercased().replacingOccurrences(of: "’", with: "'")
            .split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "'") }).map(String.init)
    }

    /// Whose thing it is when not their own: a person her memory holds, or a relation of theirs, standing as the
    /// sentence's subject ("my friend Leo starts…", "Leo starts…", "my sister has…"). nil: their own (also "dinner with
    /// Leo", "I'm seeing my sister"). The name as her memory holds it, else the relation.
    public static func owner(of text: String, people: [String]) -> String? {
        // someone coming to them ("my mum visits on Saturday") is a day of their own: she may ask how it went
        if found(comesToThem, text) { return nil }
        var words = tokens(text)
        while let first = words.first, leads.contains(first) { words.removeFirst() }
        if words.first == "on", words.count > 2 { words.removeFirst(2) }
        guard !words.isEmpty else { return nil }
        let names = Dictionary(people.map { ($0.lowercased(), $0) }, uniquingKeysWith: { a, _ in a })
        func name(_ w: String) -> String? { names[w] ?? names[w.replacingOccurrences(of: "'s", with: "")] }
        if let n = name(words[0]) { return follows(words, 1) ? n : nil }
        guard words[0] == "my" else { return nil }
        var i = 1
        while i < words.count, relationAdjectives.contains(words[i]) { i += 1 }
        guard i < words.count else { return nil }
        let bare = words[i].replacingOccurrences(of: "'s", with: "")
        let two = i + 1 < words.count ? bare + " " + words[i + 1].replacingOccurrences(of: "'s", with: "") : ""
        let relation = relationWords.contains(two) ? two : relationWords.contains(bare) ? bare : nil
        guard let relation else { return nil }
        let next = i + (relation == two ? 2 : 1)
        if next < words.count, let n = name(words[next]) { return follows(words, next + 1) ? n : nil }
        return follows(words, next) ? relation : nil
    }

    /// Their own doubt about a thing, in its sentence (closed, wide: a match costs a wish and gives a question).
    static let notSure = re(#"\b(?:might|maybe|perhaps|possibly|probably|not sure|unsure|not certain|not confirmed|not decided|undecided|haven'?t decided|don'?t know (?:if|whether|yet|when)|dunno|may (?:have|be|go|need|get)|could be|if (?:i|we|it|they|he|she|the|my|all)\b|unless|depends|we'?ll see|tbc|tbd|hopefully|supposed to|meant to|i think|think (?:i|we|it)|in theory|tentative\w*|pencil\w*)\b"#)
    static let comesToThem = re(#"\b(?:visits?|visiting|(?:is |are |'s )?coming (?:over|round|around|to stay|to visit|to see (?:me|us)|home)|comes (?:over|round|to stay|to visit|home)|stay(?:s|ing) with (?:me|us))\b"#)

    /// The subject is theirs alone: not "Leo and I", not "my sister and I".
    private static func follows(_ words: [String], _ i: Int) -> Bool {
        guard i < words.count else { return false }
        return !(words[i] == "and" && i + 1 < words.count && (firstPerson.contains(words[i + 1]) || words[i + 1] == "me"))
    }

    /// The words that are the thing itself: their sentence's content stems without the day, the feeling and the owner.
    public static func thingStems(_ text: String, owner: String? = nil) -> Set<String> {
        var out = MemoryRules.topic(text).subtracting(plain)
        if let owner { out.subtract(MemoryRules.stems(owner)) }
        // "the final", "my finals": the noun is the thing ("finally" is only a feeling word, and shares its stem)
        let words = tokens(text)
        if words.contains("final") || words.contains("finals") { out.formUnion(MemoryRules.stems("final")) }
        return out
    }

    static let plain = MemoryRules.stems("""
        nervous anxious worried worrying scared dreading dread terrified stressed stress freaking panicking excited wait \
        looking forward important huge finally feel feeling felt bit quite pretty super honestly actually guess maybe \
        probably hope hoping wish luck friend start starts started starting got have having had first next coming \
        thinking planning trying learning love like enjoy want wanted always been meaning
        """)

    // MARK: the pick

    /// A sore subject: a fixed day-only line on its morning, and nothing else about it.
    static func sore(_ text: String, care: CareSubjects) -> Bool {
        care.touches(text) || found(SpeaksFirstOpening.grief, text) || !CareSubjects.found(in: text).isEmpty
    }

    static func day(_ iso: String, _ add: Int) -> String { MemoryDay.fromISO(iso).map { $0.adding(days: add).iso } ?? iso }
    static func daysBetween(_ a: String, _ b: String) -> Int {
        guard let x = MemoryDay.fromISO(a), let y = MemoryDay.fromISO(b) else { return 0 }
        return y.ordinal - x.ordinal
    }

    /// Words of distress, or a low line, in their talk within `lowFor` before the ring: nothing of hers.
    public static func low(_ heard: [SpeaksFirstHeard], ring: Date) -> Bool {
        let from = ring.timeIntervalSince1970 - lowFor
        return heard.contains { $0.at >= from && (MemoryRules.distress.test($0.text) || MemoryRules.low.test($0.text)) }
    }

    /// Letters and digits only, lower case, single spaces: how a kept sentence is matched to what they said.
    static func fold(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: "’", with: "'")
            .split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "'") }).joined(separator: " ")
    }

    /// The kept sentence is the person's own: a turn of theirs holds it word for word, or her memory's own rules kept it
    /// as said by them (`own`: the facts of kind "said"). A paraphrase ("He has ...") is neither, and is never named or
    /// quoted (the thing in their own words, or not at all).
    static func theirs(_ text: String, talk: [String]) -> Bool {
        let want = fold(text)
        return !want.isEmpty && talk.contains { $0.contains(want) }
    }

    /// The candidates for a line of `kind` ringing at `ring`, best first: what the closed rules allow. The writer asks
    /// her mind whether each still stands (`standing`) and takes the first that does.
    /// `dated`: their sentences with a day (never a learned paraphrase); `said`: their kept sentences with none;
    /// `heard`: their talk turns, oldest first; `notes`: the facts her memory holds (for the called-off read).
    public static func candidates(kind: SpeaksFirstKind, ring: Date, calendar: Calendar, dated: [SpeaksFirstSource],
                                  said: [SpeaksFirstSource] = [], heard: [SpeaksFirstHeard], notes: [SpeaksFirstHeard] = [],
                                  people: [String] = [], care: CareSubjects = .none, past: SpeaksUpPast = SpeaksUpPast(),
                                  flaggedKeys: Set<String> = [], own: [String] = []) -> [SpeaksUpPick] {
        guard kind == .morning || kind == .followUp else { return [] }
        let ringDay = SpeaksFirstOpening.iso(ring.timeIntervalSince1970, calendar)
        if low(heard, ring: ring) { return [] }
        func nearFlag(_ at: Double) -> Bool { Self.nearFlag(at, past.flags) }
        let talk = (heard.map(\.text) + own).map(fold)
        func usable(_ s: SpeaksFirstSource) -> Bool {
            !s.learned && !flaggedKeys.contains(s.key) && !nearFlag(s.at) && !s.text.contains("?") && s.text.count <= 200
                && theirs(s.text, talk: talk)
        }
        func spokenToday(_ s: SpeaksFirstSource) -> Bool {
            past.spoken.contains { key, days in
                days.contains(ringDay) && (key == s.key || dated.contains { $0.key == key && same($0, s) })
            }
        }
        func askedBefore(_ s: SpeaksFirstSource) -> Bool {
            past.asked.contains(s.key) || dated.contains { past.asked.contains($0.key) && same($0, s) }
        }
        // the rows that hold a day disagree about this thing's day: silent (round 4's rule)
        func disputed(_ s: SpeaksFirstSource) -> Bool {
            dated.contains { $0.key != s.key && !($0.eventOn ?? "").isEmpty && $0.eventOn != s.eventOn && SpeaksFirstOpening.shares($0.text, s.text) }
        }
        var out: [SpeaksUpPick] = []
        var seen: [SpeaksFirstSource] = []
        // one thing held twice (a thread and a fact, a second telling) is one thing: the oldest row carries it
        let carriers = dated.filter(usable).sorted { $0.at < $1.at }.filter { s in
            defer { seen.append(s) }
            return !seen.contains { same($0, s) }
        }
        for s in carriers {
            guard let on = s.eventOn, !on.isEmpty, !disputed(s), !spokenToday(s) else { continue }
            let gap = daysBetween(on, ringDay)  // days since its day
            let owner = owner(of: s.text, people: people)
            let sore = sore(s.text, care: care)
            let off = SpeaksFirstOpening.calledOff(s, heard: heard, notes: notes, calendar: calendar, asks: gap >= 0 && kind == .followUp)
            let told = SpeaksFirstOpening.told(s, heard: heard, notes: notes, calendar: calendar)
            if off || told { continue }
            if found(notSure, s.text) {
                // asked about on its morning (only when their sentence can be quoted whole), else left
                if kind == .morning && gap == 0 && !sore && quote(s.text) != nil {
                    var pick = SpeaksUpPick(topic: .today, source: s, owner: owner, dayWord: "today")
                    pick.unsure = true
                    out.append(pick)
                }
                continue
            }
            if kind == .morning && gap == 0 {
                out.append(SpeaksUpPick(topic: .today, source: s, owner: owner, sore: sore, dayWord: "today"))
            } else if kind == .followUp && gap == -1 && !sore && found(feeling, s.text) {
                out.append(SpeaksUpPick(topic: .eve, source: s, owner: owner, dayWord: "tomorrow"))
            } else if gap >= 0, !sore, !askedBefore(s), !found(range, s.text),
                      SpeaksFirstOpening.ended(s, by: ring, calendar: calendar) {
                if owner == nil, gap <= wentWithinDays {
                    out.append(SpeaksUpPick(topic: .went, source: s, dayWord: gap == 0 ? "today" : gap == 1 ? "yesterday" : weekday(on)))
                } else if owner != nil, kind == .followUp, gap >= personAfterDays, gap <= personWithinDays, !past.pickUpDays.contains(ringDay) {
                    out.append(SpeaksUpPick(topic: .person, source: s, owner: owner))
                }
            }
        }
        // today's thing first, then how one went (the newest ended), then the evening before, then a person's news
        let order: [SpeaksUpTopic] = kind == .morning ? [.today, .went] : [.went, .eve, .person]
        out = order.flatMap { t in out.filter { $0.topic == t }.sorted { ($0.source?.eventOn ?? "") > ($1.source?.eventOn ?? "") } }
        if kind == .followUp, !past.pickUpDays.contains(ringDay) {
            // a pick-up: their oldest kept sentence about a person's news or an interest, not spoken of since
            let later = { (s: SpeaksFirstSource) in heard.filter { $0.at > s.at + 60 && SpeaksFirstOpening.shares($0.text, s.text) }.map(\.at).max() ?? s.at }
            for s in said.filter(usable).sorted(by: { $0.at < $1.at }) where (s.eventOn ?? "").isEmpty {
                guard !past.asked.contains(s.key), past.spoken[s.key] == nil, !sore(s.text, care: care),
                      !SpeaksFirstOpening.off(s.text) else { continue }
                let quiet = daysBetween(SpeaksFirstOpening.iso(later(s), calendar), ringDay)
                let owner = owner(of: s.text, people: people)
                if let owner, found(news, s.text), quiet >= personAfterDays {
                    out.append(SpeaksUpPick(topic: .person, source: s, owner: owner))
                } else if owner == nil, found(interest, s.text), !found(notInterest, s.text), quiet >= interestAfterDays {
                    out.append(SpeaksUpPick(topic: .interest, source: s))
                }
            }
        }
        // (not the morning after a line of hers about a thing: one unanswered line is not followed by another at once)
        let fresh = [ringDay, day(ringDay, -1)]
        if kind == .morning, out.isEmpty, let last = heard.map(\.at).max(),
           ring.timeIntervalSince1970 - last >= helloAfter, (past.helloFor ?? 0) < last,
           !past.spoken.values.contains(where: { days in fresh.contains(where: days.contains) }) {
            out.append(SpeaksUpPick(topic: .hello, source: nil))
        }
        return out
    }

    static func same(_ a: SpeaksFirstSource, _ b: SpeaksFirstSource) -> Bool {
        a.key == b.key || ((a.eventOn ?? "") == (b.eventOn ?? "") && SpeaksFirstOpening.shares(a.text, b.text))
    }

    static func weekday(_ iso: String) -> String { SpeaksFirstOpening.weekday(iso) ?? "" }

    // MARK: does it still stand (her mind's one word)

    /// Their words since they told her of it that can bear on it, for the question: a line that shares one of the
    /// thing's words, or that speaks of a change without naming anything ("it's off", "that got moved"). The newest
    /// eight, each cut to 200 characters. None: nothing they said since touches it, and it stands as told.
    public static func laterWords(_ source: SpeaksFirstSource, heard: [SpeaksFirstHeard]) -> [String] {
        let its = thingStems(source.text)
        return heard.filter { $0.at > source.at + 1 && $0.text != source.text && !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
            .filter { !MemoryRules.topic($0.text).isDisjoint(with: its) || found(change, $0.text) }
            .sorted { $0.at < $1.at }.suffix(8).map { String(MemoryRules.oneLine($0.text).prefix(200)) }
    }

    /// Moved, pushed, postponed or called off in a later line that names the thing (shares a word of it): closed by
    /// their words alone, for every kind of line. A miss costs a line; her mind is not asked to weigh it.
    public static func changedInWords(_ source: SpeaksFirstSource, heard: [SpeaksFirstHeard]) -> Bool {
        let its = thingStems(source.text)
        return heard.contains { $0.at > source.at + 1 && $0.text != source.text && found(moved, $0.text)
            && !MemoryRules.topic($0.text).isDisjoint(with: its) }
    }
    static let moved = re(#"\b(?:postpon\w*|resched\w*|delay\w*|push(?:ed|ing)? (?:(?:it|that|this|the \w+|my \w+|our \w+) )?(?:back|to|out)|(?:got|been|was|is|are|were) (?:moved|pushed)|moved (?:it|that|this|the \w+|my \w+|our \w+)|moved to|put (?:it|that|this|the \w+|my \w+) off|brought forward|rebook\w*|re-?arrang\w*|can'?t (?:make|go to|do|get to)|not (?:going|doing|happening|coming)|won'?t (?:make|be going|be doing|happen)|isn'?t happening|pull(?:ed|ing) out|back(?:ed|ing) out|bail\w*|skipp\w*|cancel\w*|call(?:ed|ing)? (?:(?:it|that|this|the \w+|my \w+|our \w+) )?off|fell through|scrapp\w*)\b"#)

    /// A change spoken of with no name: wide on purpose (a line it lets through is only read by her mind).
    static let change = re(#"\b(?:cancel\w*|call(?:ed|ing)? (?:it |that |this )?off|(?:it|that|this)(?:'s| is| was| got| has been|'s been)? (?:all )?(?:off|over|done|moved|pushed|postponed|delayed)|postpon\w*|resched\w*|delay\w*|moved|pushed (?:back|to)|not (?:going|doing|happening|coming)|isn'?t (?:happening|going|coming)|won'?t (?:be|happen|go|make|do)|can'?t (?:go|make|do)|pull(?:ed|ing) out|back(?:ed|ing) out|bail\w*|g[ai]ve (?:it |that |this )?up|giving (?:it |that |this )?up|quit\w*|dropp\w*|never ?mind|changed? my mind|no longer|not anymore|any ?more|instead|fell through|scrapp\w*|(?:it|that|this) went|went (?:well|badly|fine|great|ok\w*|terribl\w*|really)|got through it|nailed it|bombed|glad (?:it|that)(?:'s| is) over|forget (?:it|that|about))\b"#)

    public enum Standing: String, Sendable, Equatable { case on = "ON", off = "OFF", moved = "MOVED", done = "DONE", unsure = "UNSURE" }

    /// The question, asked with no persona: one word back. Only ON lets her speak.
    public static func standingPrompt(_ pick: SpeaksUpPick, later: [String], ring: Date, calendar: Calendar,
                                      plan: Bool = false) -> [BrainMessage] {
        guard let s = pick.source else { return [] }
        let saidDay = longDay(SpeaksFirstOpening.iso(s.at, calendar))
        let its = (s.eventOn ?? "").isEmpty ? "" : " The plan is for \(longDay(s.eventOn ?? ""))."
        let list = later.enumerated().map { "\($0.offset + 1). \"\($0.element)\"" }.joined(separator: "\n")
        let ask: String
        switch plan ? SpeaksUpTopic.today : pick.topic {
        case .went, .person where !(s.eventOn ?? "").isEmpty:
            ask = "Answer ON if nothing they said later changes the plan and they have not yet said how it went. Answer OFF if it was "
                + "cancelled, called off, they pulled out, they are not doing it, or it did not happen. Answer MOVED if its day or time "
                + "changed, or it was pushed back, postponed or delayed. Answer DONE if they already told how it went or that it is over."
        case .interest, .person:
            ask = "Answer ON if nothing they said later changes it. Answer OFF if they gave it up, changed their mind, or it is no "
                + "longer true. Answer DONE if they already told more about how it is going."
        default:
            ask = "Answer ON if nothing they said later changes the plan. Answer OFF if it was cancelled, called off, they pulled out, "
                + "they are not doing it, or it will not happen. Answer MOVED if its day or time changed, or it was pushed back, postponed or delayed. Answer DONE if it already happened."
        }
        let user = "A person told their companion on \(saidDay): \"\(MemoryRules.oneLine(s.text))\".\(its)\n"
            + "Later they said, in order:\n\(list)\n\n\(ask) A later line about something else, or one that only says how they "
            + "feel about it, changes nothing: answer ON. If a later line touches it and you cannot tell what it means, answer UNSURE. "
            + "Answer with one word."
        return [BrainMessage(role: "system", content: "You read short notes carefully and answer with exactly one word: ON, OFF, MOVED, DONE or UNSURE."),
                BrainMessage(role: "user", content: user)]
    }

    /// Her mind's answer read: its first word; anything else is UNSURE.
    public static func standing(_ raw: String) -> Standing {
        let word = raw.uppercased().split(whereSeparator: { !$0.isLetter }).first.map(String.init) ?? ""
        return Standing(rawValue: word) ?? .unsure
    }

    static func longDay(_ iso: String) -> String {
        let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]) else { return iso }
        return "\(weekday(iso)) \(parts[2]) \(months[parts[1] - 1])"
    }

    // MARK: the frame her mind writes inside

    /// The instruction her mind is given after her persona and the ring's moment. The facts are fixed here (their
    /// sentence, the day word, whose it is); she gives the warmth in one short sentence. `plainer`: the second try.
    public static func instruction(_ pick: SpeaksUpPick, ring: Date, calendar: Calendar, heldName: String?, plainer: Bool = false) -> String {
        let ringDay = SpeaksFirstOpening.iso(ring.timeIntervalSince1970, calendar)
        let lead = "[This is not a reply. You are writing one short note that he will read on his lock screen on \(weekday(ringDay)). "
            + "Write only the note: one sentence, no tags, no quotes.]"
        let name = (heldName ?? "").trimmingCharacters(in: .whitespaces).isEmpty ? "Call him by no name."
            : "Call him by no name, or only by his own: \(heldName ?? ""). Never Amika: that is your name."
        let rules = " Name the thing in his own words. Add no detail he did not say: no place, no person, no time, no reason. "
            + "No clock time, no weather, no \"good morning\" or \"good evening\". " + name
        guard let s = pick.source else {
            return lead + "\nHe has not talked to you for two days. Write ONE light hello of at most 10 words, in your own voice. "
                + "Ask nothing about where he was or why, no guilt, nothing about his life, nothing about missing him. "
                + "Nothing about the weather, the day, the hour or anything you saw or did: only that you are here. " + name
        }
        let told = "\nHe told you on \(weekday(SpeaksFirstOpening.iso(s.at, calendar))): \"\(MemoryRules.oneLine(s.text))\""
        let whose = pick.owner.map { " This is about \(display($0)), not about him: say \(display($0))." } ?? ""
        switch pick.topic {
        case .today:
            return lead + told + "\nThat is today." + whose + "\nWrite ONE short sentence of at most 16 words, in your own voice: "
                + (plainer ? "say only that it is today and that you are thinking of him." : "tell him you know it is today and wish him well.")
                + " Use the word \"today\". Do not ask a question." + rules
        case .eve:
            return lead + told + "\nThat is tomorrow." + whose + "\nWrite ONE short sentence of at most 16 words, in your own voice: "
                + (plainer ? "say only that it is tomorrow and that you are thinking of him." : "tell him you know it is tomorrow and that you are with him.")
                + " Use the word \"tomorrow\". Do not ask a question." + rules
        case .went:
            return lead + told + "\nIt is over now (it was \(pick.dayWord))." + "\nWrite ONE short question of at most 12 words, in your own voice: "
                + "ask him how it went" + (plainer ? ". Use the form: How did … go?" : " (the plain way: How did … go?).") + " Do not guess how it went. Do not say \"tomorrow\"." + rules
        case .interest:
            return lead + told + "\nThat was some days ago and you have not talked about it since.\nWrite ONE short, light question of at "
                + "most 14 words, in your own voice: ask him about it." + (plainer ? " Use the form: Any news on …?" : "")
                + " Do not assume he did anything yet. No day words." + rules
        case .person:
            let who = pick.owner.map(display) ?? "them"
            // a dated thing of theirs is over by now (the pick waits for its end): asked as past, never "is it going well"
            if !(s.eventOn ?? "").isEmpty {
                return lead + told + "\nThat day has passed." + whose + "\nWrite ONE short question of at most 14 words, in your own voice: "
                    + "ask him how it went for \(who)" + (plainer ? ". Use the form: How did … go?" : " (the plain way: How did … go?).")
                    + " Do not guess how it went. No day words." + rules
            }
            return lead + told + "\nThat was some days ago." + whose + "\nWrite ONE short question of at most 14 words, in your own voice: "
                + "ask him how it is going for \(who)." + (plainer ? " Use the form: How is … getting on with …?" : "")
                + " Do not guess how it is going. No day words." + rules
        case .hello:
            return lead
        }
    }

    /// A name as it is, a relation as "his sister" in the frame.
    static func display(_ owner: String) -> String { relationWords.contains(owner.lowercased()) ? "his \(owner)" : owner }

    // MARK: the check after writing

    /// The plain warm words a line of hers may hold beside their own (closed; a word outside fails the line, and the
    /// fixed line stands in). Function words are dropped by the stemmer before the list is read.
    static let warm = MemoryRules.stems("""
        hope hoping goes go going went gone well great good best luck lucky wish wishing thinking think thought thoughts mind \
        rooting cheering root cheer believe believing proud here with got this do did does done doing fine okay alright \
        ready breathe breath deep easy gentle kind calm steady nerves nervous normal big day morning know knew remember \
        remembered remembering told mentioned said say hear heard tell telling curious wonder wondering how feel feeling felt \
        happen happened turn turned out end ended finally over yet still any news update progress far along come coming \
        getting get on settle settling settled start started starting first begin began pick picked up try tried trying \
        chance time look looked find found make made made it give gave shot sure hey hi hello you me i just saying wanted \
        checking check in say hi around whenever want talk talking chat here's there little bit really so much lot all \
        fingers crossed crush crushing nail nailing smash smashing shine shining rock rocking ace acing kill killing it \
        amazing wonderful awesome brilliant fantastic incredible special exciting excited fun enjoy enjoying enjoyed love \
        loving lovely nice sweet sending strength hug hugs heart behind beside side moment today's tomorrow's it's that's \
        absolutely totally definitely certainly truly seriously honestly promise promised you're you've i'm i've having have appointment
        """)
    static let dayWords = re(#"\b(today|tonight|tomorrow|yesterday|this (?:morning|afternoon|evening|week|weekend)|last night|next week|monday|tuesday|wednesday|thursday|friday|saturday|sunday)(?:'s)?\b"#)
    static let guilt = re(#"\b(?:miss(?:ed|ing)? you|where (?:have|did|are) you|long time|forgot(?:ten)?|ignor\w+|been quiet|so quiet|silent|disappear\w*|stranger|abandon\w*|finally|at last|worried about you|lonely|without you)\b"#)
    static let yourThing = re(#"\byour\s+([a-z']+)"#)
    /// "How did … go?", "How was …?": the whole plain question, not a clipped one ("The exam… go?").
    static let howPast = re(#"\bhow (?:did|was|were)\b"#)
    static let how = re(#"\bhow\b"#)
    /// "remembering your mum" reads as a loss nobody told her of.
    static let loss = re(#"\b(?:remembering|in memory|memory of)\b"#)
    /// "How did your mum go?": a person asked after as if they were the thing.
    static let personGo = re(#"\bhow (?:did|was|were) (?:(?:your|his|her|their|the) )?([a-z]+)(?:'s)? go\b"#)

    /// The check. `.pass(line)` or `.drop(why)`: why names the rule, never her words or theirs.
    public static func check(_ raw: String, pick: SpeaksUpPick, ring: Date, calendar: Calendar, heldName: String?,
                             people: [String] = []) -> SpeaksFirstGate.Verdict {
        let text = SpeaksFirstGate.clean(raw).replacingOccurrences(of: "’", with: "'")
        if text.isEmpty { return .drop("empty") }
        if text.count > SpeaksFirstPlan.maxCharacters { return .drop("more than 140 characters") }
        if SpeaksFirstGate.sentences(text).count > 2 { return .drop("more than two sentences") }
        if SpeaksFirstGate.found(SpeaksFirstGate.ownName, text) { return .drop("her own name") }
        let held = heldName?.trimmingCharacters(in: .whitespaces).lowercased() ?? ""
        for s in SpeaksFirstGate.sentences(text) {
            if let name = SpeaksFirstGate.address(s), name.lowercased() != held || held.isEmpty,
               !people.contains(where: { $0.lowercased() == name.lowercased() }) { return .drop("not their name") }
        }
        if SpeaksFirstGate.found(SpeaksFirstGate.deed, text) { return .drop("deed") }
        if SpeaksFirstGate.found(SpeaksFirstGate.clock, text) { return .drop("clock time") }
        let theirs = pick.source?.text ?? ""
        if SpeaksFirstGate.liveWords(text, own: pick.asks ? theirs + " news" : theirs) { return .drop("live fact") }
        let questions = text.filter { $0 == "?" }.count
        if pick.asks ? questions != 1 : questions != 0 { return .drop(pick.asks ? "no single question" : "a question where a wish was asked") }
        // found on her real mind (round 13): clipped questions, a living person "remembered", their name as a third person
        let lower = text.lowercased()
        if found(loss, lower) && !found(loss, theirs.lowercased()) { return .drop("a word of loss") }
        if !held.isEmpty, held != pick.owner?.lowercased(), lower.contains(held + "'s ") || lower.contains(held + "' ") {
            return .drop("their name as another's")
        }
        if pick.topic == .went {
            if !found(howPast, lower) { return .drop("not a whole how-did-it-go") }
            if let m = personGo.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)), let r = Range(m.range(at: 1), in: lower),
               relationWords.contains(String(lower[r])) || people.contains(where: { $0.lowercased() == lower[r] }) {
                return .drop("a person asked as the thing")
            }
        }
        if pick.topic == .person, !(pick.source?.eventOn ?? "").isEmpty, !found(how, lower) { return .drop("not a whole how-did-it-go") }
        // the day words: only the frame's, or one their own sentence holds for the same day
        let ringDay = SpeaksFirstOpening.iso(ring.timeIntervalSince1970, calendar)
        let range = NSRange(text.startIndex..., in: text)
        var said: [String] = []
        for m in dayWords.matches(in: text, range: range) {
            if let r = Range(m.range(at: 1), in: text) { said.append(text[r].lowercased()) }
        }
        let on = pick.source?.eventOn ?? ""
        let allowed: Set<String>
        switch pick.topic {
        case .today: allowed = ["today", weekday(ringDay).lowercased()]
        case .eve: allowed = ["tomorrow", weekday(day(ringDay, 1)).lowercased()]
        case .went: allowed = Set([pick.dayWord.lowercased(), weekday(on).lowercased()] + (on == ringDay ? ["today"] : on == day(ringDay, -1) ? ["yesterday"] : []))
        case .interest, .person, .hello: allowed = []
        }
        if said.contains(where: { !allowed.contains($0) }) { return .drop("a wrong day word") }
        if pick.topic == .today && !said.contains("today") || pick.topic == .eve && !said.contains("tomorrow") { return .drop("the day word missing") }
        if text.contains(where: \.isNumber) && !theirs.contains(where: \.isNumber) { return .drop("a number they did not say") }
        let hers = MemoryRules.stems(text)
        let nameStems = held.isEmpty ? Set<String>() : MemoryRules.stems(held)
        if pick.topic == .hello {
            if found(guilt, text) { return .drop("guilt in a hello") }
            if !hers.subtracting(warm).subtracting(nameStems).isEmpty { return .drop("not a plain word") }
            return .pass(text)
        }
        // the thing is named in their words: one of its own words is in her line
        let thing = thingStems(theirs, owner: pick.owner)
        if hers.isDisjoint(with: thing.isEmpty ? MemoryRules.topic(theirs) : thing) { return .drop("the thing's words missing") }
        // whose it is: another person's thing names that person, and is never "your <thing>"
        if let owner = pick.owner {
            let ownerStems = MemoryRules.stems(owner)
            if hers.isDisjoint(with: ownerStems) && !tokens(text).contains(owner.lowercased()) { return .drop("the person's name missing") }
            for m in yourThing.matches(in: text.lowercased(), range: NSRange(text.startIndex..., in: text)) {
                guard let r = Range(m.range(at: 1), in: text.lowercased()) else { continue }
                let word = String(text.lowercased()[r])
                if !relationWords.contains(word) && !relationAdjectives.contains(word) && !MemoryRules.stems(word).isDisjoint(with: thing) {
                    return .drop("another person's thing as theirs")
                }
            }
        }
        // closed: every other content word of hers is theirs or a plain warm word
        let free = hers.subtracting(MemoryRules.stems(theirs)).subtracting(warm).subtracting(nameStems)
        if !free.isEmpty { return .drop("a word they did not say") }
        return .pass(text)
    }

    // MARK: the fixed plain line

    /// Their sentence as a quote: trimmed, one line, its end mark off, the first letter raised. nil when too long to quote.
    static func quote(_ text: String) -> String? {
        var t = MemoryRules.oneLine(text).trimmingCharacters(in: .whitespaces)
        while let last = t.last, ".!,;: ".contains(last) { t.removeLast() }
        guard !t.isEmpty, t.count <= quoteLimit, !t.contains("\""), !SpeaksFirstGate.found(SpeaksFirstGate.ownName, t) else { return nil }
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    /// The fixed plain line of the pick's kind: their own sentence quoted whole, or only its day. Never her model's.
    public static func fixed(_ pick: SpeaksUpPick, seed: Int = 0) -> String {
        let quoted = pick.sore ? nil : pick.source.flatMap { quote($0.text) }
        if pick.unsure { return quoted.map { "You told me: \"\($0).\" Is that on today?" } ?? "Hey. Just saying hi." }
        switch pick.topic {
        case .today:
            return quoted.map { "You told me: \"\($0).\" That's today. I'm thinking of you." } ?? "Today's the day you told me about. I'm thinking of you."
        case .eve:
            return quoted.map { "You told me: \"\($0).\" That's tomorrow. I'm with you." } ?? "Tomorrow's the day you told me about. I'm with you."
        case .went:
            let day = pick.dayWord.isEmpty ? "it" : pick.dayWord
            return quoted.map { "You told me: \"\($0).\" How did it go?" } ?? "How did \(day) go?"
        case .interest:
            return quoted.map { "You told me: \"\($0).\" Any news on that?" } ?? "Any news on the thing you told me about?"
        case .person:
            let dated = !(pick.source?.eventOn ?? "").isEmpty
            return quoted.map { "You told me: \"\($0).\" " + (dated ? "How did that go?" : "How is that going?") } ?? "How are your people doing?"
        case .hello:
            let lines = ["Hey. Just saying hi.", "Hi. I'm here whenever you want to talk.", "Hey you. Just checking in."]
            return lines[abs(seed) % lines.count]
        }
    }
}

// MARK: - the ledger's side

extension SpeaksFirstLedger {
    /// What the pick needs of the ledger: things asked, the days each thing was spoken of, the hello sent.
    public func speaksUp(calendar: Calendar) -> SpeaksUpPast {
        var past = SpeaksUpPast()
        past.asked = askedKeys
        for b in bookings {
            let day = HourlyMute.dayKey(b.fireDate, calendar: calendar)
            if let key = b.aboutKey { past.spoken[key, default: []].append(day) }
            if b.topic == SpeaksUpTopic.interest.rawValue || b.topic == SpeaksUpTopic.person.rawValue { past.pickUpDays.append(day) }
        }
        past.helloFor = helloFor
        past.flags = [lastFlaggedAt, episodeStart, startedAt].compactMap { $0?.timeIntervalSince1970 }
        return past
    }
}

// MARK: - what bears today, for her "now" block and the calendar ask

/// The same knowledge when they speak first (brief item 4): their dated things of today and tomorrow that still stand
/// by the closed rules, and her memory's open thread, as lines of her context on every turn.
public enum SpeaksUpToday {
    public struct Bearing: Sendable, Equatable {
        /// "today", "tomorrow" or "open".
        public var when: String
        public var text: String
        public var sore: Bool
    }

    public static func bearing(_ store: MemoryStore, now: Date, calendar: Calendar) -> [Bearing] {
        let today = SpeaksFirstOpening.iso(now.timeIntervalSince1970, calendar)
        let found = SpeaksFirstWriter.sources(store, ringDay: today)
        let heard = SpeaksFirstWriter.heard(store), notes = SpeaksFirstWriter.notes(store)
        let flagged = (try? store.flaggedFacts()) ?? []
        let flags = (try? store.flaggedTimes()) ?? []  // nothing said around a flagged turn is hers to bring up
        func near(_ s: SpeaksFirstSource) -> Bool { SpeaksUp.nearFlag(s.at, flags) }
        let care = CareSubjects.read(store)
        var out: [Bearing] = []
        var seen: [SpeaksFirstSource] = []
        let own = ((try? store.facts()) ?? []).filter { $0.kind == "said" }.map(\.text)
        let talk = (heard.map(\.text) + own).map(SpeaksUp.fold)
        for s in found.dated.filter({ !$0.learned && !flagged.contains($0.key) && !near($0) && SpeaksUp.theirs($0.text, talk: talk) }).sorted(by: { $0.at < $1.at }) {
            guard let on = s.eventOn, on == today || on == SpeaksUp.day(today, 1), !seen.contains(where: { SpeaksUp.same($0, s) }) else { continue }
            seen.append(s)
            if SpeaksFirstOpening.calledOff(s, heard: heard, notes: notes, calendar: calendar)
                || SpeaksFirstOpening.told(s, heard: heard, notes: notes, calendar: calendar) { continue }
            // her mind is not asked here whether it stands: a later line of theirs that can change it keeps it out
            if SpeaksUp.found(SpeaksUp.notSure, s.text) { continue }  // their own doubt: never handed to her as a fact
            if SpeaksUp.changedInWords(s, heard: heard)
                || SpeaksUp.laterWords(s, heard: heard).contains(where: { SpeaksUp.found(SpeaksUp.change, $0) }) { continue }
            out.append(Bearing(when: on == today ? "today" : "tomorrow", text: MemoryRules.oneLine(s.text), sore: SpeaksUp.sore(s.text, care: care)))
        }
        if let open = found.open, !flagged.contains(open.key), !near(open), !SpeaksFirstOpening.off(open.text), SpeaksUp.theirs(open.text, talk: talk) {
            out.append(Bearing(when: "open", text: MemoryRules.oneLine(open.text), sore: SpeaksUp.sore(open.text, care: care)))
        }
        return Array(out.prefix(4))
    }

    public static let lead = "[What he told you earlier that bears on today. You know it; he did not say it just now. Use it only if it "
        + "fits what he says. It is all you know of his day: you cannot see his calendar.]"
    /// On a greeting or an ask about the day: she brings the first one up now. `%@`: "Today" or "Tomorrow", then their sentence.
    static func leadAsked(_ day: String, _ text: String) -> String {
        "[You remember: \(day.lowercased()) is a day he told you about. He said: \"\(text)\". He greets you or asks about his day, so "
            + "answer like a friend who remembered: greet him back, then name the thing itself in his own words, say it is "
            + "\(day.lowercased()), and wish him well with it. Two short sentences. Nothing about your own day in this reply. Add no "
            + "detail he did not give. You cannot see his calendar.]"
    }

    /// A greeting, or an ask about the day (closed): the turns on which she brings today's thing up herself.
    static let opens = SpeaksUp.re(
        #"^\W*(?:good )?(?:morning|mornin|afternoon|evening)\b[^?]{0,24}$|^\W*(?:hi|hey|hello|heya|yo|hiya)\b[^?]{0,16}$|\bwhat(?:'s| is| do i have| have i got)(?: going)? (?:on|up|happening|planned)?\s*(?:for |with )?(?:me )?(?:today|tomorrow|this (?:morning|afternoon|evening)|tonight)\b|\bwhat(?:'s| is) (?:my|the) (?:day|plan)\b|\banything (?:on|planned|happening) (?:for )?(?:today|tomorrow)\b|\bwhat(?:'s| is) (?:today|tomorrow)(?: looking)? like\b"#)

    public static func opens(_ text: String) -> Bool { SpeaksUp.found(opens, text) }

    /// The lines for her context, "" when nothing bears. `asked`: their turn greets her or asks about the day.
    public static func block(_ bearing: [Bearing], now: Date, calendar: Calendar, asked: Bool = false) -> String {
        guard !bearing.isEmpty else { return "" }
        let today = SpeaksFirstOpening.iso(now.timeIntervalSince1970, calendar)
        let lines = bearing.map { b -> String in
            switch b.when {
            case "today": "- today (\(SpeaksUp.weekday(today))): \"\(b.text)\""
            case "tomorrow": "- tomorrow (\(SpeaksUp.weekday(SpeaksUp.day(today, 1)))): \"\(b.text)\""
            default: "- still open: \"\(b.text)\""
            }
        }
        // a sore thing is never pressed on her: she knows it, and brings it up only if they do
        if asked, let first = bearing.first, !first.sore, first.when != "open" {
            let pressed = leadAsked(first.when == "today" ? "Today" : "Tomorrow", first.text)
            return lines.count > 1 ? ([pressed, lead] + lines.dropFirst()).joined(separator: "\n") : pressed
        }
        return ([lead] + lines).joined(separator: "\n")
    }

    public static func block(_ store: MemoryStore, now: Date, calendar: Calendar, said: String = "") -> String {
        block(bearing(store, now: now, calendar: calendar), now: now, calendar: calendar, asked: opens(said))
    }

    public static let calendarYet = "I can't see your calendar yet: you can allow it in the Settings app."

    /// "What's on today?" with no calendar to read: what they told her of that day, in their own words, and the
    /// calendar-permission line as its second half. nil when nothing they told her bears on the day asked (the plain
    /// permission line stays). `day`: "today" or "tomorrow".
    public static func calendarAnswer(_ bearing: [Bearing], day: String) -> String? {
        let on = bearing.filter { $0.when == day && !$0.sore }.compactMap { SpeaksUp.quote($0.text) }
        guard !on.isEmpty else { return nil }
        let told = on.prefix(3).map { "\"\($0).\"" }.joined(separator: " And: ")
        return "\(day == "today" ? "Today" : "Tomorrow"), from what you told me: \(told) " + calendarYet
    }

    /// A day that is neither today nor tomorrow, named in an ask.
    static let otherDay = #"\b(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|next|week|weekend|month|year|yesterday|january|february|march|april|may|june|july|august|september|october|november|december|\d+(?:st|nd|rd|th)?)\b"#

    /// The hands' calendar-permission line as it is said: when they asked about today or tomorrow and told her
    /// something of that day, that first and the permission as the second half; any other line or ask is unchanged.
    public static func said(_ line: String, asked: String, store: MemoryStore?, now: Date, calendar: Calendar) -> String {
        guard line == HandsLine.calendarDenied, let store else { return line }
        let words = asked.lowercased()
        let day: String
        if words.range(of: #"\btomorrow\b"#, options: .regularExpression) != nil { day = "tomorrow" }
        else if words.range(of: otherDay, options: .regularExpression) != nil { return line }  // another day: the plain line
        else { day = "today" }
        if (try? store.flaggedTimes().contains { now.timeIntervalSince1970 - $0 < SpeaksUp.lowFor }) == true { return line }
        return calendarAnswer(bearing(store, now: now, calendar: calendar), day: day) ?? line
    }
}

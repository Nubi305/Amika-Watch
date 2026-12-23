import Foundation

// docs/briefs/her-sense.md part 1: a calendar question she cannot answer from the calendar, answered from what they
// told her. review-69 round 3's rules:
// 1. It is never said as a fact of now. She says what they told her and when ("You told me on Monday: dentist
//    appointment, Friday at 3."); the real calendar stays the source for what is on.
// 2. Only a sentence whose subject is "I", "my", "we" or "our" is theirs (HandsMemoryOwn.swift). Another's is said only
//    when that one is asked about, and whole, in their words.
// 3. Any later word of theirs on the same thing is doubt, whatever it says: she gives that one and asks whether the
//    thing still stands. The lists of "off" and "done" words only make it plainer ("You said that was off.").

extension HandsMemory {
    /// "at 10am", "at 7:30 pm", "at 10".
    static let clockSaid = HandsPattern(#"\bat\s+(\d{1,2})(?:[:.](\d{2}))?\s*(a\.?m\.?|p\.?m\.?)?(?=\W|$)(?!\s*(?:percent|%))"#)
    /// A thing said to be over.
    static let finished = HandsPattern(#"\b(?:is|are|was|were|it's|that's|all|got|i'm|im|finally|i've|have|just|he's|she's|they're)\s+(?:\w+\s+)?(?:done|over|finished|behind me|sorted|completed|submitted|signed off)\b|\b(?:done with|finished|handed in|turned in|wrapped up|went (?:well|great|fine|okay|ok|badly|alright)|no longer (?:have|need|going)|don't (?:have|need) to)\b|^\s*(?:\w+\s+){1,3}done\b"#)
    /// A thing called off.
    static let settledOff = HandsPattern(#"\b(?:cancell?ed|cancell?ing|called (?:it )?off|scrapped|not happening|isn't happening|won't happen|is off|it's off|fell through|postponed|not going|can't make it|bailed)\b"#)
    static let sharesWeek = HandsPattern(#"\b(this|next|the rest of (?:the|this)) week\b|\bweek\b"#)

    /// Words of a calendar question that name nothing of theirs.
    static let calendarWords = MemoryRules.stems("calendar schedule agenda diary plans plan planned event events appointment appointments meeting meetings anything something thing things left coming going happening free busy booked available day days week weeks weekend month today tonight tomorrow morning afternoon evening night monday tuesday wednesday thursday friday saturday sunday when what whats time do have got is are my any on in at the this next rest show tell check look see read list up for me know please amika noon midday hour hours whole all")
    /// Of those, a word that still names a kind of thing when it is all they said ("when is my appointment?").
    static let genericThings = MemoryRules.stems("appointment appointments meeting meetings event events")

    // MARK: what they said, in order

    /// One thing they said: a sentence with the ones that go on from it ("I have the dentist on Friday. It's at 3.").
    struct Mention: Sendable, Equatable {
        var text: String
        var at: Double
        /// Which of their messages it came in, in order.
        var turn: Int
        var eventOn: String?
        /// Whether it may be said back.
        var says: Bool
    }

    /// Every message of theirs cut into mentions, and the rows no kept message holds, the oldest first. Questions of
    /// theirs ("When is my dentist appointment?") tell nothing and are left out.
    static func mentions(rows: [Row], turns: [Turn]) -> [Mention] {
        func flat(_ t: String) -> String {
            MemoryRules.oneLine(MemoryRules.straight(t)).lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .!?…"))
        }
        // A row and its message have the same time: only those are compared.
        var near: [Int: [(row: Row, small: String, i: Int)]] = [:], lone = Set(rows.indices)
        for (i, row) in rows.enumerated() { near[Int(row.at / 5), default: []].append((row, flat(row.text), i)) }
        var out: [Mention] = []
        for (n, turn) in turns.enumerated() {
            let mine = (-1...1).flatMap { near[Int(turn.at / 5) + $0] ?? [] }, whole = flat(turn.text)
            for r in mine where !r.small.isEmpty && whole.contains(r.small) { lone.remove(r.i) }
            var parts: [String] = []
            for s in MemoryRules.sentences(MemoryRules.straight(turn.text)) {
                if !parts.isEmpty, goesOn.matches(openersCut.sub("", s)) { parts[parts.count - 1] += " " + s } else { parts.append(s) }
            }
            let says = !turn.flagged && quotable(turn.text)
            for s in parts where !asks.matches(s) {
                let small = flat(s)
                let row = turn.flagged ? nil : mine.last { $0.small.contains(small) || (!$0.small.isEmpty && small.contains($0.small)) }?.row
                out.append(Mention(text: s, at: turn.at, turn: n + 1, eventOn: row?.eventOn, says: (says || row != nil) && !turn.flagged && quotable(s)))
            }
        }
        out = lone.sorted().map { Mention(text: rows[$0].text, at: rows[$0].at, turn: 0, eventOn: rows[$0].eventOn, says: true) } + out
        return out.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
    }

    static let openersCut = HandsPattern(#"^(?:(?:oh|ok|okay|wait|actually|but|and|no|so|well|sorry|anyway|turns out)[, ]+)+"#)
    /// A question asked of her: it tells her nothing.
    static let asks = HandsPattern(#"^(?:(?:hey|hi|ok|okay|so|and|amika|please|um|uh)[, ]+)*(?:(?:who|what|when|where|how|which|whose|why)(?:'s|s|'re)?\s+(?:is|are|was|were|do|does|did|time|many|much|old|about|my|the|on|have|has|am)\b|(?:who|what|when|where)(?:'s|s)\s|who\b[^.]*\?$|(?:is|are|do|does|did|am|have|has)\b[^.]*\?$|(?:tell|remind|show) me (?:when|what|who|about|where)\b)"#)
    /// Words that may change a thing with no word of it: read only right after it, or beside its day.
    static let cue = HandsPattern(#"n't\b|\b(?:no|not|never|cannot|cant|wont|off|cancel\w*|scrap\w*|scratch|skip\w*|drop\w*|ditch\w*|bin|binned|bail\w*|mov(?:e|ed|ing)|push\w*|chang\w*|swap\w*|switch\w*|postpon\w*|delay\w*|reschedul\w*|instead|after all|already|any ?more|no longer|wrong|mistake|mixed|forget|done|over|finished|went|free|clash\w*|fell|called|late\w*|earlier)\b"#)

    // MARK: a calendar question

    /// What they told her that answers a calendar question, or nil when they told her nothing of it.
    func calendarAnswer(_ text: String, clock: HandsClock) -> String? {
        let words = MemoryRules.stems(HandsReminder.clockWords(MemoryRules.straight(text)).replacingOccurrences(of: #"\d+"#, with: " ", options: .regularExpression))
        let subject = words.subtracting(Self.calendarWords).filter { $0.contains(where: \.isLetter) }
        switch whose(text) {
        case .another(let who): return anothers(subject.union(who), who: who, text: text, clock: clock)
        case .unclear: return nil
        case .theirs: break
        }
        if !subject.isEmpty { return thingAnswer(subject, clock: clock) }
        if let generic = Optional(words.intersection(Self.genericThings)), !generic.isEmpty, Self.oneThing.matches(text) {
            return thingAnswer(generic, clock: clock)
        }
        return dayAnswer(text, clock: clock)
    }

    static let oneThing = HandsPattern(#"\b(?:when(?:'s|s)?|what time(?:'s)?)\b.*\bmy\b"#)

    enum Whose { case theirs, another(Set<String>), unclear }

    /// Whom a question asks about: "my dentist" is theirs, "Ravi's dentist" and "the kids' recital" are another's.
    func whose(_ text: String) -> Whose {
        let words = HandsOwn.words(text.replacingOccurrences(of: SpeaksFirstOpening.compounds.pattern, with: "appointment", options: [.regularExpression, .caseInsensitive]))
        var who = Set<String>()
        for (i, w) in words.enumerated() {
            let own = (w.low.hasSuffix("'s") && !["what's", "when's", "who's", "where's", "how's", "it's", "that's", "there's", "let's"].contains(w.low) && !HandsOwn.isWhen(w.low)) || w.low.hasSuffix("s'")
            if w.low == "amika" || ["you", "your", "you're", "team", "class", "crew", "staff"].contains(w.low) { continue }
            if HandsOwn.isPerson(w, names: known, but: []) {
                if !own, HandsOwn.visited.contains(w.low) { continue }
                who.formUnion(MemoryRules.stems(HandsMemory.bare(w.low)))
                if who.isEmpty { return .unclear }  // "his", "their": she does not guess who
            } else if own, i > 0, !["my", "our", "the"].contains(words[i - 1].low) { return .unclear }
        }
        return who.isEmpty ? .theirs : .another(who)
    }

    /// The names she holds, small, each word of them.
    var known: Set<String> { Set(people.flatMap { $0.name.lowercased().split(separator: " ").map(String.init) } + named.keys.map { $0.lowercased() }) }

    // MARK: a later word on it

    /// What stands of a thing they told her: nothing said since; a later word on it; or only a later word on someone in it.
    enum Since { case nothing, said(Mention), someone }

    /// Words that name what is done with a thing, not the thing.
    static let verbsOfThings = MemoryRules.stems("move cancel change today want book see go start end need new first last big long time make take keep forget remember plan hope work do run come leave finally")

    func since(_ i: Int, subject: Set<String>, clock: HandsClock) -> Since {
        let base = mentions[i], day = Self.day(base, clock: clock)
        let names = known.union(HandsOwn.words(base.text).filter { HandsOwn.isPerson($0, names: known, but: subject) }.map(\.low))
        let someone = Set(names.flatMap { MemoryRules.stems(Self.bare($0)) }).subtracting(subject)
        let generic = Self.genericThings.subtracting(subject)
        let all = MemoryRules.topic(base.text).subtracting(Self.verbsOfThings).filter { !$0.contains(where: \.isNumber) }.union(subject)
        let thing = all.subtracting(someone).subtracting(generic)
        let weekday = day.flatMap { SpeaksFirstOpening.weekday($0.iso) }?.lowercased()
        var said: Mention?, person = false
        for m in mentions[(i + 1)...] {
            let stems = MemoryRules.stems(m.text), cue = Self.cue.matches(m.text)
            if !stems.isDisjoint(with: thing) { said = m; continue }
            // A thing of its own that shares only "appointment", or only the day, is no word on this one.
            let another = Self.day(m, clock: clock) != nil && plain(m.text) && HandsOwn.theirs(m.text, asked: nil, names: known)
            if !stems.isDisjoint(with: generic), !all.isDisjoint(with: generic) || cue, !another { said = m; continue }
            if let weekday, m.text.lowercased().contains(weekday), cue || !another {
                if cue { said = m; continue }
                person = true
            }
            // The rest of the same message takes a turn: "Or rather my brother does."
            if m.turn == base.turn, base.turn > 0, Self.turnsRound.matches(m.text) { said = m; continue }
            let named = stems.subtracting(Self.verbsOfThings).subtracting(MemoryRules.whenWords).count
            // Right after it, with no other thing named, it is about this one; with more in it, it may be: she asks.
            if cue, m.turn <= base.turn + 2, Self.pointsBack.matches(m.text) || Self.mistaken.matches(m.text), !another {
                if named <= 3 { said = m; continue }
                if named <= 5 { person = true }
            }
            // "They rang", "Wren pulled the plug on it", "The surgery closed down": a word that needs something said
            // before it may mean this one, whatever else it says.
            if m.turn <= base.turn + 6, !another, Self.refers.matches(m.text) || (m.turn <= base.turn + 2 && Self.theSubject.matches(m.text)) { person = true }
            if named <= 2, SpeaksFirstGate.found(SpeaksFirstOpening.movedBare, m.text) { said = m; continue }
            if !stems.isDisjoint(with: someone) { person = true }
        }
        return said.map { .said($0) } ?? (person ? .someone : .nothing)
    }
    static let turnsRound = HandsPattern(#"^(?:or|but|except|only|although|though|well|wait|no|nope|actually|i mean|sorry|rather|just)\b"#)
    static let refers = HandsPattern(#"\b(?:it|it's|they|they're|they've|they'll|them|that's|that one)\b|\bthat[.!]?$"#)
    static let theSubject = HandsPattern(#"^(?:(?:oh|ok|okay|so|and|ugh|well)[, ]+)*the\b"#)
    static let pointsBack = HandsPattern(#"\b(?:it|it's|that|that's|this|they|they're|them|one|i'm|i|we)\b"#)

    /// Their newest word on it, and the question whether it still stands. nil: that word is one she does not say back.
    private func heard(_ m: Mention, about base: Mention, clock: HandsClock) -> String? {
        guard m.says else { return nil }
        let someone = HandsOwn.names(someoneIn: m.text, names: known, but: [])
        if !someone, let over = Self.plainlyOver(m.text) { return over + " " + quote(m, clock: clock) }
        if !someone, Self.takesBack(m.text) { return quote(m, clock: clock) }
        return quote(m, clock: clock) + " " + stillOn(base, clock: clock)
    }

    private func stillOn(_ base: Mention, clock: HandsClock) -> String {
        guard let day = Self.day(base, clock: clock), !Self.due.matches(base.text), let said = Self.dayPhrase(day, clock: clock), !said.past else { return "Does that still stand?" }
        return "Is " + said.words + (Self.hour(base.text).map { " " + $0 } ?? "") + " still on?"
    }

    /// The stronger case, by the lists: they said in so many words that it is off, or done.
    static func plainlyOver(_ text: String) -> String? {
        let t = MemoryRules.straight(text)
        guard !hedged.matches(t) else { return nil }
        return settledOff.matches(t) ? "You said that was off." : finished.matches(t) ? "You said that was done." : nil
    }
    static let hedged = HandsPattern(#"n't\b|\b(?:not|never|nearly|almost|if|might|may|maybe|unless|until|till|back on|still|again|rebooked|after all|instead|moved|think|thought|hope|wish|to (?:mon|tues|wednes|thurs|fri|satur|sun)day)\b"#)

    // MARK: one thing of theirs

    private func thingAnswer(_ subject: Set<String>, clock: HandsClock) -> String? {
        let own = mentions.indices.filter { i in
            subject.isSubset(of: MemoryRules.stems(mentions[i].text)) && HandsOwn.theirs(mentions[i].text, asked: subject, names: known)
        }
        guard let base = own.last(where: { Self.day(mentions[$0], clock: clock) != nil && plain(mentions[$0].text) }) ?? own.last else { return nil }
        let m = mentions[base]
        switch since(base, subject: subject, clock: clock) {
        case .said(let later): return heard(later, about: m, clock: clock)
        case .someone: return m.says ? told(m, clock: clock) + " " + stillOn(m, clock: clock) : nil
        case .nothing:
            guard m.says else { return nil }
            if !HandsOwn.names(someoneIn: m.text, names: known, but: subject), let over = Self.plainlyOver(m.text) { return over + " " + quote(m, clock: clock) }
            // They gave it another day before: the newest is said, and she asks.
            let day = Self.day(m, clock: clock)
            let other = own.contains { $0 < base && Self.day(mentions[$0], clock: clock).map { $0 != day } ?? false }
            return stated(m, clock: clock) + (other ? " Is that still right?" : "")
        }
    }

    /// Their words; with more in the sentence than the thing and its day (a "but", a "had", a hedge), and the question.
    private func stated(_ m: Mention, clock: HandsClock) -> String {
        let line = told(m, clock: clock)
        guard HandsOwn.plainThing(m.text) == nil else { return line }
        let more = HandsOwn.clauses(m.text).count > 1 || Self.cue.matches(m.text) || !plain(m.text) || Self.pastOfTheirs.matches(m.text)
        return more ? line + " " + stillOn(m, clock: clock) : line
    }

    /// "I had", "we watched": what they did, not what is on.
    static let pastOfTheirs = HandsPattern(#"^(?:\w+[, ]+){0,2}?(?:i|we) (?:was|were|had|saw|went|did|met|ate|got to|(?!(?:booked|scheduled|arranged|planned|moved|need|remembered|organi[sz]ed|signed|enrolled)\b)\w+ed)\b"#)

    /// Theirs and said as so: no "no", no wish, no hedge, not over.
    private func plain(_ text: String) -> Bool {
        let t = MemoryRules.straight(text)
        return !Self.closes(t) && !Self.takesBack(t) && !Self.unsure.matches(t)
    }

    // MARK: another person's thing

    /// Asked about someone by name or by what they are: their words on that one, whole, with a question when they said
    /// more since. `who`: the stems of the person.
    private func anothers(_ subject: Set<String>, who: Set<String>, text: String, clock: HandsClock) -> String? {
        // "When is Ravi's meeting?" names no day: only "what has Ravi got on Friday?" is read by its span.
        let asksWhen = Self.whenAsked.matches(text)
        let kind = asksWhen && subject == who ? MemoryRules.stems(text).intersection(Self.genericThings) : []
        let subject = subject.union(kind)
        let span: ClosedRange<String>? = subject == who && !asksWhen ? Self.span(text, clock: clock) : nil
        let about = mentions.indices.filter { i in
            let m = mentions[i], words = HandsOwn.words(m.text)
            guard subject.isSubset(of: MemoryRules.stems(m.text)) else { return false }
            if let span, !(Self.day(m, clock: clock).map { span.contains($0.iso) } ?? false) { return false }
            // "Ravi's mum" is not "my mum".
            return !words.enumerated().contains { j, w in
                guard j > 0, !who.isDisjoint(with: MemoryRules.stems(Self.bare(w.low))) else { return false }
                let of = words[j - 1].low
                return ["his", "her", "their", "your"].contains(of) || (of.hasSuffix("'s") && who.isDisjoint(with: MemoryRules.stems(Self.bare(of))) && !of.hasPrefix("it'"))
            }
        }
        guard let base = about.last else { return nil }
        let m = mentions[base], thing = subject.subtracting(who)
        // What they have themselves ("I have an eye test too") is no word on this one's.
        let later = mentions[(base + 1)...].filter { !HandsOwn.theirs($0.text, asked: thing, names: known) }
        // A word on the thing is on this one's when it names them, or names nobody.
        if let last = later.last(where: { l in
            let stems = MemoryRules.stems(l.text)
            return !stems.isDisjoint(with: thing) && (!stems.isDisjoint(with: who) || !(HandsOwn.names(someoneIn: l.text, names: known, but: thing) || Self.someoneHas.matches(l.text)))
        }) {
            return last.says ? quote(last, clock: clock) + " Does that still stand?" : nil
        }
        guard m.says else { return nil }
        let more = later.contains { !MemoryRules.stems($0.text).isDisjoint(with: who) } || about.count > 1
            || later.contains { $0.turn <= m.turn + 2 && (Self.refers.matches($0.text) || Self.cue.matches($0.text) && Self.pointsBack.matches($0.text) || Self.aboutThem.matches($0.text)) }
        return quote(m, clock: clock) + (more ? " Does that still stand?" : "")
    }

    /// "Wren has a meeting on Monday": a thing of somebody's own, whoever they are.
    static let someoneHas = HandsPattern(#"\b(?:has|have|got|having)\b"#)
    static let whenAsked = HandsPattern(#"\b(?:when|what time)(?:'s|s)?\b"#)
    /// "She rang", "He called it off": about whoever was named before.
    static let aboutThem = HandsPattern(#"^(?:(?:oh|ok|okay|so|and|but|ugh|well|then|now|yeah|yes|no|actually)[, ]+)*(?:he|she|they|we)(?:'s|'re|'ve|'ll|'d)?\b"#)

    /// A wish, a hedge, a plan not made yet, an old habit: the day in it is not a day it is on.
    static let unsure = HandsPattern(#"\b(?:wish|if|hop(?:e|ing)|want(?:ed)?|would|i'd|need to|needs to|have to (?:book|get|make|call)|trying|tried|to (?:book|schedule|arrange|make|get|cancel|move)|should|supposed to|used to|might|may (?:be|have|get)|maybe|perhaps|possibly|probably|think|thought|guess|not sure|unsure|not certain|could|tentative(?:ly)?|unless|either|whether|dreamt|dreamed|imagine|instead of|almost|nearly|never|nothing|not)\b|n't\b"#)
    /// They say it is not so, or no longer.
    static let takenBack = HandsPattern(#"\b(?:isn't|is not|aren't|are not|wasn't|was not|no longer|any ?more|don't have|do not have|haven't got|have not got|didn't have|never (?:had|was)|there's no|there is no|there was no|there isn't|without|not (?:on )?(?:mon|tues|wednes|thurs|fri|satur|sun)day|ha(?:s|ve) no|got (?:it|that|the \w+|the day) wrong|mixed (?:it|that|them) up|mistaken|my mistake|wrong day|made (?:it|that) up)\b"#)
    static let mistaken = HandsPattern(#"\b(?:got (?:it|that) wrong|my mistake|mixed (?:it|that|them) up|i was wrong|i made (?:it|that) up|scratch that)\b|^(?:(?:actually|no|wait|sorry|oh|turns out)[, ]+)*(?:it|that)(?:'s not| isn't| wasn't| is not| was not)\b"#)

    static func takesBack(_ text: String) -> Bool { takenBack.matches(MemoryRules.straight(text)) }

    static let due = HandsPattern(#"\b(?:by|until|till|before|after|since)\s+(?:the\s+)?(?:end|monday|tuesday|wednesday|thursday|friday|saturday|sunday|tomorrow|tonight|next|this|noon|\d)"#)

    static func closes(_ text: String) -> Bool { let t = MemoryRules.straight(text); return finished.matches(t) || settledOff.matches(t) }

    /// The day a mention names: her memory's, or read from the words as they were said.
    static func day(_ m: Mention, clock: HandsClock) -> MemoryDay? {
        if let on = m.eventOn, !on.isEmpty { return MemoryDay.fromISO(on) }
        return MemoryDay.fromISO(SpeaksFirstOpening.iso(m.at, clock.calendar)).flatMap { MemoryRules.eventDay(m.text, said: $0) }
    }

    /// "at 10am", as they said it; nil when they gave no clock time.
    static func hour(_ text: String) -> String? {
        guard let m = clockSaid.search(HandsReminder.clockWords(MemoryRules.straight(text))), let h = m.group(1).flatMap({ Int($0) }), h <= 23 else { return nil }
        let minutes = m.group(2).map { ":" + $0 } ?? ""
        let half = (m.group(3) ?? "").lowercased().replacingOccurrences(of: ".", with: "")
        return "at \(h)\(minutes)\(half)"
    }

    static func dayPhrase(_ day: MemoryDay, clock: HandsClock) -> (words: String, past: Bool)? {
        let today = SpeaksFirstOpening.iso(clock.now.timeIntervalSince1970, clock.calendar)
        guard let from = MemoryDay.fromISO(today), let name = SpeaksFirstOpening.weekday(day.iso) else { return nil }
        let date = "\(day.monthName.prefix(1).uppercased() + day.monthName.dropFirst()) \(day.day)"
        switch day.ordinal - from.ordinal {
        case 0: return ("today", false)
        case 1: return ("tomorrow", false)
        case 2...6: return (name, false)
        case -1: return ("yesterday", true)
        case -6 ... -2: return ("on \(name)", true)
        case 7...: return ("\(name), \(date)", false)
        default: return ("on \(name), \(date)", true)
        }
    }

    // MARK: a day, or a week

    /// The things of their own they told her for the span asked about, the soonest day first, each with its later word.
    private func dayAnswer(_ text: String, clock: HandsClock) -> String? {
        guard let span = Self.span(text, clock: clock) else { return nil }
        var kept: [(day: String, line: String)] = []
        for (i, m) in mentions.enumerated() {
            guard m.says, let day = Self.day(m, clock: clock)?.iso, span.contains(day), HandsOwn.theirs(m.text, asked: nil, names: known), !Self.pastOfTheirs.matches(m.text),
                  Self.plainlyOver(m.text) == nil else { continue }
            var line: String?
            switch since(i, subject: [], clock: clock) {
            case .nothing: line = stated(m, clock: clock)
            case .someone: line = told(m, clock: clock) + " " + stillOn(m, clock: clock)
            case .said(let later):
                // Said again as so: that one is listed for itself, on whatever day it gives. Off or done: not listed.
                if HandsOwn.theirs(later.text, asked: nil, names: known), Self.day(later, clock: clock) != nil, plain(later.text) { continue }
                if Self.plainlyOver(later.text) != nil || Self.takesBack(later.text) { continue }
                line = heard(later, about: m, clock: clock)
            }
            if let line, !kept.contains(where: { $0.line == line }) { kept.append((day, line)) }
        }
        guard !kept.isEmpty else { return nil }
        let order = kept.enumerated().sorted { ($0.element.day, $0.offset) < ($1.element.day, $1.offset) }.map(\.element.line)
        return order.prefix(Self.mostListed).joined(separator: " ")
    }

    /// At most this many of their rows in one answer.
    static let mostListed = 3

    /// The ISO days the question asks about: the day it names, the rest of the week, the next one, or today and tomorrow.
    static func span(_ text: String, clock: HandsClock) -> ClosedRange<String>? {
        func iso(_ d: Date) -> String { SpeaksFirstOpening.iso(d.timeIntervalSince1970, clock.calendar) }
        guard let today = MemoryDay.fromISO(iso(clock.now)) else { return nil }
        let toSunday = (7 - today.ordinal % 7) % 7  // ordinal 1 was a Monday
        if case .scope(let scope)? = HandsCalendarAsk.read(text, clock: clock) {
            return iso(scope.start)...max(iso(scope.start), iso(scope.end.addingTimeInterval(-1)))
        }
        if let m = sharesWeek.search(text) {
            if m.group(1)?.lowercased() == "next" { return today.adding(days: toSunday + 1).iso...today.adding(days: toSunday + 7).iso }
            return today.iso...today.adding(days: toSunday == 0 ? 7 : toSunday).iso  // on a Sunday, the one coming
        }
        return today.iso...today.adding(days: 1).iso
    }

    // MARK: the hands' replies

    /// A calendar reply with what they told her first. `reply`: what the calendar gave. A calendar she cannot read, or
    /// one that holds nothing for what they asked, gets their own words before it; any other stands as it is.
    func withCalendar(_ reply: HandsReply, text: String, clock: HandsClock) -> HandsReply {
        let denied = reply.text == HandsLine.calendarDenied
        let nothing = reply.text == HandsLine.calendarEmpty || reply.text.hasPrefix(HandsCalendarAsk.nothingLead)
        guard denied || nothing, let known = calendarAnswer(text, clock: clock) else { return reply }
        var out = reply
        out.text = known + " " + (denied ? HandsLine.calendarUnchecked : reply.text)
        out.history = nil
        return out
    }
}

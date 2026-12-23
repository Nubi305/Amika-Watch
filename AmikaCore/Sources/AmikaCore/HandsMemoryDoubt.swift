import Foundation

// docs/briefs/her-sense.md, review-69 round 4 (D-27843): when a later word of theirs is doubt on a thing they told her.
// Only when it is about that thing AND says it changed: a word of change, or another day or time for it. A neutral word
// on it ("Bought shoes for the interview"), or a line about anything else, is no doubt; "still on" takes a doubt back.
// One rule for all who speak from memory: her hands (HandsMemoryCalendar.swift), her own lines
// (SpeaksFirstOpening.calledOff) and what the morning's first prompt holds (TomorrowPack).

enum HandsDoubt {
    typealias Mention = HandsMemory.Mention

    /// Says a thing it is said OF has changed, is over, or may not be. Read only in a line that names the thing.
    static let change = HandsPattern(#"n't\b|\b(?:not|never|no|cannot|cant|wont|isnt|cancel\w*|scrap\w*|scratch\w*|skip\w*|ditch\w*|bin (?:it|that|the|my)|binned|binning|bail\w*|(?:re)?mov(?:e|ed|ing)|push(?:ed|ing)?|chang(?:e|ed|ing)|swap\w*|switch\w*|postpon\w*|delay\w*|reschedul\w*|rearrang\w*|rebook\w*|instead|any ?more|no longer|wrong|mistake|mistaken|mixed up|done|finished|already|missed|clash\w*|fell through|might|may be|maybe|perhaps|not sure|unsure|probably|brought forward|put (?:\w+ )?(?:back|off)|turned (?:\w+ )?down|(?:drop|dropp)(?:ed|ing)?(?! (?:by|in|off|me|you|him|her|them|us)\b)|off(?! (?:to|work)\b)|(?:is|are|was|it's|that's|all) over|went|closed|closing|shut|bust|retired|on holiday|on strike|ill|flu|sick(?! of)|quit|quitting|gave up|giving up|waste|double[- ]?booked|someone else|somebody else|so much for|rather|dead|(?<!run )(?<!ran )out of|bothering|stopped|(?:pull|back|drop)(?:ed|p?ing|ped)? out|away(?! from)|abandoned|axed|shelved|on hold|on ice|(?:fallen|falling|falls) through|withdr\w+|unavailable|unlikely|in doubt|up in the air|tbc|unconfirmed|fully booked|sold out|can only|shifted|shunted|bumped|(?:is|are|it's|be) (?:later|earlier|sooner)|(?:passed|failed|aced|flunked) (?:my|the|it|that)|too (?:ill|busy|tired|late)|other plans|(?:gave|given|handed|handing|giving) (?:my|the|up|away|over)|lost (?:it|the|my|our)|took (?:my|the|that)|had (?:my|the) \w+ (?:done|out|taken)|taken|broke)\b"#)
    /// A "not" that is no word on whether it stands: how they feel of it, what it is like.
    static let neutralNo = HandsPattern(#"\b(?:not|never|can't|cannot|cant|don't|didn't|isn't|aren't|won't|haven't|i'm not|no) (?:(?:really|very|so|too|that|all|even|exactly|let me|been|particularly) )*(?:look(?:ing)? forward(?: to)?|wait|nervous|scared|worried|anxious|excited|ready|prepared|know (?:what|where|how|who)|sure (?:what|where|how|who)|decided what|sle(?:pt|ep)|stop thinking|like|love|enjoy|hate|mind|forget|forgotten|remember|bad|hard|easy|far|long|cheap|expensive|fun|scary|painful|great|ideal|big deal|problem|worries|idea (?:what|where|how|who)|been|had an?|done an?|seen|finished|started)\b"#)
    /// The same said with no name of the thing: "it's off", "they can't see me", "Wren pulled the plug on it".
    private static let saidOfIt = HandsPattern(#"\b(?:can't|cant|cannot|couldn't) (?:go|make it|see me|do it|fit me in|come)\b|\bnot (?:going(?! to)|coming|doing it|happening)\b|\bnever ?mind\b|\bscratch that\b|\bforget it\b|\bon the waiting list\b|\b(?:it|that|they)(?:'s|'re| is| are| got| was)? (?:\w+ )?(?:off|cancell?ed|postponed|moved|put back|pushed back|brought forward|called off|scrapped|not on)\b(?! (?:to|the|my|our|a)\b)"#)
    /// The same, plain enough that no other thing in the line can be meant.
    private static let doneToIt = HandsPattern(#"\b(?:pulled the plug on|got out of|getting out of|called off|calling off|binned|ditched|scrapped|skipped|skipping|dropped|cancell?ed|moved|postponed|rescheduled|missed|gave up on|swapped|turned down|bailed on|backed out of|pulled out of) (?:it|that)(?=[^\w]|$)(?! \w+(?:'s)? (?:to|into|onto)\b)|\b(?:i|we|they|he|she)(?:'ve| have| had| just)? (?:cancell?ed|rescheduled|postponed|bailed|backed out|pulled out)(?=\s*(?:[.!,;]|$))|\bgot out of it\b|\bturned (?:it|that) down\b"#)
    private static let thatOne = HandsPattern(#"\bthat (?:one|slot|time|spot|place|booking|appointment)\b"#)
    /// It stands: takes an earlier doubt back.
    static let confirms = HandsPattern(#"\b(?:still|definitely|all|back|it's|is|are) (?:on|going ahead|happening|good|set|booked|standing|stands)(?=\s*(?:[.!,;]|$|for\b|on\b|at\b|then\b|after all\b|with\b|as\b|mon|tues|wed|thurs|fri|sat|sun))|\bconfirmed\b|\bgoing ahead\b|\bstill (?:is )?(?:on )?(?:mon|tues|wednes|thurs|fri|satur|sun)day\b"#)
    private static let negated = HandsPattern(#"n't\b|\b(?:not|never|no longer|if|whether|unless|un\w*confirmed|hasn't|haven't)\b"#)
    /// "Or rather my brother does.": the rest of the same message takes a turn.
    private static let turnsRound = HandsPattern(#"^(?:or|but|except|only|although|though|well|wait|no|nope|actually|i mean|sorry|rather|just)\b"#)
    private static let startsWithIt = HandsPattern(#"^(?:(?:oh|ok|okay|so|and|but|ugh|well|then|now|yeah|yes|no|wait|sorry|actually|turns out)[, ]+)*(?:it|that)(?:'s| is|'ll be| will be)\b(?!.*\btoday\b)"#)
    /// In one of theirs itself: it is not firm.
    static let ownDoubt = HandsPattern(#"\b(?:if|unless|kidding|joking|cancel\w*|not sure|unsure|might (?:not|have|move|change|cancel)|maybe not|or maybe|called off|depends|depending)\b"#)

    static var patterns: [HandsPattern] {
        [change, neutralNo, saidOfIt, doneToIt, thatOne, confirms, negated, turnsRound, startsWithIt, ownDoubt, dayOff]
    }

    static func changes(_ text: String) -> Bool { change.matches(neutralNo.sub(" ", MemoryRules.straight(text))) }

    // MARK: what a line is about

    private static let small = MemoryRules.stems("everything everybody everyone all nothing anything something work working works ill now sorry looking look empty clear free back open actually turns turned out just really guess think well okay yes yeah tell told said say called call rang know someone them they gets got put after again more much then set still confirmed ahead happening definitely do does did go goes make sure any wait")
    private static let determiners: Set<String> = ["my", "our", "the", "a", "an", "his", "her", "their", "this", "that", "no"]
    private static let noThing: Set<String> = ["lot", "bit", "moment", "call", "phone", "way", "plug", "end", "one", "slot", "spot", "whole", "only", "waiting", "appointment", "booking", "day", "time", "week", "weekend", "wait", "worries"]

    /// Whether a line names some thing of its own ("a parcel", "the party", "my yoga"), other than `thing`.
    private static func namesAThing(_ words: [OwnWord], but thing: Set<String>) -> Bool {
        words.enumerated().contains { i, w in
            guard thing.isDisjoint(with: MemoryRules.stems(w.low)), !HandsOwn.isWhen(w.low), !noThing.contains(w.low), !change.matches(w.low),
                  !HandsOwn.iWords.contains(w.low), !HandsOwn.verbs.contains(w.low), !["he", "she", "they", "it", "you", "that", "this"].contains(w.low) else { return false }
            if SpeaksFirstOpening.eventHeads.contains(w.low), !["call", "day", "show", "move", "run", "play", "date", "visit", "walk", "talk", "ride", "review", "meet"].contains(w.low) { return true }
            return i > 0 && determiners.contains(words[i - 1].low)
        }
    }

    /// The stems that name the thing in their sentence: what happens on a day and the words that say which.
    static func core(_ text: String) -> Set<String> {
        if let plain = HandsOwn.plainThing(text) { return MemoryRules.stems(plain) }
        let w = HandsOwn.words(text)
        var out = Set<String>()
        for (i, word) in w.enumerated() where SpeaksFirstOpening.eventHeads.contains(word.low) && !HandsOwn.isWhen(word.low) {
            out.formUnion(MemoryRules.stems(word.low))
            var j = i - 1
            while j >= 0, i - j <= 2, !determiners.contains(w[j].low), !HandsOwn.verbs.contains(w[j].low), !HandsOwn.handing.contains(w[j].low),
                  !HandsOwn.iWords.contains(w[j].low), !HandsOwn.isWhen(w[j].low), !w[j].low.hasSuffix("ing") || SpeaksFirstOpening.plainFirst.contains(w[j].low) {
                out.formUnion(MemoryRules.stems(w[j].low)); j -= 1
            }
        }
        return out.isEmpty ? MemoryRules.topic(text).subtracting(HandsMemory.verbsOfThings).subtracting(MemoryRules.whenWords).filter { !$0.contains(where: \.isNumber) } : out
    }

    /// Whether the line names `thing`, and the thing it names is the one of whoever is asked about (`owner`: theirs when
    /// empty). "My hair appointment" is not the dentist's, "my sister's dentist" is not theirs.
    private static func names(_ w: [OwnWord], _ thing: Set<String>, _ generic: Set<String>, owner: Set<String>, known: Set<String>, with company: Set<String> = []) -> Bool {
        /// "Rain's stopped tennis": here "'s" is "has" or "is", and nobody owns it.
        let does = Set(w.indices.dropFirst().filter { (w[$0].low.hasSuffix("ed") || w[$0].low.hasSuffix("ing")) && w[$0 - 1].low.hasSuffix("'s") }.map { w[$0 - 1].low })
        func person(_ x: OwnWord) -> Bool { HandsOwn.isPerson(x, names: known, but: thing) || HandsOwn.owns(x) && !does.contains(x.low) && thing.isDisjoint(with: MemoryRules.stems(HandsMemory.bare(x.low))) }
        for (i, x) in w.enumerated() {
            let stems = MemoryRules.stems(HandsMemory.bare(x.low)), before = i > 0 ? w[i - 1].low : ""
            let isThing = !stems.isDisjoint(with: thing), isKind = !stems.isDisjoint(with: generic)
            guard isThing || isKind else { continue }
            // A word that only says what kind it is ("test", "appointment") names it when nothing says another one.
            if isKind || (thing.count > 1 && SpeaksFirstOpening.eventHeads.contains(x.low)) {
                let free = i == 0 || determiners.contains(before) || HandsOwn.isWhen(before) || HandsOwn.verbs.contains(before) || HandsOwn.openers.contains(before)
                    || HandsOwn.handing.contains(before) || !thing.isDisjoint(with: MemoryRules.stems(before)) || before.hasSuffix("ed") || before.hasSuffix("ing")
                guard free else { continue }
            }
            let ahead = w[..<i]
            if !owner.isEmpty {
                let who = w.contains { !owner.isDisjoint(with: MemoryRules.stems(HandsMemory.bare($0.low))) }
                let mine = ahead.contains { HandsOwn.iWords.contains($0.low) || HandsOwn.myWords.contains($0.low) }
                if who || (!mine && !ahead.contains(where: person) && !w.contains { ["has", "have"].contains($0.low) }) { return true }
                continue
            }
            if ahead.isEmpty || ["the", "that", "this", "no"].contains(before) { return true }
            let own = ahead.lastIndex { HandsOwn.myWords.contains($0.low) }
            if let own, !w[(own + 1)..<i].contains(where: person) { return true }
            // "Teodor cancelled dinner": the dinner is with Teodor, so it is that one.
            if !ahead.contains(where: { person($0) && company.isDisjoint(with: MemoryRules.stems(HandsMemory.bare($0.low))) }) { return true }
        }
        return false
    }

    // MARK: the rule

    /// The newest later line that puts `mentions[i]` in doubt, or nil: it stands as they told it. `subject`: the stems
    /// asked about; `owner`: the stems of whose it is, empty for theirs; from `until` on (its day is over) a bare "it" is
    /// some other thing.
    static func on(_ i: Int, in mentions: [Mention], subject: Set<String> = [], owner: Set<String> = [], known: Set<String> = [], until: Double? = nil, day: (Mention) -> MemoryDay?) -> Mention? {
        let base = mentions[i], baseDay = day(base), hour = HandsMemory.hour(base.text)
        let core = core(base.text)
        let all = core.union(subject).subtracting(owner)
        let generic = HandsMemory.genericThings
        let kind = all.intersection(generic), thing = all.subtracting(generic).isEmpty ? all : all.subtracting(generic)
        let weekday = baseDay.flatMap { SpeaksFirstOpening.weekday($0.iso) }?.lowercased()
        let company = Set(HandsOwn.words(base.text).filter { HandsOwn.isPerson($0, names: known, but: all) }.flatMap { MemoryRules.stems(HandsMemory.bare($0.low)) })
        var doubt: Mention?, clear = true  // clear: no other thing was named since, so "it" is still this one
        for m in mentions[(i + 1)...] {
            let text = MemoryRules.straight(m.text), w = HandsOwn.words(text), stems = MemoryRules.stems(text)
            let near = clear && m.turn <= base.turn + 6 && until.map { m.at < $0 } ?? true
            let other = namesAThing(w, but: all)
            let named = names(w, thing, kind, owner: owner, known: known, with: company)
            let left = MemoryRules.topic(text).subtracting(small).subtracting(all).subtracting(MemoryRules.whenWords).filter { !$0.contains(where: \.isNumber) }
            let changed = changes(text), rest = left.subtracting(MemoryRules.stems(changeWords(text)))
            let another = !named && other
            defer { if another { clear = false } }

            // It stands, said again: no doubt is left.
            let itself = named || (near && !other && left.count <= 1)
            if itself, confirms.matches(text), !negated.matches(neutralNo.sub(" ", text)) { doubt = nil; continue }
            // A weekday whose date is not read ("the exam is Wednesday", said on a Wednesday) is still another day.
            let otherWeekday = weekday.map { on in Self.weekdays.contains { $0 != on && w.map(\.low).contains($0) } && !text.lowercased().contains(on) } ?? false
            let moved = day(m).map { d in baseDay.map { $0 != d } ?? false } ?? otherWeekday
            let later = HandsMemory.hour(text).map { h in hour.map { !same($0, h) } ?? false } ?? false
            if named {
                let someoneElses = owner.isEmpty && HandsOwn.names(someoneIn: text, names: known, but: all)
                let tells = !HandsMemory.pastOfTheirs.matches(text)
                if changed || ((moved || later) && tells && !someoneElses) { doubt = m; continue }
                // The same day again, said plainly.
                if let d = day(m), d == baseDay, !later { doubt = nil }
                continue
            }
            if near {
                if doneToIt.matches(text) || (thatOne.matches(text) && changed) { doubt = m; continue }
                if !other, saidOfIt.matches(text) || SpeaksFirstGate.found(SpeaksFirstOpening.movedBare, text)
                    || (HandsMemory.mistaken.matches(text) && (rest.isEmpty || weekday.map(text.lowercased().contains) == true)) { doubt = m; continue }
                if !other, moved || later, startsWithIt.matches(text), rest.isEmpty { doubt = m; continue }
            }
            if m.turn == base.turn, base.turn > 0, turnsRound.matches(text), changed || HandsOwn.names(someoneIn: text, names: known, but: all) { doubt = m; continue }
            // "Friday's off", "I'm free Friday now": the day, a change, and nothing else named.
            if let weekday, text.lowercased().contains(weekday), changed || dayOpen.matches(text), rest.isEmpty, !other { doubt = m; continue }
            // "Odile can't make it": who was to be there, or whose it is, and no other plan.
            // "Noor's off tomorrow" is a day off work, and says nothing of Noor's birthday.
            let who = company.union(owner)
            let changedFor = owner.isEmpty ? changed : changes(dayOff.sub(" ", text))
            if !who.isEmpty, !stems.isDisjoint(with: who), changedFor, !w.contains(where: { SpeaksFirstOpening.eventHeads.contains($0.low) && !HandsOwn.isWhen($0.low) }),
               !w.enumerated().contains(where: { i, x in i > 0 && ["his", "her", "their"].contains(w[i - 1].low) && !HandsOwn.isWhen(x.low) }) { doubt = m }
        }
        return doubt
    }
    private static let weekdays = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
    private static let dayOff = HandsPattern(#"\b\w+(?:'s| is| was| has)? (?:\w+ )?off(?= (?:today|tonight|tomorrow|work|this|next|on|until|all|for)\b|\s*(?:[.,!]|$))"#)
    private static let dayOpen = HandsPattern(#"\b(?:free|empty|clear|open)\b"#)

    private static func changeWords(_ text: String) -> String {
        guard let re = change.regex else { return "" }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }.joined(separator: " ")
            + " " + HandsOwn.words(text).map(\.low).filter { $0.hasSuffix("n't") }.joined(separator: " ")
    }

    /// "at 3" and "at 3pm" are one time.
    private static func same(_ a: String, _ b: String) -> Bool {
        func cut(_ s: String) -> String { s.replacingOccurrences(of: #"(?::00)?\s*[ap]m$"#, with: "", options: .regularExpression) }
        let half = a.hasSuffix("m") && b.hasSuffix("m")
        return half ? a == b : cut(a) == cut(b)
    }

    /// The same rule for a row of her memory and the words they said since (her own lines, the morning's prompt).
    static func casts(on text: String, at: Double, eventOn: String?, later: [SpeaksFirstHeard], calendar: Calendar) -> Bool {
        func day(_ m: Mention) -> MemoryDay? {
            if let on = m.eventOn, !on.isEmpty { return MemoryDay.fromISO(on) }
            return MemoryDay.fromISO(SpeaksFirstOpening.iso(m.at, calendar)).flatMap { MemoryRules.eventDay(m.text, said: $0) }
        }
        var all = [Mention(text: text, at: at, turn: 0, eventOn: eventOn, says: true)]
        for (n, h) in later.enumerated() {
            for s in MemoryRules.sentences(MemoryRules.straight(h.text)) where !HandsMemory.asks.matches(s) { all.append(Mention(text: s, at: h.at, turn: n + 1, eventOn: nil, says: true)) }
        }
        return all.count > 1 && on(0, in: all, until: SpeaksFirstOpening.end(of: SpeaksFirstSource(key: "", text: text, eventOn: eventOn, at: at, learned: false), calendar: calendar)?.timeIntervalSince1970, day: day) != nil
    }
}

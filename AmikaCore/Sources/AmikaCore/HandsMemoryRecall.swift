import Foundation

// docs/briefs/her-sense.md, round 5: "what did I tell you about my sister?" is answered with what they said, quoted
// whole with when they said it, never with her model's story of it (on 2026-12-22 the phone's own model, given "my
// sister Maya is visiting on Friday, she loves hiking", said they planned to take Maya hiking). Taken as `.facts`
// (HandsIntent): read from her memory, and never looked up on the web. What this file has no words for (a thing said in
// other words, "what did I say yesterday?") stays her mind's. Every name here and in the tests is made up.

/// The question itself: a closed form, the whole utterance.
enum HandsTold {
    enum Ask: Equatable {
        /// "what did I tell you about …": anything of theirs.
        case said(String)
        /// "what do you know about …", "tell me about …": only what is plainly theirs; the rest is the public world's.
        case known(String)
        /// "who is my sister?", "what's my sister's name?": the word for what they are.
        case who(String)
        /// "when is Noor's birthday?", "what time is my dentist?", "is my exam tomorrow?": a day or time they told her,
        /// asked in words the calendar hand does not take.
        case when
    }

    private static let lead = #"^(?:(?:hey|hi|ok|okay|so|and|um|uh|amika|please)[,\s]+)*(?:(?:can|could|would|will|do) you (?:please )?(?:tell me |remind me |remember |recall |know )|(?:tell|remind) me (?:again )?)?"#
    private static let tail = #"(?:\s+(?:again|before|earlier|the other day|last time))?$"#
    static let said = HandsPattern(lead + #"(?:what|everything|anything)(?: (?:all|else|exactly))?(?: it (?:is|was)(?: that)?)?(?: (?:did|have|had))? i(?:'ve| have| had)? (?:already |just )?(?:tell|told|say|said|mention|mentioned)(?: (?:to )?you)? (?:about|of|on) (.{2,60}?)"# + tail)
    static let known = HandsPattern(lead + #"(?:what(?: else)? (?:do|can) you (?:know|remember|recall|tell me)|what you (?:know|remember|recall)|(?<=tell me |remind me )) ?about (.{2,60}?)"# + tail)
    static let who = HandsPattern(lead + #"(?:who(?:'s| is)? (?:my|our) ("# + MemoryRules.relation + #")(?: is)?|what(?:'s| is)? (?:my|our) ("# + MemoryRules.relation + #")(?:'s name(?: is)?| is called|(?: is)? called))$"#)
    // Never a habit: "when do I go to the gym?" is what they usually do, and an old sentence is no answer to it.
    static let when = HandsPattern(lead + #"(?:(?:when|what time|what day|what date)(?:'s|'re| is| are) (?:my|our|the|we|[\w'-]+'s|[\w'-]+s') ?(?!.*\b(?:life|turn|chance|luck|time|feel|be|over|happy|better)\b)[\w'-]+(?: [\w'-]+){0,3}|(?:when|what time|what day) am i (?:seeing|meeting|flying|going to see|due at) .{2,40}|(?:is|are) (?:my|our) .{2,40}? (?:today|tonight|tomorrow|this (?:morning|afternoon|evening|week|weekend)|(?:on )?(?:mon|tues|wednes|thurs|fri|satur|sun)day))$"#)
    /// "What did I tell you about interrupting me?" is no question about something kept.
    private static let notAThing = HandsPattern(#"^(?:\w+ing\b(?! )|\w+ing (?:me|my|your|to|on|in|at|with|so|like|that|the|a)\b|(?:me|you|it|this|that|these|those|him|her|them|us|yourself|myself|not|how|what|why|when|who|where|if)\b)"#)

    /// "Am I doing anything tonight?": their day, as "do I have anything tonight" is.
    static let anythingOn = HandsPattern(lead + #"(?:am i|are we) (?:doing|up to) anything (?:today|tonight|tomorrow(?: \w+)?|this (?:morning|afternoon|evening|week|weekend)|(?:on )?(?:mon|tues|wednes|thurs|fri|satur|sun)day(?: \w+)?)$"#)

    static func ask(_ text: String) -> Ask? {
        let s = HandsFacts.said(text), low = s.lowercased()
        if let m = who.search(low), let r = m.group(1) ?? m.group(2) { return .who(r) }
        if when.matches(low) { return .when }
        func topic(_ p: HandsPattern) -> String? {
            // The topic as they wrote it: a name keeps its capital.
            guard let t = p.search(low)?.group(1), let r = low.range(of: t, options: .backwards), !notAThing.matches(t),
                  low.count == s.count else { return nil }
            let from = low.distance(from: low.startIndex, to: r.lowerBound)
            return String(s.dropFirst(from).prefix(t.count)).trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
        }
        if let t = topic(said) { return .said(t) }
        return topic(known).map { .known($0) }
    }

    /// Taken as a hands turn. "Tell me about your day" is talk: the open form counts only with a "my" or a name in it.
    static func asks(_ text: String) -> Bool {
        guard case .known(let topic) = ask(text) else { return ask(text) != nil }
        let low = topic.lowercased()
        return low.hasPrefix("my ") || low.hasPrefix("our ") || !HandsMemory.nameRuns("so " + topic).isEmpty
    }
}

extension HandsMemory {
    /// At most this many of their sentences are said back, the newest.
    static let recalled = 3

    /// Their own words on what they ask about, or nil: her mind answers.
    func recollect(_ text: String, clock: HandsClock) -> String? {
        switch HandsTold.ask(text) {
        case nil: return nil
        case .when: return weAre(text, clock: clock) ?? calendarAnswer(text, clock: clock) ?? dated(text, clock: clock)
        case .who(let relation): return whoTheyAre(relation, clock: clock)
        case .said(let topic): return onTopic(topic, asked: true, clock: clock)
        case .known(let topic): return onTopic(topic, asked: false, clock: clock)
        }
    }

    /// The words for one relation: asked about "my mum", "my mother" is the same one.
    static let sameRelation: [Set<String>] = [
        ["mother", "mum", "mom"], ["father", "dad"], ["grandmother", "grandma", "gran", "nan"], ["grandfather", "grandpa", "granddad", "grandad"],
        ["neighbour", "neighbor"], ["flatmate", "roommate", "housemate"], ["stepmother", "stepmum", "stepmom"], ["stepfather", "stepdad"],
    ]
    private static func forms(_ relation: String) -> Set<String> { sameRelation.first { $0.contains(relation) } ?? [relation] }
    private static let bareRelation = HandsPattern(#"^(?:my|our) (?:(?:little|big|older|younger|old|new|lovely) )?("# + MemoryRules.relation + #")$"#)

    private static let pets: Set<String> = ["cat", "kitten", "dog", "puppy", "rabbit", "bunny", "hamster", "gerbil", "horse", "pony", "parrot", "budgie", "bird", "fish", "tortoise", "turtle", "snake", "lizard"]
    /// "My cat Pixel hides when it rains": Pixel.
    private static func petName(_ pet: String, in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: #"\b(?i:my|our) (?:\w+ )?"# + pet + #",? (?i:is called |is named |called |named )?([A-Z][a-z]+)\b"#) else { return nil }
        let t = MemoryRules.straight(text), ns = t as NSString
        return re.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: 1)) }
    }
    private static let ofTheirs = HandsPattern(#"^(?:my|our) (\w+)$"#)

    private func named(as forms: Set<String>) -> [String] { people.filter { forms.contains($0.relation.lowercased()) }.map(\.name) }

    static let weAsked = HandsPattern(#"\b(?:when|what (?:time|day|date)) are we (\w+ing)\b"#)
    /// "When are we moving?": what they do, not a thing: their own "we're moving" is looked for, never "the dentist moved it".
    private func weAre(_ text: String, clock: HandsClock) -> String?? {
        guard let doing = Self.weAsked.search(HandsFacts.said(text).lowercased())?.group(1) else { return .none }
        let said = SpeaksFirstGate.re(#"(?i)\b(?:we|we're|we are|we'll be|i'm|i am|our|us)\b(?:(?![.!?]).)*\b"# + doing + #"\b"#)
        let own = mentions.indices.filter { SpeaksFirstGate.found(said, MemoryRules.straight(mentions[$0].text)) }
        guard let last = own.last, own.allSatisfy({ mentions[$0].says }) else { return .some(nil) }
        let later = doubt(last, subject: MemoryRules.stems(doing), clock: clock)
            .flatMap { HandsDoubt.core($0.text).isDisjoint(with: MemoryRules.stems(mentions[last].text)) ? nil : mentions.lastIndex(of: $0) }
        if let later, !mentions[later].says { return .some(nil) }
        return .some(lines(own + (later.map { own.contains($0) ? [] : [$0] } ?? []), clock: clock))
    }

    /// "Dentist tomorrow at 10.", "The vet is on Friday at 4.": no "my" in it, so the calendar's rule does not take it as
    /// theirs. Said back whole, with when they said it, it is still what they told her, when nobody else is named in it.
    private func dated(_ text: String, clock: HandsClock) -> String? {
        guard case .theirs = whose(text) else { return nil }
        let subject = MemoryRules.stems(HandsFacts.said(text)).subtracting(Self.calendarWords).subtracting(MemoryRules.whenWords)
            .filter { !$0.contains(where: \.isNumber) }
        guard !subject.isEmpty else { return nil }
        let own = mentions.indices.filter { i in
            subject.isSubset(of: MemoryRules.stems(mentions[i].text)) && Self.day(mentions[i], clock: clock) != nil
                && !HandsOwn.names(someoneIn: mentions[i].text, names: known, but: subject)
                // It opens with the thing itself: "Odile has an eye test on Tuesday." is Odile's.
                && HandsOwn.words(mentions[i].text).first { !["the", "a", "an", "oh", "and", "so", "ugh", "ok", "okay"].contains($0.low) }
                    .map { !MemoryRules.stems($0.low).isDisjoint(with: subject) } ?? false
        }
        guard let last = own.last, mentions[last].says else { return nil }
        guard let later = doubt(last, subject: subject, clock: clock) else { return lines([last], clock: clock) }
        return later.says ? mentions.lastIndex(of: later).map { lines([last, $0], clock: clock) } : nil
    }

    private func whoTheyAre(_ relation: String, clock: HandsClock) -> String? {
        let names = named(as: Self.forms(relation))
        guard names.count == 1, let line = about("Who is \(names[0])?", clock: clock) else { return nil }
        // The name is asked for: an old word that they left on a train is no answer to it.
        guard let role = role(names[0]), line.contains(role), !line.hasPrefix("You told me " + role) else { return line }
        // "I quit my job." since then: she asks whether that one is still the boss.
        let since = mentions.lastIndex { Self.has($0.text, names[0]) }.map { mentions[($0 + 1)...] } ?? []
        let ends = Self.endings(MemoryRules.stems(relation))
        return since.contains { ends?.matches($0.text) == true } ? line : "You told me \(role)."
    }

    private func onTopic(_ topic: String, asked: Bool, clock: HandsClock) -> String? {
        let low = topic.lowercased(), shown = low.hasPrefix("my ") || low.hasPrefix("our ") ? "your " + topic.drop { $0 != " " }.dropFirst() : topic
        let relation = Self.bareRelation.search(low)?.group(1).map(Self.forms)
        // The names in it: the ones of the relation, else those they wrote or she knows. "Ravi's sister" is not Ravi.
        var names = relation.map { named(as: $0) } ?? []
        if relation == nil {
            let words = topic.split(separator: " ").map(String.init)
            let own = words.map { Self.bare($0) }.filter { w in knownPerson(w) }
            let whole = Self.nameRuns("so " + topic).first { $0.lowercased() == low }
            names = own.isEmpty ? whole.map { [$0] } ?? [] : own.count == words.count || words.count > 1 && !words.dropLast().contains(where: { $0.lowercased().hasSuffix("'s") }) ? own : []
        }
        // "My cat" is Pixel, by the name they gave.
        let pet = relation == nil && names.isEmpty ? Self.ofTheirs.search(low)?.group(1) : nil
        if let pet, Self.pets.contains(pet) {
            names = Array(Set(named.filter { $0.value.lowercased() == pet }.map(\.key) + held.compactMap { Self.petName(pet, in: $0) }))
        }
        // "Rosa Parks" is not their Rosa.
        if relation == nil, pet == nil, let run = Self.nameRuns("so " + topic).first(where: { $0.contains(" ") }), !held.contains(where: { Self.has($0, run) }) { return nil }
        let person = relation != nil || !names.isEmpty
        guard person else { return onThing(topic, shown: shown, asked: asked, clock: clock) }
        // "What do you know about Lisbon?" is the public world's, unless Lisbon is someone of theirs.
        if !asked, relation == nil, !names.contains(where: knownPerson) { return nil }
        let word = (relation ?? (names.isEmpty ? nil : pet.map { [$0] })).flatMap { r in try? NSRegularExpression(pattern: #"\b(?:my|our) (?:\w+ ){0,2}?(?:"# + r.sorted().joined(separator: "|") + #")\b(?!'s)"#, options: [.caseInsensitive]) }
        func isOn(_ t: String) -> Bool {
            names.contains { Self.hasAnyCase(t, $0) } || word.map { SpeaksFirstGate.found($0, MemoryRules.straight(t)) } ?? false
        }
        var told: [Int] = []
        for i in mentions.indices {
            if isOn(mentions[i].text) { told.append(i); continue }
            if let l = told.last, goesOnAbout(i, from: l) { told.append(i) }
        }
        let neutral = "You've told me about \(shown). Do you want to tell me more?"
        if held.contains(where: { isOn($0) && Self.grieves($0) }) || told.contains(where: { Self.grieves(mentions[$0].text) }) { return neutral }
        guard let last = told.last else {
            if held.contains(where: isOn) { return nil }
            return asked ? "I don't have anything you told me about \(shown). Do you want to tell me now?" : nil
        }
        guard mentions[last].says else { return neutral }
        return lines(told, clock: clock)
    }

    /// A thing of theirs: every word they ask by is in the sentence. Said in other words it is not found here, so
    /// nothing is claimed about what they never said.
    private func onThing(_ topic: String, shown: String, asked: Bool, clock: HandsClock) -> String? {
        let low = topic.lowercased()
        guard asked || low.hasPrefix("my ") || low.hasPrefix("our ") else { return nil }
        let subject = MemoryRules.stems(topic).subtracting(Self.noThing)
        guard !subject.isEmpty else { return nil }
        let own = mentions.indices.filter { subject.isSubset(of: MemoryRules.stems(mentions[$0].text)) }
        guard let last = own.last, own.allSatisfy({ mentions[$0].says }) else { return nil }
        var all = own
        // A later word that it is off or moved belongs beside it, said with no name of the thing.
        if let later = doubt(last, subject: subject, clock: clock) {
            guard later.says, let i = mentions.lastIndex(of: later) else { return nil }
            if !all.contains(i) { all.append(i) }
        }
        return lines(all.sorted(), clock: clock)
    }
    private static let noThing = MemoryRules.stems("my our the a an your this that thing things stuff day days week weekend today tomorrow yesterday tonight morning evening life plans everything anything something")

    /// The newest of them, the oldest first, each with when they said it.
    private func lines(_ at: [Int], clock: HandsClock) -> String {
        var seen = Set<String>()
        let kept = at.reversed().filter { mentions[$0].says && seen.insert(Self.words(mentions[$0].text).lowercased()).inserted }.prefix(Self.recalled).reversed()
        return kept.enumerated().map { quote(mentions[$1], clock: clock, again: $0 > 0) }.joined(separator: " ")
    }

    /// "She rang": about whoever was named just before (`l`), unless anyone else could be meant: another person or a
    /// place with someone in it between ("The dentist is done."), or a "she" for one they called "he".
    func goesOnAbout(_ i: Int, from l: Int) -> Bool {
        let m = mentions[i]
        guard m.turn <= mentions[l].turn + 2, m.turn > 0, m.at - mentions[l].at <= 2 * 3600, Self.aboutThem.matches(m.text) else { return false }
        let they = Self.sheOrHe(m.text), named = Self.sheOrHe(mentions[l].text)
        guard they == nil || named == nil || they == named else { return false }
        return mentions[(l + 1)..<i].allSatisfy { between in
            !HandsOwn.names(someoneIn: between.text, names: known, but: []) && !HandsOwn.words(between.text).contains { Self.seen.contains($0.low) }
        }
    }
    /// Whoever they went to see is "she" in the next line as well.
    static let seen = HandsOwn.visited.union(["dentist", "optician", "nurse", "hygienist", "physio", "physiotherapist", "vet", "barber", "hairdresser", "stylist", "surgeon",
        "gp", "consultant", "specialist", "midwife", "counsellor", "counselor", "lawyer", "solicitor", "plumber", "electrician", "builder", "tutor", "instructor", "trainer",
        "interviewer", "recruiter", "agent", "appointment", "interview", "meeting", "checkup", "lesson", "someone", "somebody", "woman", "man", "girl", "guy", "lady"])
    static let sheWord = HandsPattern(#"\b(?:she|her|hers)\b"#), heWord = HandsPattern(#"\b(?:he|him|his)\b"#)
    /// "she", "he", or nil when both or neither is said.
    private static func sheOrHe(_ text: String) -> String? {
        let t = MemoryRules.straight(text), she = sheWord.matches(t), he = heWord.matches(t)
        return she == he ? nil : she ? "she" : "he"
    }

    private func knownPerson(_ name: String) -> Bool { known.contains(name.lowercased()) }

    static func hasAnyCase(_ text: String, _ name: String) -> Bool { has(text.lowercased(), name.lowercased()) }
}

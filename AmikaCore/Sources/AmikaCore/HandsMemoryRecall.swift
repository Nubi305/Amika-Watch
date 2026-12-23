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
    }

    private static let lead = #"^(?:(?:hey|hi|ok|okay|so|and|um|uh|amika|please)[,\s]+)*(?:(?:can|could|would|will|do) you (?:please )?(?:tell me |remind me |remember |recall |know )|(?:tell|remind) me (?:again )?)?"#
    private static let tail = #"(?:\s+(?:again|before|earlier|the other day|last time))?$"#
    static let said = HandsPattern(lead + #"(?:what|everything|anything)(?: (?:all|else|exactly))?(?: it (?:is|was)(?: that)?)?(?: (?:did|have|had))? i(?:'ve| have| had)? (?:already |just )?(?:tell|told|say|said|mention|mentioned)(?: (?:to )?you)? (?:about|of|on) (.{2,60}?)"# + tail)
    static let known = HandsPattern(lead + #"(?:what(?: else)? (?:do|can) you (?:know|remember|recall|tell me)|what you (?:know|remember|recall)|(?<=tell me |remind me )) ?about (.{2,60}?)"# + tail)
    static let who = HandsPattern(lead + #"(?:who(?:'s| is)? (?:my|our) ("# + MemoryRules.relation + #")(?: is)?|what(?:'s| is)? (?:my|our) ("# + MemoryRules.relation + #")(?:'s name(?: is)?| is called|(?: is)? called))$"#)
    /// "What did I tell you about interrupting me?" is no question about something kept.
    private static let notAThing = HandsPattern(#"^(?:\w+ing\b(?! )|\w+ing (?:me|my|your|to|on|in|at|with|so|like|that|the|a)\b|(?:me|you|it|this|that|these|those|him|her|them|us|yourself|myself|not|how|what|why|when|who|where|if)\b)"#)

    static func ask(_ text: String) -> Ask? {
        let s = HandsFacts.said(text), low = s.lowercased()
        if let m = who.search(low), let r = m.group(1) ?? m.group(2) { return .who(r) }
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

    private func named(as forms: Set<String>) -> [String] { people.filter { forms.contains($0.relation.lowercased()) }.map(\.name) }

    private func whoTheyAre(_ relation: String, clock: HandsClock) -> String? {
        let names = named(as: Self.forms(relation))
        guard names.count == 1 else { return nil }
        return about("Who is \(names[0])?", clock: clock)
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
        let person = relation != nil || !names.isEmpty
        guard person else { return onThing(topic, shown: shown, asked: asked, clock: clock) }
        // "What do you know about Lisbon?" is the public world's, unless Lisbon is someone of theirs.
        if !asked, relation == nil, !names.contains(where: knownPerson) { return nil }
        let word = relation.flatMap { r in try? NSRegularExpression(pattern: #"\b(?:my|our) (?:\w+ ){0,2}?(?:"# + r.sorted().joined(separator: "|") + #")\b(?!'s)"#, options: [.caseInsensitive]) }
        func isOn(_ t: String) -> Bool {
            names.contains { Self.hasAnyCase(t, $0) } || word.map { SpeaksFirstGate.found($0, MemoryRules.straight(t)) } ?? false
        }
        var told: [Int] = []
        for i in mentions.indices {
            if isOn(mentions[i].text) { told.append(i); continue }
            // "She rang": about whoever was named just before.
            if let l = told.last, mentions[i].turn <= mentions[l].turn + 2, mentions[i].turn > 0, Self.aboutThem.matches(mentions[i].text),
               mentions[(l + 1)..<i].allSatisfy({ !HandsOwn.names(someoneIn: $0.text, names: known, but: []) }) { told.append(i) }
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

    private func knownPerson(_ name: String) -> Bool { known.contains(name.lowercased()) }

    static func hasAnyCase(_ text: String, _ name: String) -> Bool { has(text.lowercased(), name.lowercased()) }
}

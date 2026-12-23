// What a question asks, put to what she keeps (memory.py `_who_asked`, `_add_pronouns`, `_about_me`, `_done_since`,
// `_earlier` and the parts of `recall` that use them; the rules are in MemoryAsk.swift).

import Foundation

/// A question read against her facts: whom it is about, and which facts have a word of it that is not in their text (a
/// topic, or the person a "she" in them is).
struct MemoryAsked {
    var who: Set<String> = []
    var latest = false
    /// The facts (row ids) that carry a word they do not say themselves.
    var marked: [String: Set<Int64>] = [:]
    var ofThem: Set<Int64> = []
    /// What of theirs has a name ("my car's ... called Doris"): Doris is theirs, not someone.
    var things: Set<String> = []
    var query: [(String, Double)]
    let index: FactIndex

    init(query: [(String, Double)], index: FactIndex) {
        self.query = query
        self.index = index
    }

    func has(_ id: Int64, _ word: String) -> Bool {
        index.entries[id]?.stems.contains(word) == true || marked[word]?.contains(id) == true
    }

    /// The facts (not core) with `word`.
    func facts(with word: String) -> Set<Int64> {
        guard let more = marked[word] else { return index.postings[word] ?? [] }
        return (index.postings[word] ?? []).union(more)
    }

    func stems(_ id: Int64) -> Set<String> {
        var out = index.entries[id]?.stems ?? []
        for (word, ids) in marked where ids.contains(id) { out.insert(word) }
        return out
    }
}

extension MemoryStore {
    /// memory.py `recall`, "what it is about, whose, and of which days". `df` gets how many facts are on each topic asked.
    func asked(_ message: String, _ index: FactIndex, _ relations: OrderedMap<String>, _ start: [(String, Double)],
               _ df: inout [String: Int]) -> MemoryAsked {
        typealias R = MemoryRules
        var out = MemoryAsked(query: start, index: index)
        let who = whoAsked(message, index, relations)
        out.who = who
        if !who.isEmpty {
            addPronouns(&out)
            let both = who.subtracting(R.kinStems).filter { df[$0] != nil }  // nobody they never named
            if !both.isEmpty, R.andMe.test(message) {  // "Where are Mia and I off to?": a note with "we" in it is of both
                let named = who.reduce(into: Set<Int64>()) { $0.formUnion(out.facts(with: $1)) }
                let ours = index.having("we") { R.weWord.test($0.text) }.subtracting(named)
                for w in both { out.marked[w, default: []].formUnion(ours) }
            }
        }
        var query = OrderedMap<Double>()
        for (s, much) in start { query[s] = much }
        for w in who.sorted() { query[w] = max(query[w] ?? 0, 0.9) }
        for t in R.topicsAsked(message).sorted() {
            let on = index.onTopic(t)
            if on.isEmpty { continue }
            out.marked[t] = on
            df[t] = on.count
            query[t] = 0.9
        }
        // "What night do I sing?": sing; "...when I'm not at work?": less
        for (part, much) in [(R.slotAsked, 0.0), (R.whenPart, 0.5)] {
            guard let m = part.search(message) else { continue }
            let rest = R.stems(String(message[..<m.start]) + " " + String(message[m.end...])).filter { query.contains($0) }
            if rest.isEmpty && !query.keys.contains(where: { $0.hasPrefix("#") }) { continue }
            for w in R.stems(m.group(0) ?? "").subtracting(rest) {
                for near in Set([w]).union(R.synonyms[w] ?? []) where !rest.contains(near) && !who.contains(near) {
                    if let now = query[near] { query[near] = now * much }
                }
            }
        }
        out.query = query.items.filter { $0.1 != 0 }
        out.ofThem = who.reduce(into: Set<Int64>()) { $0.formUnion(out.facts(with: $1)) }
        if !who.isEmpty && R.latestAsked.test(message) {
            let about = Set(out.query.map(\.0)).subtracting(who).subtracting(R.latestWords)
            out.latest = !about.contains { word in !out.facts(with: word).isDisjoint(with: out.ofThem) }
        }
        if who.isEmpty {
            for id in index.having("called", { R.calledName.test($0.text) && !R.someoneByRole.test($0.text) && R.whose($0.text) == "mine" }) {
                for m in R.calledName.finditer(index.entries[id]?.fact.text ?? "") { out.things.insert(R.stem((m.group(1) ?? "").pyLower)) }
            }
        }
        return out
    }

    /// memory.py `_who_asked`: the people a question is about, by stems: who it names, and the name of whom it names by
    /// what they are to them ("my aunt": aunt, philippa). Empty when it asks of their own things only ("my dentist").
    private func whoAsked(_ message: String, _ index: FactIndex, _ relations: OrderedMap<String>) -> Set<String> {
        typealias R = MemoryRules
        let named = R.someone(message, known: Set(relations.keys)).subtracting(R.holidays)
        let roles = Set(R.someoneByRole.finditer(message).compactMap { Py.split(($0.group(0) ?? "").pyLower).last.map { R.stem($0) } })
        let kin = named.union(roles.intersection(R.kinStems))
        if kin.isEmpty && !(!roles.isEmpty && R.latestAsked.test(message)) && !R.whoAsked.test(message) { return [] }
        var who = kin.union(roles)
        for r in roles { who.formUnion((R.synonyms[r] ?? []).intersection(R.roleStems)) }  // "my boss": a team lead
        if named.subtracting(roles).subtracting(R.kinStems).isEmpty {  // no name said: what they are leads to it
            for id in roles.reduce(into: Set<Int64>(), { $0.formUnion(index.postings[$1] ?? []) }) {
                for pair in R.namesOfRoles(R.unwrapped(index.entries[id]?.fact.text ?? "")) where roles.contains(pair.role) {
                    who.insert(pair.name)
                }
            }
        }
        return who
    }

    /// memory.py `_add_pronouns`: "My mum lives in Galway", then "Her name is Orla": a note that starts with he, she or
    /// they (or has him or her in it, and names nobody else) is of whom the note just before it named, within
    /// `pronounMinutes`.
    private func addPronouns(_ asked: inout MemoryAsked) {
        typealias R = MemoryRules
        let index = asked.index
        let hits = asked.who.reduce(into: Set<Int64>()) { $0.formUnion(asked.facts(with: $1)) }
        let order = index.lifeOrder()
        for from in hits.compactMap({ index.placeInLife($0) }).sorted() {
            var i = from
            while i + 1 < order.count {
                let next = order[i + 1]
                let text = index.entries[next.id]?.fact.text ?? ""
                guard next.at - order[i].at <= R.pronounMinutes * 60,
                      R.ofThem.match(text) != nil || (R.himOrHer.test(text) && !R.isAnothers(R.firstPerson.sub(text, " "))) else { break }
                for w in asked.who where asked.has(order[i].id, w) { asked.marked[w, default: []].insert(next.id) }
                i += 1
            }
        }
    }

    /// memory.py `_about_me`: asked all she knows of them: the newest note of theirs on each thing a friend would name,
    /// then the people.
    func aboutMe(_ index: FactIndex) -> [MemoryFact] {
        func newest(_ ids: Set<Int64>) -> [MemoryFact] {
            ids.compactMap { index.entries[$0] }.filter { !$0.core }
                .sorted { $0.fact.at != $1.fact.at ? $0.fact.at > $1.fact.at : $0.id < $1.id }.map(\.fact)
        }
        var out: [MemoryFact] = []
        for topic in MemoryRules.aboutMeTopics {
            let found = newest(index.onTopic(topic)).first { f in
                f.kind != "person" && !out.contains { $0.key == f.key } && !MemoryRules.isAnothers(MemoryRules.unwrapped(f.text))
            }
            if let found { out.append(found) }
        }
        return out + newest(index.persons)
    }

    /// memory.py `_done_since`: for each event of theirs in `shown` that has come: the later note that says it is done,
    /// which takes its place.
    func doneSince(_ index: FactIndex, _ shown: [MemoryFact]) -> [String: MemoryFact] {
        let events = shown.filter { !($0.eventOn ?? "").isEmpty && $0.key.hasPrefix("life:") }
        guard let first = events.map(\.at).min() else { return [:] }
        let done = index.having("done") { $0.key.hasPrefix("life:") && MemoryRules.doneSaid.test($0.text) }
            .compactMap { index.entries[$0] }.filter { $0.fact.at > first }
            .sorted { $0.fact.at != $1.fact.at ? $0.fact.at < $1.fact.at : $0.id < $1.id }
            .flatMap { e in MemoryRules.sentences(e.fact.text).flatMap { MemoryRules.finished($0) }.map { (e.fact, $0) } }
        var out: [String: MemoryFact] = [:]
        for old in events {
            let words = MemoryRules.stems(old.text)
            for (f, thing) in done where f.at > old.at && f.key != old.key && (old.eventOn ?? "") <= day(f.at).iso
                && words.isSuperset(of: thing) { out[old.key] = f }
        }
        return out
    }

    /// memory.py `_earlier`: the notes of theirs a later one on the same thing follows: it answers the question about as
    /// well, and they have two words or topics in common ("tea, two sugars", then "no sugar in my tea"), or one when the
    /// later says it changed. They are given with their day. Asked the latest on someone, all but the newest.
    func earlier(_ asked: MemoryAsked, _ facts: [MemoryFact], _ score: [Int64: Double], core: [MemoryFact]) -> Set<String> {
        typealias R = MemoryRules
        struct Note { let fact: MemoryFact; let stems: Set<String>; let values: Set<String>; let score: Double; let day: MemoryDay }
        let words = Set(asked.query.map(\.0))
        let notes = facts.compactMap { f -> Note? in
            guard let id = asked.index.byKey[f.key] else { return nil }
            return Note(fact: f, stems: asked.stems(id), values: asked.latest ? [] : R.values(f.text), score: score[id] ?? 0, day: day(f.at))
        }
        var out = Set<String>()
        let said = notes.filter { $0.fact.key.hasPrefix("life:") }
        for old in said {
            for new in asked.latest ? said : notes where !["person", "learned"].contains(new.fact.kind) {
                if new.fact.at <= old.fact.at || (new.day == old.day && (asked.latest || !R.putsRight.test(new.fact.text))) { continue }
                if !asked.latest {
                    let both = old.stems.intersection(new.stems)
                    if both.isDisjoint(with: words) { continue }
                    let news = R.news.test(new.fact.text) || R.forGood.test(new.fact.text) || R.putsRight.test(new.fact.text)
                    if both.count < 2 && !(news && both.contains { $0.hasPrefix("#") }) { continue }
                    if !news && !(!old.values.isEmpty && !new.values.isEmpty && old.values != new.values) && !R.newNow.test(new.fact.text) { continue }
                    if new.score < (news ? 0.5 : 0.8) * old.score - R.near { continue }
                    let one = R.whose(old.fact.text), other = R.whose(new.fact.text)
                    if one != other, asked.who.isDisjoint(with: both), !one.isEmpty, !other.isEmpty,
                       !R.calledName.finditer(old.fact.text).contains(where: { R.stem(($0.group(1) ?? "").pyLower) == other }) {
                        continue  // "my dentist's on 14 April" and "Jory's got the dentist" are two things
                    }
                }
                out.insert(old.fact.key)
                break
            }
        }
        if asked.who.isEmpty {  // where they work or live now is a fact she keeps by itself
            for (topic, key) in [("#job", "work"), ("#home", "home")] where words.contains(topic) {
                guard let now = core.first(where: { $0.key == key }) else { continue }
                for old in said where old.stems.contains(topic) && day(now.at) > old.day && R.whose(old.fact.text) == "mine"
                    && R.placed.test(old.fact.text)
                    && R.stems(now.text).intersection(R.stems(old.fact.text)).isSubset(of: R.placedStems) { out.insert(old.fact.key) }
            }
        }
        return out
    }
}

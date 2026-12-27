// What a question asks, put to what she keeps (memory.py `_who_asked`, `_add_pronouns`, `_about_me`, `_done_since`,
// `_earlier` and the parts of `recall` that use them; the rules are in MemoryAsk.swift).

import Foundation

/// A question read against her facts: whom it is about, and which facts have a word of it that is not in their text (a
/// topic, or the person a "she" in them is).
struct MemoryAsked {
    var who: Set<String> = []
    var latest = false
    /// "How's my cousin doing for work?": what the newest word is asked on.
    var newestOn: Set<String> = []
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
        out.query = query.items.filter { $0.1 != 0 && !R.titleStems.contains($0.0) }
        out.ofThem = who.reduce(into: Set<Int64>()) { $0.formUnion(out.facts(with: $1)) }
        if !who.isEmpty && R.latestAsked.test(message) {
            let of = R.roleOf.search(message).map { R.stems($0.group(0) ?? "") } ?? []  // "Wren's teacher" is who it is about, not what
            let about = Set(out.query.map(\.0)).subtracting(who).subtracting(R.latestWords).subtracting(of)
            out.latest = !about.contains { word in !out.facts(with: word).isDisjoint(with: out.ofThem) }
        }
        if !out.latest && R.latestAsked.test(message) {
            out.newestOn = Set(out.query.map(\.0)).subtracting(who).subtracting(R.latestWords)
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
            .subtracting(R.titleStems)
            .subtracting(Set(R.capitals.finditer(message).map { R.stem(($0.group(0) ?? "").pyLower) }).subtracting(R.givenNames))  // an MOT is nobody
        if let of = R.roleOf.search(message) {  // "Wren's teacher" is whoever a note says that is, not Wren
            let whom = R.stem((of.group(1) ?? "").pyLower), role = R.stem(Py.split((of.group(2) ?? "").pyLower).last ?? "")
            var called = Set<String>()
            for id in (index.postings[whom] ?? []).intersection(index.postings[role] ?? []) {
                for pair in R.namesOfRoles(R.unwrapped(index.entries[id]?.fact.text ?? "")) where pair.role == role { called.insert(pair.name) }
            }
            called.remove(whom)
            if !called.isEmpty { return called }
        }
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
        let goesOn = index.having("goes on") { f in
            f.key.hasPrefix("life:") && (R.ofThem.match(f.text) != nil
                || (R.himOrHer.test(f.text) && !R.isAnothers(R.firstPerson.sub(R.seenBy.sub(f.text, ""), " "))))
        }
        for from in hits.compactMap({ index.placeInLife($0) }).sorted() {
            var i = from
            while i + 1 < order.count {
                let next = order[i + 1]
                guard next.at - order[i].at <= R.pronounMinutes * 60, goesOn.contains(next.id) else { break }
                for w in asked.who where asked.has(order[i].id, w) { asked.marked[w, default: []].insert(next.id) }
                i += 1
            }
        }
    }

    /// What she knows of them, by kind (MemoryKnows): always what her facts say now, so a Forget or a Fix of the fact is one
    /// of the knowledge too. memory.py's `knowledge`. Asked again, only the notes from the first that changed are read. The
    /// first time after a launch reads them all (`warmKnowledge`), and a talk beside it is not kept waiting for the store.
    public func knowledge() throws -> [MemoryKnown] { try knowledge(with: []) }

    /// `fresh`: what they told her a moment ago and she has not learned yet (`justTold`), read after what she keeps.
    func knowledge(with fresh: [MemoryFact]) throws -> [MemoryKnown] {
        let (facts, knows) = try { () throws -> ([MemoryFact], MemoryKnows.Kept) in
            lock.lock(); defer { lock.unlock() }
            return (try self.facts(), try factIndex().knows)
        }()
        return knows.knowledge(facts + fresh, dayOf: day)
    }

    /// Reads what she knows ahead of being asked, off the turn's path.
    public func warmKnowledge() { _ = try? knowledge() }

    /// memory.py `_about_me`: "What do you know about me?", "What do I like?": what she knows of them, by kind, and what to
    /// do with it; nil for any other question. `nothingElse`: her notes had nothing that fits either.
    func aboutMe(_ message: String, today: MemoryDay, budget: Int, nothingElse: Bool = false) throws -> MemoryRecall? {
        guard let kinds = MemoryKnows.askedOfMe(message) else { return nil }
        let (fresh, clear) = try justTold(), known = try knowledge(with: fresh)
        let (lines, tell, _) = MemoryKnows.profile(known, kinds, today: today, budget: max(budget, MemoryKnows.profileTokens), dayOf: day)
        // nothing by that kind: her notes may still have it ("What are my hobbies?", "I'm knitting a cardigan")
        if lines.isEmpty, kinds.count < MemoryKnows.kinds.count, !nothingElse { return nil }
        let say = clear && MemoryKnows.justAsks(message) ? MemoryKnows.spoken(known, kinds, today: today, dayOf: day) : []
        return MemoryRecall(facts: lines, check: tell, say: say)
    }

    /// memory.py `_says_none`: what she says when they ask what she knows of a kind ("What do I like?") or of someone ("...
    /// about my brother?") and they never told her: her notes came up with something else, and her mind would make an answer
    /// out of that. Empty when she may know: a note she could not sort is among those that came up, or some note or turn
    /// speaks of them.
    func saysNone(_ message: String, shown: [MemoryFact], today: MemoryDay) throws -> [String] {
        guard MemoryKnows.justAsks(message) else { return [] }
        let who = MemoryKnows.askedOfSomeone(message)
        if !who.isEmpty {
            let words = MemoryKnows.wordsFor(who)
            if try facts().contains(where: { !words.isDisjoint(with: MemoryRules.stems($0.text)) }) { return [] }
            if try saidWith(words).contains(where: { !words.isDisjoint(with: MemoryRules.stems($0)) }) { return [] }
            return MemoryKnows.sayNoOne(who)
        }
        guard let kinds = MemoryKnows.askedOfMe(message) else { return [] }
        let (fresh, clear) = try justTold()
        if !clear { return [] }
        let known = try knowledge(with: fresh), sorted = Set(known.map(\.key))
        if shown.contains(where: { $0.key.hasPrefix("life:") && !sorted.contains($0.key) }) { return [] }
        return MemoryKnows.spoken(known, kinds, today: today, dayOf: day)
    }

    static let justToldTurns = 6, justToldMinutes = 60.0  // how far back she looks for what she has not learned yet

    /// memory.py `_just_told`: what they told her in the last turns that no fact holds yet, and whether she can go by it. A
    /// turn's words wait for the crisis screen's verdict before they are learned, and she is not to say "You haven't told me"
    /// of what they said a moment ago. Read here only, never written. Not clear: one of those turns is flagged, or speaks of
    /// distress, or changes what a fact says; then her mind answers, as on any other turn.
    func justTold() throws -> (fresh: [MemoryFact], clear: Bool) {
        typealias R = MemoryRules
        lock.lock(); defer { lock.unlock() }
        let rows = try read("SELECT turn_id, at, user_text FROM turns WHERE kind = 'talk' AND at > ? ORDER BY id DESC LIMIT ?",
                            [.real(clock() - Self.justToldMinutes * 60), .int(Int64(Self.justToldTurns))])
        if rows.isEmpty { return ([], true) }
        let facts = try self.facts(), done = try forgetDone()
        let held = Set(facts.map { R.unwrapped($0.text) } + facts.map(\.text))
        var fresh: [MemoryFact] = []
        for row in rows {  // newest first: from one that taught her something back, all are learned
            let id = row[0].text ?? "", at = row[1].real ?? 0, text = row[2].text ?? ""
            if try isHard(id, text) { return ([], false) }
            if !(try read("SELECT 1 FROM facts WHERE turn_id = ? LIMIT 1", [.text(id)])).isEmpty { break }
            if done.contains(id) || ForgetSpoken.isStrict(text) { continue }
            if R.usedToFeel.test(text) || R.goneOff.test(text) || R.likeNow.test(text) { return ([], false) }
            let told = MemoryTold.toldIn(text).enumerated().map { MemoryFact(key: "life:now:\(id):\($0.offset)", kind: "said", text: $0.element, at: at) }
            let people = R.factsFrom(text).filter { $0.kind == "person" }.map {
                MemoryFact(key: $0.key, kind: $0.kind, text: $0.text, at: at, person: $0.text.components(separatedBy: " is ")[0])
            }
            fresh = (told + people).filter { !held.contains($0.text) } + fresh
        }
        return (fresh, true)
    }

    /// memory.py `_said_with`: what they said in turns still kept with one of the words, flagged turns too; not the asking.
    private func saidWith(_ words: Set<String>) throws -> [String] {
        let like = Array(repeating: "user_text LIKE ?", count: words.count).joined(separator: " OR ")
        return try read("SELECT user_text FROM turns WHERE kind = 'talk' AND (\(like))", words.sorted().map { .text("%\($0)%") })
            .compactMap { $0[0].text }.filter { MemoryKnows.askedOfSomeone($0).isEmpty }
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

    /// memory.py `_ended`: for each note among the first two that says what they do ("I swim at the baths saturdays"), the
    /// newest later one of theirs that says it has ended, by a word few notes have ("baths are shut till winter").
    func ended(_ asked: MemoryAsked, _ strong: [MemoryFact], _ df: [String: Int]) -> [(old: String, new: MemoryFact)] {
        typealias R = MemoryRules
        let words = Set(asked.query.map(\.0)), topics = words.filter { $0.hasPrefix("#") }.subtracting(R.manyTrue)
        var out: [(old: String, new: MemoryFact)] = []
        if topics.isEmpty { return out }
        for old in strong.prefix(2) where old.key.hasPrefix("life:") {
            guard let id = asked.index.byKey[old.key], topics.contains(where: { asked.has(id, $0) }) else { continue }
            let ids = asked.stems(id).filter { !$0.hasPrefix("#") && !words.contains($0) && df[$0, default: 0] <= R.rareIn }
                .reduce(into: Set<Int64>()) { $0.formUnion(asked.facts(with: $1)) }
            let later = ids.compactMap { asked.index.entries[$0] }.filter { e in
                e.fact.at > old.at && e.fact.key.hasPrefix("life:") && R.endedSaid.test(e.fact.text) && !R.isAnothers(e.fact.text)
            }
            if let new = later.max(by: { $0.fact.at != $1.fact.at ? $0.fact.at < $1.fact.at : $0.id > $1.id }) { out.append((old.key, new.fact)) }
        }
        return out
    }

    /// A note as `earlier` compares it: each thing read from its words is read once, when first asked.
    private final class Compared {
        typealias R = MemoryRules
        let fact: MemoryFact, stems: Set<String>, score: Double, day: MemoryDay
        init(_ fact: MemoryFact, stems: Set<String>, score: Double, day: MemoryDay) {
            self.fact = fact
            self.stems = stems
            self.score = score
            self.day = day
        }
        private func found(_ rule: PyRegex) -> Set<String> {
            Set(rule.finditer(fact.text).map { R.stem(($0.group(1) ?? "").pyLower) })
        }
        lazy var values = R.values(fact.text)
        lazy var whose = R.whose(fact.text)
        lazy var called = found(R.calledName)
        lazy var gone = found(R.noTrace)
        lazy var things = found(R.theThing)
        lazy var putsRight = R.putsRight.test(fact.text)
        lazy var news = R.news.test(fact.text) || R.forGood.test(fact.text) || putsRight
        lazy var newNow = R.newNow.test(fact.text)
        lazy var aNew = R.aNew.test(fact.text)
        lazy var anHour = R.anHour.test(fact.text)
        lazy var money = R.moneySaid.test(fact.text)
        lazy var left = R.leftNow.test(fact.text)
        lazy var putThere = R.putThere.test(fact.text)
        var event: String { fact.eventOn ?? "" }
    }

    /// Whether `new`, a later note, is how it is now, and `old` how it was, for what is asked (the body of memory.py `_earlier`).
    private func follows(_ new: Compared, _ old: Compared, _ asked: MemoryAsked, _ words: Set<String>, place: Bool, howMuch: Bool) -> Bool {
        typealias R = MemoryRules
        let who = asked.who
        var both = old.stems.intersection(new.stems).subtracting(R.manyTrue)
        if both.isEmpty { return false }  // nothing in common: none of what follows holds
        var shares = both.filter { !$0.hasPrefix("#") }
        let theirs = !who.isDisjoint(with: both), nearly = new.score >= 0.8 * old.score - R.near
        if !asked.newestOn.isDisjoint(with: both), who.isEmpty || theirs, nearly { return true }
        let turned = new.newNow || (shares.subtracting(who).count >= 2 && new.aNew)  // "new skylight's in on the caravan"
        // "Thea's having a baby, due the 11th of july" stands whatever else is said of the baby
        if !old.event.isEmpty && new.event.isEmpty && !new.news && !turned && !new.anHour { return false }
        let daysDiffer = theirs && !old.event.isEmpty && !new.event.isEmpty && old.event != new.event
        both.subtract(who)  // a name both notes give is not a thing they share
        shares.subtract(who)
        let askedOf = !both.isDisjoint(with: words)
        if daysDiffer && !askedOf && nearly { return true }  // "Dad's coming on Friday the 9th", then "he'll arrive the 17th"
        if both.isEmpty { return false }
        let one = old.whose, other = new.whose, ofIt = old.called.contains(other)
        let differ = R.differ(old.values, new.values)
        let same = (one == other && !one.isEmpty) || theirs || ofIt
        // "Dilys is getting married, the 19th of june", "the wedding's the 3rd of july": another day for it; else "birthday"
        // and its topic are one thing in common, unless it is the same one's
        let shared = daysDiffer || (theirs && differ) ? 2 : same ? both.count : shares.count
        let apart = one != other && !one.isEmpty && !other.isEmpty
        if howMuch, askedOf, !apart, old.money, new.money { return true }  // "he quoted £2,300 for the roof", then "£3,100 all in"
        // "Morven's chucked the dentist's"; "not a trace of that limp"
        if !shares.isEmpty && ((theirs && new.left) || !new.gone.isDisjoint(with: shares)) { return true }
        if !askedOf { return false }
        let placed = place && new.putThere && !shares.isDisjoint(with: words), oneOnly = !both.isDisjoint(with: R.oneTrue)
        if !(shared >= 2 || placed || ((new.news || oneOnly) && both.contains { $0.hasPrefix("#") })) { return false }
        if !new.news && !placed && !oneOnly && !differ && !turned { return false }
        if new.score < (new.news || placed || turned ? 0.5 : 0.8) * old.score - R.near { return false }
        // "my dentist's on 14 April" and "Jory's got the dentist" are two things; "Rafe's borrowed the tent": the tent, not one of Rafe's
        return !apart || theirs || ofIt || (placed && !new.things.isDisjoint(with: shares.intersection(words)))
    }

    /// memory.py `_earlier`: the notes of theirs a later one on the same thing follows: it answers the question about as
    /// well, and they have two words or topics in common ("tea, two sugars", then "no sugar in my tea"), or one when the
    /// later says it changed. Asked where a thing is (`place`), two places for the same thing are enough. They are given
    /// with their day. Asked the latest on someone, all but the newest.
    func earlier(_ asked: MemoryAsked, _ facts: [MemoryFact], _ score: [Int64: Double], core: [MemoryFact], place: Bool = false,
                 howMuch: Bool = false) -> Set<String> {
        typealias R = MemoryRules
        let words = Set(asked.query.map(\.0))
        let notes = facts.compactMap { f -> Compared? in
            guard let id = asked.index.byKey[f.key] else { return nil }
            return Compared(f, stems: asked.stems(id), score: score[id] ?? 0, day: day(f.at))
        }
        var out = Set<String>()
        let said = notes.filter { $0.fact.key.hasPrefix("life:") }
        for old in said {
            let later = (asked.latest ? said : notes).contains { new in
                if ["person", "learned"].contains(new.fact.kind) || new.fact.at <= old.fact.at { return false }
                if asked.latest { return new.day != old.day }
                return (new.day != old.day || new.putsRight) && follows(new, old, asked, words, place: place, howMuch: howMuch)
            }
            if later { out.insert(old.fact.key) }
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

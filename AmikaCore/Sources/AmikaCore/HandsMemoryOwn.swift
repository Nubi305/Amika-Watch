import Foundation

// docs/briefs/her-sense.md part 1, review-69 round 3: whose a thing is, read from the grammar of the sentence and never
// from a list of "other" words alone. A sentence is theirs only when its subject is "I", "my", "we" or "our" and nothing
// between that subject and the thing hands it to someone else. Everything else is not theirs: a name, "the kids", "they",
// "the ...", a sentence with no subject. A false "not theirs" costs an answer; a false "theirs" is a wrong one.

/// One word of a sentence: as written, and small with one apostrophe.
struct OwnWord {
    var raw: String
    var low: String
    /// The word starts its sentence, where any word has a capital.
    var first: Bool
}

enum HandsOwn {
    private static func set(_ words: String) -> Set<String> { Set(words.split(separator: " ").map(String.init)) }

    static let iWords = set("i i'm i've i'll i'd im ive we we're we've we'll we'd")
    static let myWords = set("my our")
    static let openers = set("so oh hey ok okay well also amika btw fyi remember reminder yes yeah no yep please actually wait sorry right anyway um uh hmm look listen guess what p.s ps ugh finally luckily sadly just like anyways hi hello")
    /// Days, hours and the small words around them: where a thing's name ends.
    static let when = set("""
        on at this next coming the in for by from until till around about today tonight tomorrow monday tuesday wednesday thursday friday saturday sunday
        mon tue tues wed thu thur thurs fri sat sun january february march april may june july august september october november december
        jan feb mar apr jun jul aug sep sept oct nov dec morning afternoon evening night noon midday midnight week weekend am pm a.m p.m o'clock half past quarter to of
        one two three four five six seven eight nine ten eleven twelve
        """.replacingOccurrences(of: "\n", with: " "))
    /// Of those, the ones that name a day or a part of one.
    static let dayWords = when.subtracting(set("on at this next coming the in for by from until till around about half past quarter to of one two three four five six seven eight nine ten eleven twelve am pm a.m p.m o'clock may"))
    static let determiners = set("the my our a an these those both some all this that his her their your")
    static let verbs = set("""
        has have had having hasn't haven't is are was were isn't aren't wasn't weren't be been goes go going got gets get needs need will won't can can't cannot could
        does did do doesn't don't didn't starts begins ends wants want says said called rang made makes takes took cancelled canceled moved changed asked left comes came
        """.replacingOccurrences(of: "\n", with: " "))
    static let handing = set("to at in into from for up off with about of")
    static let saying = set("think thought heard hear told tell said say know knew hope guess believe reckon found see saw noticed suppose expect wish forgot remembered mentioned glad happy sad")
    /// People with no name, besides the relations her memory knows.
    static let folk = set("""
        he she they he's she's they're they've he'll she'll they'll him her them his hers their theirs you your you're you've you'll yours someone somebody everyone everybody nobody anyone
        kid kids child children twins triplets lad lads girl girls boy boys baby babies toddler toddlers parent parents folks family flatmates housemates roommates lodger lodgers
        guest guests mate mates pal buddy fiance fiancee inlaws in-laws stepson stepdaughter grandson granddaughter grandkids grandchildren godson goddaughter tenant tenants client clients student students pupil pupils
        dog cat puppy kitten rabbit horse guy guys bloke woman man people person team class crew staff
        """.replacingOccurrences(of: "\n", with: " "))
    static let relations = SpeaksFirstGate.re("^(?:\(MemoryRules.relation))s?$")
    /// A person someone books a visit with: "my doctor" asked of names their own thing.
    static let visited = set("doctor doctors therapist teacher coach manager boss landlord")
    static let fineEndings = set("sports maths sales glasses business class chess tennis fitness wellness business series darts drums bus gas pilates xmas yes this is was as us plus less boss dress press")

    static func words(_ text: String) -> [OwnWord] {
        var out: [OwnWord] = [], first = true
        for piece in MemoryRules.straight(text).split(whereSeparator: \.isWhitespace) {
            let raw = piece.trimmingCharacters(in: CharacterSet(charactersIn: ",.;:!?\"()[]…*"))
            if !raw.isEmpty { out.append(OwnWord(raw: raw, low: raw.lowercased(), first: first)) }
            first = piece.last.map { ".!?".contains($0) } ?? false
        }
        return out
    }

    /// The parts of a sentence that may each have a subject of their own.
    static func clauses(_ text: String) -> [[OwnWord]] {
        let cut = joints.sub(" | ", MemoryRules.straight(text))
        var out: [[OwnWord]] = [], start = true
        for part in cut.split(separator: "|") {
            var w = words(String(part))
            if !w.isEmpty { w[0].first = start; start = false; out.append(w) }
        }
        return out
    }
    static let joints = HandsPattern(#"[,;:!?]+(?=\s|$)|\.(?=\s|$)|\s[-–—]+\s|\s(?:and|but|because|cause|cos|so|while|when|if|since|though|although|that|which|then|or|plus|except)(?=\s)"#)

    static func isWhen(_ w: String) -> Bool {
        when.contains(w) || w.first?.isNumber == true || (w.hasSuffix("'s") && when.contains(String(w.dropLast(2))))
    }

    static func namesDay(_ w: String) -> Bool {
        dayWords.contains(w) || w.first?.isNumber == true && w.contains(where: \.isLetter) || (w.hasSuffix("'s") && dayWords.contains(String(w.dropLast(2))))
    }

    /// Whether a word is somebody: a person word, a relation, a name she knows, or a word written as a name.
    static func isPerson(_ w: OwnWord, names: Set<String>, but asked: Set<String>) -> Bool {
        let bare = w.low.hasSuffix("'s") ? String(w.low.dropLast(2)) : w.low.hasSuffix("s'") ? String(w.low.dropLast()) : w.low
        if names.contains(bare) { return true }
        if !asked.isDisjoint(with: MemoryRules.stems(bare)) { return false }
        if folk.contains(w.low) || folk.contains(bare) || SpeaksFirstGate.found(relations, bare) { return true }
        guard !w.first, let c = w.raw.first, c.isUppercase, !iWords.contains(w.low), !isWhen(bare), writtenAs[bare] == nil else { return false }
        return w.raw.count > 1 && w.raw != w.raw.uppercased()
    }
    private static let writtenAs = SpeaksFirstOpening.written

    static func owns(_ w: OwnWord) -> Bool {
        (w.low.hasSuffix("'s") || w.low.hasSuffix("s'")) && !isWhen(w.low) && !["it's", "that's", "there's", "here's", "let's", "what's", "when's", "where's"].contains(w.low)
    }

    /// The clause without its opening words and the day in front ("Oh, on Friday I have ...").
    static func body(_ clause: [OwnWord]) -> [OwnWord] {
        let at = clause.firstIndex { !openers.contains($0.low) && !isWhen($0.low) }
        return at.map { Array(clause[$0...]) } ?? []
    }

    /// Whether the sentence says a thing of theirs. `asked`: the stems of the thing asked about, or nil for whatever they
    /// have on the day the sentence names.
    static func theirs(_ text: String, asked: Set<String>?, names: Set<String>) -> Bool {
        var before = false, found = false
        for clause in clauses(text) {
            let b = body(clause)
            let target = asked.map { a in b.contains { !a.isDisjoint(with: MemoryRules.stems($0.low)) } } ?? clause.contains { namesDay($0.low) }
            guard !b.isEmpty else { if target, asked == nil, before { found = true }; continue }
            // "... but it's for my son", "... and that's Wren's": said of the thing just before, it is somebody else's.
            if found, !target, turnsBack.contains(b[0].low), b.contains(where: { isPerson($0, names: names, but: asked ?? []) || owns($0) && !turnsBack.contains($0.low) }) { return false }
            let own = clauseIsTheirs(b, asked: asked, names: names, before: before)
            if target {
                if !own { return false }
                found = true
            }
            // Only a clause that has or goes to something lends its subject to the next ("I'm happy for them, wedding on
            // Friday" does not).
            before = own && (target || clause.contains { having.contains($0.low) || $0.low.hasSuffix("'ve") })
        }
        return found
    }

    private static let turnsBack = set("it it's its that that's this")
    private static let having = set("have having got get booked seeing going see need ive my our")

    /// "the shop opens", "the band played": a "the" thing that does something is its own subject.
    private static func acts(_ words: some Collection<OwnWord>, but isThing: (OwnWord) -> Bool) -> Bool {
        let w = Array(words)
        return w.indices.contains { i in
            guard i >= 2, ["the", "that", "this", "those", "these"].contains(w[i - 2].low), !isWhen(w[i - 1].low), !isThing(w[i]) else { return false }
            if w[i].low.hasSuffix("ed"), i >= 3, ["have", "having", "get", "getting"].contains(w[i - 3].low) { return false }  // "having the boiler serviced"
            return w[i].low.count > 3 && (w[i].low.hasSuffix("s") || w[i].low.hasSuffix("ed")) && !fineEndings.contains(w[i].low)
        }
    }

    private static func clauseIsTheirs(_ b: [OwnWord], asked: Set<String>?, names: Set<String>, before: Bool) -> Bool {
        let a = asked ?? []
        func person(_ w: OwnWord) -> Bool { isPerson(w, names: names, but: a) }
        func isThing(_ w: OwnWord) -> Bool { !a.isDisjoint(with: MemoryRules.stems(w.low)) }
        if iWords.contains(b[0].low) {
            let rest = Array(b.dropFirst())
            // "I think the kids have it on Friday": what they say, think or hear has a subject of its own.
            if let s = rest.prefix(4).firstIndex(where: { saying.contains($0.low) }) {
                let inner = body(Array(rest[(s + 1)...]))
                guard let f = inner.first else { return false }
                if iWords.contains(f.low) || myWords.contains(f.low) { return clauseIsTheirs(inner, asked: asked, names: names, before: false) }
                if inner.contains(where: { verbs.contains($0.low) || person($0) || owns($0) }) { return false }
            }
            let end = asked == nil ? rest.count : rest.firstIndex(where: isThing) ?? rest.count
            if acts(rest[..<min(end + 1, rest.count)], but: isThing) { return false }
            var named = false, together = false, planned = false
            for (i, w) in rest.enumerated() {
                if i <= end {
                    // "taking the twins to the dentist", "glad the lads have it": someone stands between them and the thing.
                    // "an appointment at the garage", "a meeting with the notary" say where, or with whom, the plan is.
                    if SpeaksFirstOpening.eventHeads.contains(w.low), !isWhen(w.low) { planned = true }
                    if named, asked != nil, i < end, !(planned && ["at", "with", "in", "for", "about", "on"].contains(w.low)), handing.contains(w.low) || verbs.contains(w.low) { return false }
                    if named, asked == nil, ["has", "have", "is", "are", "goes", "got", "needs"].contains(w.low) { return false }
                    if determiners.contains(w.low) { named = true }
                }
                if w.low == "with" { together = true }
                if owns(w), !isThing(w) || asked == nil { return false }
                if person(w) {
                    if asked == nil {
                        if i + 1 < rest.count, verbs.contains(rest[i + 1].low) || (rest[i + 1].low.hasSuffix("s") && !isWhen(rest[i + 1].low) && !determiners.contains(rest[i + 1].low)) { return false }
                    } else if i > end, i > 0, ["to", "from", "in"].contains(rest[i - 1].low) {  // "a train to Leeds": where it goes
                    } else if !(together && i > end) { return false }
                }
                // "a check-up for the twins"
                if asked != nil, i > end, w.low == "for", i + 1 < rest.count, !isWhen(rest[i + 1].low), !myWords.contains(rest[i + 1].low) { return false }
                if asked != nil, i > end, w.low == "for", i + 2 < rest.count, rest[i + 1].low == "the", !isWhen(rest[i + 2].low) { return false }
                if i < end, w.low.hasSuffix("s"), w.low.count > 3, !verbs.contains(w.low), !fineEndings.contains(w.low), i + 1 == end, named { return false }
            }
            return true
        }
        if myWords.contains(b[0].low) {
            let rest = Array(b.dropFirst())
            let stop = rest.firstIndex { verbs.contains($0.low) || isWhen($0.low) } ?? rest.count
            let name = rest[..<stop]
            guard !name.isEmpty, !name.contains(where: person) else { return false }
            for (i, w) in name.enumerated() {
                if owns(w), i < name.count - 1 { return false }
                if w.low.hasSuffix("s"), w.low.count > 3, i < name.count - 1, !fineEndings.contains(w.low), !owns(w), !isThing(w) || asked == nil { return false }
            }
            if asked != nil, !name.contains(where: isThing) { return false }
            guard stop < rest.count else { return true }
            let verb = rest[stop].low, next = stop + 1 < rest.count ? rest[stop + 1] : nil
            if isWhen(verb) { return true }
            if ["starts", "begins", "ends", "moved", "cancelled", "canceled", "changed"].contains(verb) { return !rest.contains(where: person) }
            if ["is", "are", "was", "were", "got", "will", "isn't", "wasn't", "won't"].contains(verb) || (verb == "has" && next?.low == "been") {
                guard let next else { return false }
                let settled: Set<String> = ["moved", "booked", "scheduled", "set", "due", "now", "still", "back", "be", "been", "cancelled", "canceled", "changed", "off", "not", "actually", "only"]
                return (settled.contains(next.low) || isWhen(next.low)) && !rest.contains(where: person)
            }
            return false
        }
        // No subject of its own ("and the dentist on Friday"): the one before it holds, when nothing in it is somebody's.
        return before && !acts(b, but: isThing) && !b.contains { verbs.contains($0.low) || person($0) || owns($0) }
    }

    /// Whether a row of her memory is theirs, its day in its words or only in `eventOn`.
    static func theirRow(_ text: String, names: Set<String>) -> Bool {
        if clauses(text).contains(where: { $0.contains { namesDay($0.low) } }) { return theirs(text, asked: nil, names: names) }
        let core = HandsDoubt.core(text)
        return !core.isEmpty && theirs(text, asked: core, names: names)
    }

    /// Whether a row is somebody else's thing: not theirs, and another person comes before it ("My brother has a driving
    /// test"). A bare one ("Dentist tomorrow", "Lunch with Sam") says no one else's name before it.
    static func anothersRow(_ text: String, names: Set<String>) -> Bool {
        if theirRow(text, names: names) { return false }
        let core = HandsDoubt.core(text), w = words(text)
        guard let thing = w.firstIndex(where: { !core.isDisjoint(with: MemoryRules.stems(HandsMemory.bare($0.low))) && !isPerson($0, names: names, but: []) && !owns($0) })
        else { return false }
        let ahead = w[..<thing]
        return ahead.contains { isPerson($0, names: names, but: []) || owns($0) }
            || (ahead.contains { $0.low == "has" } && !ahead.contains { iWords.contains($0.low) })
    }

    /// Whether anybody else is in it.
    static func names(someoneIn text: String, names: Set<String>, but asked: Set<String>) -> Bool {
        words(text).contains { isPerson($0, names: names, but: asked) || owns($0) }
    }

    /// The thing in the plainest sentence there is ("I have a dentist appointment on Friday at 3."): a first person, the
    /// thing, its day, and nothing else at all. Any other sentence is said back whole.
    static func plainThing(_ text: String) -> String? {
        let w = words(text), b = body(w)
        guard clauses(text).count == 1, let head = b.first else { return nil }
        var i = 1
        if iWords.contains(head.low) {
            while i < b.count, ["have", "got", "having", "a", "an", "my", "the", "our"].contains(b[i].low) { i += 1 }
            guard i > 1 || head.low.hasSuffix("'ve") || head.low == "ive" else { return nil }
            guard b[1...].prefix(i - 1).contains(where: { ["have", "got", "having"].contains($0.low) }) else { return nil }
        } else if !myWords.contains(head.low) { return nil }
        var thing: [String] = []
        while i < b.count, !isWhen(b[i].low), !["is", "are"].contains(b[i].low) {
            var word = b[i].raw
            i += 1
            if b[i - 1].low.hasSuffix("'s"), myWords.contains(head.low) { word = String(word.dropLast(2)); thing.append(word); break }
            thing.append(word)
        }
        guard (1...4).contains(thing.count), !thing.contains(where: { verbs.contains($0.lowercased()) || handing.contains($0.lowercased()) || $0.contains("'") }) else { return nil }
        if i < b.count, ["is", "are"].contains(b[i].low) { i += 1 }
        guard i < b.count, b[i...].allSatisfy({ isWhen($0.low) }) else { return nil }
        return thing.joined(separator: " ")
    }
}

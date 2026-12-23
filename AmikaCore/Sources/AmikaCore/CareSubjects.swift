import Foundation

// review-67: who and what is sore for them, as her memory holds it: someone dead, gravely ill, estranged or hurt, and the
// words of it. A reminder or a plan that names one is "something at 10", and their birthday isn't brought up. Read from
// her memory's facts and their recent words by the sentence; nothing is written. A wrong hit only costs a name.
public struct CareSubjects: Codable, Sendable, Equatable {
    /// Each a set of words that together name one ("mara", or "mara" and "dad" for "Mara's dad").
    var known: Set<Set<String>> = []
    /// Her memory could not be read (or isn't on this device, the Watch): any plan with a person in it, and any words of
    /// their own, are treated as sore. "Dentist" isn't.
    var unread = false

    public static let none = CareSubjects()
    public static let unreadable = CareSubjects(known: [], unread: true)

    /// Death, grave illness, a break, harm.
    static let grave = SpeaksFirstGate.re(#"\b(?:die[sd]?|dying(?! (?:to|for))|dead(?!line)|death|passed(?! (?:my|our|his|her|their|your|the|a|an|it|through|by|out|on|up|with)\b)|funerals?|memorial|burial|buried|cremat\w*|ashes|urn|coffin|hospice|terminal(?:ly)?|cancer|chemo\w*|tumou?rs?|leuk\w*|stroke|coma|icu|life support|dementia|alzheimer\w*|miscarr\w*|stillb\w*|suicid\w*|overdos\w*|killed|murder\w*|drown\w*|lost (?!the\b|a\b|an\b|it\b|weight|track|count|interest|time|to\b|on\b|in\b)|losing (?:my|our|her|him|his|them|their)|loss of|put (?:down|to sleep)|grie[fv]\w*|mourn\w*|estranged|(?:don'?t|doesn'?t|do not|does not|didn'?t|not|no longer|stopped|never|haven'?t|hasn'?t|aren'?t|isn'?t) (?:really )?(?:speak\w*|spoken|talk\w*)(?: to)?|(?:cut|cuts|cutting) (?:me|him|her|them|\w+) off|no contact|disown\w*|divorc\w*|separated|broke up|break ?up|split up|left me|walked out|cheated|abus\w*|assault\w*|rape[ds]?|raping|attacked|hits? me|beats? me|hurts? me|violent|restraining order|arrested|prison|jail|court|custody|sentenc\w*|inquest|in (?:the )?hospital|hospitali[sz]ed|intensive care|car crash|accident|badly hurt|missing)\b"#)
    /// The words of `grave` that name a thing, so a reminder can name it too ("call the hospice").
    static let things = Set("funeral memorial burial cremation ashes urn coffin hospice chemo cancer court custody inquest divorce prison jail hospital sentencing miscarriage".split(separator: " ").map(String.init))

    static let relations = Set(same.values)
    private static let same: [String: String] = {
        var out: [String: String] = [:]
        for group in ["mum mom mummy mommy mam mother", "dad daddy father", "nan nana gran granny grandma grandmother", "grandpa grandad granddad grandfather gramps",
                      "brother bro", "sister sis", "aunt auntie aunty", "wife", "husband", "partner", "girlfriend", "boyfriend", "fiance fiancee", "son", "daughter",
                      "cousin", "uncle", "niece", "nephew", "friend", "baby", "dog puppy", "cat kitten", "stepmum stepmom stepmother", "stepdad stepfather", "horse", "rabbit", "ex"] {
            let words = group.split(separator: " ").map(String.init)
            for w in words { out[w] = words[0] }
        }
        return out
    }()
    /// Capitalised at the head of a sentence, or inside one, and no name.
    private static let noName = Set("""
        i we the my it he she they our his her their that this these those when after since because today yesterday tomorrow last and but so no not if a an
        in on at for with from as is was are were there here what who why how then now just still once you your all every some one two never always also maybe
        monday tuesday wednesday thursday friday saturday sunday january february march april may june july august september october november december christmas easter
        amika ok okay yes yeah oh well god dr mr mrs ms miss has had have been being be get got feels felt almost already finally sadly really probably someone everyone nobody
        phone battery laptop car computer watch internet wifi plant plants
        """.split(whereSeparator: \.isWhitespace).map(String.init))
    private static let lowerDied = SpeaksFirstGate.re(#"\b([a-z]{2,})(?: (?:has|had|just|recently|sadly|finally|is|was)){0,2} (?:died|passed away|dead|dying|drowned|killed)\b"#)

    static func words(_ text: String) -> [String] { PlainPlan.tokens(text).map { same[$0] ?? $0 } }

    /// The subjects in one text of theirs. `person`: who her memory files it under.
    static func found(in text: String, person: String? = nil, people: Set<String> = []) -> Set<Set<String>> {
        var out: Set<Set<String>> = []
        let plain = text.replacingOccurrences(of: "’", with: "'")
        for sentence in plain.split(whereSeparator: { ".!?;\n".contains($0) }).map(String.init) where SpeaksFirstGate.found(grave, sentence) {
            var pending: String?  // "Mara's" waiting for whose: "dad"
            var here: Set<Set<String>> = []
            for raw in sentence.split(whereSeparator: { !($0.isLetter || $0 == "'" || $0 == "-") }).map(String.init) {
                guard let word = words(raw).first else { continue }
                let relation = same.values.contains(word)
                let name = !relation && word.count > 1 && !noName.contains(word)
                    && (people.contains(word) || (raw.first?.isUppercase == true && raw != raw.uppercased()) || PlainPlan.isName(word))
                if relation {
                    here.insert(pending.map { [$0, word] } ?? [word])
                    pending = nil
                } else if name {
                    if let p = pending { here.insert([p]) }
                    pending = raw.hasSuffix("'s") ? word : nil
                    if pending == nil { here.insert([word]) }
                } else {
                    if let p = pending { here.insert([p]) }
                    pending = nil
                }
                if things.contains(word) { here.insert([word]) }
            }
            if let pending { here.insert([pending]) }
            let lower = sentence.lowercased()
            for m in lowerDied.matches(in: lower, range: NSRange(lower.startIndex..., in: lower)) {
                if let r = Range(m.range(at: 1), in: lower), let w = words(String(lower[r])).first, !noName.contains(w) { here.insert([w]) }
            }
            if let who = person.map(words), !who.isEmpty, !here.contains(where: { !$0.isDisjoint(with: who) }) { here.insert(Set(who)) }
            out.formUnion(here)
        }
        return out
    }

    /// From her memory: its facts and their newest talk turns.
    public static func read(_ store: MemoryStore) -> CareSubjects {
        guard let facts = try? store.facts(), let turns = try? store.recentTurns(400), let named = try? store.people() else { return .unreadable }
        let people = Set(named.flatMap { words($0.name) })
        var known: Set<Set<String>> = []
        for f in facts { known.formUnion(found(in: f.text, person: f.person, people: people)) }
        for t in turns where t.kind == "talk" { known.formUnion(found(in: t.userText, people: people)) }
        return CareSubjects(known: known)
    }

    /// Whether an everyday plan (PlainPlan) names one of them.
    func touchesPlan(_ text: String) -> Bool {
        guard unread else { return touches(text) }
        return PlainPlan.tokens(text).contains { PlainPlan.company.contains($0) || PlainPlan.isName($0) }
    }

    /// Whether `text` names one of them.
    func touches(_ text: String) -> Bool {
        if unread { return true }
        if known.isEmpty { return false }
        let here = Set(CareSubjects.words(text))
        return known.contains { $0.isSubset(of: here) }
    }
}

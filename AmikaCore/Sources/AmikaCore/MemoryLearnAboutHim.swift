import Foundation

/// ollama.py `about_him`, character for character: a learned fact about someone else in his life, written as his, is
/// filed under that person or dropped. Each step reads only his words in that exchange (F-phone-35/37: on memory-long,
/// "He lives in Spokane." was his mum's and "He is eight months old." his nephew's). learn.json holds the shared cases.
extension MemoryLearnCall {
    static let relationWords: Set<String> = Set(("mum mother dad father sister brother boss friend neighbour neighbor nephew niece son "
        + "daughter wife husband girlfriend boyfriend partner aunt uncle cousin colleague dog cat pet starter baby").split(separator: " ").map(String.init))
    static let relationPairs: [(String, String)] = [("team", "lead"), ("baby", "boy"), ("baby", "girl")]
    static let selfWords: Set<String> = ["i", "i'm", "i've", "i'll", "i'd", "im", "ive", "me", "my", "we", "we're", "we've", "weve", "our", "us"]
    static let pronouns: Set<String> = ["he", "he's", "hes", "she", "she's", "shes", "it", "it's", "they", "they're", "theyre"]
    static let subjectVerbs: Set<String> = Set(("is was has had says said wants hates loves likes went gave made lives works plays slept "
        + "flew asked seems gardens snores hides").split(separator: " ").map(String.init))
    static let titles: Set<String> = ["Mrs.", "Mr.", "Ms.", "Dr."]
    static let stopWords: Set<String> = Set(("the a an and or but to of in on at for with his her he she is was are has have had that "
        + "this be by from as it its about when who which will would their").split(separator: " ").map(String.init))
    static let auxiliaries: Set<String> = Set(("is are was were has have had does did will would can be being been also really often "
        + "usually").split(separator: " ").map(String.init))
    static let prepositions: Set<String> = ["from", "at", "of", "in", "with", "near"]
    /// His own: "He owns a beagle." is not the beagle's.
    static let keepVerbs = ["owns", "has", "had", "keeps", "adopted", "got", "bought", "walks", "feeds"]

    private static let token = PyRe("[A-Za-z][A-Za-z.'-]*")
    private static let sentenceBreak = PyRe(#"(?<!Mrs\.)(?<!Mr\.)(?<!Ms\.)(?<!Dr\.)(?<=[.!?])\s+"#)
    private static let naming = PyRe(#"^(He is named|He is called|His name is)\b(.*)$"#)
    private static let startsHe = PyRe(#"^He\b"#)
    private static let startsKeep = PyRe(#"^He (?:"# + keepVerbs.joined(separator: "|") + #")\b"#)
    /// His sentence saying the same of himself without saying what: "So do I.", "Me too.", "I do as well."
    private static let echo = PyRe(#"^(?:(?:so|neither|nor) (?:do|does|did|am|is|was|have|can|will) (?:i|we)\b|(?:me|i|we)(?: do| did| am| have| can)? "#
        + #"(?:too|as well|also)\b|same here\b|(?:me|us) neither\b)"#)

    /// A-Z to a-z, nothing else (ollama.py `fold`).
    static func fold(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for u in s.unicodeScalars { out.append(u.value >= 65 && u.value <= 90 ? Unicode.Scalar(u.value + 32)! : u) }
        return String(out)
    }

    private static func cap(_ w: String) -> Bool { w.unicodeScalars.first.map { $0.value >= 65 && $0.value <= 90 } ?? false }

    private static func unpos(_ w: String) -> String { w.hasSuffix("'s") ? Py.prefix(w, Py.len(w) - 2) : w }

    /// str.strip(chars) for a set of ASCII characters.
    private static func strip(_ s: String, _ chars: String, left: Bool = true) -> String {
        let set = Set(chars.unicodeScalars)
        var scalars = Array(s.unicodeScalars)
        while let last = scalars.last, set.contains(last) { scalars.removeLast() }
        if left { while let first = scalars.first, set.contains(first) { scalars.removeFirst() } }
        var out = String.UnicodeScalarView(); out.append(contentsOf: scalars); return String(out)
    }

    private static func tokens(_ s: String) -> [String] { token.findall(s) }

    private static func stem(_ w: String) -> String {
        let w = strip(fold(w), ".'")
        for suffix in ["ing", "ed", "es", "s"] where Py.len(w) > 4 && w.hasSuffix(suffix) {
            return Py.prefix(w, Py.len(w) - Py.len(suffix))
        }
        return w
    }

    private static func relAt(_ t: [String], _ i: Int) -> (String?, Int) {
        if i + 1 < t.count, relationPairs.contains(where: { $0 == (fold(t[i]), fold(t[i + 1])) }) {
            return (fold(t[i]) + " " + fold(t[i + 1]), i + 2)
        }
        if i < t.count, relationWords.contains(fold(unpos(t[i]))) { return (fold(unpos(t[i])), i + 1) }
        return (nil, i)
    }

    private static func nameAt(_ t: [String], _ start: Int) -> (String, Int) {
        var out: [String] = [], i = start
        while i < t.count, cap(t[i]), !selfWords.contains(fold(t[i])), !pronouns.contains(fold(t[i])) {
            out.append(titles.contains(t[i]) ? t[i] : strip(unpos(t[i]), ".", left: false))
            i += 1
        }
        return (out.joined(separator: " "), i)
    }

    private static func sentences(_ said: String) -> [String] {
        var pieces: [String] = [], last = 0
        for m in sentenceBreak.finditer(said) {
            pieces.append(said.u16(last, m.start()))
            last = m.end()
        }
        pieces.append(said.u16(last))
        return pieces.map(Py.strip).filter { !$0.isEmpty }
    }

    /// about_him.py `_his_own_name`: "called" or "named" right after his own I'm, I am or me names him (round 17).
    private static func hisOwnName(_ low: [String], _ i: Int) -> Bool {
        i > 0 && (["i'm", "im", "me"].contains(low[i - 1]) || (i > 1 && low[i - 2] == "i" && low[i - 1] == "am"))
    }

    private static func analyse(_ said: String) -> [(sentence: String, label: String?, names: [String])] {
        var out: [(sentence: String, label: String?, names: [String])] = []
        var last: String?
        for s in sentences(said) {
            let t = tokens(s), low = t.map(fold)
            var names: [String] = [], label: String?
            for (i, w) in low.enumerated() {
                if (w == "called" || w == "named"), i + 1 < t.count, cap(t[i + 1]), !hisOwnName(low, i) { names.append(nameAt(t, i + 1).0) }
                if w == "my" {
                    let (r, at) = relAt(t, i + 1)
                    var j = at
                    while r != nil, j < t.count, ["there", "is", "was", "called", "named"].contains(low[j]) { j += 1 }
                    if r != nil, j < t.count, cap(t[j]), !selfWords.contains(low[j]), !pronouns.contains(low[j]), low[j] != "from" {
                        names.append(nameAt(t, j).0)
                    }
                }
            }
            if low.first == "my" {
                let (r, j) = relAt(t, 1)
                if let r {
                    let n = j < t.count && cap(t[j]) ? nameAt(t, j).0 : ""
                    label = "His " + r + (n.isEmpty ? "" : " " + n)
                }
            } else if let first = low.first, ["mum", "dad"].contains(unpos(first)) {
                label = "His " + unpos(first)
            } else if let first = low.first, pronouns.contains(first) {
                label = last
            } else if let first = t.first, cap(first), !selfWords.contains(low[0]) {
                let (n, j) = nameAt(t, 0)
                if titles.contains(first) || first.hasSuffix("'s") || (j < low.count && subjectVerbs.contains(low[j])) {
                    label = n
                    names.insert(n, at: 0)
                }
            }
            if low.enumerated().contains(where: { k, w in selfWords.contains(w) && !(k == 0 && w == "my" && label != nil) }) {
                label = nil  // "I", "me", "we" in it: what it says may be his own
            }
            out.append((s, label, names))
            last = names.last ?? (label ?? last)
        }
        return out
    }

    /// `\b` + name + `\b` as Python's re reads it (Py.isWord).
    private static func hasWord(_ text: String, _ name: String) -> Bool {
        let s = Array(text.unicodeScalars), n = Array(name.unicodeScalars)
        guard !n.isEmpty, n.count <= s.count else { return false }
        func edge(_ a: Unicode.Scalar?, _ b: Unicode.Scalar?) -> Bool { (a.map(Py.isWord) ?? false) != (b.map(Py.isWord) ?? false) }
        for i in 0...(s.count - n.count) where Array(s[i..<(i + n.count)]) == n {
            if edge(i > 0 ? s[i - 1] : nil, n.first), edge(n.last, i + n.count < s.count ? s[i + n.count] : nil) { return true }
        }
        return false
    }

    private static func relationOf(_ said: String, _ name: String) -> String? {
        let escaped = name.unicodeScalars.map { u -> String in
            (u.value >= 48 && u.value <= 57) || (u.value >= 65 && u.value <= 90) || (u.value >= 97 && u.value <= 122) || u == "_"
                ? String(u) : "\\" + String(u)
        }.joined()
        guard let m = PyRe(#"\b[Mm]y (team lead|baby boy|[a-z]+)(?: there)?(?: is| was)?(?: called| named)? "# + escaped + #"\b"#)
            .search(said), let r = m.group(1) else { return nil }
        return relationWords.contains(r) || r == "team lead" ? r : nil
    }

    private static func mainOf(_ fact: String) -> (String?, String?) {
        let t = tokens(fact).dropFirst().map { strip(fold($0), ".'") }
        var i = 0
        while i < t.count, auxiliaries.contains(t[i]) { i += 1 }
        let verb = i < t.count ? t[i] : nil
        let object = i + 1 < t.count ? t[(i + 1)...].first { !stopWords.contains($0) && Py.len($0) > 2 } : nil
        return (verb, object)
    }

    /// His sentence's words after its subject, as stems: "My friend Jake from college plays guitar" -> plays guitar ...
    private static func predicate(_ sentence: String) -> Set<String> {
        let t = tokens(sentence), low = t.map(fold)
        var i = 0
        if low.first == "my" {
            i = relAt(t, 1).1
            while i < t.count, ["there", "called", "named"].contains(low[i]) { i += 1 }
            if i < t.count, cap(t[i]) { i = nameAt(t, i).1 }
        } else if let first = low.first, pronouns.contains(first) {
            i = 1
        } else if let first = t.first, cap(first) {
            i = nameAt(t, 0).1
        }
        if i < low.count, prepositions.contains(low[i]) {  // "Jake from college": a phrase on the subject, not what he does
            i += 1
            while i < low.count, ["the", "a", "an", "my", "his", "her"].contains(low[i]) { i += 1 }
            i += 1
        }
        return Set(i < t.count ? t[i...].map(stem) : [])
    }

    /// The fact as his, or nil to drop it (ollama.py `about_him`).
    /// Two stems of one word: "lik" (likes) and "like", "play" and "plays".
    private static func same(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let (short, long) = Py.len(a) <= Py.len(b) ? (a, b) : (b, a)
        return Py.len(short) >= 3 && long.unicodeScalars.starts(with: short.unicodeScalars) && Py.len(long) - Py.len(short) <= 2
    }

    /// A sentence of his with I, me or we in it that says the fact of himself: "I like it too.", "So do I."
    private static func hisOwn(_ sentence: String, _ verb: String?, _ object: String?) -> Bool {
        let low = tokens(sentence).map { strip(fold($0), ".", left: false) }  // "So do I." ends in "I."
        guard low.contains(where: { selfWords.contains($0) }) else { return false }
        if echo.match(fold(sentence)) != nil { return true }
        let words = Set(low.filter { !stopWords.contains($0) && !selfWords.contains($0) && !pronouns.contains($0) }.map(stem))
        let keys = [verb, object].compactMap { $0 }.filter { !stopWords.contains($0) && Py.len($0) > 2 }.map(stem)
        return keys.contains { k in words.contains { same(k, $0) } }
    }

    // Where he lives, who he lives with, his spouse: kept only when his own words say it (F-phone-48005; memory-long kept
    // "He lives with Nora." of her visit, "He lives in Spokane." of "I'm driving up to Spokane" and "He is helping his wife
    // after surgery." of his mum). Folded text; about_him.py's patterns.
    private static let home = PyRe(#"^he (?:still |now |currently |also )?(?:lives|is living|resides|has moved|moved|is moving)\b"#
        + #"|^his (?:home|house|flat|apartment|hometown|address)\b"#)
    private static let spouse = PyRe(#"\bhis (?:wife|husband|spouse|fianc)|^he (?:is|got|was|has been) (?:married|engaged)\b"#)
    private static let homeSaid = PyRe(#"\b(?:i|we)(?:'?m| am| are|'?ve| have)? (?:just |still |now )?"#
        + #"(?:live|living|lived|moved|moving|stay|staying|grew up)\b"#
        + #"|\bmy (?:place|home|house|flat|apartment|hometown|neighbourhood|neighborhood|roommate|flatmate)\b"#
        + #"|\bour (?:place|home|house|flat|apartment)\b"#)
    private static let spouseSaid = PyRe(#"\bmy (?:wife|husband|spouse|fianc)|\bi(?:'?m| am| got) (?:married|engaged)\b|\bour wedding\b"#)
    /// "The flat feels quiet.": his, when the fact names that same flat.
    private static let homes = ["flat", "house", "apartment"]

    /// A fact of where he lives or of his spouse needs his own words for it; any other fact passes.
    private static func saidByHim(_ fact: String, _ said: String) -> Bool {
        let (f, s) = (fold(fact), fold(said))
        if home.search(f) != nil, homeSaid.search(s) == nil {
            let sameHome = homes.contains { n in
                PyRe(#"\b"# + n + #"\b"#).search(f) != nil && PyRe(#"\b(?:the|our|my) "# + n + #"\b"#).search(s) != nil
            }
            if !sameHome { return false }
        }
        if spouse.search(f) != nil, spouseSaid.search(s) == nil { return false }
        return true
    }

    /// about_him.py `about_him`: his words read with their apostrophe marks straightened (MemoryRules.straight: "He’s
    /// eight months old." is a pronoun's sentence as "He's" is); the fact kept gives back each word as written (round 15).
    public static func aboutHim(_ fact: String, said: String) -> String? {
        let (f, s) = (MemoryRules.straight(fact), MemoryRules.straight(said))
        let his = filed(f, said: s)
        return asWritten(his == f && !saidByHim(f, s) ? nil : his, fact: fact, said: said)
    }

    /// about_him.py `_as_written`: `his`, read on straightened words, with each word as he or the fact wrote it (each
    /// mark is one UTF-16 unit, so the offsets are his).
    private static func asWritten(_ his: String?, fact: String, said: String) -> String? {
        guard let his else { return nil }
        if his == MemoryRules.straight(fact) { return fact }
        var written: [String: String] = [:]
        for text in [said, fact] {
            let ns = text as NSString
            for m in token.finditer(MemoryRules.straight(text)) {
                written[m.group() ?? ""] = ns.substring(with: NSRange(location: m.start(), length: m.end() - m.start()))
            }
        }
        return token.sub(his) { m in written[m.group() ?? ""] ?? (m.group() ?? "") }
    }

    /// The fact as his, filed under another person of his words, or nil.
    private static func filed(_ fact: String, said: String) -> String? {
        let analysed = analyse(said)
        let names = Set(analysed.flatMap(\.names).filter { !$0.isEmpty })
        if let m = naming.match(fact) {  // "His name is Nora." of his sister: his relation's name, or nothing
            let rest = m.group(2) ?? ""
            let hit = names.filter { hasWord(rest, $0) }.sorted { $0.unicodeScalars.lexicographicallyPrecedes($1.unicodeScalars) }
            if let first = hit.first {
                return relationOf(said, first).map { "His \($0) is named \(first)." }
            }
            return fact
        }
        if startsHe.match(fact) != nil, startsKeep.match(fact) == nil {
            if names.contains(where: { hasWord(fact, $0) }) { return fact }
            if tokens(fact).dropFirst().contains(where: { relationWords.contains(strip(fold(unpos($0)), ".")) }) { return fact }
            let (verb, object) = mainOf(fact)
            // he says it of himself too ("My sister Nora likes hiking. I like it too."): his, and no second fact for her
            if analysed.contains(where: { $0.label == nil && hisOwn($0.sentence, verb, object) }) { return fact }
            for (sentence, label, _) in analysed {
                guard let label else { continue }
                let pred = predicate(sentence)
                if (verb.map { pred.contains(stem($0)) } ?? false) || (object.map { pred.contains(stem($0)) } ?? false) {
                    return label + Py.dropping(fact, 2)  // "He lives in Spokane." -> "His mum Linda lives in Spokane."
                }
            }
        }
        return fact
    }

    /// The learned facts as his: each through `aboutHim`, the dropped ones left out (ollama.py `facts`, after the five).
    public static func his(_ facts: [String], said: String) -> [String] { facts.compactMap { aboutHim($0, said: said) } }
}

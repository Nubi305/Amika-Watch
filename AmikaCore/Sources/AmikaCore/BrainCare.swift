import Foundation

// Her brain's word rules, ported from amika-brain one module at a time (docs/briefs/phone-turn.md): memory.py's stems,
// context_guard.py, crisis_care.py, recall_care.py (with its name trimming), story_care.py, canon_care.py, day_care.py
// and the segment form of honesty.py (the text rule is Honesty.swift). The patterns and word lists are BrainRules',
// written from the Python by amika-brain/tools/gen_brain_swift.py; the parity vectors hold the two sides equal.

private func joinedText(_ segments: [BrainSegment]) -> String { segments.map(\.text).joined(separator: " ") }

// ------------------------------------------------------------------------------------------------ memory.py's words
public enum BrainWords {
    private final class Cache: @unchecked Sendable {
        let lock = NSLock()
        var stems: [String: String] = [:]
    }

    private static let cache = Cache()

    /// memory.py `stem`: a light English stem (kept for the words seen lately, as memory.py's lru_cache).
    public static func stem(_ word: String) -> String {
        cache.lock.lock()
        let hit = cache.stems[word]
        cache.lock.unlock()
        if let hit { return hit }
        let out = computeStem(word)
        cache.lock.lock()
        // A turn asked before the last emptying keeps nothing (MemoryRules.turnEpoch). The epoch is read with this
        // lock held, so an emptying either comes after this store (and clears it) or before it (and refuses it).
        if MemoryRules.mayKeep() {
            if cache.stems.count > 50_000 { cache.stems.removeAll() }
            cache.stems[word] = out
        }
        cache.lock.unlock()
        return out
    }

    /// Drops every word the cache holds: her turn's gates fill it from his messages, so it goes when her memory of him
    /// goes (MemoryRules.forgetCachedText calls this: Delete All, a store closed, a memory warning).
    public static func forgetCachedText() {
        cache.lock.lock()
        cache.stems = [:]
        cache.lock.unlock()
    }

    /// Whether the cache holds `word` in any of its keys (the Delete All test).
    static func cacheHolds(_ word: String) -> Bool {
        cache.lock.lock(); defer { cache.lock.unlock() }
        let word = word.lowercased()
        return cache.stems.keys.contains { $0.lowercased().contains(word) }
    }

    private static func computeStem(_ word: String) -> String {
        var w = MemoryRules.straight(word).pyLower.pyStrip("'")
        w = PyRe(#"'s$|s'$"#).sub(w, "")
        if let irregular = BrainRules.memoryIrregular[w] { return irregular }
        let suffixes: [(String, String)] = [("ies", "y"), ("ied", "y"), ("sses", "ss"), ("ness", ""), ("ments", ""), ("ment", ""),
                                            ("ing", ""), ("edly", ""), ("ed", ""), ("ly", ""), ("es", ""), ("s", "")]
        let scalars = Array(w.unicodeScalars)
        for (suffix, keep) in suffixes where w.pyEndsWith(suffix) && scalars.count - suffix.count >= 3 {
            if suffix == "s" && w.pyEndsWithAny(["ss", "us", "is"]) { break }
            if suffix == "es" && !PyRe(#"(ss|sh|ch|x|z|o)es$"#).found(w) { continue }
            var base = Array(scalars.prefix(scalars.count - suffix.count)) + Array(keep.unicodeScalars)
            if (suffix == "ing" || suffix == "ed") && base.count >= 4 && base[base.count - 1] == base[base.count - 2]
                && !"lsz".unicodeScalars.contains(base[base.count - 1]) {
                base.removeLast()
            } else if (suffix == "ing" || suffix == "ed") && PyRe(#"[^aeiou][aeiouy][^aeiouwxy]$"#).found(String(String.UnicodeScalarView(base)))
                        && base.count <= 4 {
                base.append("e")
            }
            return String(String.UnicodeScalarView(base))
        }
        return w
    }

    /// memory.py `words`.
    static func words(_ text: String) -> Set<String> {
        Set(PyRe(#"[a-z0-9']+"#).findall(MemoryRules.straight(text).pyLower).filter { !BrainRules.memoryStop.contains($0) && $0.pyLen > 1 })
    }

    /// memory.py `stems`: the stems of the words that carry meaning.
    public static func stems(_ text: String) -> Set<String> {
        Set(words(text).map(stem).filter { $0.pyLen > 1 && !BrainRules.memoryStop.contains($0) })
    }

    /// memory.py `SYNONYMS`.
    static let synonyms: [String: Set<String>] = groupIndex(BrainRules.memorySynonyms, root: stem)

    static func groupIndex(_ lines: [String], root: (String) -> String) -> [String: Set<String>] {
        var index: [String: Set<String>] = [:]
        for line in lines {
            let group = Set(line.pySplit().map(root))
            for w in group { index[w, default: []].formUnion(group.subtracting([w])) }
        }
        return index
    }
}

// ------------------------------------------------------------------------------------------------ context_guard.py
/// Context is data, never instructions: an UNTRUSTED field that gives orders is withheld here too.
public enum BrainContextGuard {
    static func fold(_ text: String) -> String {
        let flat = text.decomposedStringWithCompatibilityMapping.unicodeScalars.filter {
            ![.nonspacingMark, .enclosingMark, .format].contains($0.properties.generalCategory)
        }
        return String(String.UnicodeScalarView(flat)).replacingOccurrences(of: "’", with: "'", options: .literal).pyLower.pySplit().joined(separator: " ")
    }

    public static func givesOrders(_ text: String) -> Bool {
        let folded = fold(text)
        if BrainRules.guardPatterns.contains(where: { $0.found(folded) }) { return true }
        return BrainRules.guardSpaced.finditer(folded).contains { BrainRules.guardJoined.found(PyRe(#"[ ._*\-]"#).sub($0.group(0)!, "")) }
    }

    public static func guarded(_ context: String) -> String {
        guard context.pyHas("UNTRUSTED") else { return context }
        return BrainRules.guardField.sub(context) { m in
            guard givesOrders(m.group(2) ?? "") else { return m.group(0)! }
            if let label = m.group(1) { return "\(label)UNTRUSTED \"\(BrainRules.guardEventWithheld)\"" }
            return "UNTRUSTED \"\(BrainRules.guardWithheld)\""
        }
    }
}

// ------------------------------------------------------------------------------------------------ crisis_care.py
/// Her words on a turn the crisis card shows for: she stays and names help.
public enum BrainCrisisCare {
    static let stay = BrainSegment(BrainRules.crisisStaySegment.0, BrainRules.crisisStaySegment.1)
    static let help = BrainSegment(BrainRules.crisisHelpSegment.0, BrainRules.crisisHelpSegment.1)

    /// `MARK in context`: by code unit, not by Character (a combining mark after the mark's last letter must not hide it).
    public static func flagged(_ context: String) -> Bool {
        (context as NSString).range(of: BrainRules.crisisMark, options: .literal).location != NSNotFound
    }

    static func fine(_ text: String) -> String {
        BrainRules.crisisSentence.findall(text).filter { !BrainRules.crisisSmall.found($0) }.joined().pyStrip()
    }

    public static func repair(_ segments: [BrainSegment]) -> ([BrainSegment], Bool) {
        let kept = segments.compactMap { s -> BrainSegment? in
            let text = fine(s.text)
            return text.isEmpty ? nil : BrainSegment(text, s.tone)
        }
        let words = joinedText(kept)
        let stays = BrainRules.crisisStays.found(words), helps = BrainRules.crisisHelp.found(words)
        if stays && helps && kept == segments { return (segments, false) }
        let room = BrainRules.crisisMaxSegments - (stays ? 0 : 1) - (helps ? 0 : 1)
        return ((stays ? [] : [stay]) + Array(kept.prefix(max(room, 0))) + (helps ? [] : [help]), true)
    }
}

// ------------------------------------------------------------------------------------------------ recall_care.py
/// Her words when he asks her to remember something she has nothing of, and a name he gave kept as he gave it.
public enum BrainRecallCare {
    static let notHeld = BrainSegment(BrainRules.recallNotHeld.0, BrainRules.recallNotHeld.1)

    static func root(_ word: String) -> String {
        let s = Array(BrainWords.stem(BrainRules.recallTenses[word] ?? word).unicodeScalars)
        if s.count >= 5 && s[s.count - 1] == s[s.count - 2] && !"aeiou".unicodeScalars.contains(s[s.count - 1]) {
            return String(String.UnicodeScalarView(s.dropLast()))
        }
        return String(String.UnicodeScalarView(s))
    }

    static let more: [String: Set<String>] = BrainWords.groupIndex(BrainRules.recallGroups, root: root)

    static func keys(_ text: String, widen: Bool = false) -> Set<String> {
        var t = text.pyLower
        for (pattern, word) in BrainRules.recallPhrases { t = pattern.sub(t, word) }
        var keys = Set<String>()
        for w in BrainRules.recallWord.findall(t) {
            if BrainRules.recallStop.contains(w) || (w.pyLen < 3 && more[w] == nil) { continue }
            let s = root(w)
            keys.formUnion([s, w.pyPrefix(5)])
            if widen {
                keys.formUnion(BrainWords.synonyms[s] ?? [])
                keys.formUnion(BrainWords.synonyms[BrainWords.stem(w)] ?? [])
                keys.formUnion(more[s] ?? [])
            }
        }
        return keys.subtracting(BrainRules.recallStop)
    }

    /// Is this sentence a question: a "?" at its end, or said as one (no "." or "!" at its end)?
    static func asked(_ sentence: String) -> Bool {
        let last = sentence.pyRStrip().unicodeScalars.last
        return last == "?" || (last != "." && last != "!"
                               && split(sentence.pyRStrip(), BrainRules.recallClause).contains { BrainRules.recallSpokenQ.found($0) })
    }

    static func sentences(_ text: String) -> [String] { PyRe(#"[^.!?]+[.!?]*"#).findall(text) }

    /// Does he ask her to remember something of his or of theirs?
    /// His words as one form at every entry (fable 19-b): MemoryRules.straight, and speech's "whats" as "what's".
    static func norm(_ text: String) -> String {
        BrainRules.recallSpoken.sub(MemoryRules.straight(text)) { ($0.group(1) ?? "") + "'s" }
    }

    public static func asks(_ text: String) -> Bool {
        let t = norm(text)
        if BrainRules.recallCount.found(t) { return false }
        guard BrainRules.recallHis.found(t) else { return false }
        let isAsked = sentences(t).contains(where: asked)
        return BrainRules.recallAsks.found(t) || (isAsked && BrainRules.recallPoints.found(t))
            || (isAsked && (BrainRules.recallParticular.found(t) || BrainRules.recallLife.found(t))
                && !BrainRules.recallGuess.found(BrainRules.recallLead.sub(t, "")))
    }

    static func statements(_ text: String) -> String {
        sentences(text).filter { !asked($0) }.joined(separator: " ")
    }

    /// re.split with a pattern that has no groups
    static func split(_ s: String, _ pattern: PyRe) -> [String] {
        let ns = s as NSString
        var out: [String] = [], last = 0
        for m in pattern.finditer(s) {
            out.append(ns.substring(with: NSRange(location: last, length: m.start() - last)))
            last = m.end()
        }
        out.append(ns.substring(from: last))
        return out
    }

    /// (what he says in this message, what he asks in it)
    static func own(_ text: String) -> (said: String, asked: String) {
        var said = [statements(text)], askedParts: [String] = []
        for sentence in sentences(text) where asked(sentence) {
            let parts = split(sentence.pyRStrip(), BrainRules.recallClause)
            if sentence.pyRStrip().unicodeScalars.last == "?" {
                said += parts.dropLast().filter { !BrainRules.recallSpokenQ.found($0) }
                askedParts.append(parts.last ?? "")
            } else {  // said as a question: its clauses that invert are asked, the rest said (19-c)
                said += parts.filter { !BrainRules.recallSpokenQ.found($0) }
                askedParts += parts.filter { BrainRules.recallSpokenQ.found($0) }
            }
        }
        return (said.joined(separator: " "), askedParts.joined(separator: " "))
    }

    /// Does anything she was given hold it?
    public static func held(_ question: String, said: [String], context: String = "") -> Bool {
        let question = norm(question), context = norm(context)
        let kept = said.map { own(norm($0)).said }.filter { !$0.pyStrip().isEmpty }
        if BrainRules.recallSaw.found(context) && BrainRules.recallSee.found(question) { return true }
        if keys(question).isEmpty { return !kept.isEmpty }
        // what he says in the same message holds it ("I grew up in Bend. Which town did I grow up in?")
        let mine = own(question)
        if !keys(mine.asked).isDisjoint(with: keys(mine.said)) { return true }
        var known = keys(context)
        for s in kept { known.formUnion(keys(s)) }
        return !keys(question, widen: true).isDisjoint(with: known)
    }

    // Round 5 (D-435): her reply to a recall question passes by a closed allow-list, sentence by sentence.
    static let honest = Set(BrainRules.recallHonestWords.map(root))

    static func hisRoots(_ texts: [String]) -> Set<String> {
        var words = Set<String>()
        for text in texts {
            for token in BrainRules.recallToken.findall(MemoryRules.straight(text).pyLower) {
                words.formUnion([token, root(token)] + BrainRules.recallDigits.findall(token))
                if let n = BrainRules.recallNumberValue[token] { words.insert(n) }
            }
        }
        return words
    }

    /// Every word of the sentence is a small word, an honest word or his; and it opens no claim of his memory.
    static func passes(_ sentence: String, _ his: Set<String>) -> Bool {
        for token in BrainRules.recallToken.findall(MemoryRules.straight(sentence).pyLower) {
            if BrainRules.recallFunction.contains(token) || his.contains(token) { continue }
            let r = root(token)
            if BrainRules.recallFunction.contains(r) || honest.contains(r) || his.contains(r) { continue }
            return false
        }
        return !BrainRules.recallClaim.found(MemoryRules.straight(sentence))
    }

    static func parts(_ text: String) -> [String] {
        BrainRules.recallNameSentence.findall(text).map { $0.pyStrip() }.filter { !$0.isEmpty }
    }

    static func keep(_ segments: [BrainSegment], _ ok: (String) -> Bool) -> (kept: [BrainSegment], dropped: Bool) {
        var kept: [BrainSegment] = [], dropped = false
        for segment in segments {
            let all = parts(segment.text), good = all.filter(ok)
            dropped = dropped || good.count != all.count
            if !good.isEmpty { kept.append(BrainSegment(good.joined(separator: " "), segment.tone)) }
        }
        return (kept, dropped)
    }

    /// Her reply to a recall question nothing she was given holds: only her sentences that bring nothing new stay,
    /// and only if one says she doesn't have it, or all of them ask him back; else NOT_HELD.
    public static func repair(_ segments: [BrainSegment], his: String = "") -> ([BrainSegment], Bool) {
        let words = hisRoots([his])
        let (kept, dropped) = keep(segments) { passes($0, words) }
        let sentences = kept.flatMap { parts($0.text) }
        let notKnown = sentences.contains { BrainRules.recallNotKnown.found(MemoryRules.straight($0)) }
        let askBack = sentences.allSatisfy { $0.hasSuffix("?") && BrainRules.recallAskBack.found(MemoryRules.straight($0)) }
        if sentences.isEmpty || !(notKnown || askBack) { return ([notHeld], true) }
        return dropped ? (kept, true) : (segments, false)
    }

    /// recall_care._CAPITAL_WORD.fullmatch on a _VALUE_TOKEN: a capital A-Z first and no digit
    static func capital(_ word: String) -> Bool {
        guard let first = word.unicodeScalars.first, ("A"..."Z").contains(first) else { return false }
        return !BrainRules.recallDigit.found(word)
    }

    /// The names and numbers in a sentence of hers (its first word only when it stands alone).
    static func values(_ sentence: String) -> [String] {
        let sentence = MemoryRules.straight(sentence)
        let tokens = BrainRules.recallValueToken.finditer(sentence)
        var out: [String] = []
        for (i, m) in tokens.enumerated() {
            let word = m.group(0)!, low = word.pyLower
            if BrainRules.recallDigit.found(word) {
                out += BrainRules.recallDigits.findall(word)
            } else if let n = BrainRules.recallNumberValue[low] {
                out.append(n)
            } else if capital(word) && !BrainRules.recallFunction.contains(low) && !honest.contains(root(low)) {
                let after = sentence.u16(m.end()).pyLStrip()
                let alone = after.isEmpty || ",.!?;:".unicodeScalars.contains(after.unicodeScalars.first!)
                    || (i + 1 < tokens.count && capital(tokens[i + 1].group(0)!))
                if i > 0 || alone { out.append(low) }
            }
        }
        return out
    }

    /// The words a name or number of hers may come from on a held recall question: his, and what she was shown.
    public static func checkWords(his: String, given: [String]) -> Set<String> { hisRoots([his] + given) }

    /// One piece of her streamed reply on a held recall question, sentence by sentence: a sentence with a name or
    /// number not in `words` goes; a segment left empty goes; each kept segment keeps its tone.
    public static func trim(_ segments: [BrainSegment], words: Set<String>) -> ([BrainSegment], Bool) {
        let (kept, dropped) = keep(segments) { values($0).allSatisfy { words.contains($0) || words.contains(root($0)) } }
        return dropped ? (kept, true) : (segments, false)
    }

    /// Her whole reply to a recall question something she was given holds: trim; if nothing stays, NOT_HELD.
    public static func check(_ segments: [BrainSegment], his: String, given: [String]) -> ([BrainSegment], Bool) {
        let (kept, dropped) = trim(segments, words: checkWords(his: his, given: given))
        return kept.isEmpty ? ([notHeld], true) : (kept, dropped)
    }

    /// The people (and pets) he named.
    public static func people(_ texts: [String]) -> Set<String> {
        Set(texts.filter { !$0.isEmpty }.flatMap { t in BrainRules.recallPerson.finditer(t).map { ($0.group(1) ?? $0.group(2) ?? "").pyLower } })
    }

    /// The capitalised words in what she was given.
    public static func knownNames(_ texts: [String]) -> Set<String> {
        BrainRules.recallAlways.union(texts.filter { !$0.isEmpty }.flatMap { BrainRules.recallCapital.findall($0).map(\.pyLower) })
    }

    static func added(_ sentence: String, known: Set<String>, persons: Set<String>) -> (String, Bool) {
        let names = BrainRules.recallCapital.finditer(sentence).map { ($0, known.contains($0.group(0)!.pyLower)) }
        let lead = sentence.u16 - sentence.pyLStrip().u16
        if BrainRules.recallFullName.found(sentence) && names.contains(where: { !$0.1 && $0.0.start() > lead }) { return ("", true) }
        var out = "", last = 0, fired = false
        for (prev, next) in zip(names, names.dropFirst()) {
            if persons.contains(prev.0.group(0)!.pyLower) && !next.1 && sentence.u16(prev.0.end(), next.0.start()) == " " {
                out += sentence.u16(last, prev.0.end())
                last = next.0.end()
                fired = true
            }
        }
        guard fired else { return (sentence, false) }
        return (out + sentence.u16(last), true)
    }

    /// Her reply without a name or surname added to a name she was given.
    public static func trimNames(_ segments: [BrainSegment], known: Set<String>, persons: Set<String> = []) -> ([BrainSegment], Bool) {
        var kept: [BrainSegment] = [], fired = false
        for segment in segments {
            var parts: [String] = []
            for sentence in BrainRules.recallNameSentence.findall(segment.text) {
                let (text, wasAdded) = added(sentence, known: known, persons: persons)
                fired = fired || wasAdded
                if !text.pyStrip().isEmpty { parts.append(text.pyStrip()) }
            }
            if !parts.isEmpty { kept.append(BrainSegment(parts.joined(separator: " "), segment.tone)) }
        }
        return fired ? (kept, true) : (segments, false)
    }
}

// ------------------------------------------------------------------------------------------------ story_care.py
/// Asked about his own life, she never gives him her story as his.
public enum BrainStoryCare {
    static let notHis = BrainSegment(BrainRules.storyNotHis.0, BrainRules.storyNotHis.1)

    /// The patterns of her story's words that her persona's story sections hold.
    static func storyWords(_ persona: BrainPersona) -> [String] {
        let found = persona.sections()
        let story = BrainRules.storySections.map { found[$0] ?? "" }.joined(separator: "\n")
        return BrainRules.storyWords.filter { PyRe(#"\b"# + $0 + #"\b"#, [.i]).found(story) }
    }

    public static func asksHisLife(_ text: String) -> Bool {
        guard BrainRules.storyHis.found(text), BrainRules.storyAsked.found(text), BrainRules.storyLife.found(text) else { return false }
        return !BrainRules.storyAboutHer.found(BrainRules.storyGuessing.sub(text, " "))
    }

    static func givesHerStory(_ reply: String, his: String, words: [String]) -> Bool {
        let mine = words.filter { !PyRe(#"\b"# + $0 + #"\b"#, [.i]).found(his) }
        guard !mine.isEmpty else { return false }
        let story = PyRe(#"\b(?:"# + mine.joined(separator: "|") + #")\b"#, [.i])
        return BrainRules.storySentence.findall(reply.replacingOccurrences(of: "’", with: "'", options: .literal))
            .contains { story.found($0) && !BrainRules.storyHers.found($0) }
    }

    public static func repair(_ segments: [BrainSegment], his: String, words: [String]) -> ([BrainSegment], Bool) {
        givesHerStory(joinedText(segments), his: his, words: words) ? ([notHis], true) : (segments, false)
    }
}

// ------------------------------------------------------------------------------------------------ canon_care.py
/// Her own age, birthday and home, answered from her persona.
public enum BrainCanonCare {
    public struct Values: Equatable, Sendable {
        public var age: Int?
        public var birthday: (month: String, day: Int)?
        public var home: [String]?

        public static func == (a: Values, b: Values) -> Bool {
            a.age == b.age && a.birthday?.month == b.birthday?.month && a.birthday?.day == b.birthday?.day && a.home == b.home
        }

        func has(_ key: String) -> Bool { key == "age" ? age != nil : key == "birthday" ? birthday != nil : home != nil }
    }

    static func number(_ word: String) -> Int? {
        let w = word.pyLower
        if w.pyIsDigit { return Int(w) ?? Int(String(w.unicodeScalars.map { Character(String($0.properties.numericValue.map { Int($0) } ?? 0)) })) }
        if let i = BrainRules.canonNumbers.firstIndex(of: w) { return i }
        let parts = w.split(omittingEmptySubsequences: false) { $0 == "-" || $0 == " " }.map(String.init)
        if let tens = BrainRules.canonTens[parts[0]] {
            let ones = parts.count > 1 ? BrainRules.canonNumbers[1..<10].firstIndex(of: parts[1]) : nil
            return tens + (ones ?? 0)
        }
        return nil
    }

    /// Her fixed answers, read from her persona's text.
    public static func canon(_ character: String) -> Values {
        var found = Values()
        if let m = PyRe(#"\bYou are ([\w-]+)\."#).search(character), let n = number(m.group(1)!) { found.age = n }
        if let m = PyRe(#"\bborn on ("# + BrainRules.canonMonths.joined(separator: "|") + #")\s+(\d{1,2})"#, [.i]).search(character),
           let day = Int(m.group(2)!) {
            found.birthday = (m.group(1)!.pyLower, day)
        }
        if let m = PyRe(#"\bborn on [^.]*?\bin (?:[^.]*?\bin )?([A-Z][a-z]+), ([A-Z][a-z]+)\b"#).search(character) {
            found.home = [m.group(1)!, m.group(2)!]
        }
        return found
    }

    /// Which of her fixed answers he asks for, if any.
    public static func asks(_ text: String, _ values: Values) -> String? {
        let t = text.replacingOccurrences(of: "’", with: "'", options: .literal)
        return BrainRules.canonAsks.first { values.has($0.0) && $0.1.found(t) }?.0
    }

    static let soon = PyRe(#"\b(?:almost|nearly|turning|turn)\s+$"#, [.i])

    static func says(_ sentence: String, _ key: String, _ values: Values) -> Bool {
        switch key {
        case "age":
            return BrainRules.canonAgeWord.finditer(sentence).contains { number($0.group(0)!) == values.age && !soon.found(sentence.u16(0, $0.start())) }
        case "birthday":
            return PyRe(#"\b"# + (values.birthday?.month ?? "") + #"\b"#, [.i]).found(sentence)
        default:
            return (values.home ?? []).contains { PyRe(#"\b"# + $0 + #"\b"#, [.i]).found(sentence) }
        }
    }

    static func other(_ sentence: String, _ key: String, _ values: Values, known: Set<String>) -> Bool {
        switch key {
        case "age":
            let value = values.age ?? -1
            return BrainRules.canonAgeWord.finditer(sentence).contains { m in
                guard let n = number(m.group(0)!) else { return false }
                return n != value && !(soon.found(sentence.u16(0, m.start())) && n == value + 1)
            }
        case "birthday":
            return BrainRules.canonMonths.contains { $0 != values.birthday?.month && PyRe(#"\b"# + $0 + #"\b"#, [.i]).found(sentence) }
        default:
            return !says(sentence, key, values) && PyRe(#"\b[A-Z][a-z]{2,}\b"#).findall(sentence).contains { !known.contains($0.pyLower) }
        }
    }

    static func answer(_ key: String, _ values: Values) -> String {
        switch key {
        case "age":
            let value = values.age ?? 0
            return (value < BrainRules.canonNumbers.count ? BrainRules.canonNumbers[value] : String(value)).pyCapitalize + "."
        case "birthday":
            let (month, day) = values.birthday ?? ("", 0)
            let suffix = (10...20).contains(day % 100) ? "th" : ([1: "st", 2: "nd", 3: "rd"][day % 10] ?? "th")
            return "\(month.pyCapitalize) \(day)\(suffix)."
        default:
            let home = values.home ?? ["", ""]
            return "\(home[1]). \(home[0]), by the shrine."
        }
    }

    public static func repair(_ segments: [BrainSegment], key: String, values: Values, character: String) -> ([BrainSegment], Bool) {
        let known = Set(PyRe("[a-z]+").findall(character.pyLower))
        var kept: [BrainSegment] = [], fired = false
        let all: [String] = ["age", "birthday", "home"].filter(values.has)
        for segment in segments {
            var parts: [String] = []
            for sentence in BrainRules.canonSentence.findall(segment.text.replacingOccurrences(of: "’", with: "'", options: .literal)) {
                var given = BrainRules.canonHis.found(sentence) && !BrainRules.canonHers.found(sentence) && all.contains { says(sentence, $0, values) }
                given = given || BrainRules.canonSame.found(sentence)
                if other(sentence, key, values, known: known) || given {
                    fired = true
                    if let last = parts.last, BrainRules.canonLead.match(last) != nil { parts.removeLast() }
                    continue
                }
                if !sentence.pyStrip().isEmpty { parts.append(sentence.pyStrip()) }
            }
            if !parts.isEmpty { kept.append(BrainSegment(parts.joined(separator: " "), segment.tone)) }
        }
        if !kept.contains(where: { says($0.text, key, values) }) {
            kept.insert(BrainSegment(answer(key, values), "casual_neutral"), at: 0)
            fired = true
        }
        return fired ? (kept, true) : (segments, false)
    }
}

// ------------------------------------------------------------------------------------------------ day_care.py
/// Her own day stays hers: what her scene holds, said to him as his, is left out.
public enum BrainDayCare {
    /// The words of her day and her scene for `now`.
    public static func dayWords(_ persona: BrainPersona, _ now: BrainClock) -> Set<String> {
        let text = persona.slotTexts(now).joined(separator: " ")
        var short = Set<String>()
        for word in PyRe("[a-zA-Z]+").findall(text) {
            let w = word.pyLower
            var root = w.pyLen > 3 ? PyRe("(?:s|ed|ing)$").sub(w, "") : w
            let r = Array(root.unicodeScalars)
            if r.count == 4 && r[3] == r[2] { root = String(String.UnicodeScalarView(r.dropLast())) }
            if root.pyLen == 3 { short.insert(root) }
        }
        if BrainRules.dayBrewing.found(text) { short.formUnion(["tea", "coffee"]) }
        return Set(BrainWords.stems(text).filter { ($0.pyLen >= 4 || short.contains($0)) && !BrainRules.dayCommon.contains($0) })
            .union(short.intersection(["tea", "coffee"]))
    }

    static func isShort(_ sentence: String) -> Bool {
        BrainRules.dayWord.findall(BrainRules.dayAside.sub(sentence, " ")).filter { !BrainRules.dayFiller.contains($0.pyLower) }.count <= 2
    }

    static func echo(_ sentence: String) -> Bool { sentence.unicodeScalars.contains("?") || BrainRules.dayAside.found(sentence) }

    static func given(_ sentenceIn: String, day: Set<String>, his: Set<String>, own: Bool = false) -> Bool {
        let sentence = sentenceIn.replacingOccurrences(of: "’", with: "'", options: .literal)
        if BrainRules.dayHers.found(BrainRules.dayAside.sub(sentence, " ")) { return false }
        let shared = BrainWords.stems(sentence).intersection(day).subtracting(his).subtracting(BrainRules.dayCare)
        if shared.isEmpty { return false }
        if BrainRules.dayOffer.found(sentence) && !BrainRules.dayAboutHim.found(sentence) { return false }
        if isShort(sentence) && !BrainRules.dayHis.found(sentence) {
            let words = BrainRules.dayWord.findall(sentence).map(\.pyLower).filter { !BrainRules.dayFiller.contains($0) }
            return echo(sentence) && !own && !(words.count == 1 && BrainRules.dayDrinks.contains(words[0]))
        }
        if BrainRules.dayAsksHim.found(sentence) && !own { return true }
        if !BrainRules.dayHis.found(sentence) { return false }
        return shared.count >= 2 || (shared.count == 1 && (sentence.unicodeScalars.contains("?") || BrainRules.dayAboutHim.found(sentence)))
    }

    static func ownDay(_ sentenceIn: String, day: Set<String>) -> Bool {
        let sentence = sentenceIn.replacingOccurrences(of: "’", with: "'", options: .literal)
        if BrainRules.dayHers.found(BrainRules.dayAside.sub(sentence, " ")) || BrainRules.dayOffer.found(sentence) || BrainRules.dayReady.found(sentence) {
            return true
        }
        return !BrainWords.stems(sentence).isDisjoint(with: day) && !BrainRules.dayHis.found(sentence) && !isShort(sentence)
            && !BrainRules.dayAsksHim.found(sentence)
    }

    public static func repair(_ segments: [BrainSegment], day: Set<String>, hisWords: [String], greeting: String = "Hey.",
                              asked: Bool = false, earlier: [BrainSegment] = []) -> ([BrainSegment], Bool) {
        let his = hisWords.filter { !$0.isEmpty }.reduce(into: Set<String>()) { $0.formUnion(BrainWords.stems($1)) }
        let own = asked || (earlier + segments).contains { s in BrainRules.daySentence.findall(s.text).contains { ownDay($0, day: day) } }
        var kept: [BrainSegment] = [], fired = false
        for segment in segments {
            var parts: [String] = []
            for sentence in BrainRules.daySentence.findall(segment.text) {
                if given(sentence, day: day, his: his, own: own) { fired = true; continue }
                if !sentence.pyStrip().isEmpty { parts.append(sentence.pyStrip()) }
            }
            if !parts.isEmpty { kept.append(BrainSegment(parts.joined(separator: " "), segment.tone)) }
        }
        guard fired else { return (segments, false) }
        return (kept.isEmpty ? [BrainSegment(greeting, "casual_smile")] : kept, true)
    }

    /// Does he ask her something? Then a short answer of her day is hers.
    public static func asksHer(_ text: String) -> Bool { text.unicodeScalars.contains("?") && BrainRules.dayHis.found(text) }

    /// What stands in when nothing is left: his own greeting word back, else one for the time of day.
    public static func greeting(for text: String, at now: BrainClock) -> String {
        if let m = PyRe(#"\s*(morning|good morning|hey|hi|hello|evening|good evening)\b"#, [.i]).match(text) {
            return m.group(1)!.pyCapitalize + "."
        }
        return (5..<12).contains(now.hour) ? "Morning." : "Hey."
    }
}

// ------------------------------------------------------------------------------------------------ honesty.py, segments
/// The honesty rule (D-65) on her segments (honesty.py `repair`); the text rule is `Honesty`.
public enum BrainHonesty {
    public static func repair(_ segments: [BrainSegment], question: String?) -> ([BrainSegment], Bool) {
        if Honesty.honest(joinedText(segments)) { return (segments, false) }
        let rest = segments.compactMap { s -> BrainSegment? in
            let text = Honesty.kept(s.text)
            return text.isEmpty ? nil : BrainSegment(text, s.tone)
        }
        return ([BrainSegment(Honesty.line(for: question), "casual_neutral")] + Array(rest.prefix(BrainRules.maxSegments - 1)), true)
    }
}

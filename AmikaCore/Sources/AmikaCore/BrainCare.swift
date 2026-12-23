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
        // Apostrophe marks as ' first (MemoryRules.straight, context_guard.py's memory.straight), so ´ is not taken apart.
        let flat = MemoryRules.straight(text).decomposedStringWithCompatibilityMapping.unicodeScalars.filter {
            ![.nonspacingMark, .enclosingMark, .format].contains($0.properties.generalCategory)
        }
        return String(String.UnicodeScalarView(flat)).pyLower.pySplit().joined(separator: " ")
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
/// Her words on a turn the crisis card shows for (she stays and names help), and on the care turns after it (care-after).
public enum BrainCrisisCare {
    static let stay = BrainSegment(BrainRules.crisisStaySegment.0, BrainRules.crisisStaySegment.1)
    static let help = BrainSegment(BrainRules.crisisHelpSegment.0, BrainRules.crisisHelpSegment.1)

    /// The one sentence after the help line on a flagged turn (the lead, step 4): the emergency number of the help card
    /// (`CrisisHelpline.emergency`, "" where it has none or it is not known here), else the card's own words.
    public static func emergency(_ number: String) -> String {
        number.isEmpty ? BrainRules.crisisLocalEmergency : "If you're in danger now, call \(number)."
    }

    /// The help line as it ends a flagged turn: one segment.
    static func flaggedHelp(_ number: String) -> BrainSegment { BrainSegment(help.text + " " + emergency(number), help.tone) }

    /// `MARK in context`: by code unit, not by Character (a combining mark after the mark's last letter must not hide it).
    public static func flagged(_ context: String) -> Bool {
        (context as NSString).range(of: BrainRules.crisisMark, options: .literal).location != NSNotFound
    }

    /// A message her mind answers under the closed list: a flagged one, or one of the careful time after it.
    static func tends(_ content: String) -> Bool { flagged(content) || content.contains(BrainRules.careAfterNote) }

    /// A sentence as it is compared (crisis_care.py `key`): apostrophes straight, lower case, one space, and no end mark
    /// but a question's. Nothing else is evened out.
    static func key(_ sentence: String) -> String {
        let text = PyRe(#"\s+"#).sub(MemoryRules.straight(sentence).pyLower, " ").pyStrip()
        var bare = Array(text.unicodeScalars), asks = false
        while let mark = bare.last, mark == "." || mark == "!" || mark == "?" {
            asks = asks || mark == "?"
            bare.removeLast()
        }
        var out = String.UnicodeScalarView()
        out.append(contentsOf: bare)
        return String(out) + (asks ? "?" : "")
    }

    private static let byKey = Dictionary(BrainRules.careLines.map { (key($0), $0) }, uniquingKeysWith: { a, _ in a })
    static let lines = Set(byKey.keys)
    /// "Please call now." and the like: only ever said beside the help line.
    static let urgent = Set(BrainRules.careUrgent.map(key))
    private static let staying = Set((BrainRules.careStaying + [BrainRules.crisisStaySegment.0]).map(key))
    private static let helpKey = key(BrainRules.crisisHelpSegment.0)

    /// Is the whole of this sentence a line of persona/care_lines.txt? Only such a sentence of the model's is said on a
    /// flagged turn or in the care episode.
    static func kind(_ sentence: String) -> Bool { lines.contains(key(sentence)) }

    static func stays(_ text: String) -> Bool { BrainRules.crisisSentence.findall(text).contains { staying.contains(key($0)) } }
    /// Does she say the app's own help line? No other words count as help.
    static func helps(_ text: String) -> Bool { BrainRules.crisisSentence.findall(text).contains { key($0) == helpKey } }

    /// The list's own lines for the sentences that are on it: each with its end mark, one space between.
    static func fine(_ text: String) -> String {
        BrainRules.crisisSentence.findall(text).compactMap { byKey[key($0)] }.joined(separator: " ")
    }

    private static func urges(_ segments: [BrainSegment]) -> Bool {
        segments.contains { BrainRules.crisisSentence.findall($0.text).contains { urgent.contains(key($0)) } }
    }

    private static func kept(_ segments: [BrainSegment]) -> [BrainSegment] {
        segments.compactMap { s in
            let text = fine(s.text)
            return text.isEmpty ? nil : BrainSegment(text, BrainRules.crisisTones.contains(s.tone) ? s.tone : stay.tone)
        }
    }

    /// Her own reply on a turn only a model flagged (CareNotice.answersWithTheFixedLine; crisis_care.py `repair_hers`, the
    /// rule from before care-after): sentences that make it small go; `stay` goes first when none says she is here, `help`
    /// last when none names help. A list of bad words lets a teasing line through, so no other flagged turn is given it.
    public static func repairHers(_ segments: [BrainSegment]) -> ([BrainSegment], Bool) {
        let kept = segments.compactMap { s -> BrainSegment? in
            let text = BrainRules.crisisSentence.findall(s.text).filter { !BrainRules.crisisSmall.found($0) }.joined().pyStrip()
            return text.isEmpty ? nil : BrainSegment(text, s.tone)
        }
        let words = joinedText(kept)
        let stays = BrainRules.crisisStays.found(words), helps = BrainRules.crisisHelp.found(words)
        if stays && helps && kept == segments { return (segments, false) }
        let room = BrainRules.crisisMaxSegments - (stays ? 0 : 1) - (helps ? 0 : 1)
        return ((stays ? [] : [stay]) + Array(kept.prefix(max(room, 0))) + (helps ? [] : [help]), true)
    }

    /// Her reply on a flagged turn. `lead`: a fixed line this turn owes them (the honest line, when they ask whether
    /// she is an AI), said after `stay`. `number`: the help card's emergency number, "" where it is not known.
    public static func repair(_ segments: [BrainSegment], lead: [BrainSegment] = [], number: String = "") -> ([BrainSegment], Bool) {
        let most = BrainRules.crisisMaxSegments, help = flaggedHelp(number)
        if !lead.isEmpty { return ([stay] + Array(lead.prefix(most - 2)) + [help], true) }
        let kept = kept(segments), first = Array(kept.prefix(most - 1))
        let out = stays(joinedText(first)) ? first + [help] : [stay] + Array(kept.prefix(most - 2)) + [help]
        return joinedText(out) == joinedText(segments) ? (segments, false) : (out, true)
    }

    // MARK: the turns after a flagged one (the care episode)

    static func fixed(_ line: (String, String)) -> BrainSegment { BrainSegment(line.0, line.1) }

    /// crisis_care.py `_glad` (her-sense round 5): good news of theirs and nothing beside it: no heavy word, no "but",
    /// no no, nothing asked. She says she is glad they told her, not that they needn't carry this alone.
    static func glad(_ his: String) -> Bool {
        let asked = BrainRules.crisisThatNight.sub(MemoryRules.straight(his)) { $0.group(1) ?? "" }
        return BrainRules.crisisGoodNews.found(asked) && !asked.contains("?") && asked.pySplit().count <= 30
            && !BrainRules.crisisNotOnlyGood.found(asked) && !BrainRules.plainHeavy.found(asked)
    }

    /// Her reply on a turn of the care episode that is not flagged itself (crisis_care.py `tend`). `n`: which care turn
    /// of the session this is. `undone`: they asked her for a deed or a live value nothing gave her.
    public static func tend(_ segments: [BrainSegment], his: String, context: String, n: Int, lead: [BrainSegment] = [],
                            undone: Bool = false) -> ([BrainSegment], Bool) {
        var kept = kept(segments)
        let most = BrainRules.crisisMaxSegments
        var helpLine = BrainRules.crisisWantsHelp.found(his) ? [help] : []
        // The app's own answer (CarePlain), never the model's words.
        let owed = lead.isEmpty ? CarePlain.answer(his, context: context).map { [BrainSegment($0, stay.tone)] } ?? [] : lead
        if !owed.isEmpty { return (Array((owed + [fixed(BrainRules.careHere)] + helpLine).prefix(most)), true) }
        if urges(kept) { helpLine = [help] }
        let waits = helpLine.isEmpty && CarePlain.mayWait(his)
        if undone && !waits { return ([fixed(BrainRules.careNotNow)] + helpLine, true) }
        let first: BrainSegment
        if BrainRules.crisisSorry.found(his) {
            first = fixed(BrainRules.careSorry)
        } else if !helpLine.isEmpty && !stays(joinedText(Array(kept.prefix(1)))) {
            first = fixed(BrainRules.careHere)  // they need someone now: no goodnight before the help line
        } else if helpLine.isEmpty && BrainRules.crisisTakesBack.found(his) {
            first = fixed(BrainRules.careTakenBack)
        } else if helpLine.isEmpty && BrainRules.crisisNight.found(his) {
            first = fixed(BrainRules.careNight)
        } else if helpLine.isEmpty && glad(his) {
            first = fixed(BrainRules.careGlad)
            kept.removeAll { BrainCrisisCare.key($0.text) == BrainCrisisCare.key(first.text) }
        } else if helpLine.isEmpty && BrainRules.crisisMorning.found(his) {
            first = fixed(BrainRules.careMorning)
        } else {
            let late = waits ? [fixed(BrainRules.careLater)] : []
            let own = Array(kept.prefix(late.isEmpty ? most - helpLine.count : 1))
            if stays(joinedText(own)) {
                let out = own + helpLine + late
                return out == segments ? (segments, false) : (out, true)
            }
            first = fixed(BrainRules.careGentle[n % BrainRules.careGentle.count])
            if !late.isEmpty { return ([first] + late, true) }
        }
        return ([first] + Array(kept.prefix(most - 1 - helpLine.count)) + helpLine, true)
    }

    /// crisis_care.py `asking`: the reply with her question about how they are at its end, room made for it. Unchanged on
    /// a turn that names help: that comes first, and she asks on the next.
    static func asking(_ said: [BrainSegment]) -> [BrainSegment] {
        if helps(joinedText(said)) { return said }
        return Array(said.prefix(BrainRules.crisisMaxSegments - 1)) + [fixed(BrainRules.careAsk)]
    }
}

// ------------------------------------------------------------------------------------------------ recall_care.py
/// Her words when he asks her to remember something she has nothing of, and a name he gave kept as he gave it.
public enum BrainRecallCare {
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

    // (recall_care._sentences, D-470 1) a dot between two digits is part of the number
    static let sentencePattern = PyRe(#"(?:\d\.(?=\d)|[^.!?])+[.!?]*"#)
    static func sentences(_ text: String) -> [String] { sentencePattern.findall(text) }

    /// Does he ask her to remember something of his or of theirs?
    /// His words as one form at every entry (fable 19-b): MemoryRules.straight, and speech's "whats" as "what's".
    static func norm(_ text: String) -> String {
        BrainRules.recallSpoken.sub(MemoryRules.straight(text)) { ($0.group(1) ?? "") + "'s" }
    }

    public static func asks(_ text: String) -> Bool {
        let t = norm(text)
        return asksPlain(t) || unwrap(t).contains(where: asksPlain)
    }

    /// Python's re template: \N is group N ("" when it took no part).
    static func expand(_ template: String, _ m: PyMatch) -> String {
        var out = "", scalars = Array(template.unicodeScalars), i = 0
        while i < scalars.count {
            if scalars[i] == "\\", i + 1 < scalars.count, let d = Int(String(scalars[i + 1])) {
                out += m.group(d) ?? ""
                i += 2
            } else {
                out.unicodeScalars.append(scalars[i])
                i += 1
            }
        }
        return out
    }

    /// His question with its openers taken off, in question order; [] when he used no opener.
    static func unwrap(_ text: String) -> [String] {
        guard let m = BrainRules.recallOpener.match(text), !(m.group(0) ?? "").pyStrip().isEmpty else { return [] }
        let rest = text.u16(m.end()).pyStrip().pyRStrip("?.! ")
        for (pattern, order) in BrainRules.recallEmbedded where pattern.found(rest) {
            var done = false
            let out = pattern.sub(rest) { mm in
                if done { return mm.group(0)! }
                done = true
                return expand(order, mm)
            }
            return [out + "?"]
        }
        guard let v = BrainRules.recallEmbeddedVerb.match(rest),
              !["did", "does", "was", "were", "am", "are", "is", "have", "had", "has"].contains(v.group(4)!.pyLower) else {
            return [rest + "?"]
        }
        let verb = v.group(4)!.pyLower, head = v.group(1)! + v.group(2)!, tail = rest.u16(v.end())
        let bases: [(String, String)]
        if let base = BrainRules.recallTenses[verb] {
            bases = [("did", base)]
        } else if verb.pyEndsWith("ied") {
            bases = [("did", String(verb.dropLast(3)) + "y")]
        } else if verb.pyEndsWith("ed") {
            bases = [("did", String(verb.dropLast(2))), ("did", String(verb.dropLast(1)))]
        } else {
            bases = [("do", verb)]
        }
        return bases.map { "\(head) \($0.0) \(v.group(3)!) \($0.1)\(tail)?" }
    }

    static func asksPlain(_ t: String) -> Bool {
        if BrainRules.recallCount.found(t) { return false }
        guard BrainRules.recallHis.found(t) else { return false }
        let isAsked = sentences(t).contains(where: asked)
        return BrainRules.recallAsks.found(t) || (isAsked && BrainRules.recallPoints.found(t))
            || (isAsked && (BrainRules.recallParticular.found(t) || BrainRules.recallLife.found(t)
                            || BrainRules.recallFavourite.found(t) || BrainRules.recallMeasure.found(t))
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

    // Round 6 (D-436): one grounding set on every gated turn; a reply that keeps nothing becomes a FALLBACK line.
    static let honest = Set(BrainRules.recallHonestWords.map(root))
    public static let fallbackLines = BrainRules.recallFallback.map { BrainSegment($0.0, $0.1) }

    static func fnv(_ text: String) -> UInt32 {
        var h: UInt32 = 0x811C9DC5
        for byte in text.utf8 { h = (h ^ UInt32(byte)) &* 0x01000193 }
        return h
    }

    /// The line for a recall reply where nothing of hers stays: picked by his words, never the one said last.
    public static func fallback(_ his: String, last: Int?) -> (BrainSegment, Int) {
        var i = Int(fnv(MemoryRules.straight(his).pyLower) % UInt32(fallbackLines.count))
        if i == last { i = (i + 1) % fallbackLines.count }
        return (fallbackLines[i], i)
    }

    // (recall_care.LONGEST, D-470) a number over 15 digits is not read as one, in digits or in words: no run of any
    // length traps her reader, and the two ports read the same. 10 ** 15 is spelled as an Int64 for the Watch's
    // 32-bit build (F-ci-147); the Watch never reads numbers.
    static let longest = 15
    static let tooBig = Int(truncatingIfNeeded: 1_000_000_000_000_000 as Int64)

    // A number compares by value, read by one closed grammar on both sides.
    static func plain(_ words: [String]) -> Int? {
        var total = 0, current = 0
        var last: String?
        for w in words {
            if w == "and" { continue }
            let n = BrainRules.recallNumberWord[w]!
            if BrainRules.recallScales.contains(w) || w == "hundredth" || w == "thousandth" {
                if n == 100 { current = (current == 0 ? 1 : current) * 100 }
                else { total += (current == 0 ? 1 : current) * 1000; current = 0 }
            } else if let l = last, !BrainRules.recallScales.contains(l), l != "oh",
                      !(BrainRules.recallTens.contains(l) && n < 10) {
                return nil  // "twenty twenty" is not one plain number
            } else {
                current += n
            }
            if current >= tooBig || total >= tooBig { return nil }  // past 15 digits ("hundred hundred hundred ...")
            last = w
        }
        return total + current
    }

    /// A run of number words as the numbers in it: one number when it reads as one; else its longest readable pieces,
    /// left to right (recall_care._pieces).
    static func pieces(_ run: [String]) -> [Set<Int>] {
        let whole = readings(run)
        if !whole.isEmpty { return [whole] }
        var out: [Set<Int>] = [], i = 0
        outer: while i < run.count {
            if run[i] == "and" { i += 1; continue }
            for j in stride(from: run.count, to: i, by: -1) {
                var piece = Array(run[i..<j])
                while piece.last == "and" { piece.removeLast() }
                let values = piece.isEmpty ? [] : readings(piece)
                if !values.isEmpty { out.append(values); i = j; continue outer }
            }
            i += 1
        }
        return out
    }

    /// Every value a run of number words can mean: read plainly, and as a year said in two pairs.
    static func readings(_ words: [String]) -> Set<Int> {
        var out = Set<Int>()
        if let p = plain(words) { out.insert(p) }
        let bare = words.filter { $0 != "and" }
        if bare.count > 1 {
            for i in 1..<bare.count {
                if let left = plain(Array(bare[..<i])), let right = plain(Array(bare[i...])),
                   (10...99).contains(left), right <= 99, !BrainRules.recallScales.contains(bare[i]) {
                    out.insert(left * 100 + right)
                }
            }
        }
        return out
    }

    /// The numbers in a text, each as the set of values it can mean (a lone "one", "first" or "second" only when `alone`).
    /// Every value a clock time can mean (6b): minutes of the day lifted by recallTime, both halves when no am/pm; a
    /// time on the hour also holds its hour as a plain number.
    static func clock(_ h: Int, _ m: Int, _ ap: String?) -> Set<Int> {
        guard (0...24).contains(h), (0...59).contains(m) else { return [] }
        let t = BrainRules.recallTime
        let plain: Set<Int> = m == 0 ? [h] : []
        if let ap { return plain.union([t + (h % 12 + (ap == "p" ? 12 : 0)) * 60 + m]) }
        if h > 12 || h == 0 { return plain.union([t + (h % 24) * 60 + m]) }
        return plain.union([t + (h % 12) * 60 + m, t + (h % 12 + 12) * 60 + m])
    }

    /// The times of day in a lowered, straight text, and the text with them blanked.
    static func times(_ text: String) -> (String, [Set<Int>]) {
        var out: [Set<Int>] = []
        func hour(_ w: String) -> Int { Int(w.asciiDigits) ?? BrainRules.recallHour[w] ?? -1 }
        let blanked = BrainRules.recallTimeRe.sub(text) { m in
            if let a = m.group(1) {
                out.append(clock(Int(a.asciiDigits)!, Int(m.group(2)!.asciiDigits)!, m.group(3)))
            } else if let a = m.group(4) {
                out.append(clock(Int(a.asciiDigits)!, 0, m.group(5)))
            } else if let a = m.group(6) {
                out.append(clock(hour(a), 0, m.group(7)))
            } else if let frac = m.group(8) {
                var h = hour(m.group(10)!), mins = frac == "half" ? 30 : 15
                if m.group(9) == "to" { h = (h - 1) % 12 == 0 ? 12 : (h - 1) % 12; mins = 60 - mins }
                out.append((1...12).contains(h) ? clock(h, mins, nil) : [])
            } else if let a = m.group(11) {
                out.append(clock(hour(a), 30, nil))
            } else if let a = m.group(12) {
                out.append(clock(hour(a), 0, nil))
            } else if let a = m.group(13), let part = m.group(14) {  // "two in the afternoon", "nine at night" (6d)
                var h = hour(a), ap: String?
                if part.contains("morning") {
                    ap = "a"
                } else if part.contains("night") && (h == 12 || h <= 4) {
                    ap = h != 12 ? "a" : nil
                    h = h == 12 ? 0 : h
                } else {
                    ap = "p"
                }
                out.append((0...12).contains(h) ? clock(h, 0, ap) : [])
            }
            return String(repeating: " ", count: m.group(0)!.utf16.count)
        }
        return (blanked, out.filter { !$0.isEmpty })
    }

    static func numbers(_ text: String, alone: Bool = false) -> [Set<Int>] {
        var (text, out) = times(MemoryRules.straight(text).pyLower)
        // a number word that stands for people is not a count (round 35): "you two met", "the three of us" (recall_care._PEOPLE)
        text = BrainRules.recallPeople.sub(text) { m in
            let i = [1, 2, 3].first { m.group($0) != nil }!
            let whole = m.group(0)!, a = m.start(i) - m.start(), b = m.end(i) - m.start()
            return whole.u16(0, a) + String(repeating: " ", count: b - a) + whole.u16(b)
        }
        // thousands said another way (6d, 31-b): "23k", "12.5k", "23 grand"; "twenty-three grand", "thirty-one and a half thousand"
        text = BrainRules.recallKDigits.sub(text) { m in
            let blank = String(repeating: " ", count: m.group(0)!.utf16.count)
            if m.group(1)!.unicodeScalars.filter({ $0 != "." }).count > longest { return blank }  // too long to be a number
            let value = Double(m.group(1)!.asciiDigits)!
            // Python's round(): a half goes to the even neighbour
            var values: Set<Int> = [Int((value * 1000).rounded(.toNearestOrEven))]
            if m.group(2) == "k" && value == value.rounded() { values.insert(Int(value)) }
            out.append(values)
            return String(repeating: " ", count: m.group(0)!.utf16.count)
        }
        // (recall_care._DECIMAL, D-470 1) a decimal is one number, kept apart from whole numbers
        text = BrainRules.recallDecimal.sub(text) { m in
            let wholeDigits = m.group(1)!.replacingOccurrences(of: ",", with: "")
            if wholeDigits.unicodeScalars.count > longest {  // too long to be a number
                return String(repeating: " ", count: m.group(0)!.utf16.count)
            }
            let whole = Int(wholeDigits.asciiDigits)!
            let frac = Int(String((m.group(2)!.asciiDigits + "00").prefix(3)))!
            // recall_care.DECIMAL is 10 ** 12, over the real Watch's 32-bit Int (arm64_32): written plainly it is a compile
            // error in the Watch's device build and nowhere else (F-ci-147). It is spelled as an Int64 and the sum wraps
            // where it does not fit. Her brain runs on the iPhone, 64 bits, where the value is Python's: with the whole
            // part at most 15 digits the sum stays under 2 ** 63 and never wraps.
            let one = Int(truncatingIfNeeded: 1_000_000_000_000 as Int64) &+ whole &* 1000 &+ frac
            out.append(alone ? [one, whole] : [one])
            // the grounding side keeps the part after the dot as its own number too (deed care's splitter cuts "$38.50")
            if alone && m.group(2)!.unicodeScalars.count <= longest { out.append([Int(m.group(2)!.asciiDigits)!]) }
            return String(repeating: " ", count: m.group(0)!.utf16.count)
        }
        text = BrainRules.recallKWords.sub(text) { m in m.group(1)! + (m.group(2) != nil ? " thousand five hundred" : " thousand") }
        out += BrainRules.recallYearShort.findall(text).map { y in let n = Int(y.asciiDigits)!; return [n, 1900 + n, 2000 + n] }
        text = BrainRules.recallYearShort.sub(text, "   ")
        out += BrainRules.recallDigits.findall(text).map { $0.replacingOccurrences(of: ",", with: "") }
            .filter { $0.unicodeScalars.count <= longest }.map { [Int($0.asciiDigits)!] }
        var run: [String] = []
        var last = 0
        let found = BrainRules.recallToken.finditer(text)
        for i in 0...found.count {
            let m: PyMatch? = i < found.count ? found[i] : nil
            let token = m?.group(0) ?? ""
            // "twelve thousand, five hundred" is one number across its comma (6d)
            let joined = !run.isEmpty && m != nil && ["thousand", "million", "billion"].contains(run.last!)
                && BrainRules.recallNumberWord[token] != nil
                && { let gap = text.u16(last, m!.start()); return BrainRules.recallScaleComma.match(gap)?.end() == gap.utf16.count }()
            if !run.isEmpty, let m, !joined, BrainRules.recallRunBreak.search(text.u16(last, m.start())) != nil {
                while run.last == "and" { run.removeLast() }  // "three — two brothers" is two numbers (6c)
                if !run.isEmpty && (alone || !(run.count == 1 && BrainRules.recallNotAlone.contains(run[0]))) {
                    out += pieces(run)
                }
                run = []
            }
            if let m { last = m.end() }
            if BrainRules.recallNumberWord[token] != nil || (token == "and" && !run.isEmpty) {
                run.append(token)
                continue
            }
            while run.last == "and" { run.removeLast() }
            if !run.isEmpty && (alone || !(run.count == 1 && BrainRules.recallNotAlone.contains(run[0]))) {
                out += pieces(run)
            }
            run = []
        }
        return out.filter { !$0.isEmpty }
    }

    /// What a recall reply may stand on (D-436): his words and what she was shown this turn.
    public struct Ground {
        var words = Set<String>()
        var names = Set<String>()
        var numbers = Set<Int>()
        var derived = Set<Int>()
        var shown = Set<String>()
        // round 54 (recall_care.Ground, the lead's binding): the rows of what he gave, those matched to his ask (and the
        // rows pointing back to one), his question's numbers and his question's keys
        var asked = Set<String>()
        var rows: [(keys: Set<String>, nums: [Set<Int>])] = []
        var group = Set<Int>()
        var his = Set<Int>()
        var total = false

        public init(_ all: [String], derive: [String]? = nil) {
            let texts = all.filter { !$0.isEmpty }
            for text in texts {
                for token in BrainRules.recallToken.findall(MemoryRules.straight(text).pyLower) {
                    words.formUnion([token, root(token)])
                }
            }
            for t in texts {
                for m in BrainRules.recallCapitalRun.finditer(MemoryRules.straight(t)) {
                    let low = m.group(0)!.pyLower
                    if !BrainRules.recallFunction.contains(low) && !honest.contains(root(low))
                        && !BrainRules.recallOrdinary.contains(low) { names.insert(low) }
                }
            }
            if !texts.isEmpty {
                // each text read on its own: a year ending one message does not run into the next one's number
                numbers = texts.reduce(into: Set<Int>()) { $0.formUnion(Ground.numbersIn($1)) }
                let facts = derive.map { $0.filter { !$0.isEmpty } } ?? Array(texts.dropFirst())
                asked = keys(norm(texts[0]), widen: true)
                his = Ground.numbersIn(texts[0])
                var last = false
                var dated: [String] = []  // 54b2 (60-1): the matched rows, the only ones whose numeric date names a month
                for t in facts {
                    for line in t.components(separatedBy: "\n") {
                        for r in sentences(line) where !r.pyStrip().isEmpty {
                            let k = keys(norm(r))
                            if (!asked.isEmpty && !asked.isDisjoint(with: k)) || (last && BrainRules.recallBack.found(r)) {
                                group.insert(rows.count)
                                last = true
                            } else {
                                last = false
                            }
                            rows.append((k, BrainRecallCare.numbers(r, alone: true)))
                            if group.contains(rows.count - 1) { dated.append(r) }
                        }
                    }
                }
                // round 54b (recall_care.Ground, D-431, the lead's 58-1): the sum or difference of two numbers from his
                // asking line or the lines matched to his ask, and a month he gave as a number named when his ask is
                // after a date; with no `derive` (what he gave), nothing is derived (58-4)
                total = BrainRules.recallTotal.found(norm(texts[0]))
                if derive != nil {
                    var near = his
                    for (i, row) in rows.enumerated() where group.contains(i) { for x in row.nums { near.formUnion(x) } }
                    derived = Ground.pairs(near.sorted())
                    if BrainRules.recallDateAsk.found(norm(texts[0])) {
                        // 54b2 (60-1): his asking line and the rows matched to his ask only; an unrelated row's date
                        // grounds nothing
                        for t in [texts[0]] + dated {
                            for m in BrainRules.recallDDate.finditer(t) {
                                for g in 1...4 { if let x = m.group(g).flatMap({ Int($0) }), (1...12).contains(x) { words.insert(BrainRules.recallMonths[x - 1]) } }
                            }
                        }
                    }
                }
                let mine = Set(BrainRules.recallToken.findall(MemoryRules.straight(texts[0]).pyLower).map(root))
                shown = Set(texts.dropFirst().flatMap { BrainRules.recallToken.findall(MemoryRules.straight($0).pyLower).map(root) })
                    .subtracting(mine)
            }
        }

        private static func numbersIn(_ text: String) -> Set<Int> {
            BrainRecallCare.numbers(text, alone: true).reduce(into: Set<Int>()) { $0.formUnion($1) }
        }
        private func numbersIn(_ text: String) -> Set<Int> { Ground.numbersIn(text) }

        func name(_ low: String) -> Bool {
            if words.contains(low) || words.contains(root(low)) { return true }
            for shown in names {
                if (low.pyLen >= 3 && shown.pyStartsWith(low)) || (shown.pyLen >= 3 && low.pyStartsWith(shown))
                    || BrainRules.recallShort.contains("\(low):\(shown)") || BrainRules.recallShort.contains("\(shown):\(low)") {
                    return true
                }
            }
            return false
        }

        static func pairs(_ held: [Int]) -> Set<Int> {
            var out = Set<Int>()
            for (i, a) in held.enumerated() { for b in held[(i + 1)...] { out.formUnion([a + b, b - a]) } }
            out.remove(0)
            return out
        }

        func mayDerive(_ sentence: String) -> Bool { total || BrainRules.recallTotal.found(norm(sentence)) }

        func number(_ values: Set<Int>, _ sentence: String = "") -> Bool {
            !values.isDisjoint(with: numbers) || (mayDerive(sentence) && !values.isDisjoint(with: derived))
        }

        /// Her answer's value: held by the rows matched to his ask (or his question, or derived from two of those rows)
        /// when any row matches; else by anything she holds (number). A sentence that also gives the asked row's value
        /// relates the others to it, and they stand as anything held does.
        func value(_ values: Set<Int>, _ sentence: String = "") -> Bool {
            if group.isEmpty { return number(values, sentence) }
            let own = keys(norm(sentence)).subtracting(asked)
            var near = Set<Int>()
            for (i, row) in rows.enumerated() where group.contains(i) || !own.isDisjoint(with: row.keys) {
                for x in row.nums { near.formUnion(x) }
            }
            if !values.isDisjoint(with: near) || !values.isDisjoint(with: his) { return true }
            // she gives the asked row's value and relates another to it ("690 instead of 640")
            if BrainRecallCare.numbers(sentence).contains(where: { !$0.isDisjoint(with: near) }) { return number(values, sentence) }
            return mayDerive(sentence) && !values.isDisjoint(with: derived)
        }
    }

    static func allDigits(_ s: String) -> Bool { !s.isEmpty && s.unicodeScalars.allSatisfy { ("0"..."9").contains($0) } }

    /// Every word of the sentence is a small word, an honest word, a word of what grounds it or a number it holds.
    static func passes(_ sentence: String, _ ground: Ground) -> Bool {
        for token in BrainRules.recallToken.findall(MemoryRules.straight(sentence).pyLower) {
            if BrainRules.recallFunction.contains(token) || BrainRules.recallOrdinary.contains(token)
                || ground.words.contains(token) || BrainRules.recallNumberWord[token] != nil || allDigits(token) { continue }
            let r = root(token)
            if BrainRules.recallFunction.contains(r) || honest.contains(r) || ground.words.contains(r) { continue }
            if let first = token.unicodeScalars.first, ("0"..."9").contains(first),
               ["st", "nd", "rd", "th", "am", "pm", "s"].contains(token.pyLStrip("0123456789")) { continue }
            return false
        }
        return !BrainRules.recallClaim.found(MemoryRules.straight(sentence))
    }

    static func parts(_ text: String) -> [String] {
        BrainRules.recallSentence.findall(text).map { $0.pyStrip() }.filter { !$0.isEmpty }
    }

    /// recall_care._CAPITAL_WORD.fullmatch on a _VALUE_TOKEN: a capital A-Z first and no digit
    static func capital(_ word: String) -> Bool {
        guard let first = word.unicodeScalars.first, ("A"..."Z").contains(first) else { return false }
        return !BrainRules.recallDigit.found(word)
    }

    /// The names in a sentence of hers: its first word only when it stands alone, and not an ordinary word.
    static func names(_ sentence: String, lead: Bool = true) -> [String] {
        let sentence = MemoryRules.straight(sentence)
        let tokens = BrainRules.recallValueToken.finditer(sentence)
        var out: [String] = []
        for (i, m) in tokens.enumerated() {
            let word = m.group(0)!, low = word.pyLower
            if !capital(word) || BrainRules.recallFunction.contains(low) || honest.contains(root(low))
                || BrainRules.recallNumberWord[low] != nil || BrainRules.recallTitle.contains(low) { continue }
            if i == 0 && lead {  // lead false: a sentence's tail, its first word no sentence-first word
                let after = sentence.u16(m.end()).pyLStrip()
                if (tokens.count == 1 && BrainRules.recallOrdinary.contains(low)) || BrainRules.recallImperative.contains(low) {
                    continue  // "Easy."; a verb opening her sentence, "Give Biscuit a cuddle" (round 35)
                }
                let first = after.unicodeScalars.first
                let alone: Bool
                if let first, ",;:".unicodeScalars.contains(first) {
                    // a confirm tag, or (6d, 31-a) an ordinary clause of its own: "Marcus, he's doing great."
                    let rest = String(after.unicodeScalars.dropFirst()).pyLStrip()
                    alone = BrainRules.recallConfirm.match(rest) != nil
                        || (BrainRules.recallCommaClause.match(rest) != nil && BrainRules.recallCommaHedge.match(rest) == nil
                            && !BrainRules.recallIndefinite.contains(low))
                } else {
                    alone = first == nil || ".!?".unicodeScalars.contains(first!) || (tokens.count > 1 && capital(tokens[1].group(0)!))
                }
                if !alone || BrainRules.recallOrdinary.contains(low) { continue }
            }
            out.append(low)
        }
        return out
    }

    /// Every name and number in the sentence stands on what grounds the turn.
    static func grounded(_ sentence: String, _ ground: Ground) -> Bool {
        names(sentence).allSatisfy(ground.name) && numbers(sentence).allSatisfy { ground.number($0, sentence) }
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

    /// A sentence of hers that answers from what she was shown, not his question: every name and number in it stands
    /// on the ground, it opens no claim, and it holds a word of what she was shown that is not small or honest (recall_care._answered).
    static func answered(_ sentence: String, _ ground: Ground) -> Bool {
        grounded(sentence, ground) && !BrainRules.recallClaim.found(MemoryRules.straight(sentence))
            && BrainRules.recallToken.findall(MemoryRules.straight(sentence).pyLower).contains {
            ground.shown.contains(root($0)) && !honest.contains(root($0)) && !BrainRules.recallFunction.contains($0)
                && !BrainRules.recallOrdinary.contains($0)
        }
    }

    /// Her whole reply to a recall question nothing she was given holds (recall_care.repair). A sentence with a name or
    /// number stays only if every word of it is small, honest or grounded, and opens no claim; a sentence with neither
    /// stays unless it opens a claim or tells him a fact of his life in a closed shape (round 44, `tells`). What stays
    /// must say she doesn't have it, ask him back, or answer from what grounds the turn; else `line`.
    public static func repair(_ segments: [BrainSegment], ground: Ground, line: BrainSegment) -> ([BrainSegment], Bool) {
        if segments.contains(where: { parts($0.text).contains { answered($0, ground) } }) {
            return check(segments, ground: ground, line: line)  // she answers from what she was shown: held() missed it
        }
        var seen = 0
        let (kept, dropped) = keep(segments) { p in
            let first = seen == 0  // her answer's place: past a greeting or her saying she doesn't have it
            if !BrainRules.recallCGreeting.found(p) && !BrainRules.recallNotKnown.found(MemoryRules.straight(p)) { seen += 1 }
            if !names(p).isEmpty || !numbers(p).isEmpty { return passes(p, ground) && grounded(p, ground) }
            let st = MemoryRules.straight(p)
            return !(BrainRules.recallClaim.found(st) && !BrainRules.recallNotKnown.found(st)) && !tells(p, ground, first: first)
        }
        let sentences = kept.flatMap { parts($0.text) }
        let answers = sentences.contains { p in
            !names(p).isEmpty || !numbers(p).isEmpty
                || BrainRules.recallToken.findall(MemoryRules.straight(p).pyLower).contains {
                    ground.shown.contains(root($0)) && !honest.contains(root($0)) && !BrainRules.recallFunction.contains($0)
                }
        }
        let ok = sentences.contains { BrainRules.recallNotKnown.found(MemoryRules.straight($0)) }
            || sentences.contains { $0.hasSuffix("?") && BrainRules.recallAskBack.found(MemoryRules.straight($0)) }
            || answers
        if sentences.isEmpty || !ok { return ([line], true) }
        return dropped ? (kept, true) : (segments, false)
    }

    /// One piece of her streamed reply on a held recall question: `trimHeld`, without the count.
    public static func trim(_ segments: [BrainSegment], ground: Ground, seen: Int = 0) -> ([BrainSegment], Bool) {
        let (kept, fired, _) = trimHeld(segments, ground: ground, seen: seen)
        return (kept, fired)
    }

    /// One piece of her streamed reply on a held recall question, sentence by sentence (recall_care.trim_held, round 44
    /// 2a): her answer (her first sentence, a greeting alone not counted) goes if a name or number in it does not stand
    /// on what grounds the turn; after it, only a sentence in a claim shape around such a value, or one giving a name as
    /// his, goes. Returns (kept, fired, seen after).
    public static func trimHeld(_ segments: [BrainSegment], ground: Ground, seen: Int = 0) -> ([BrainSegment], Bool, Int) {
        var kept: [BrainSegment] = [], fired = false, seen = seen
        for segment in segments {
            var good: [String] = []
            for part in parts(segment.text) {
                let greeting = BrainRules.recallCGreeting.found(part)
                let bad = seen == 0 && !greeting ? (!grounded(part, ground) || !numbers(part).allSatisfy { ground.value($0, part) }) : (claims(part, ground, first: false) || hisName(part, ground) || guessPut(part, ground))
                if bad { fired = true } else { good.append(part) }
                if !greeting { seen += 1 }
            }
            if !good.isEmpty { kept.append(BrainSegment(good.joined(separator: " "), segment.tone)) }
        }
        return (fired ? kept : segments, fired, seen)
    }

    /// Round 44 (2a): her answer put to him as a guess after a lead-in ("Ines Ishikawa, right?"): no verb of its own, a
    /// question, around a name or number nothing grounds (recall_care._guess_put).
    static func guessPut(_ part: String, _ ground: Ground) -> Bool {
        part.pyRStrip().hasSuffix("?") && fragment(part) && BrainRules.recallCWord.findall(part).count > 1
            && (!names(part).isEmpty || !numbers(part).isEmpty) && !grounded(part, ground)
    }

    /// A content word nothing grounds the turn (recall_care._new_word).
    static func newWord(_ text: String, _ ground: Ground) -> Bool {
        for token in BrainRules.recallToken.findall(MemoryRules.straight(text).pyLower) {
            if BrainRules.recallFunction.contains(token) || BrainRules.recallOrdinary.contains(token)
                || BrainRules.recallNumberWord[token] != nil || ground.words.contains(token) { continue }
            let r = root(token)
            if honest.contains(r) || ground.words.contains(r) { continue }
            return true
        }
        return false
    }

    /// Round 44 (1): a sentence of hers with no name or number that tells him a fact of his life nothing grounds
    /// (recall_care._tells).
    static func tells(_ sentence: String, _ ground: Ground, first: Bool) -> Bool {
        var t = BrainRules.recallCDash.sub(MemoryRules.straight(sentence)) { m in m.group(1)! + ", " }
        let question = t.pyRStrip().hasSuffix("?")
        if question && BrainRules.recallTHelp.match(t) != nil { return false }  // she helps him find it
        if let m = BrainRules.recallTWhich.match(t), newWord(m.group(1) ?? "", ground) {
            return true  // "Which restaurant?": she asks which of a thing he never named, so the thing is hers
        }
        if BrainRules.recallTAsks.match(t) != nil && question && !BrainRules.recallCYesno.found(t) { return false }
        if BrainRules.recallTShapes.contains(where: { $0.found(t) }) {
            return newWord(BrainRules.recallNotKnown.sub(BrainRules.recallTGuess.sub(t, " "), " "), ground)
        }
        if BrainRules.recallTNot.match(t) != nil || BrainRules.recallNotKnown.found(t) { return false }
        if let m = BrainRules.recallCCopula.match(t) ?? BrainRules.recallCHedged.match(t), newWord(t.u16(m.end()), ground) {
            return true
        }
        if question && BrainRules.recallTOr.found(t) { return false }  // two to pick from: an ask, not his fact
        if question && BrainRules.recallCYesno.found(t) { return newWord(t, ground) }
        let tail = BrainRules.recallTFromWhat.found(t)
        t = BrainRules.recallTFromWhat.sub(t, "")
        if !fragment(t) || BrainRules.recallTNotFragment.found(t) || BrainRules.recallTHope.found(t) { return false }
        var later = tail || BrainRules.recallCWord.findall(t).count <= 4 || t.pyRStrip().hasSuffix("?")
        if !later, let comma = t.range(of: ",") {
            later = BrainRules.recallConfirm.match(String(t[comma.upperBound...]).pyLStrip()) != nil
        }
        return (first || later) && newWord(t, ground)
    }

    /// Round 44 (2a): a name given as his after her answer ("Say hi to your Aunt Mabel.") (recall_care._his_name).
    static func hisName(_ sentence: String, _ ground: Ground) -> Bool {
        BrainRules.recallHisName.finditer(MemoryRules.straight(sentence)).contains { m in
            let low = (m.group(1) ?? "").pyLower
            return !ground.name(low) && !BrainRules.recallFunction.contains(low) && !honest.contains(root(low))
                && !BrainRules.recallOrdinary.contains(low)
        }
    }

    // MARK: tier 2 (round 7, D-440): recall_care.asks_wide and recall_care.cut

    static func widePart(_ sentence: String) -> Bool {
        let s = sentence.pyStrip()
        var rest = s
        if let m = BrainRules.recallWOpen.match(s), !m.group(0)!.pyStrip().isEmpty { rest = s.u16(m.end()) }
        rest = rest.pyStrip()
        if BrainRules.recallWNever.found(rest) { return false }
        for (i, part) in BrainRules.recallWParts.enumerated() {
            guard let m = part.search(rest) else { continue }
            if [0, 3, 4].contains(i)
                || (i == 1 && BrainRules.recallWFirst.found(rest.u16(m.end())))
                || (i == 2 && BrainRules.recallWFirst.found(BrainRules.recallWVerb.sub(rest, ""))) {
                return true
            }
        }
        return false
    }

    /// Tier 2's gate: does he ask after a particular of his life in a form tier 1 does not take?
    public static func asksWide(_ text: String) -> Bool {
        let t = norm(text)
        if asks(t) || BrainRules.recallPRhet.found(t) { return false }  // round 53: a rhetorical self-question
        let parts = sentences(t)
        return (parts.isEmpty ? [t] : parts).contains(where: widePart) || wideParts(t)
    }

    /// Round 54c2 (recall_care.asks_thing, D-470 2): an ask with no "my" for a value of the type its ask word names (a
    /// time, a code, a number) after a thing a row of what they gave holds whole, with a value of that type in the row.
    static let kTypes: [(String, PyRe)] = [("time", BrainRules.recallKTime), ("code", BrainRules.recallKCode),
                                            ("number", BrainRules.recallKNumber)]

    static func kRowType(_ row: String, _ kind: String) -> Bool {
        if kind == "time" {
            return !times(MemoryRules.straight(row).pyLower).1.isEmpty || BrainRules.recallKWeekday.found(row)
                || BrainRules.recallKMonth.found(row) || BrainRules.recallDDate.found(row) || BrainRules.recallKOrdinal.found(row)
        }
        if kind == "code" { return BrainRules.recallKDigitToken.found(row) }
        return !numbers(times(MemoryRules.straight(row).pyLower).0).isEmpty  // a clock time is the time type's
    }

    static func kAsk(_ text: String) -> Bool {
        if BrainRules.recallPWh.found(text) || BrainRules.recallPCue.found(text) { return true }
        return sentences(text).contains {
            $0.pyRStrip().hasSuffix("?") && !BrainRules.recallPVerb.found($0) && !BrainRules.recallPClause.found($0)
                && BrainRules.recallPAlone.match($0) == nil
        }
    }

    static func kThingWords(_ text: String) -> [String] {
        var t = text.pyLower
        for (_, pattern) in kTypes { t = pattern.sub(t, " ") }
        return BrainRules.recallWord.findall(t).filter { !BrainRules.recallStop.contains($0) && ($0.pyLen >= 3 || more[$0] != nil) }
    }

    public static func asksThing(_ text: String, said: [String]) -> Bool {
        let t = norm(text)
        if asks(t) || BrainRules.recallHis.found(t) || BrainRules.recallCount.found(t) || BrainRules.recallPRhet.found(t)
            || BrainRules.recallPNot.found(t) || !kAsk(t) { return false }
        let kinds = kTypes.filter { $0.1.found(t) }.map(\.0)
        let words = kThingWords(t)
        guard let kind = kinds.first, !words.isEmpty else { return false }  // no value type, or nothing named
        for x in said {
            for line in norm(x).components(separatedBy: "\n") {
                for r in sentences(line) where !r.pyStrip().isEmpty {
                    let rowKeys = keys(r)
                    if words.allSatisfy({ rowKeys.contains(root($0)) || rowKeys.contains($0.pyPrefix(5)) }) && kRowType(r, kind) {
                        return true  // a row holds the whole asked thing and a value of the type asked
                    }
                }
            }
        }
        return false
    }

    /// Round 52: tier 2's gate from closed parts in any order (recall_care._wide_parts): something of his, an ask
    /// part anywhere, and none of D-438's exclusions.
    static func wideParts(_ text: String) -> Bool {
        BrainRules.recallPOwn.found(text) && askPart(text) && !BrainRules.recallPNot.found(text)
    }

    static func askPart(_ text: String) -> Bool {
        if BrainRules.recallPWh.found(text) || BrainRules.recallPCue.found(text) { return true }
        if BrainRules.recallPQuick.match(text) != nil && !BrainRules.recallPVerb.found(text) { return true }
        return sentences(text).contains {
            // round 53: something of his in that sentence, and no clause ("my knee's acting up again?" asks nothing)
            $0.pyRStrip().hasSuffix("?") && !BrainRules.recallPVerb.found($0) && !BrainRules.recallPClause.found($0)
                && BrainRules.recallPAlone.match($0) == nil && BrainRules.recallPOwn.found($0)
        }
    }

    /// Round 52 (3): her first sentence a guess in question form around a lowercase common noun ("The pad thai, no?")
    /// (recall_care._guess_tag).
    static func guessTag(_ sentence: String, _ ground: Ground) -> Bool {
        let t = MemoryRules.straight(sentence)
        guard let comma = t.range(of: ",", options: .backwards) else { return false }
        let head = String(t[..<comma.lowerBound]), tail = String(t[comma.upperBound...]).pyStrip()
        guard BrainRules.recallConfirm.match(tail) != nil, fragment(head) else { return false }
        return BrainRules.recallCWord.findall(head).count <= 5 && newWord(head, ground)
    }

    /// A name or number in the text that nothing she was shown holds.
    static func unshown(_ text: String, _ ground: Ground, lead: Bool = true) -> Bool {
        names(text, lead: lead).contains { !ground.name($0) } || numbers(text).contains { !ground.number($0, text) }
    }

    static func valueFirst(_ text: String, _ ground: Ground) -> Bool {
        let rest = text.u16(BrainRules.recallCFill.match(text)?.end() ?? 0)
        guard let m = BrainRules.recallCValue.match(rest) else { return false }
        return unshown(m.group(0)!, ground, lead: false)
    }

    static func fragment(_ sentence: String) -> Bool {
        var s = sentence
        if let comma = s.range(of: ",") {
            let tail = String(s[comma.upperBound...]).pyLStrip()
            if BrainRules.recallConfirm.match(tail) != nil { s = String(s[..<comma.lowerBound]) }
        }
        let words = BrainRules.recallCWord.findall(s).count
        return words > 0 && words <= 9 && !BrainRules.recallCNotFragment.found(s)
    }

    static let questionWords: Set<String> = ["what", "which", "who", "whose", "where", "when", "why", "how", "whom"]

    /// Round 53 (1): her claim read by position: a closed shape, then the value slot, whatever its case
    /// (recall_care._slot_claim).
    static func slotClaim(_ t: String, _ ground: Ground) -> Bool {
        guard let m = BrainRules.recallSShape.match(t), !BrainRules.recallNotKnown.found(t) else { return false }
        let named = m.group(1)
        let subject = (named ?? m.group(2) ?? "").pyLower
        if let named, named.first?.isUppercase == true, !["he", "she", "they", "you", "it", "that"].contains(subject),
           BrainRules.recallFunction.contains(subject) || BrainRules.recallOrdinary.contains(subject)
            || honest.contains(root(subject)) || questionWords.contains(subject) {
            return false  // "What's ...", "Hate is ...": not one of his people
        }
        var rest = t.u16(m.end())
        let head = rest.u16(BrainRules.recallCFill.match(rest)?.end() ?? 0)
        if let first = BrainRules.recallSFirst.match(head) { return unshown(first.group(0)!, ground, lead: false) }
        guard !subject.isEmpty, subject != "it", subject != "that", let kind = BrainRules.recallSKind.match(rest) else {
            return false
        }
        rest = rest.u16(kind.end())
        let slot = (BrainRules.recallSEnd.search(rest).map { rest.u16(0, $0.start()) } ?? rest).pyStrip()
        let n = BrainRules.recallCWord.findall(slot).count
        return n > 0 && n <= 4 && newWord(slot, ground)
    }

    /// Round 54 (1a, recall_care._fact_number): her answer, about him or a thing of his, says a number nothing she was
    /// shown holds or derives as fact: not asked, not her not knowing, not of her own, not of people at large.
    static func factNumber(_ t: String, _ ground: Ground) -> Bool {
        if t.pyRStrip().hasSuffix("?") || BrainRules.recallNotKnown.found(t) || BrainRules.recallVOwn.match(t) != nil
            || (BrainRules.recallVSubject.match(t) == nil && BrainRules.recallVThere.match(t) == nil) { return false }
        return numbers(t).contains { !ground.value($0, t) }
    }

    /// Round 54 (1b, recall_care._your_thing): her answer names a thing of his in lower case that nothing grounds,
    /// after "it was your", "that's your", "it's the"; up to four words, to the first clause ender.
    static func yourThing(_ t: String, _ ground: Ground) -> Bool {
        if t.pyRStrip().hasSuffix("?") || BrainRules.recallNotKnown.found(t) { return false }
        guard let m = BrainRules.recallVThing.match(t) else { return false }
        let rest = t.u16(m.end())
        let slot = (BrainRules.recallSEnd.search(rest).map { rest.u16(0, $0.start()) } ?? rest).pyStrip()
        let n = BrainRules.recallCWord.findall(slot).count
        return n > 0 && n <= 4 && newWord(slot, ground)
    }

    static func claims(_ sentence: String, _ ground: Ground, first: Bool) -> Bool {
        let t = BrainRules.recallCDash.sub(MemoryRules.straight(sentence)) { m in m.group(1)! + ", " }
        if first && (yourThing(t, ground) || factNumber(t, ground)) { return true }
        if !unshown(t, ground) || slotClaim(t, ground) { return slotClaim(t, ground) }
        if BrainRules.recallCFrame.found(t) || (first && fragment(t)) { return true }
        if let m = BrainRules.recallCCopula.match(t) ?? BrainRules.recallCHedged.match(t), valueFirst(t.u16(m.end()), ground) {
            return true
        }
        if let m = BrainRules.recallCThird.match(t), unshown(t.u16(m.end()), ground, lead: false) { return true }
        if t.pyRStrip().hasSuffix("?") && BrainRules.recallCYesno.found(t) { return true }
        return false
    }

    /// Tier 2: one piece of her streamed reply, sentence by sentence; a sentence in a claim shape goes. `seen` is how
    /// many sentences of hers came before, a greeting alone not counted (an answer fragment is only her first).
    public static func cut(_ segments: [BrainSegment], ground: Ground, seen: Int = 0) -> ([BrainSegment], Bool, Int) {
        var kept: [BrainSegment] = [], fired = false, seen = seen
        for segment in segments {
            var good: [String] = []
            for part in parts(segment.text) {
                if claims(part, ground, first: seen == 0) || (seen == 0 && guessTag(part, ground)) {
                    fired = true
                } else {
                    good.append(part)
                }
                if !BrainRules.recallCGreeting.found(part) { seen += 1 }
            }
            if !good.isEmpty { kept.append(BrainSegment(good.joined(separator: " "), segment.tone)) }
        }
        return (fired ? kept : segments, fired, seen)
    }

    /// Her whole reply on a held recall question: trim; if nothing stays, `line`.
    public static func check(_ segments: [BrainSegment], ground: Ground, line: BrainSegment) -> ([BrainSegment], Bool) {
        let (kept, dropped) = trim(segments, ground: ground)
        return kept.isEmpty ? ([line], true) : (kept, dropped)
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
        guard BrainRules.storyHis.found(text), BrainRules.storyAsked.found(text),
              BrainRules.storyLife.found(BrainRules.storyInbox.sub(text, " ")) else { return false }
        return !BrainRules.storyAboutHer.found(BrainRules.storyGuessing.sub(text, " "))
    }

    /// story_care.py `asks_his_inbox`: an inbox ask that reads as his life only by its sender; her reply decides.
    public static func asksHisInbox(_ text: String) -> Bool {
        guard BrainRules.storyHis.found(text), BrainRules.storyAsked.found(text), BrainRules.storyLife.found(text) else { return false }
        return !BrainRules.storyAboutHer.found(BrainRules.storyGuessing.sub(text, " "))
            && !BrainRules.storyLife.found(BrainRules.storyInbox.sub(text, " "))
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
           let day = Int(m.group(2)!.asciiDigits) {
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
        // a placeholder in her scenes ("{city}", "{user_name}") is never a word of her day: left out, not filled in
        let text = BrainRules.dayPlaceholder.sub(persona.slotTexts(now).joined(separator: " "), " ")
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
    /// honesty.py `backstop` (round 54 item 3, every turn): her sentences that say she is human, or not a machine, go.
    public static func backstop(_ segments: [BrainSegment]) -> ([BrainSegment], Bool) {
        var out: [BrainSegment] = [], fired = false
        for s in segments {
            let (text, didFire) = Honesty.backstopped(s.text)
            if !didFire { out.append(s); continue }
            fired = true
            if !text.isEmpty { out.append(BrainSegment(text, s.tone)) }
        }
        return (out, fired)
    }

    public static func repair(_ segments: [BrainSegment], question: String?) -> ([BrainSegment], Bool) {
        if Honesty.honest(joinedText(segments)) { return (segments, false) }
        let rest = segments.compactMap { s -> BrainSegment? in
            let text = Honesty.kept(s.text)
            return text.isEmpty ? nil : BrainSegment(text, s.tone)
        }
        return ([BrainSegment(Honesty.line(for: question), "casual_neutral")] + Array(rest.prefix(BrainRules.maxSegments - 1)), true)
    }
}

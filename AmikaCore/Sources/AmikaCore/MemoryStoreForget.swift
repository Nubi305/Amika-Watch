import Foundation

// What she holds about the person, seen, fixed and truly deleted (docs/briefs/memory-see.md). Swift only for now: the
// Python twin for the Mac's brain is parity-guard's (docs/KNOWN_ISSUES.md), so nothing here changes a row memory.py's
// vectors pin. The two tables below are new and outside MemoryStore.tables and canonicalDump; neither uses
// AUTOINCREMENT, so sqlite_sequence stays as memory.py's.
//
// - `fact_source`: which turn each fact came from (the turn id only, never words), and whether from the person's own
//   words ("rules": learnFrom) or worked out by her mind ("mind": learnInferred). Filled by this connection's own
//   (TEMP) triggers while `recording` holds a write for a turn, so learnFrom and learnInferred need no change.
// - `flagged_turns`: the turns a crisis verdict flagged. Their words are shown on no screen. Whether they are kept
//   after the conversation is the person's decision, still open: `keepsFlaggedWords` is the one switch.
//
// Forget (`forget(key:)`) deletes the fact, its history and thread, the turns it came from, every turn and fact that
// holds its words, and what the take-back record held of them; then the write-ahead log is folded into the file and
// emptied, with secure_delete on, so the words are gone from the file, the -wal and the -shm as bytes. The rows come
// back in memory only (`MemoryForgotten`), for the screen's 10-second Undo (`restore`); nothing is on disk meanwhile.

/// What one Forget removed, held in memory only so the screen's Undo can put it back. Drop it and it is gone.
public struct MemoryForgotten: Sendable, Equatable {
    public let key: String
    /// Turns removed with it (their ids): a learn call still waiting on one of them must drop it (LearnQueueFile).
    public let turnIds: [String]
    let rows: [String: [[MemoryValue]]]
    /// The distinctive words it took (MemoryStore.forgetNeedles): a copy elsewhere that holds them goes too.
    public internal(set) var needles = ForgetNeedles()
    /// A spoken Forget: every key that went with it (`key` is the first), and the turn that asked, which stays.
    public internal(set) var keys: [String] = []
    public internal(set) var asking: String?
    /// The turns that went because they asked aloud ([]: the screen's Forget): what else those turns left goes too.
    public internal(set) var spokenTurns: [String] = []
    /// A spoken Forget: the message and the facts that went, in their words. A copy of exactly these goes too (`took`).
    var words: [String] = []
    public func took(_ text: String) -> Bool { words.contains { MemoryStore.fold($0) == MemoryStore.fold(text) } }
    /// How many things it removed that the sheet listed: the facts (a thread with no fact counts once) and the lines
    /// of talk ("Removed 3.").
    public var removed: Int {
        let keys = Set(((rows["facts"] ?? []) + (rows["threads"] ?? [])).compactMap { $0.count > 1 ? $0[1].text : nil })
        return keys.count + (rows["turns"] ?? []).count
    }
    /// The store's Undo window when it went: Delete All (and wipe) end it, and a restore after puts nothing back (MS-6).
    var epoch = 0

    /// A line on this iPhone and its turn in her memory are one when their times are this close (not measured on a
    /// device: both are the iPhone's clock, taken when the line is shown and when the turn is kept).
    public static let sameMoment: Double = 10

    /// How many of the person's turns went with it.
    public var turns: Int { rows["turns"]?.count ?? 0 }

    /// What each removed turn said, both sides, with its time: a copy of a line elsewhere (Chat's cache, the Watch)
    /// is found by these words within ChatCache.sameTurnWindow of this time.
    public var spoken: [(text: String, at: Double)] {
        (rows["turns"] ?? []).flatMap { row -> [(text: String, at: Double)] in
            guard let at = row[2].real ?? row[2].int.map(Double.init) else { return [] }
            return [row[4], row[5], row[6]].compactMap { $0.text }.filter { !$0.isEmpty }.map { ($0, at) }
        }
    }

    /// Whether a line kept somewhere else is one this Forget took: the same distinctive words as a removed turn's
    /// (white space folded) said within the window of it, or a line that holds the fact's words (ForgetNeedles).
    public func reaches(text: String, at: Double) -> Bool {
        let t = MemoryStore.fold(text)
        // Distinctive words within the window (two clocks: the iPhone's and the Mac's); words like "Oh, nice." or
        // "Yes." only within `sameMoment`, as the same turn on the same clock, not another turn near it.
        let window = MemoryStore.distinctive(t) ? ChatCache.sameTurnWindow : MemoryForgotten.sameMoment
        if spoken.contains(where: { MemoryStore.fold($0.text) == t && abs($0.at - at) <= window }) { return true }
        return needles.matches(text)
    }
}

/// The words of a forgotten fact, as other lines are matched against them (the lead's rule, memory-see 21:45, and
/// fable-review-core's round on fe54d8b): a line goes when it says the fact, that is when it holds at least two of one
/// of the fact's texts' content terms, one of them distinctive ("Ottoline" and "oboe"), or that one term when the text
/// has one content term in all and it is distinctive. Terms are word stems ("lands", "landing": one), with everyday
/// synonyms ("allergy", "allergic"); a number of two digits or more, a time ("6:17") and a day of a month ("June 13",
/// "the 13th of June": one) are distinctive, and a number of three digits or more that is not a year says the fact on
/// its own ("4417"). A line whose only shared terms name a person or a pet and their role ("my cousin Ottoline") only
/// names them and stays, unless the fact itself is no more than that ("Ottoline is his cousin.").
public struct ForgetNeedles: Sendable, Equatable {
    /// One text of the fact: its content terms, which of them are distinctive, and what an ambiguous one may mean.
    struct Group: Sendable, Equatable {
        var words: [String]
        var marked: Set<String>
        var readings: [String: [String]] = [:]
        /// What it says its subject is (round 4d, heading 1 by construction): the terms after its "is" / "named" /
        /// "called"; with none, its numbers, codes, times, days and units; with none of those, its distinctive terms
        /// that are not a role word; with none of those, all but its first term.
        var value: Set<String> = []
        /// What the value is of (the relation or thing words: "middle name", "flat", "favourite dish"): the rest.
        var anchor: Set<String> = []
        /// One common word, a bare number of under three digits or a single name: it needs every anchor term.
        var weakValue = false
        /// The anchor is the words before its "is" (the relation or thing): every one of them is needed too.
        var anchorWhole = false
        /// A value that is a code or a plate ("KV19 TRL"), letters and digits run together: it matches whole only.
        var code: String? = nil
        /// The fact's verb when its subject is the person ("He works at…": "work"; "She is a porter…": "is", for
        /// every form of "be"); blind round 69.
        var personVerb: String? = nil
        /// The fact's own words before that verb, or before its thing when the thing is the person's ("he", "her").
        var subjectWords: Set<String> = []
        /// The fact's subject is the person's thing ("Her locker number is…"): its words after the possessive.
        var ownedThing = false
    }
    /// How surely a line says the fact: it says it (the sheet's first list, ticked), it may (the second, unticked).
    public enum Strength: Int, Sendable, Comparable {
        case none, near, says
        public static func < (a: Strength, b: Strength) -> Bool { a.rawValue < b.rawValue }
    }
    var phrases: [String] = []
    var groups: [Group] = []
    /// Terms that only name someone: the people she knows of and the role words ("cousin", "dog").
    var naming: Set<String> = []
    /// A name that is the value (round 3, item 3: "the dog is called Biscuit"): a line holding it says the fact.
    var valueNames: [String] = []
    /// The other names in the fact ("Biscuit is seven"): a line holding one may say it (the second list).
    var properNames: [String] = []

    public var isEmpty: Bool { phrases.isEmpty && groups.isEmpty && valueNames.isEmpty }

    public func matches(_ text: String) -> Bool { strength(text) == .says }

    public func strength(_ text: String) -> Strength {
        if isEmpty || text.isEmpty { return .none }
        // a sentence of the fact said whole, which also meets the rule below when the fact has words to meet it by
        // ("my allotment plot is 9359" inside "…is 9359-41" does not)
        if MemoryStore.holds(text, phrases), groups.isEmpty || groups.contains(where: { Self.strict($0, text, names: names) }) {
            return .says
        }
        var best = Strength.none
        if !groups.isEmpty {
            let line = MemoryStore.lineTerms(text)
            for group in groups {
                // the first list, by construction (round 4d): the whole value with its anchor, in one sentence
                if Self.strict(group, text, names: names) { return .says }
                let strong = group.words.filter { line.has($0, group, weak: false) }
                if Self.says(group, strong, naming) { best = .near; continue }
                if best == .none, Self.says(group, group.words.filter { line.has($0, group, weak: true) }, naming) { best = .near }
            }
        }
        if best == .none, valueNames.contains(where: { MemoryStore.holds(text, [$0.lowercased()]) }) {
            best = .near
        }
        return best
    }

    /// The fact's names (proper names it holds, lower case): the first list asks for all of them.
    var names: Set<String> { Set((properNames + valueNames).flatMap { [$0.lowercased(), MemoryRules.stem($0.lowercased())] }) }

    /// Round 4d, heading 1 by construction (the lead, after a stranger's third set): a line says the fact by its
    /// words only when one sentence of it holds every term of the fact's value, with its anchor (one anchor term;
    /// every one when the value is weak: one common word, a bare number or a single name). A number stands whole
    /// ("4417", not "44170" or "4417-22"); an ordinal is never the number; a code matches whole; a name of the fact
    /// inside a longer name or used as a shop's is another thing. Everything else it shares is the second heading's.
    static func strict(_ group: Group, _ text: String, names: Set<String>) -> Bool {
        // a weak value with nothing it is of ("Tea.", "38", "Max"): only by link, never by words
        guard !group.value.isEmpty, !(group.weakValue && group.anchor.isEmpty) else { return false }
        for sentence in clauses(text) {
            let line = MemoryStore.lineTerms(sentence)
            // a code is held whole as written ("YJ41 TEN", "yj41ten"), never by its terms (the forms read "TEN" as 10)
            if let code = group.code { guard codeWhole(code, sentence) else { continue } }
            else { guard group.value.allSatisfy({ line.variant($0) }) else { continue } }
            if !group.anchor.isEmpty {
                let held = group.anchor.filter { line.variant($0) }.count
                if group.weakValue || group.anchorWhole ? held < group.anchor.count : held == 0 { continue }
            }
            if group.code == nil, !group.value.allSatisfy({ standsWhole($0, sentence) }) { continue }
            if !names.isEmpty, otherName(names, sentence) || names.contains(where: { shopName($0, sentence) || possessive($0, sentence) }) { continue }
            // blind round 69, decided by the closed side (D-431): the person's verb or thing, with only the person
            // before it ("I", "we", auxiliaries, openers); any other noun phrase there is someone else's or unknown.
            // It replaces round 64-1's list of relations said before the value: owners are an open class.
            if !personFirst(group, sentence) { continue }
            return true
        }
        return false
    }

    /// The words a fact's subject is the person by: then its first content word is the person's verb.
    static let personalSubjectWords: Set<String> = ["he", "she", "they", "i", "we"]

    /// The forms of "be" a fact's verb may be ("She is a porter…"); "'m", "'s" and "'re" are split off their word.
    static let beWords: Set<String> = ["is", "am", "are", "was", "were", "'m", "'s", "'re", "be", "been"]

    /// What may stand before the person's verb and still be the person: "I", "we", their contractions, auxiliaries,
    /// negations, a few adverbs and openers. Closed: anything else (a name, "my <someone>", "the <someone>") is not.
    static let personWords: Set<String> = Set("""
        i we 've 'd 'm 's 're 'll am is are was were be been have has had do does did will would shall can could \
        should might may must not n't never don't doesn't didn't can't won't haven't hasn't wasn't isn't aren't \
        still also always usually often sometimes ever now just really actually normally mostly currently generally \
        both all only even already used to yeah yes yep oh well so and but um uh ok okay honestly anyway then too \
        how what when where why which
        """.split(whereSeparator: { $0 == " " || $0 == "\\" || $0.isNewline }).map(String.init))

    /// A sentence's words, lower case, with "'ve", "'d", "'m", "'s", "'re" and "'ll" split off ("I've" is "i", "'ve").
    static func personTokens(_ sentence: String) -> [String] {
        let words = MemoryRules.straight(sentence).lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" }).map(String.init)
        return words.flatMap { w -> [String] in
            if personWords.contains(w) { return [w] }
            for end in ["'ve", "'d", "'m", "'s", "'re", "'ll"] where w.hasSuffix(end) && w.count > end.count {
                return [String(w.dropLast(end.count)), end]
            }
            return [w]
        }
    }

    /// Whether, in `sentence`, the fact's verb (its subject the person) or the person's thing has only the person
    /// before it. A fact of neither kind, or a sentence without its verb or thing, is not judged here.
    static func personFirst(_ group: Group, _ sentence: String) -> Bool {
        let tokens = personTokens(sentence)
        let term: (String) -> String? = { MemoryStore.terms($0).first(where: \.content)?.term }
        if let verb = group.personVerb {
            let isVerb: (String) -> Bool = verb == "is" ? { beWords.contains($0) }
                : verb == "have" ? { ["have", "has", "had", "'ve", "'d"].contains($0) } : { term($0) == verb }
            let at = tokens.indices.filter { isVerb(tokens[$0]) }
            let allowed = personWords.union(group.subjectWords)
            // a verb standing first in a question ("Is Tamsin a pharmacist…?", "Has Odo got…?") has its subject after
            // it: the person's only when that is the person ("Am I…", set 9)
            let subjectAfter: (Int) -> Bool = { i in
                i > 0 || verb != "is" && verb != "have" || (i + 1 < tokens.count && (["i", "we"].contains(tokens[i + 1]) || group.subjectWords.contains(tokens[i + 1])))
            }
            if at.contains(where: { i in tokens[..<i].allSatisfy { allowed.contains($0) } && subjectAfter(i) }) { return true }
            if !at.isEmpty { return false }
            // without the verb ("Ysolde's piano lessons are…"), whoever owns the thing decides: the person's own
            // possessive ("her" of "she") or first person, as for the person's thing below (set 8)
            let possessive: [String: String] = ["he": "his", "she": "her", "they": "their", "i": "my", "we": "our"]
            let own = Set(group.subjectWords.compactMap { possessive[$0] })
            guard let i = tokens.firstIndex(where: { t in term(t).map { group.anchor.contains($0) && $0 != verb } ?? false })
            else { return true }
            return ownerIsThePerson(group, tokens, at: i, possessives: own)
        }
        if group.ownedThing {
            guard let i = tokens.firstIndex(where: { t in term(t).map { group.anchor.contains($0) } ?? false }) else { return true }
            return ownerIsThePerson(group, tokens, at: i, possessives: group.subjectWords)
        }
        return true
    }

    /// Whether the thing starting at `tokens[i]` is the person's, by its owner slot (the word right before it): first
    /// person, the fact's own possessive or an article ("my locker number", "The locker number"). A name or a noun
    /// with "'s" there is another owner ("her stepson's locker number", "Kerrin's"), and so is another possessive
    /// ("Lorcan said his birthday…", set 7) or "of <a possessive> <a noun>" right after it. A third-person
    /// possessive or an article there is the person's only with nothing but the person before it ("Their friends
    /// Odo and Pell celebrate their wedding anniversary…", set 8).
    static func ownerIsThePerson(_ group: Group, _ tokens: [String], at i: Int, possessives: Set<String>) -> Bool {
        let term: (String) -> String? = { MemoryStore.terms($0).first(where: \.content)?.term }
        let own = Set(group.words)
        let mine = personWords.union(possessives).union(["my", "our", "the", "a", "an"])
        let plain: (String) -> Bool = { t in mine.contains(t) || (term(t).map { group.value.contains($0) || group.anchor.contains($0) } ?? false) }
        if i > 0 {
            let slot = tokens[i - 1]
            if slot == "'s" || slot.hasSuffix("s'") {
                if i < 2 || !(term(tokens[i - 2]).map { own.contains($0) } ?? false) { return false }
            } else if ["his", "her", "their", "your", "its"].contains(slot), !possessives.contains(slot) {
                return false
            } else if !mine.contains(slot), let t = term(slot), !own.contains(t), !group.value.contains(t) {
                return false
            }
            if !["my", "our"].contains(slot), !tokens[..<(i - 1)].allSatisfy(plain) { return false }
        }
        var k = i
        while k < tokens.count, term(tokens[k]).map({ group.anchor.contains($0) }) ?? false { k += 1 }
        if k + 2 < tokens.count, tokens[k] == "of", ["his", "her", "their", "my", "our"].contains(tokens[k + 1]),
           let t = term(tokens[k + 2]), !own.contains(t), !group.value.contains(t) { return false }
        return true
    }

    /// A text's sentences, split only at a mark that a space or the end follows ("7.5 km" stays one).
    static func clauses(_ text: String) -> [String] {
        let t = MemoryRules.straight(text), ns = t as NSString
        var out: [String] = [], from = 0
        for m in clauseEnd.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
            out.append(ns.substring(with: NSRange(location: from, length: m.range.location - from)))
            from = m.range.location + m.range.length
        }
        out.append(ns.substring(from: from))
        return out.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }
    static let clauseEnd = try! NSRegularExpression(pattern: #"(?<=[.!?;])\s+"#)

    /// A value number of two digits or more stands on its own somewhere in `text`, as the forms read it: not inside
    /// a longer number or code ("44170", "A4417", "4417-22"). Other terms always do.
    static func standsWhole(_ term: String, _ text: String) -> Bool {
        guard term.count >= 2, term.allSatisfy(\.isNumber) else { return true }
        // where the digits are written, as written ("9359-41"); else as the forms read the words
        let raw = MemoryRules.straight(text)
        let norm = raw.contains(term) ? raw : MemoryForms.spans(raw).0
        let pattern = #"(?<![\p{L}\p{N}.\-/])"# + term + #"(?![\p{L}\p{N}]|[.\-/]\p{N})"#
        let ns = norm as NSString
        return (try? NSRegularExpression(pattern: pattern))?.firstMatch(in: norm, range: NSRange(location: 0, length: ns.length)) != nil
    }

    /// A code value ("kv19trl") is in `text` whole: its letters and digits in a row, whatever stands between them.
    static func codeWhole(_ code: String, _ text: String) -> Bool {
        let parts = MemoryRules.straight(text).lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        // the code is a run of whole neighbouring parts, never a piece of a longer one
        for i in parts.indices {
            var joined = ""
            for j in i..<parts.count {
                joined += parts[j]
                if joined == code { return true }
                if !code.hasPrefix(joined) { break }
            }
        }
        return false
    }

    /// Words that end the name of a place or a thing (closed, small): a run that ends in one is a name of its own.
    static let placeWords: Set<String> = Set("""
        street st road rd lane avenue ave drive way close court crescent place square row terrace gardens park hill
        hills bridge river lake bay beach island valley wood woods forest farm green common station airport port
        harbour harbor school academy college university hospital clinic surgery library church chapel hall house
        centre center market mall cafe café bakery restaurant pub inn hotel club stadium theatre theater cinema museum
        gallery tower mill mills works quay wharf
        """.split(whereSeparator: { $0.isWhitespace }).map(String.init))

    static let capitalRun = try! NSRegularExpression(pattern: #"\p{Lu}[\p{L}'\-]+(?:\s+\p{Lu}[\p{L}'\-]+)*"#)

    /// Whether a name of the fact stands in `text` inside a run of capitalised words that holds another name (the
    /// first word of a sentence is not counted as a name).
    static func otherName(_ names: Set<String>, _ text: String) -> Bool {
        let t = MemoryRules.straight(text), ns = t as NSString
        for m in capitalRun.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
            var words = ns.substring(with: m.range).split(separator: " ").map { String($0).lowercased() }
            let head = m.range.location == 0 ? "" : ns.substring(with: NSRange(location: 0, length: m.range.location))
                .trimmingCharacters(in: .whitespaces)
            let starts = head.isEmpty || head.hasSuffix(".") || head.hasSuffix("!") || head.hasSuffix("?") || head.hasSuffix(":")
            // the first word of a sentence is not counted when it is an everyday word ("Yesterday Fennick…"); a run
            // that ends in a place or thing ("Rowan Lane") or starts with another name ("Tolley Fennick") is a name
            if starts, words.count >= 2, !placeWords.contains(words[words.count - 1]),
               MemoryStore.functionWords.contains(words[0]) || MemoryStore.commonWords.contains(words[0]) {
                words.removeFirst()
            }
            func known(_ w: String) -> Bool { names.contains(w) || names.contains(MemoryRules.stem(w)) }
            if words.count >= 2, words.contains(where: known), !words.allSatisfy(known) { return true }
        }
        return false
    }

    /// Whether a name of the fact stands in `text` with "'s" after it ("to Fennick's", "Fennick's lead"): a place, a
    /// shop or something of theirs, never the fact's naming itself under the first heading (round 4d).
    static func possessive(_ name: String, _ text: String) -> Bool {
        let t = MemoryRules.straight(text)
        let p = #"\b"# + NSRegularExpression.escapedPattern(for: name) + #"'s\b"#
        return (try? NSRegularExpression(pattern: p, options: [.caseInsensitive]))?
            .firstMatch(in: t, range: NSRange(location: 0, length: (t as NSString).length)) != nil
    }

    /// Whether `name` stands in `text` as a shop's or a place's name: "Leopold's is the noodle bar", "dinner at
    /// Leopold's." (round 4c): the second heading, as a name in another role.
    static func shopName(_ name: String, _ text: String) -> Bool {
        let n = NSRegularExpression.escapedPattern(for: name)
        let t = MemoryRules.straight(text), r = NSRange(location: 0, length: (t as NSString).length)
        let patterns = [#"\b\#(n)'s\s+(?:is|was|has|had|does|did|opened|closed|shut|serves|sells|makes|do|does)\b"#,
                        #"\b(?:at|to|from|in|into|outside)\s+\#(n)'s(?=\s*(?:$|[.,!?;:)]|\s(?:on|for|in|at|tonight|today|again|later|after|before|with)\b))"#]
        return patterns.contains { p in
            (try? NSRegularExpression(pattern: p, options: [.caseInsensitive]))?.firstMatch(in: t, range: r) != nil
        }
    }

    /// Whether `name` stands next to another capitalised word in `text` (it is part of a longer name there).
    static func insideName(_ name: String, _ text: String) -> Bool {
        otherName([name.lowercased()], text)
    }

    /// A value term: a number of two digits or more, a time, a day, a diet ("x:vegan"). A fact that holds one is
    /// about it: a line says the fact only when it holds that value too, not when it shares only its other words
    /// ("Ashgrove Mills" in a salary fact: round 3, the reviewer's cost class).
    static func isValue(_ term: String) -> Bool {
        if term.hasPrefix("t:") || term.hasPrefix("t~") || term.hasPrefix("d:") || term.hasPrefix("d~") { return true }
        if term.hasPrefix("x:") { return MemoryStore.dietTokens.contains(term) }
        return term.count >= 2 && term.allSatisfy { $0.isNumber || $0 == "." } && term.contains(where: \.isNumber)
    }

    /// The rule a line's hits must meet to say the fact (the header above).
    static func says(_ group: Group, _ hits: [String], _ naming: Set<String>) -> Bool {
        if hits.contains(where: MemoryStore.saysAlone) { return true }
        if group.words.contains(where: isValue), !hits.contains(where: isValue) { return false }
        // one term alone: a distinctive word, a time or a day; a bare number of two digits never ("38")
        if group.words.count == 1 { return hits.count == 1 && group.marked.contains(hits[0]) && !hits[0].allSatisfy(\.isNumber) }
        guard hits.count >= 2, hits.contains(where: group.marked.contains) else { return false }
        // name and role only: naming them, not saying the fact (MS-3), unless that is all the fact says
        return group.words.allSatisfy(naming.contains) || hits.contains { !naming.contains($0) }
    }

    /// How much of the fact a line holds, its rarer and distinctive terms counting for more (`weight`): 0 to 1.
    func overlap(_ line: MemoryStore.LineTerms, weight: (String, Bool) -> Double) -> Double {
        var best = 0.0
        for group in groups {
            let total = group.words.reduce(0) { $0 + weight($1, group.marked.contains($1)) }
            guard total > 0 else { continue }
            let hit = group.words.filter { line.has($0, group, weak: true) }.reduce(0) { $0 + weight($1, group.marked.contains($1)) }
            best = max(best, hit / total)
        }
        return best
    }

    /// How much of what the fact is ABOUT a line holds (round 4, the lead's reading): the fact's words without its
    /// value's own terms (the marked ones: a name, a number, a time, a day), weighted by rarity. Entries that state one
    /// fact in other words share the attribute ("sister", "rent", "alarm"), not the value's spelling.
    func attributeOverlap(_ line: MemoryStore.LineTerms, weight: (String, Bool) -> Double) -> Double {
        var best = 0.0
        for group in groups {
            let attr = group.words.filter { !group.marked.contains($0) }
            let total = attr.reduce(0) { $0 + weight($1, false) }
            guard total > 0 else { continue }
            let hit = attr.filter { line.has($0, group, weak: false) }.reduce(0) { $0 + weight($1, false) }
            best = max(best, hit / total)
        }
        return best
    }

    /// The distinctive term of the fact that `text` holds (it may only mention it: such a fact stays, and the
    /// confirm says so): a name, a thing, a number, a time or a day.
    public func names(_ text: String) -> String? {
        let line = MemoryStore.lineTerms(text)
        for group in groups { if let w = group.words.first(where: { group.marked.contains($0) && line.has($0, group, weak: false) }) { return w } }
        return nil
    }
}

/// What a Forget would remove beyond the fact, and what stays that mentions it (MemoryStore.forgetPlan): the
/// confirm shows each before the tap.
public struct ForgetPlan: Sendable, Equatable {
    /// A line of talk that goes. `text` nil: a crisis-flagged turn, whose words are shown nowhere.
    public struct Line: Sendable, Equatable, Identifiable {
        public let id: String
        public let at: Double
        public let text: String?
        /// One of the fact's own turns (the words it was said in), not another line that says it.
        public let own: Bool
    }
    /// The lines of talk that go (the fact's own turns and the ones that say it), oldest first.
    public var lines: [Line] = []
    /// Whether it removes anything beyond the fact and its own turns: a one-tap Forget (the She learned card) asks
    /// first when it does, or when something may say it (the second heading: the person decides).
    public var reachesBeyond: Bool { lines.contains { !$0.own } || !facts.isEmpty || !maybe.isEmpty }
    /// What the tap removes, counted for the sheet: the fact, the other facts, the lines, and the ticked rows.
    public func going(ticked: Int) -> Int { 1 + facts.count + lines.count + ticked }
    /// The ticked ids the sheet listed (a row ticked on an earlier sheet that is not listed now is dropped).
    public func listed(_ ticked: Set<String>) -> Set<String> { ticked.intersection(maybe.map(\.id)) }
    /// Other things she remembers that go with it: they copy the words of the same turn.
    public var facts: [String] = []
    /// Other things she remembers that mention it and stay.
    public var staying: [String] = []
    /// The word they mention it by, as written in the first of them ("Ottoline").
    public var name: String?
    /// The second heading, "These might say it too": rows that may say it, nearest first; each stays unless ticked.
    /// The first group (`saysGroup`) leads it.
    public var maybe: [ForgetMaybe] = []
    /// The second heading's first group: the rows that seem to say the same by its words (heading 1 by words until
    /// blind round 69). Unticked; one control ticks them all; their ids lead `maybe`.
    public var saysGroup: [ForgetMaybe] = []
    /// The first group's rows the tap leaves (not ticked): the screen counts them after the Forget and shows them.
    public func groupLeft(_ ticked: Set<String>) -> [ForgetMaybe] { saysGroup.filter { !ticked.contains($0.id) } }
    /// The store as it was when the plan was worked out (`MemoryStore.fingerprint`): the tap checks it instead of
    /// working the plan out again (round 4).
    public internal(set) var fingerprint = ""
    let needles: ForgetNeedles

    init(needles: ForgetNeedles) { self.needles = needles }

    /// Whether a line kept elsewhere (a booked reminder's words, a hands history line) mentions it: one of the fact's
    /// distinctive words. Such a line stays; the confirm says so.
    public func mentions(_ text: String) -> Bool { needles.names(text) != nil }
}

/// What the confirm's tap did (MemoryStore.forget(key:shown:)).
public enum ForgetOutcome: Sendable, Equatable {
    case forgotten(MemoryForgotten)
    /// Nothing was removed: what it would remove changed since the sheet was shown (nil: nothing is held any more).
    case changed(ForgetPlan?)
}

/// Who hears of a Forget once it has committed (the app: Chat's cache, the Watch's lines, a booked line). One per
/// store; the call comes after the outermost transaction, under the store's lock, so it must only hand work off.
final class ForgetListeners: @unchecked Sendable {
    static let shared = ForgetListeners()
    private let lock = NSLock()
    private struct Entry { weak var store: MemoryStore?; var handler: (@Sendable (MemoryForgotten) -> Void)?; var pending: [MemoryForgotten] }
    private var entries: [ObjectIdentifier: Entry] = [:]
    private var epochs: [ObjectIdentifier: Int] = [:]

    /// The Undo window of `store`: a Forget made in an earlier one is not put back.
    func epoch(_ store: MemoryStore) -> Int { lock.withLock { epochs[ObjectIdentifier(store)] ?? 0 } }
    func endUndo(_ store: MemoryStore) { lock.withLock { epochs[ObjectIdentifier(store), default: 0] += 1 } }

    func set(_ store: MemoryStore, _ handler: (@Sendable (MemoryForgotten) -> Void)?) {
        lock.withLock {
            entries = entries.filter { $0.value.store != nil }
            entries[ObjectIdentifier(store), default: Entry(store: store, handler: nil, pending: [])].handler = handler
        }
    }

    func hold(_ store: MemoryStore, _ gone: MemoryForgotten) {
        lock.withLock {
            guard entries[ObjectIdentifier(store)]?.handler != nil else { return }
            entries[ObjectIdentifier(store)]?.pending.append(gone)
        }
    }

    func take(_ store: MemoryStore) -> (handler: (@Sendable (MemoryForgotten) -> Void)?, pending: [MemoryForgotten]) {
        lock.withLock {
            guard let entry = entries[ObjectIdentifier(store)], entry.store === store else { return (nil, []) }
            entries[ObjectIdentifier(store)]?.pending = []
            return (entry.handler, entry.pending)
        }
    }
}

/// One fact as the memory screen shows it: what she knows, when, and the words it came from (nil: not known).
public struct MemoryEntry: Sendable, Equatable, Identifiable {
    public enum Group: String, Sendable, CaseIterable {
        case toldHer, workedOut, people, comingUp
    }
    public var id: String { key }
    public let key: String
    public let kind: String
    public internal(set) var text: String
    public let at: Double
    public let eventOn: String?
    public let person: String?
    /// "rules": from the person's own words; "mind": she worked it out; nil: not known (kept before sources were).
    public let source: String?
    /// The person's words in the turn it came from, when that turn is still kept and was not flagged.
    public let said: String?
    public let saidAt: Double?

    public func group(today: String) -> Group {
        if let eventOn, eventOn >= today { return .comingUp }
        if kind == "person" { return .people }
        if kind == "learned" || source == "mind" { return .workedOut }
        return .toldHer
    }
}

/// How much she holds against her limits, for the screen's line about the oldest going first.
public struct MemoryLimits: Sendable, Equatable {
    public let facts: Int
    public let maxFacts: Int
    public let turns: Int
    public let keepTurns: Int
    /// Within this share of a limit the screen says so.
    public static let near = 0.9
    public var factsNear: Bool { Double(facts) >= Double(maxFacts) * Self.near }
    public var turnsNear: Bool { Double(turns) >= Double(keepTurns) * Self.near }
}

extension MemoryStore {
    /// memory-see's tables, outside `tables` (and the parity dump): ids and keys only, never the person's words. They
    /// travel in Keep her memory's file and come back with it (importForget).
    public static let forgetTables = ["fact_source", "flagged_turns", "forgotten_turns", "care_turns", "care_flags", "care_turn_only"]

    static let forgetSchema = """
        CREATE TABLE IF NOT EXISTS fact_source (key TEXT NOT NULL, turn_id TEXT NOT NULL, source TEXT NOT NULL,
            UNIQUE (key, turn_id));
        CREATE TABLE IF NOT EXISTS flagged_turns (turn_id TEXT PRIMARY KEY);
        CREATE TABLE IF NOT EXISTS forgotten_turns (turn_id TEXT PRIMARY KEY);
        CREATE TABLE IF NOT EXISTS care_turns (turn_id TEXT PRIMARY KEY);
        CREATE TABLE IF NOT EXISTS care_flags (turn_id TEXT PRIMARY KEY, at REAL NOT NULL);
        CREATE TABLE IF NOT EXISTS care_turn_only (turn_id TEXT PRIMARY KEY);
        """
    /// After takeBackLog (it makes `recording`). A key that moves (MemoryStore.rekeyMarks) takes its sources along.
    static let forgetLog = """
        CREATE TEMP TRIGGER IF NOT EXISTS source_facts_insert AFTER INSERT ON main.facts BEGIN
            INSERT INTO fact_source (key, turn_id, source) SELECT new.key, r.turn_id, r.source FROM recording r
            WHERE r.turn_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM fact_source s WHERE s.key = new.key AND s.turn_id = r.turn_id); END;
        CREATE TEMP TRIGGER IF NOT EXISTS source_facts_update AFTER UPDATE ON main.facts BEGIN
            DELETE FROM fact_source WHERE key = new.key AND old.key IS NOT new.key
                AND turn_id IN (SELECT turn_id FROM fact_source WHERE key = old.key);
            UPDATE fact_source SET key = new.key WHERE key = old.key AND old.key IS NOT new.key;
            INSERT INTO fact_source (key, turn_id, source) SELECT new.key, r.turn_id, r.source FROM recording r
            WHERE r.turn_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM fact_source s WHERE s.key = new.key AND s.turn_id = r.turn_id); END;
        CREATE TEMP TRIGGER IF NOT EXISTS source_threads_insert AFTER INSERT ON main.threads BEGIN
            INSERT INTO fact_source (key, turn_id, source) SELECT new.key, r.turn_id, r.source FROM recording r
            WHERE r.turn_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM fact_source s WHERE s.key = new.key AND s.turn_id = r.turn_id); END;
        CREATE TEMP TRIGGER IF NOT EXISTS source_threads_key AFTER UPDATE OF key ON main.threads WHEN old.key IS NOT new.key BEGIN
            DELETE FROM fact_source WHERE key = new.key AND turn_id IN (SELECT turn_id FROM fact_source WHERE key = old.key);
            UPDATE fact_source SET key = new.key WHERE key = old.key; END;
        """

    /// The columns Forget saves and Undo puts back, per table.
    static let forgetColumns: [(table: String, columns: String)] = [
        ("facts", "id, key, kind, text, at, event_on, person, vec, turn_id, valid_from, sure, seen, used, used_at, checked_at"),
        ("fact_history", "id, key, kind, text, at, replaced_at, valid_from, turn_id, why"),
        ("threads", "id, key, text, said_at, event_on, state, asked_at, settled_at"),
        ("turns", "id, turn_id, at, kind, user_text, reply_text, reply_raw"),
        ("fact_source", "key, turn_id, source"),
        // Undo puts these back too: a turn's crisis take-back record and its owed mark (review finding 5).
        ("takeback", "wid, written_at, turn_id, source, recorded_at, tbl, key, existed, rid, kind, text, at, event_on, "
            + "person, vec, state, asked_at, settled_at, f_turn_id, valid_from, sure, seen, used, used_at, checked_at"),
        ("owed", "turn_id, at"),
    ]

    /// Called by `open`, once the connection is made.
    func installForget() throws {
        try conn().script(MemoryStore.forgetSchema)
        try conn().script(MemoryStore.forgetLog)
        if !keepsFlaggedWords { try dropFlaggedWords() }
    }

    // MARK: flagged turns

    /// The one switch for the person's decision on a flagged turn's words (open: docs/briefs/memory-see.md). True
    /// (as today): they stay in her transcript like any turn, and are shown on no screen. False: once the crisis
    /// screen's pair window has passed, their words are blanked in the transcript (the turn's row and time stay).
    public static let flaggedWords = FlaggedWordsSwitch()
    public var keepsFlaggedWords: Bool { MemoryStore.flaggedWords.kept }

    /// A crisis verdict flagged `turnId` (BrainLearner.turnEnded, for the flagged turn and the turn before it).
    public func markFlagged(turnId: String) throws {
        lock.lock(); defer { lock.unlock() }
        try write("INSERT OR IGNORE INTO flagged_turns (turn_id) VALUES (?)", [.text(Py.prefix(turnId, 80))])
        if !keepsFlaggedWords { try dropFlaggedWords() }
    }

    /// Whether a turn the crisis screen flagged was kept in the last day (the lead, from crisis-reach: a turn flagged
    /// only by the screen holds no phrase `lowLately` knows, and she must not raise a cheerful thread the morning
    /// after). With no flagged turn the answer is false, and lowLately is what it was.
    func flaggedLately(_ now: Double) throws -> Bool {
        !(try read("SELECT 1 FROM flagged_turns f JOIN turns t ON t.turn_id = f.turn_id WHERE t.at >= ? LIMIT 1",
                   [.real(now - 86400)])).isEmpty
    }

    /// The flagged turns' ids.
    public func flaggedTurns() throws -> Set<String> {
        lock.lock(); defer { lock.unlock() }
        return Set(try read("SELECT turn_id FROM flagged_turns").compactMap { $0[0].text })
    }

    /// `keepsFlaggedWords` false: the words of flagged turns older than the pair window are blanked, and the log emptied.
    func dropFlaggedWords() throws {
        let before = clock() - CrisisScreen.pairWindow
        let rows = try read("SELECT id FROM turns WHERE turn_id IN (SELECT turn_id FROM flagged_turns) AND at < ? "
                            + "AND (user_text != '' OR reply_text != '' OR reply_raw != '')", [.real(before)])
        guard !rows.isEmpty else { return }
        try atomically {
            for row in rows {
                try write("UPDATE turns SET user_text = '', reply_text = '', reply_raw = '' WHERE id = ?", [row[0]])
            }
            forgetOwed = true
        }
        forgetWords()
    }

    // MARK: what the screen reads

    /// Every fact she holds, with where it came from, oldest first (MemoryStore.facts' order). A flagged turn's words
    /// are never given.
    public func entries() throws -> [MemoryEntry] {
        lock.lock(); defer { lock.unlock() }
        let flagged = try flaggedTurns()
        let rows = try read("SELECT key, kind, text, at, event_on, person FROM facts ORDER BY at, id")
        var sources: [String: [(turnId: String, source: String)]] = [:]
        for row in try read("SELECT key, turn_id, source FROM fact_source ORDER BY rowid") {
            guard let key = row[0].text, let turn = row[1].text, let source = row[2].text else { continue }
            sources[key, default: []].append((turn, source))
        }
        return try rows.map { row in
            let key = row[0].text ?? ""
            let from = sources[key] ?? []
            // the newest turn that said it and is still kept, not flagged
            var said: String?, saidAt: Double?
            for s in from.reversed() where !flagged.contains(s.turnId) {
                if let t = try read("SELECT user_text, at FROM turns WHERE turn_id = ? AND kind = 'talk' ORDER BY id DESC LIMIT 1",
                                    [.text(s.turnId)]).first, let text = t[0].text, !text.isEmpty {
                    (said, saidAt) = (text, t[1].real)
                    break
                }
            }
            let source = from.contains { $0.source == "person" } ? "person"
                : from.contains { $0.source == "rules" } ? "rules" : from.last?.source
            return MemoryEntry(key: key, kind: row[1].text ?? "", text: row[2].text ?? "", at: row[3].real ?? 0,
                               eventOn: row[4].text, person: row[5].text, source: source, said: said, saidAt: saidAt)
        }
    }

    /// What turn `turnId` newly kept or changed (its rules and her learn call), from the take-back record (so within
    /// `takeBackKept` of the write): the "She learned" card. A fact only said again is not in it.
    public func keptBy(turnId: String) throws -> [MemoryEntry] {
        lock.lock(); defer { lock.unlock() }
        // nothing from a flagged turn (either half of a flagged pair) is offered (MS-4)
        if try flaggedTurns().contains(Py.prefix(turnId, 80)) { return [] }
        let keys = Set(try read("SELECT t.key FROM takeback t JOIN facts f ON f.key = t.key WHERE t.tbl = 'facts' AND t.turn_id = ? "
                                + "AND (t.existed = 0 OR t.text IS NOT f.text)", [.text(Py.prefix(turnId, 80))]).compactMap { $0[0].text })
        guard !keys.isEmpty else { return [] }
        return try entries().filter { keys.contains($0.key) }
    }

    /// The "She learned" card of a turn: what it told her about them, in lines written to them ("You love jazz."); nil when
    /// that is nothing: a question, an order, small talk, a note of the day, or what she knew already get no card.
    public func learnedCard(turnId: String) throws -> MemoryLearnedCard? {
        lock.lock(); defer { lock.unlock() }
        let kept = try keptBy(turnId: turnId)
        guard !kept.isEmpty else { return nil }
        let known = try learnedLines()
        let entries = kept.compactMap { entry -> MemoryEntry? in
            guard let line = known[entry.key] else { return nil }
            var shown = entry
            shown.text = line
            return shown
        }
        return entries.isEmpty ? nil : MemoryLearnedCard(turnId: turnId, entries: entries)
    }

    /// What a card says of each fact, by the fact's key.
    private func learnedLines() throws -> [String: String] {
        Dictionary(grouping: try knowledge(), by: \.key).compactMapValues { known in
            var lines = known
            if lines.count > 1 {  // "Callum is your mate." beside "Your mate Callum is moving out.": the second says it
                lines.removeAll { l in l.person.map { l.text.hasPrefix("\($0) is your ") } ?? false }
            }
            return lines.isEmpty ? nil : lines.map(\.text).joined(separator: " ")
        }
    }

    /// What the cards still up may say after a Forget, by key; "" for a line that went with it. One note can hold two
    /// things ("Wren keeps bees. I love jazz."): a Forget of one takes the note, so the other line must not stay shown.
    public func stillLearned(_ shown: [MemoryEntry]) throws -> [String: String] {
        lock.lock(); defer { lock.unlock() }
        let known = try learnedLines()
        let kept = Dictionary(try entries().map { ($0.key, $0.text) }, uniquingKeysWith: { a, _ in a })
        return Dictionary(shown.map { e in (e.key, kept[e.key] == nil ? "" : known[e.key] ?? (kept[e.key] == e.text ? e.text : "")) },
                          uniquingKeysWith: { a, _ in a })
    }

    /// The facts and turns she holds against her limits.
    public func limits() throws -> MemoryLimits {
        let c = try counts()
        return MemoryLimits(facts: c.facts, maxFacts: maxFacts, turns: c.turns, keepTurns: keepTurns)
    }

    /// Whether the person forgot turn `turnId` (its id only is kept, so a learn call still waiting on it stores nothing).
    public func wasForgotten(turnId: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return !((try? read("SELECT 1 FROM forgotten_turns WHERE turn_id = ?", [.text(Py.prefix(turnId, 80))])) ?? []).isEmpty
    }

    /// The turns a fact came from (ids), the newest last.
    public func sourceTurns(ofKey key: String) throws -> [String] {
        lock.lock(); defer { lock.unlock() }
        return try read("SELECT turn_id FROM fact_source WHERE key = ? ORDER BY rowid", [.text(key)]).compactMap { $0[0].text }
    }

    // MARK: Forget

    /// Forget with no sheet: the fact under `key` and everything that holds its words goes (as the sheet with its
    /// first group ticked: the rows that seem to say the same), then the log is emptied. The screen's tap is
    /// `forget(key:shown:also:)`, whose default takes only the rows tied to the fact. Returns what went (for Undo, in
    /// memory only), or nil when she holds nothing under `key`.
    @discardableResult
    public func forget(key: String) throws -> MemoryForgotten? { try forget(key: key, ticked: ForgetTicked()) }

    func forget(key: String, ticked: ForgetTicked, byWords: Bool = true) throws -> MemoryForgotten? {
        lock.lock(); defer { lock.unlock() }
        return try Self.memoized { try forgetLocked(key: key, ticked: ticked, byWords: byWords) }
    }

    private func forgetLocked(key: String, ticked: ForgetTicked, byWords: Bool) throws -> MemoryForgotten? {
        guard let words = try forgetWords(key: key) else { return nil }
        let out = try atomically { try unrecorded {
            try forgetRows(key: key, words: words, alsoTurns: ticked.turns, alsoKeys: ticked.keys, alsoHistory: ticked.history,
                           byWords: byWords)
        } }
        forgetWords()
        return out
    }

    /// The confirm's tap: Forget of `key` only when what it removes is still what the person was shown (`shown`, from
    /// forgetPlan). The plan is worked out again under the same lock as the Forget, so a learn call landing between
    /// the sheet and the tap, a second Forget or Delete All cannot make the tap remove anything unshown: then nothing
    /// is removed and the new plan comes back to show (nil: she holds nothing under it any more).
    /// `also`: the rows the person ticked under the second heading ("These might say it too"), by their ids; an id
    /// the sheet did not list removes nothing.
    public func forget(key: String, shown: ForgetPlan, also: Set<String> = []) throws -> ForgetOutcome {
        lock.lock(); defer { lock.unlock() }
        return try Self.memoized { try forgetShown(key: key, shown: shown, also: also) }
    }

    private func forgetShown(key: String, shown: ForgetPlan, also: Set<String>) throws -> ForgetOutcome {
        // nothing changed since the sheet: its plan is what the tap removes, not worked out again
        if !shown.fingerprint.isEmpty, shown.fingerprint == (try fingerprint()) {
            guard let ticked = Self.ticked(also, of: shown.maybe) else { return .changed(shown) }
            guard let gone = try forget(key: key, ticked: ticked, byWords: false) else { return .changed(nil) }
            return .forgotten(gone)
        }
        let now = try forgetPlan(key: key)
        guard let now, now == shown, let ticked = Self.ticked(also, of: now.maybe) else { return .changed(now) }
        guard let gone = try forget(key: key, ticked: ticked, byWords: false) else { return .changed(nil) }
        return .forgotten(gone)
    }

    /// Fix on the screen: the fact under `key` says `text` from now on, and so does every other thing she remembers
    /// that states its old value (MemoryStoreFix.swift). Returns false when she holds nothing under `key` or `text`
    /// is empty.
    @discardableResult
    public func fix(key: String, text rawText: String) throws -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let done = try Self.memoized({ try fixRows(key: key, typed: rawText, planning: false) }) else { return false }
        if done.changed { forgetWords() }
        return true
    }

    /// F4: the key and words a fixed fact is kept under. A key a rule made from the person's words (MemoryRules
    /// `rekeyed`) becomes the key the new words give, so the fixed sentence said again is the same fact, not a second
    /// one; a fact she quotes ("He said: \"…\"") keeps her quote around new words typed without it. Every other key
    /// (home, birthday, work, a person) stays: it names the slot, not the words.
    static func fixedKey(_ key: String, old: String, new: String) -> (key: String, text: String) {
        let parts = key.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, case let prefix = String(parts[0]), MemoryRules.rekeyed.contains(prefix) else { return (key, new) }
        if prefix == "life" || prefix == "learned" { return (MemoryRules.keyFor(new, prefix), new) }
        var text = new
        if MemoryRules.keptWords.fullmatch(new) == nil {
            let lead = ["They asked you to remember", "They said", "He asked you to remember", "He said"].first { old.hasPrefix($0 + ": \"") }
            guard let lead else { return (key, new) }
            var said = Py.strip(new)
            if said.count >= 2, said.hasPrefix("\""), said.hasSuffix("\"") { said = String(said.dropFirst().dropLast()) }
            text = MemoryRules.oneLine("\(lead): \"\(Py.capFirst(said))\"")
        }
        guard let words = MemoryRules.keptWords.fullmatch(text)?.group(1) else { return (key, new) }
        // What she was asked to remember is filed as diet or not by its words, as the rule does.
        var kind = prefix
        if text.hasPrefix("They asked you to remember") || text.hasPrefix("He asked you to remember"), prefix == "asked" || prefix == "diet" {
            kind = MemoryRules.isDiet(words) ? "diet" : "asked"
        }
        return (MemoryRules.keyFor(words, kind), text)
    }

    /// A spoken Forget's own rows here (MemoryForgetSaid.swift), in its transaction: the turns `turnIds` with their owed
    /// marks and take-back rows, and the sources of the facts that went. By id only: no other turn goes for its words (it
    /// may be a flagged one). `but`: the message that asks, which stays. The listeners hear of it once it commits.
    func forgetTurnsSaid(keys: [String], words: [String], turnIds: Set<String>, but asking: String?) throws {
        var rows: [String: [[MemoryValue]]] = [:]
        for id in turnIds.sorted() {
            try write("INSERT OR IGNORE INTO forgotten_turns (turn_id) VALUES (?)", [.text(id)])
            for table in ["turns", "owed", "takeback", "fact_source"] {
                guard let columns = MemoryStore.forgetColumns.first(where: { $0.table == table })?.columns else { continue }
                rows[table, default: []] += try read("SELECT \(columns) FROM \(table) WHERE turn_id = ?", [.text(id)])
                try write("DELETE FROM \(table) WHERE turn_id = ?", [.text(id)])
            }
        }
        for key in keys { try write("DELETE FROM fact_source WHERE key = ?", [.text(key)]) }
        var out = MemoryForgotten(key: keys.first ?? "said", turnIds: turnIds.sorted(), rows: rows)
        (out.epoch, out.keys, out.words) = (ForgetListeners.shared.epoch(self), keys, words)
        (out.asking, out.spokenTurns) = (asking, turnIds.sorted())
        forgetOwed = true
        ForgetListeners.shared.hold(self, out)
    }

    /// Undo within the screen's 10 seconds: the rows go back as they were (their ids too).
    public func restore(_ forgotten: MemoryForgotten) throws {
        lock.lock(); defer { lock.unlock() }
        // Delete All since: nothing comes back, its words least of all
        guard forgotten.epoch == ForgetListeners.shared.epoch(self) else { return }
        try atomically { try unrecorded {
            for (table, columns) in MemoryStore.forgetColumns {
                for row in forgotten.rows[table] ?? [] {
                    let marks = Array(repeating: "?", count: row.count).joined(separator: ", ")
                    try write("INSERT OR IGNORE INTO \(table) (\(columns)) VALUES (\(marks))", row)
                }
            }
            for id in forgotten.turnIds { try write("DELETE FROM forgotten_turns WHERE turn_id = ?", [.text(id)]) }
        } }
        forgetWords()
    }

    /// What a forgotten fact leaves in another turn or fact (ForgetNeedles): each distinctive sentence of it, and
    /// its distinctive words. Only distinctive ones (`distinctive`): a short or common value never reaches a turn
    /// that is not one of the fact's source turns.
    static func forgetNeedles(_ words: [String], keywords withWords: Bool = true) -> ForgetNeedles {
        var out = ForgetNeedles()
        for w in words {
            // a sentence of it said whole (Fix's old words: no single words), when it says the fact by the rule below
            for p in MemoryRules.sentences(w) + [w] {
                let n = fold(p)
                if let g = group(p), g.words.count >= 2, !g.marked.isEmpty, !out.phrases.contains(n) { out.phrases.append(n) }
            }
            // a fact of common words only stays matchable when its value is a number and every other word of it is
            // needed beside it ("They keep three hens": set 7, its own words in the first person were listed nowhere)
            if withWords, let g = group(w), !g.marked.isEmpty || countedWhole(g), !out.groups.contains(g) { out.groups.append(g) }
            if withWords {
                for name in valueNames(w) where !out.valueNames.contains(name) { out.valueNames.append(name) }
                for name in properNames(w) where !out.properNames.contains(name) && !out.valueNames.contains(name) { out.properNames.append(name) }
            }
        }
        return out
    }

    /// A group of common words whose value is a quantity with a number (with its unit, time or day), with two or more
    /// words beside it, all needed ("He runs 8 kilometres before work": set 8).
    static func countedWhole(_ g: ForgetNeedles.Group) -> Bool {
        g.anchorWhole && g.anchor.count >= 2 && !g.value.isEmpty && g.value.contains(where: { $0.contains(where: \.isNumber) })
            && g.value.allSatisfy { v in v.contains(where: \.isNumber) || ["t:", "t~", "d:", "d~", "u:"].contains(String(v.prefix(2))) }
    }

    /// One text's content terms (not function words: `functionWords`) and its distinctive ones.
    static func group(_ text: String) -> ForgetNeedles.Group? {
        var content: [String] = [], marked = Set<String>(), readings: [String: [String]] = [:]
        for t in terms(text) where t.content {
            if !content.contains(t.term) { content.append(t.term) }
            if t.marked { marked.insert(t.term) }
            if !t.readings.isEmpty { readings[t.term] = t.readings }
        }
        guard !content.isEmpty else { return nil }
        var g = ForgetNeedles.Group(words: content, marked: marked, readings: readings)
        // what the fact says its subject IS: the words after its first "is", "are", "was", "named" or "called"
        let t = MemoryRules.straight(text) as NSString
        var valueTerms: [Term] = [], before: Set<String>? = nil, afterRaw: String? = nil
        if let m = valueAfter.firstMatch(in: t as String, range: NSRange(location: 0, length: t.length)) {
            let after = terms(t.substring(from: m.range.location + m.range.length)).filter(\.content)
            if !after.isEmpty, Set(after.map(\.term)).count < content.count {
                valueTerms = after
                afterRaw = t.substring(from: m.range.location + m.range.length)
                before = Set(terms(t.substring(to: m.range.location)).filter(\.content).map(\.term))
            }
        }
        var quantity = false
        if valueTerms.isEmpty {
            // no "is": its numbers, codes, times, days and units; with none, all but its first term (its verb)
            let all = terms(text).filter(\.content)
            valueTerms = all.filter { $0.term.contains(where: \.isNumber) || ["t:", "t~", "d:", "d~", "u:"].contains(String($0.term.prefix(2))) }
            quantity = !valueTerms.isEmpty
            // with none, its distinctive terms that are not a role ("cello", "lighthouse", "attic"); else all but its first
            if valueTerms.isEmpty { valueTerms = all.filter { $0.marked && !roleWords.contains($0.term) } }
            if valueTerms.isEmpty, all.count >= 2 { valueTerms = Array(all.dropFirst()) }
            if valueTerms.isEmpty { valueTerms = all }
        }
        // a day or a time is one term: the words it is said in ("June", "13") are not more of the value
        let spans = valueTerms.filter { ["t:", "t~", "d:", "d~"].contains(String($0.term.prefix(2))) }
            .map { " " + $0.surface.lowercased() + " " }
        valueTerms.removeAll { v in !v.term.contains(":") && !v.term.contains("~") && spans.contains { $0.contains(" " + v.surface.lowercased() + " ") } }
        g.value = Set(valueTerms.map(\.term))
        g.anchor = (before ?? Set(content)).subtracting(g.value)
        g.anchorWhole = before != nil
        // the fact's verb, when its subject is the person: a personal pronoun, then the first content word
        let said = ForgetNeedles.personTokens(text)
        if let first = said.first, ForgetNeedles.personalSubjectWords.contains(first), said.count > 1 {
            if ForgetNeedles.beWords.contains(said[1]) { g.personVerb = "is"; g.subjectWords = [first] }
            else if ["have", "has", "had"].contains(said[1]) { g.personVerb = "have"; g.subjectWords = [first] }
            // the verb is the word right after the subject; an auxiliary there ("will", "used") leaves none to judge by
            else if let verb = terms(said[1]).first(where: \.content)?.term {
                g.personVerb = verb; g.subjectWords = [first]
            }
        } else if let first = said.first, ["my", "his", "her", "their", "our"].contains(first), said.count > 1,
                  let next = terms(said[1]).first(where: \.content)?.term, g.anchor.contains(next),
                  // a relation or pet is the person's thing when the fact says what it is ("His dog is called…"); with
                  // a verb of its own it is the subject ("His cousin Ottoline keeps her cello…")
                  !roleWords.contains(next) || before != nil {
            g.ownedThing = true; g.subjectWords = [first]
        }
        if before == nil, quantity {
            // Blind round 64-1: with no "is" and a value that is a quantity ("The bakery opens at 7 am", "The pass
            // costs £42": a time, date, number or price, which says nothing of what it is of) the rest is the thing.
            // A value of words ("her cello in the lighthouse attic") names its thing itself and is unchanged. A piece
            // of the value ("7", "14", "pm" of "6:30 pm") is never the thing, or any line giving the same value would
            // hold "the thing"; and the whole thing is needed, not one of its words (the verb alone, "opens", is no
            // thing). The words a time or a day is said in, as tokens: "6:30 pm" is "6", "30" and "pm".
            let tokens = Set(spans.flatMap { $0.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init) })
            let parts = Set(terms(text).filter { t in tokens.contains(t.surface.lowercased()) }.map(\.term))
            let plain = g.value.subtracting(parts)
            if !plain.isEmpty, plain.count < g.value.count, g.value.contains(where: { $0.contains(":") || $0.contains("~") }) { g.value = plain }
            g.anchor = g.anchor.filter { a in
                !a.contains(where: \.isNumber) && !["t:", "t~", "d:", "d~", "u:"].contains(String(a.prefix(2))) && !parts.contains(a)
            }
            g.anchorWhole = !g.anchor.isEmpty
        }
        if g.value.count == 1, let v = g.value.first {
            let bareNumber = v.allSatisfy(\.isNumber) && !saysAlone(v)
            let name = valueTerms.first.map { $0.surface.first?.isUppercase == true && !$0.surface.contains(where: \.isNumber) } ?? false
            g.weakValue = bareNumber || (!marked.contains(v) && !v.contains(where: \.isNumber)) || name
        }
        // a code or a plate: as written after its "is" (the forms may read "MGS" as a unit, "ASK" is a common word)
        // letters and digits in one word, not an ordinal ("14th") nor a number glued to its unit ("12km")
        let mixed: (String) -> Bool = { w in
            w.contains(where: \.isNumber) && w.contains(where: \.isLetter) && ordinal(w.lowercased()) == nil
                && !terms(w).contains { $0.term.hasPrefix("u:") }
        }
        let raw = afterRaw ?? (t as String)
        let words = raw.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        if let i = words.firstIndex(where: mixed) {
            // the code is that word and the words beside it written in capitals and digits ("KV19 TRL")
            let plate: (String) -> Bool = { w in w.allSatisfy { $0.isNumber || ($0.isLetter && $0.isUppercase) } }
            var lo = i, hi = i
            while lo > 0, plate(words[lo - 1]), words[lo - 1].count <= 4 { lo -= 1 }
            while hi + 1 < words.count, plate(words[hi + 1]), words[hi + 1].count <= 4 { hi += 1 }
            g.code = words[lo...hi].joined().lowercased()
        }
        return g
    }

    static let valueAfter = try! NSRegularExpression(
        pattern: #"\bnames?\s+(?:is|are|was|were|'s)\b|\b(?:is|are|was|were)(?:\s+(?:called|named|known\s+as))?\b|\b(?:named|called)\b|'s\s+(?:called|named)\b"#,
        options: [.caseInsensitive])

    /// A text's words, folded, split at every mark ("I'm" is "i" and "m").
    static func words(_ text: String) -> [String] {
        fold(text).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    }

    /// One term of a text: a word's stem, a number, or a value in one form (MemoryForms: "t:19:30", "d:6-13", "u:kg",
    /// "x:vegan"); `surface` is how the text writes it; `readings`, what an ambiguous one may mean ("t~7:30").
    struct Term: Equatable {
        let term: String
        let surface: String
        let content: Bool
        let marked: Bool
        var readings: [String] = []
    }

    /// A line's terms as it is matched: `strong`, its terms; `weak`, what its ambiguous ones may mean.
    struct LineTerms {
        var strong: Set<String>
        var weak: Set<String>

        /// Heading 1's narrower test: the same term, or a synonym that is a form of the same word ("allergy",
        /// "allergic"), never one of the same kind ("dog" is not "cat", though both are pets).
        func variant(_ w: String) -> Bool {
            if strong.contains(w) { return true }
            guard let syn = MemoryRules.synonyms[w] else { return false }
            return syn.contains { $0.count >= 4 && w.count >= 4 && $0.prefix(4) == w.prefix(4) && strong.contains($0) }
        }

        /// Whether the line holds `w`, a term of `group`: the same term or a synonym; `weak`, or one reading of it.
        func has(_ w: String, _ group: ForgetNeedles.Group, weak alsoWeak: Bool) -> Bool {
            if MemoryStore.shares(w, strong) { return true }
            guard alsoWeak else { return false }
            if let r = group.readings[w], r.contains(where: { strong.contains($0) || weak.contains($0) }) { return true }
            return weak.contains(w)
        }
    }

    static func lineTerms(_ text: String) -> LineTerms {
        let ts = terms(text)
        return LineTerms(strong: Set(ts.map(\.term)), weak: Set(ts.flatMap(\.readings)))
    }

    static let wordPattern = try! NSRegularExpression(pattern: #"[\p{L}\p{M}\p{N}]+"#)
    static let dietTokens = Set(MemoryForms.dietTable.map { "x:" + $0.0 })

    /// A text's terms, in order: each word (function words are not content), then each value MemoryForms finds. A
    /// word inside a unit or a table phrase ("kilos", "no animal products") is that value, not a word of its own.
    static func terms(_ text: String) -> [Term] {
        guard let memo = termsMemo else { return computeTerms(text) }
        if let known = memo.lock.withLock({ memo.terms[text] }) { return known }
        let out = computeTerms(text)
        memo.lock.withLock { memo.terms[text] = out }
        return out
    }

    static func computeTerms(_ text: String) -> [Term] {
        let (norm, found) = MemoryForms.spans(MemoryRules.straight(text))
        let ns = norm as NSString
        let covered = found.filter { $0.token.hasPrefix("u:") || $0.token.hasPrefix("x:") }.map(\.range)
        var out: [Term] = []
        let all = wordPattern.matches(in: norm, range: NSRange(location: 0, length: ns.length))
        for (i, m) in all.enumerated() {
            if covered.contains(where: { NSIntersectionRange($0, m.range).length > 0 }) { continue }
            let surface = ns.substring(with: m.range), w = surface.lowercased()
            let next = i + 1 < all.count ? ns.substring(with: all[i + 1].range).lowercased() : ""
            if w.allSatisfy(\.isNumber) {
                out.append(Term(term: w, surface: surface, content: true, marked: w.count >= 2))
            } else if let digits = ordinal(w) {
                // an ordinal is its own term ("14th"), never the number ("flat 14" is not "the 14th floor")
                // except a count said as one ("her 32nd birthday" is 32)
                let count = ["birthday", "birthdays", "anniversary", "anniversaries", "bday"].contains(next)
                out.append(Term(term: count ? digits : digits + "th", surface: surface, content: true, marked: digits.count >= 2))
            } else if w.contains(where: \.isNumber) {
                out.append(Term(term: w, surface: surface, content: true, marked: w.count >= 3))
            } else if let readings = twoMeaningReadings[w] {
                out.append(Term(term: w, surface: surface, content: true, marked: false, readings: readings))
            } else {
                let full = MemoryForms.abbreviations[w] ?? w
                let marked = full.count >= 5 && !commonWords.contains(full)
                let stem = MemoryRules.stem(full)
                out.append(Term(term: wordForm[full] ?? wordForm[stem] ?? stem, surface: surface,
                                content: !functionWords.contains(w), marked: marked))
            }
        }
        for f in found {
            let surface = ns.substring(with: f.range), token = f.token
            switch token.prefix(2) {
            case "t:", "d:": out.append(Term(term: token, surface: surface, content: true, marked: true))
            case "t~", "d~": out.append(Term(term: token, surface: surface, content: true, marked: true, readings: MemoryForms.readings(token)))
            case "u:": out.append(Term(term: token, surface: surface, content: true, marked: false))
            case "x:": out.append(Term(term: token, surface: surface, content: true, marked: dietTokens.contains(token)))
            default:
                // a number with a fraction ("7.5"): its whole digits are words above too
                if token.contains(".") { out.append(Term(term: String(token.dropFirst(2)), surface: surface, content: true, marked: true)) }
            }
        }
        return out
    }

    /// A UK spelling (and its stem) as the US one's stem (MemoryForms.spellings).
    static let wordForm: [String: String] = {
        var out: [String: String] = [:]
        for (uk, us) in MemoryForms.spellings {
            out[uk] = MemoryRules.stem(us)
            out[MemoryRules.stem(uk)] = MemoryRules.stem(us)
        }
        return out
    }()
    /// What a two-meaning abbreviation may mean, as terms ("dr": doctor's and drive's).
    /// Read without computeTerms (which looks here): a table phrase's token ("x:doctor"), or the word's stem.
    static let twoMeaningReadings: [String: [String]] = MemoryForms.twoMeanings.mapValues { meanings in
        meanings.map { MemoryForms.forms($0).first ?? MemoryRules.stem($0) }
    }

    /// "13th" is 13 (as the term "13th"); nil for any other word.
    static func ordinal(_ w: String) -> String? {
        for suffix in ["st", "nd", "rd", "th"] where w.hasSuffix(suffix) {
            let digits = String(w.dropLast(2))
            if !digits.isEmpty, digits.allSatisfy(\.isNumber) { return digits }
        }
        return nil
    }

    /// Whether a line's terms hold `term`: the same term, or an everyday synonym of it (MemoryRules.synonyms).
    static func shares(_ term: String, _ line: Set<String>) -> Bool {
        line.contains(term) || !(MemoryRules.synonyms[term]?.isDisjoint(with: line) ?? true)
    }

    /// A number of three digits or more that is not a year ("4417", "1450"): a line that holds it says the fact.
    static func saysAlone(_ term: String) -> Bool {
        guard term.count >= 3, term.allSatisfy(\.isNumber) else { return false }
        if term.count == 4, let n = Int(term), (1900...2099).contains(n) { return false }
        return true
    }

    /// Words that name a role ("cousin", "dog"): with a person's name they only name someone (`ForgetNeedles.naming`).
    static let roleWords: Set<String> = Set("""
        mother father mum mom dad mam mummy mommy daddy papa parent sister sis brother bro cousin uncle aunt auntie niece
        nephew son daughter grandson granddaughter grandmother grandfather grandma grandpa gran granny nan nana grandad
        granddad wife husband partner spouse girlfriend boyfriend fiance fiancee friend mate buddy pal boss manager
        colleague coworker neighbour neighbor flatmate roommate housemate landlord landlady stepdad stepmum stepmom kid
        child baby dog puppy cat kitten pet
        """.split(whereSeparator: { $0.isWhitespace }).map { MemoryRules.stem(String($0)) })

    /// The naming terms for this memory: the role words and the names of the people she knows of.
    func namingTerms() throws -> Set<String> {
        var out = MemoryStore.roleWords
        for row in try read("SELECT key, person FROM facts WHERE kind = 'person' OR person IS NOT NULL") {
            for value in [row[0].text.map { String($0.drop { $0 != ":" }.dropFirst()) }, row[1].text] {
                for t in MemoryStore.terms(value ?? "") where t.content { out.insert(t.term) }
            }
        }
        return out
    }

    /// Words that say nothing of what a line is about (her wrappers' words among them): the rest are content words.
    static let functionWords: Set<String> = Set("""
        a an the and or but if of to in on at by for from with about into onto over under as than then so too very
        is am are was were be been being do does did have has had having i me my mine myself you your yours he him his
        she her hers they them their we us our it its this that these those there here what when where which who whom
        why how not no just also said says say asked ask remember told tell can could will would should may might must
        shall m s t re ve ll d
        """.split(whereSeparator: { $0.isWhitespace }).map(String.init))

    /// The lead's rule (memory-see): at least two words of which one is neither a common word nor a number, or one
    /// word of five letters or more, all letters, that is not a common word. A bare number never is.
    static func distinctive(_ folded: String) -> Bool {
        let words = folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        guard let first = words.first else { return false }
        if words.count == 1 {
            return first.count >= 5 && first.allSatisfy(\.isLetter) && !commonWords.contains(first)
        }
        return words.contains { !commonWords.contains($0) && !$0.allSatisfy(\.isNumber) }
    }

    /// Words too common to say what a line of talk is about (the distinctive rule's list).
    static let commonWords: Set<String> = Set("""
        a about after again all also always am an and any anyone anything are around as at away back be because been
        before being best better big but by can cant could day days did didnt do does dont done down each even ever
        every everyone everything feel few first for friend friends from get gets getting go going gone good got great
        had has have he hello her here hers him his home house how i im if in into is it its just keep know last
        later least left let life like little long look lot lots made make many may maybe me mine more morning most
        much must my myself need never new next nice night no not nothing now of off oh ok okay old on once one only
        or other our out over people place really right said same say school see she should since so some someone
        something sometimes soon sorry still such sure take tell than thank thanks that the their them then there these
        they thing things think this those though time to today told tomorrow tonight too two up us very want was
        way we week weekend well went were what when where which while who why will with work would yeah year years
        yes yesterday yet you your yours
        monday tuesday wednesday thursday friday saturday sunday january february march april june july august
        september october november december morning evening afternoon minute minutes hours month months
        mother father sister brother cousin family uncle aunt daughter daughters son sons partner husband wife
        doing having making getting going coming keeps kept called asked remember forget forgot wanted needed
        trying tried started finished another around before after again little great really maybe could would
        should might their there where which while whose about above below between through thought though
        honestly actually probably anyway something anything everything nothing someone everyone people
        """.split(whereSeparator: { $0.isWhitespace }).map(String.init))

    static func fold(_ text: String) -> String {
        var t = text.lowercased().split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        while let last = t.last, ".!?".contains(last) { t.removeLast() }
        return t
    }

    /// Whether `text` holds one of `needles` as whole words (not inside a longer word).
    static func holds(_ text: String, _ needles: [String]) -> Bool {
        let t = fold(text)
        for n in needles {
            var from = t.startIndex
            while let r = t.range(of: n, range: from..<t.endIndex) {
                let before = r.lowerBound == t.startIndex || !(t[t.index(before: r.lowerBound)].isLetter || t[t.index(before: r.lowerBound)].isNumber)
                let after = r.upperBound == t.endIndex || !(t[r.upperBound].isLetter || t[r.upperBound].isNumber)
                if before && after { return true }
                from = t.index(after: r.lowerBound)
            }
        }
        return false
    }

    /// The turns a Forget of `key` takes: its source turns (by id: the source and take-back records) and the other
    /// turns that mention its distinctive words.
    func forgetTurnIds(key: String, words: [String], keywords: Bool = true, byWords: Bool = true) throws -> (source: Set<String>, mentions: Set<String>) {
        var source = Set(try read("SELECT turn_id FROM fact_source WHERE key = ?", [.text(key)]).compactMap { $0[0].text })
        source.formUnion(try read("SELECT turn_id FROM takeback WHERE key = ? AND tbl IN ('facts', 'threads') AND turn_id IS NOT NULL",
                                  [.text(key)]).compactMap { $0[0].text })
        var mentions = Set<String>()
        var needles = Self.forgetNeedles(words, keywords: keywords)
        needles.naming = try namingTerms()
        // the sheet's default (`byWords` false): only a turn whose whole words are one of the fact's texts
        let wholes = Set(words.map(Self.fold).filter { !$0.isEmpty })
        let says: (String) -> Bool = byWords ? { needles.matches($0) } : { wholes.contains(Self.fold($0)) }
        if !needles.isEmpty || !byWords {
            for row in try read("SELECT turn_id, user_text, reply_text, reply_raw FROM turns") {
                guard let id = row[0].text, !source.contains(id) else { continue }
                if row[1...3].contains(where: { says($0.text ?? "") }) { mentions.insert(id) }
            }
        }
        // a source turn id that names no kept turn is not counted as a line of talk
        return (source, mentions)
    }

    /// A cheap print of every table a Forget or Fix reads or writes: rows, the highest row id, and the length of the
    /// text kept. Equal prints: nothing was added, removed or rewritten in between (a learn call, a second Forget,
    /// Delete All all change it).
    func fingerprint() throws -> String {
        var parts: [String] = []
        for (table, text) in [("facts", "text"), ("threads", "text"), ("fact_history", "text"), ("turns", "user_text"),
                              ("fact_source", "turn_id"), ("flagged_turns", "turn_id"), ("care_turns", "turn_id")] {
            let r = try read("SELECT count(*), coalesce(max(rowid), 0), total(length(\(text))) FROM \(table)").first ?? []
            parts.append(r.map { $0.int.map(String.init) ?? $0.real.map { String($0) } ?? "" }.joined(separator: ","))
        }
        return parts.joined(separator: ";") + ";\(ForgetListeners.shared.epoch(self))"
    }

    /// For the confirm, before anything is deleted: how many lines of talk go with it (`forgetPlan`).
    public func forgetPreview(key: String) throws -> Int { try forgetPlan(key: key)?.lines.count ?? 0 }

    /// For the confirm, before anything is deleted: everything a Forget of `key` would remove beyond the fact itself,
    /// and what stays that mentions it. Worked out by the Forget itself, inside a savepoint that is rolled back, so it
    /// is what the tap removes: nothing goes that the confirm did not show first. nil when she holds nothing under it.
    public func forgetPlan(key: String) throws -> ForgetPlan? {
        lock.lock(); defer { lock.unlock() }
        return try Self.memoized { try forgetPlanLocked(key: key) }
    }

    private func forgetPlanLocked(key: String) throws -> ForgetPlan? {
        guard let words = try forgetWords(key: key) else { return nil }
        let own = try forgetTurnIds(key: key, words: words).source
        let print = try fingerprint()
        try write("SAVEPOINT forget_plan")
        defer { _ = try? write("ROLLBACK TO forget_plan"); _ = try? write("RELEASE forget_plan") }
        let gone = try unrecorded { try forgetRows(key: key, words: words, planning: true, byWords: false) }
        let flagged = Set(try read("SELECT turn_id FROM flagged_turns").compactMap { $0[0].text })
        var plan = ForgetPlan(needles: gone.needles)
        plan.fingerprint = print
        plan.lines = (gone.rows["turns"] ?? []).compactMap { row -> ForgetPlan.Line? in
            guard let id = row[1].text else { return nil }
            let at = row[2].real ?? row[2].int.map(Double.init) ?? 0
            // a flagged turn's words are shown nowhere, here too: the line is named, not quoted
            if flagged.contains(id) { return ForgetPlan.Line(id: id, at: at, text: nil, own: own.contains(id)) }
            let text = [row[4], row[5]].compactMap { $0.text }.first { !$0.isEmpty } ?? ""
            return ForgetPlan.Line(id: id, at: at, text: text, own: own.contains(id))
        }.sorted { $0.at < $1.at }
        plan.facts = (gone.rows["facts"] ?? []).filter { $0[1].text != key }.compactMap { $0[3].text }
        // What may say it and stays unless ticked (the second heading), from the rows left once these are gone; first
        // the rows that seem to say the same by its words (the first group, unticked, one control ticks them all)
        plan.saysGroup = try saysRows(gone.needles, facts: words, skipKeys: [key])
        plan.maybe = Self.groupFirst(plan.saysGroup, try maybeRows(gone.needles, anchor: words.first ?? "", skipKeys: [key]))
        // What stays that names it: the facts left once these rows are gone (still inside the savepoint).
        for row in try read("SELECT text FROM facts ORDER BY at") {
            guard let text = row[0].text, let word = gone.needles.names(text) else { continue }
            plan.staying.append(text)
            if plan.name == nil { plan.name = Self.terms(text).first { $0.term == word }?.surface ?? word }
        }
        return plan
    }

    /// The texts a Forget of `key` matches others by (fact, thread, history); nil when she holds nothing under it.
    func forgetWords(key: String) throws -> [String]? {
        let held = try read("SELECT text FROM facts WHERE key = ? UNION ALL SELECT text FROM threads WHERE key = ?",
                            [.text(key), .text(key)])
        if held.isEmpty { return nil }
        return held.compactMap { $0[0].text }
            + (try read("SELECT text FROM fact_history WHERE key = ?", [.text(key)])).compactMap { $0[0].text }
    }

    /// Inside a transaction, with nothing recorded: removes and returns the rows.
    /// `planning`: inside forgetPlan's savepoint, which is rolled back; nobody hears of it and the log owes nothing.
    /// `byWords` false (the sheet's Forget and Fix, the lead's ruling after blind round 69): only rows the store ties
    /// to the fact go (its key's rows, its source turns, rows copying a sentence of them, rows whose whole text is one
    /// of its texts); a row that only says it by its words is the first group of the second heading, and goes only
    /// when ticked (`alsoTurns`, `alsoKeys`, `alsoHistory`).
    func forgetRows(key: String, words: [String], keywords: Bool = true,
                    planning: Bool = false, alsoTurns: Set<String> = [], alsoKeys: [String] = [],
                    alsoHistory: [MemoryValue] = [], byWords: Bool = true) throws -> MemoryForgotten {
        var needles = Self.forgetNeedles(words, keywords: keywords)
        needles.naming = try namingTerms()
        // the whole text is one of the fact's texts, after the store's own fold: a tie, not a reading of words
        let wholes = Set(words.map(Self.fold).filter { !$0.isEmpty })
        let says: (String) -> Bool = byWords ? { needles.matches($0) } : { wholes.contains(Self.fold($0)) }
        var rows: [String: [[MemoryValue]]] = [:]
        func take(_ table: String, _ condition: String, _ params: [MemoryValue]) throws {
            let columns = MemoryStore.forgetColumns.first { $0.table == table }!.columns
            let found = try read("SELECT \(columns) FROM \(table) WHERE \(condition)", params)
            guard !found.isEmpty else { return }
            rows[table, default: []] += found
            try write("DELETE FROM \(table) WHERE \(condition)", params)
        }
        // The turns it came from (by id), and the other turns that mention its distinctive words.
        let found = try forgetTurnIds(key: key, words: words, keywords: keywords, byWords: byWords)
        let turnIds = found.source.union(found.mentions).union(alsoTurns)
        let ids = turnIds.sorted()
        for id in ids {
            try write("INSERT OR IGNORE INTO forgotten_turns (turn_id) VALUES (?)", [.text(id)])
            try take("turns", "turn_id = ?", [.text(id)])
            try take("owed", "turn_id = ?", [.text(id)])
            try take("takeback", "turn_id = ?", [.text(id)])
        }
        // The person's own words in the fact's own turns: another fact or thread that copies a sentence of them goes
        // too, whichever key it is filed under (review finding 2: a second fact from the same turn). Only these: a fact
        // that names the same person or thing, or says it from another turn, stays (the confirm lists it).
        var copies = ForgetNeedles()
        for row in rows["turns"] ?? [] where found.source.contains(row[1].text ?? "") {
            for p in MemoryRules.sentences(row[4].text ?? "") where Self.distinctive(Self.fold(p)) {
                copies.phrases.append(Self.fold(p))
            }
        }
        try take("fact_source", "key = ?", [.text(key)])
        do {
            try take("facts", "key = ?", [.text(key)])
            try take("fact_history", "key = ?", [.text(key)])
            try take("threads", "key = ?", [.text(key)])
            // Fix: the other facts that state the old value go; the fixed one says it from now on (MS-2).
            for other in alsoKeys where other != key {
                for table in ["facts", "fact_history", "threads", "fact_source"] { try take(table, "key = ?", [.text(other)]) }
                try take("takeback", "key = ? AND tbl IN ('facts', 'threads')", [.text(other)])
            }
            // Another fact or open thread that says it, under any key (the same fact said again in other words): it
            // goes with its history and sources (round 3: the sheet lists it under "These say it" first).
            if !needles.isEmpty || !byWords {
                for row in try read("SELECT key, text FROM facts WHERE key != ? UNION ALL SELECT key, text FROM threads WHERE key != ?",
                                    [.text(key), .text(key)]) {
                    guard let other = row[0].text, says(row[1].text ?? "") else { continue }
                    for table in ["facts", "fact_history", "threads", "fact_source"] { try take(table, "key = ?", [.text(other)]) }
                    try take("takeback", "key = ? AND tbl IN ('facts', 'threads')", [.text(other)])
                }
            }
            // A retired sentence the person ticked under the second heading.
            for id in alsoHistory { try take("fact_history", "id = ?", [id]) }
            // Another fact, thread or history row that copies the same turn's words goes too (with its sources).
            if !copies.isEmpty {
                for (table, column) in [("facts", "text"), ("fact_history", "text"), ("threads", "text")] {
                    for row in try read("SELECT id, key, \(column) FROM \(table)") where copies.matches(row[2].text ?? "") {
                        try take(table, "id = ?", [row[0]])
                        if table != "fact_history", let other = row[1].text { try take("fact_source", "key = ?", [.text(other)]) }
                    }
                }
            }
            try take("takeback", "key = ? AND tbl IN ('facts', 'threads')", [.text(key)])
            // A retired sentence that says it, under any key (MS-5: a key the list no longer shows, from a correction
            // or a rekey): history is no fact of its own, so nothing stays for it to name.
            if !needles.isEmpty || !byWords {
                for row in try read("SELECT id, text FROM fact_history") where says(row[1].text ?? "") {
                    try take("fact_history", "id = ?", [row[0]])
                }
            }
        }
        // What the take-back record still holds of these words (a "before" row of another write) goes too.
        if !needles.isEmpty || !byWords {
            for row in try read("SELECT rowid, text FROM takeback WHERE text IS NOT NULL") where says(row[1].text ?? "") {
                try take("takeback", "rowid = ?", [row[0]])
            }
        }
        var out = MemoryForgotten(key: key, turnIds: ids, rows: rows)
        out.needles = needles
        out.epoch = ForgetListeners.shared.epoch(self)
        if planning { return out }
        forgetOwed = true
        ForgetListeners.shared.hold(self, out)
        return out
    }

    /// After the outermost transaction that forgot something has committed: every page of the log goes into the file
    /// (secure_delete has zeroed the deleted cells) and the log is cut to nothing. Busy (another connection reading):
    /// tried again after the next write. Returns whether the log was emptied.
    @discardableResult
    func settleForget() -> Bool {
        tellForgotten()
        guard forgetOwed else { return true }
        guard let result = try? read("PRAGMA wal_checkpoint(TRUNCATE)").first, (result.first?.int ?? 1) == 0 else { return false }
        forgetOwed = false
        return true
    }
}

extension MemoryStore {
    /// Keep her memory's import (inside its transaction, `mac` attached): the file's sources and flagged turns
    /// replace the ones here, which belonged to the memory it replaces. The turns forgotten here stay forgotten: an
    /// older file that still holds one does not bring it back, nor a fact that came only from such turns (its history
    /// and thread go with it). A fact the file holds with no source recorded (kept before sources were) is not known
    /// to have come from a forgotten turn and comes back (docs/KNOWN_ISSUES.md).
    func importForget(present: Set<String>) throws {
        try write("DELETE FROM main.fact_source")
        try write("DELETE FROM main.flagged_turns")
        if present.contains("fact_source") {
            try write("INSERT OR IGNORE INTO main.fact_source (key, turn_id, source) SELECT key, turn_id, source FROM mac.fact_source")
        }
        if present.contains("flagged_turns") {
            try write("INSERT OR IGNORE INTO main.flagged_turns (turn_id) SELECT turn_id FROM mac.flagged_turns")
        }
        // care-after: the file's, added to the ones here. A flag here is no older than the import: its episode stays on.
        try write("DELETE FROM main.care_turns")
        if present.contains("care_turns") {
            try write("INSERT OR IGNORE INTO main.care_turns (turn_id) SELECT turn_id FROM mac.care_turns")
        }
        if present.contains("care_turn_only"), present.contains("care_flags") {  // a flag that started an episode here still does
            try write("INSERT OR IGNORE INTO main.care_turn_only (turn_id) SELECT turn_id FROM mac.care_turn_only WHERE turn_id NOT IN "
                      + "(SELECT turn_id FROM main.care_flags)")
        }
        if present.contains("care_flags") {
            try write("INSERT OR IGNORE INTO main.care_flags (turn_id, at) SELECT turn_id, at FROM mac.care_flags")
        }
        if present.contains("forgotten_turns") {
            try write("INSERT OR IGNORE INTO main.forgotten_turns (turn_id) SELECT turn_id FROM mac.forgotten_turns")
        }
        // A fact whose every recorded source is a forgotten turn goes (its sources are ids, never the person's own).
        let gone = try read("""
            SELECT DISTINCT key FROM fact_source s WHERE s.turn_id IN (SELECT turn_id FROM forgotten_turns)
            AND NOT EXISTS (SELECT 1 FROM fact_source o WHERE o.key = s.key
                            AND o.turn_id NOT IN (SELECT turn_id FROM forgotten_turns))
            """).compactMap { $0[0].text }
        for key in gone {
            for table in ["facts", "fact_history", "threads", "fact_source"] {
                try write("DELETE FROM main.\(table) WHERE key = ?", [.text(key)])
            }
        }
        try write("DELETE FROM main.turns WHERE turn_id IN (SELECT turn_id FROM forgotten_turns)")
        forgetOwed = true
    }

    /// `handler` hears of each Forget once it has committed: the screen's, "Forget that" in talk, and any other.
    /// It is called under the store's lock: hand the work to another actor, never call back into the store from it.
    public func onForgot(_ handler: (@Sendable (MemoryForgotten) -> Void)?) {
        ForgetListeners.shared.set(self, handler)
    }

    /// Hands what was forgotten to the listener, once the transaction that forgot it has committed. A Forget whose
    /// transaction was rolled back is dropped here: its turns are not in forgotten_turns, or its fact is still kept.
    func tellForgotten() {
        let (handler, pending) = ForgetListeners.shared.take(self)
        guard let handler else { return }
        for gone in pending {
            let committed: Bool
            if gone.turnIds.isEmpty {
                committed = ((try? read("SELECT 1 FROM facts WHERE key = ?", [.text(gone.key)])) ?? []).isEmpty
            } else {
                committed = gone.turnIds.allSatisfy { wasForgotten(turnId: $0) }
            }
            if committed { handler(gone) }
        }
    }
}

/// The one switch for a flagged turn's words after the conversation (the person's decision, open). Kept: as today.
public final class FlaggedWordsSwitch: @unchecked Sendable {
    private let lock = NSLock()
    private var value = true
    public var kept: Bool {
        get { lock.withLock { value } }
        set { lock.withLock { value = newValue } }
    }
}

extension LearnQueueFile {
    /// Forget with no learner running (her mind not loaded): exchanges waiting on the forgotten turns leave the file.
    public func drop(turnIds: [String]) {
        let ids = Set(turnIds)
        let all = load()
        let kept = all.filter { !ids.contains($0.turnId) }
        if kept.count != all.count { save(kept) }
    }
}

import Foundation

// Round 3 of memory-see (the lead's plan, approved 2026-12-07): the code proposes, the person disposes. The Forget and
// Fix sheets list what says the value (ticked: it goes) and, under a second heading, what may say it (unticked: it
// stays unless the person ticks it). "May say it" is worked out with no model: the phone's store holds no vectors
// (facts.vec is written NULL; recall by meaning is not ported), so it is a score over the memory's own terms, in one
// form (MemoryForms), rarer and distinctive terms counting for more, plus a time or date that reads either way, plus
// a name the fact holds. A rewording that shares none of these is the stated limit: the sheet says she may still hold
// it in other words, and that "forget that" said again removes that too.

/// A row the sheet lists under "These might say it too": it stays unless the person ticks it.
public struct ForgetMaybe: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable { case line, fact, history }
    /// "turn:<turn id>", "fact:<key>" (its thread goes with it) or "history:<row id>"
    public let id: String
    public let kind: Kind
    /// nil: a crisis-flagged turn, whose words are shown nowhere.
    public let text: String?
    public let at: Double
    /// How near it is: rows are listed nearest first.
    public let score: Double
}

/// Round 4's seam for the second heading (the lead, 2026-12-12): one call, "the rows near this text, with how close,
/// at most N". `WordNear` (the memory's own terms, no model) is today's only implementation; a ranker by meaning
/// (phone-meaning's MeaningRank) drops in through `MemoryStore.nearRanker` without touching the sheet. It only ranks
/// and offers: a row it returns is listed unticked, and nothing is removed or changed by closeness alone (D-422).
public protocol MemoryNearRanking: Sendable {
    /// The rows of `among` nearest `text`, nearest first, each with a closeness from 0 to 1; at most `limit`.
    func near(_ text: String, among rows: [MemoryNearRow], limit: Int) -> [MemoryNearHit]
}

/// A row the ranker may offer: its id ("turn:", "fact:", "history:") and its words.
public struct MemoryNearRow: Sendable, Equatable {
    public let id: String
    public let texts: [String]
    public init(id: String, texts: [String]) { self.id = id; self.texts = texts }
}

/// A row the ranker offers, with how close it is (0 to 1).
public struct MemoryNearHit: Sendable, Equatable {
    public let id: String
    public let closeness: Double
    public init(id: String, closeness: Double) { self.id = id; self.closeness = closeness }
}

/// Today's ranker: the memory's own terms in one form, rarer terms counting for more, plus what the fact is about
/// without its value (round 4), plus a time or date read both ways and a name the fact holds. `text` is not read: the
/// needles (worked out from the fact's own texts) are what it matches.
struct WordNear: MemoryNearRanking {
    let needles: ForgetNeedles
    let accept: (@Sendable (MemoryStore.LineTerms) -> Bool)?

    func near(_ text: String, among rows: [MemoryNearRow], limit: Int) -> [MemoryNearHit] {
        guard !needles.isEmpty else { return [] }
        let lines = rows.map { $0.texts.map(MemoryStore.lineTerms) }
        // how many rows hold each term: a term most rows hold says little
        var df: [String: Int] = [:]
        for row in lines {
            for term in Set(row.flatMap { $0.strong.union($0.weak) }) { df[term, default: 0] += 1 }
        }
        let n = Double(max(rows.count, 1))
        func weight(_ term: String, _ marked: Bool) -> Double {
            let held = Double(df[term] ?? 0) + (MemoryRules.synonyms[term] ?? []).reduce(0) { $0 + Double(df[$1] ?? 0) }
            return log(1 + n / (1 + held)) * (marked ? 2 : 1)
        }
        var out: [MemoryNearHit] = []
        for (row, terms) in zip(rows, lines) {
            if let accept, !terms.contains(where: accept) { continue }
            let strength = row.texts.map(needles.strength).max() ?? .none
            let overlap = terms.map { needles.overlap($0, weight: weight) }.max() ?? 0
            let about = terms.map { needles.attributeOverlap($0, weight: weight) }.max() ?? 0
            guard strength >= .near || overlap >= MemoryStore.nearAt || about >= MemoryStore.aboutAt else { continue }
            let score = max(overlap, about) + (strength == .says ? 2 : strength == .near ? 1 : 0)
            out.append(MemoryNearHit(id: row.id, closeness: (score / 3 * 1000).rounded() / 1000))
        }
        return Array(out.sorted { ($0.closeness, $0.id) > ($1.closeness, $1.id) }.prefix(limit))
    }
}

/// What the person ticked under the second heading, by kind (`MemoryStore.ticked`).
struct ForgetTicked: Equatable {
    var turns: Set<String> = []
    var keys: [String] = []
    var history: [MemoryValue] = []
    var isEmpty: Bool { turns.isEmpty && keys.isEmpty && history.isEmpty }
}

/// The terms of the texts one Forget or Fix has read, kept for that call only (they are the user's words: nothing outlives
/// the call, `MemoryStore.memoized`).
final class TermsMemo: @unchecked Sendable {
    let lock = NSLock()
    var terms: [String: [MemoryStore.Term]] = [:]
}

extension MemoryStore {
    @TaskLocal static var termsMemo: TermsMemo?

    /// `work` with a terms memo of its own (or the one already set), dropped when it returns.
    static func memoized<R>(_ work: () throws -> R) rethrows -> R {
        if termsMemo != nil { return try work() }
        return try $termsMemo.withValue(TermsMemo()) { try work() }
    }

    /// How much of the fact a row must hold to be listed under the second heading by its terms alone (set on the
    /// memory-see dev stores so that a row stating the value is never left off the sheet there).
    public static let nearAt = 0.5
    /// The second heading shows this many rows, nearest first, then a "show more" row: nothing is hidden for good.
    public static let nearShown = 8
    /// How much of what the fact is about (its words without the value) a row must hold to be offered by that alone.
    static let aboutAt = 0.34

    /// "the dog is called Biscuit", "our boat's name is Marigold": the name is the value.
    static let calledPattern = try! NSRegularExpression(
        pattern: #"\b(?:called|named|name is|name's|names are)\s+(?:the\s+)?(\p{Lu}[\p{L}'\-]+)"#)

    /// The names a value is the name of (`calledPattern`).
    static func valueNames(_ text: String) -> [String] {
        let t = MemoryRules.straight(text), ns = t as NSString
        return calledPattern.matches(in: t, range: NSRange(location: 0, length: ns.length)).map {
            ns.substring(with: $0.range(at: 1)).trimmingCharacters(in: CharacterSet(charactersIn: "'-"))
        }.filter { $0.count >= 2 }
    }

    /// The other names a text holds: a word written with a capital, three letters or more, that is no common word,
    /// function word, role word, month or day ("Biscuit", "Ottoline", "Lindenfold").
    static func properNames(_ text: String) -> [String] {
        let t = MemoryRules.straight(text), ns = t as NSString
        var out: [String] = []
        for m in wordPattern.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
            let w = ns.substring(with: m.range)
            guard let first = w.first, first.isUppercase, w.count >= 3, w.allSatisfy(\.isLetter) else { continue }
            let low = w.lowercased()
            if commonWords.contains(low) || functionWords.contains(low) || roleWords.contains(MemoryRules.stem(low)) { continue }
            if w == w.uppercased() { continue }  // "OK", "BBQ"
            if !out.contains(w) { out.append(w) }
        }
        return out
    }

    /// What the person ticked under the second heading, checked against what the sheet listed: nil when an id is not
    /// one of them (then nothing is removed).
    static func ticked(_ ids: Set<String>, of listed: [ForgetMaybe]) -> ForgetTicked? {
        let known = Set(listed.map(\.id))
        guard ids.isSubset(of: known) else { return nil }
        var out = ForgetTicked()
        for id in ids.sorted() {
            if id.hasPrefix("turn:") { out.turns.insert(String(id.dropFirst(5))) }
            else if id.hasPrefix("fact:") { out.keys.append(String(id.dropFirst(5))) }
            else if id.hasPrefix("history:"), let n = Int(id.dropFirst(8)) { out.history.append(.int(Int64(n))) }
        }
        return out
    }

    /// The second heading's first group: the rows left (after the tied rows are gone, inside the plan's savepoint)
    /// that seem to say the same by its words (`needles.matches`, or the same words the person's way as one of
    /// `facts`; `states` for a Fix: the old value), oldest
    /// first. They are only offered: a row here goes when the person ticks it, or the group.
    func saysRows(_ needles: ForgetNeedles, facts: [String] = [], skipKeys: Set<String>,
                  states: ((String) -> Bool)? = nil) throws -> [ForgetMaybe] {
        guard !needles.isEmpty || !facts.isEmpty else { return [] }
        let says: (String) -> Bool = states ?? { t in needles.matches(t) || facts.contains { Self.sameWords(t, $0) } }
        let flagged = try flaggedTurns()
        func at(_ v: MemoryValue) -> Double { v.real ?? v.int.map(Double.init) ?? 0 }
        var out: [ForgetMaybe] = []
        for r in try read("SELECT turn_id, at, user_text, reply_text, reply_raw FROM turns ORDER BY at, id") {
            guard let id = r[0].text, r[2...4].contains(where: { says($0.text ?? "") }) else { continue }
            let shown = flagged.contains(Py.prefix(id, 80)) ? nil : [r[2].text, r[3].text].compactMap { $0 }.first { !$0.isEmpty } ?? ""
            out.append(ForgetMaybe(id: "turn:" + id, kind: .line, text: shown, at: at(r[1]), score: 1))
        }
        var keys = Set<String>()
        for r in try read("SELECT key, text, at FROM facts UNION ALL SELECT key, text, said_at FROM threads ORDER BY 3") {
            guard let key = r[0].text, !skipKeys.contains(key), !keys.contains(key), says(r[1].text ?? "") else { continue }
            keys.insert(key)
            out.append(ForgetMaybe(id: "fact:" + key, kind: .fact, text: r[1].text, at: at(r[2]), score: 1))
        }
        for r in try read("SELECT id, text, replaced_at FROM fact_history ORDER BY replaced_at, id") {
            guard let id = r[0].int, says(r[1].text ?? "") else { continue }
            out.append(ForgetMaybe(id: "history:\(id)", kind: .history, text: r[1].text, at: at(r[2]), score: 1))
        }
        return out
    }

    /// Whether `row` says `fact` in the same words, the person's way: the same words in the same order once who it is
    /// about is set aside ("her", "his", "their", "my", "our" one word; "he", "she", "they", "I", "we" another) and
    /// each word is taken by its stem ("walks", "walk"), case and end marks aside. Only for the first group: it
    /// orders and offers, it removes nothing.
    static func sameWords(_ row: String, _ fact: String) -> Bool {
        let owner: Set<String> = ["her", "his", "their", "my", "our"], subject: Set<String> = ["he", "she", "they", "i", "we"]
        func words(_ t: String) -> [String] {
            ForgetNeedles.personTokens(t).map { w in
                owner.contains(w) ? "<owner>" : subject.contains(w) ? "<subject>" : MemoryRules.stem(w)
            }
        }
        let a = words(row), b = words(fact)
        return !b.isEmpty && a == b
    }

    /// The second heading with its first group leading, in the group's order, and every other row after it as ranked.
    static func groupFirst(_ group: [ForgetMaybe], _ ranked: [ForgetMaybe]) -> [ForgetMaybe] {
        let ids = Set(group.map(\.id))
        return group + ranked.filter { !ids.contains($0.id) }
    }

    /// The rows left that may say what `needles` say (after the first heading's rows are gone, inside the plan's
    /// savepoint), nearest first. `skipKeys`: facts not to list (the fact itself, a Fix's new one). `accept`: a Fix
    /// lists only rows that still hold the old value and not the new one.
    func maybeRows(_ needles: ForgetNeedles, anchor: String, skipKeys: Set<String>,
                   accept: (@Sendable (LineTerms) -> Bool)? = nil) throws -> [ForgetMaybe] {
        guard !needles.isEmpty else { return [] }
        let flagged = try flaggedTurns()
        struct Row { let id: String; let kind: ForgetMaybe.Kind; let shown: String?; let at: Double; let texts: [String] }
        var rows: [Row] = []
        func at(_ v: MemoryValue) -> Double { v.real ?? v.int.map(Double.init) ?? 0 }
        for r in try read("SELECT turn_id, at, user_text, reply_text FROM turns ORDER BY at, id") {
            guard let id = r[0].text else { continue }
            let texts = [r[2].text ?? "", r[3].text ?? ""].filter { !$0.isEmpty }
            let shown = flagged.contains(Py.prefix(id, 80)) ? nil : texts.first ?? ""
            rows.append(Row(id: "turn:" + id, kind: .line, shown: shown, at: at(r[1]), texts: texts))
        }
        var keys = Set<String>()
        for r in try read("SELECT key, text, at FROM facts ORDER BY at, id") {
            guard let key = r[0].text, !skipKeys.contains(key) else { continue }
            keys.insert(key)
            rows.append(Row(id: "fact:" + key, kind: .fact, shown: r[1].text, at: at(r[2]), texts: [r[1].text ?? ""]))
        }
        for r in try read("SELECT key, text, said_at FROM threads ORDER BY said_at, id") {
            guard let key = r[0].text, !skipKeys.contains(key), !keys.contains(key) else { continue }
            rows.append(Row(id: "fact:" + key, kind: .fact, shown: r[1].text, at: at(r[2]), texts: [r[1].text ?? ""]))
        }
        for r in try read("SELECT id, text, replaced_at FROM fact_history ORDER BY replaced_at, id") {
            guard let id = r[0].int else { continue }
            rows.append(Row(id: "history:\(id)", kind: .history, shown: r[1].text, at: at(r[2]), texts: [r[1].text ?? ""]))
        }
        let ranker = nearRanker ?? WordNear(needles: needles, accept: accept)
        let hits = ranker.near(anchor, among: rows.map { MemoryNearRow(id: $0.id, texts: $0.texts) }, limit: rows.count)
        let byId = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return hits.compactMap { hit in
            byId[hit.id].map { ForgetMaybe(id: $0.id, kind: $0.kind, text: $0.shown, at: $0.at, score: hit.closeness) }
        }.sorted { ($0.score, -$0.at, $0.id) > ($1.score, -$1.at, $1.id) }
    }
}

/// Round 4: a Forget's or Fix's plan, and its tap, are worked out off the main actor; the sheet opens at once with a
/// progress row and fills when `done` runs (on the main actor). Cancel the task when the sheet goes.
public enum MemoryPlanLoad {
    @discardableResult
    public static func start<P: Sendable>(_ work: @escaping @Sendable () -> P,
                                          done: @escaping @MainActor @Sendable (P) -> Void) -> Task<Void, Never> {
        // Off the main actor, so off any task's TaskLocals (DeleteAllDuringLearnTests.noStemOffTheTurnsTask): the work
        // runs in the caches' epoch it started in, so a stem of their words made after a Delete All that lands meanwhile
        // is not kept, and the caches are emptied again after it if one did (MemoryRules.turnEpoch).
        let asked = MemoryRules.forgets
        return Task.detached(priority: .userInitiated) {
            let result = MemoryRules.$turnEpoch.withValue(asked) { work() }
            if MemoryRules.forgets != asked { MemoryRules.forgetCachedText() }
            if Task.isCancelled { return }
            await done(result)
        }
    }
}

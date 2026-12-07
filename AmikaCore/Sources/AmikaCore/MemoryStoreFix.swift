import Foundation

// Fix on the memory screen (docs/briefs/memory-see.md: "never the old"). fable-review-core's round on fe54d8b (MS-2):
// a fact said again in other words is filed as a fact of its own, so fixing one entry left the others stating the
// old value, and recall gave it. A Fix now changes every entry that states the old value for the same subject: the
// fixed fact takes their place, and they go, with the lines of talk that say it. The confirm shows them first.

/// What a Fix changes beyond the fact itself (MemoryStore.fixPlan): the other things she remembers that state the
/// old value, and the lines of talk that say it. The confirm shows each before the tap.
public struct FixPlan: Sendable, Equatable {
    public let key: String
    public let text: String
    /// Other things she remembers that state the old value: they go, the fixed fact says it from now on.
    public var facts: [String] = []
    /// The lines of talk that say the old value and go (a flagged turn's words: nil).
    public var lines: [ForgetPlan.Line] = []
    /// Whether it changes anything beyond the fact and its own words: then the confirm asks first.
    public var reachesBeyond: Bool { !facts.isEmpty || lines.contains { !$0.own } }
}

/// What the Fix confirm's tap did.
public enum FixOutcome: Sendable, Equatable {
    case fixed
    /// Nothing was changed: what it would change changed since the sheet (nil: nothing is held under it any more).
    case changed(FixPlan?)
}

extension MemoryStore {
    /// For the confirm, before anything changes: what a Fix of `key` to `text` takes beyond the fact. Worked out by the
    /// Fix itself inside a savepoint that is rolled back, so the tap changes nothing the confirm did not show. nil when
    /// she holds nothing under `key` or `text` is empty.
    public func fixPlan(key: String, text: String) throws -> FixPlan? {
        lock.lock(); defer { lock.unlock() }
        try write("SAVEPOINT fix_plan")
        defer { _ = try? write("ROLLBACK TO fix_plan"); _ = try? write("RELEASE fix_plan") }
        return try fixRows(key: key, typed: text, planning: true)?.plan
    }

    /// The Fix confirm's tap: the Fix only when what it changes is still what the person was shown.
    public func fix(key: String, text: String, shown: FixPlan) throws -> FixOutcome {
        lock.lock(); defer { lock.unlock() }
        let now = try fixPlan(key: key, text: text)
        guard let now, now == shown else { return .changed(now) }
        return try fix(key: key, text: text) ? .fixed : .changed(nil)
    }

    /// The other facts and turns that state the old value of the fact under `key` fixed to `text`: they say the old
    /// fact (ForgetNeedles, as at Forget), they hold a term of the old words the new ones drop ("4417" fixed to
    /// "5237": 4417), and none the new ones bring (a later line that already says the new value stays).
    func oldValue(key: String, newKey: String, old: String, new: String) throws -> (keys: [String], turns: Set<String>) {
        var needles = Self.forgetNeedles([old])
        needles.naming = try namingTerms()
        guard !needles.isEmpty else { return ([], []) }
        let oldTerms = Set(Self.terms(old).filter(\.content).map(\.term))
        let newTerms = Set(Self.terms(new).filter(\.content).map(\.term))
        let dropped = oldTerms.subtracting(newTerms), brought = newTerms.subtracting(oldTerms)
        guard !dropped.isEmpty else { return ([], []) }
        func states(_ text: String) -> Bool {
            guard needles.matches(text) else { return false }
            let line = Set(Self.terms(text).map(\.term))
            return !dropped.isDisjoint(with: line) && brought.isDisjoint(with: line)
        }
        var keys: [String] = []
        for row in try read("SELECT key, text FROM facts WHERE key != ? AND key != ? ORDER BY at, id", [.text(key), .text(newKey)]) {
            if let k = row[0].text, states(row[1].text ?? "") { keys.append(k) }
        }
        var turns = Set<String>()
        for row in try read("SELECT turn_id, user_text FROM turns") {
            if let id = row[0].text, states(row[1].text ?? "") { turns.insert(id) }
        }
        return (keys, turns)
    }

    /// The Fix itself, inside a transaction (`planning`: inside fixPlan's savepoint, rolled back; nobody hears of it).
    /// The old words leave every row as at Forget (history, the turns that held them, the take-back record), every
    /// other fact stating the old value goes, and the fact is written again under the key its new words give, with
    /// its kind, day and person, as the person's own ("person"). nil: nothing under `key`, or `typed` is empty.
    func fixRows(key: String, typed rawText: String, planning: Bool) throws -> (plan: FixPlan, changed: Bool)? {
        let typed = MemoryRules.oneLine(rawText)
        guard !typed.isEmpty, let row = try read("SELECT kind, text, event_on, person, at FROM facts WHERE key = ?", [.text(key)]).first
        else { return nil }
        if row[1].text == typed { return (FixPlan(key: key, text: rawText), false) }
        // F4: the key its new words give, as when the person says them again (a rule's key; fixed keys stay).
        let (newKey, text) = Self.fixedKey(key, old: row[1].text ?? "", new: typed)
        if row[1].text == text { return (FixPlan(key: key, text: rawText), false) }
        let at = clock()
        let words = [row[1].text ?? ""] + (try read("SELECT text FROM fact_history WHERE key = ?", [.text(key)])).compactMap { $0[0].text }
        let flagged = Set(try read("SELECT turn_id FROM flagged_turns").compactMap { $0[0].text })
        let own = Set(try read("SELECT turn_id FROM fact_source WHERE key = ?", [.text(key)]).compactMap { $0[0].text })
        let stating = try oldValue(key: key, newKey: newKey, old: row[1].text ?? "", new: text)
        var plan = FixPlan(key: key, text: rawText)
        func work() throws {
            try unrecorded {
                // the new words must not be taken for the old (a fix that only adds a word keeps the turn's other facts)
                // Only the old sentences go, not its single words: what the fix keeps is still true (review finding 4).
                let old = words.filter { Self.fold(text).contains(Self.fold($0)) == false }
                let thread = try read("SELECT text, said_at, event_on, state, asked_at, settled_at FROM threads WHERE key = ?",
                                      [.text(key)]).first
                let gone = try forgetRows(key: key, words: old, keywords: false, planning: planning,
                                          alsoTurns: stating.turns, alsoKeys: stating.keys)
                plan.facts = (gone.rows["facts"] ?? []).filter { $0[1].text != key && $0[1].text != newKey }.compactMap { $0[3].text }
                plan.lines = (gone.rows["turns"] ?? []).compactMap { row -> ForgetPlan.Line? in
                    guard let id = row[1].text else { return nil }
                    let at = row[2].real ?? row[2].int.map(Double.init) ?? 0
                    if flagged.contains(id) { return ForgetPlan.Line(id: id, at: at, text: nil, own: own.contains(id)) }
                    return ForgetPlan.Line(id: id, at: at, text: row[4].text ?? "", own: own.contains(id))
                }.sorted { $0.at < $1.at }
                // The day goes with the words: "Friday" fixed to "Sunday" is Sunday, counted from when it was first said.
                var eventOn = row[2]
                if row[2].text != nil, let said = row[4].real,
                   let day = MemoryRules.eventDay(text, said: self.day(said)) { eventOn = .text(day.iso) }
                // A fact already under the new key says the same words (the key is their stems): the fixed one takes its place.
                for k in Set([key, newKey]) { try write("DELETE FROM facts WHERE key = ?", [.text(k)]) }
                try write("INSERT INTO facts (key, kind, text, at, event_on, person, vec) VALUES (?, ?, ?, ?, ?, ?, NULL)",
                          [.text(newKey), row[0], .text(text), .real(at), eventOn, row[3]])
                // Her open question on it stays, in the new words and on the new day.
                if let thread {
                    for k in Set([key, newKey]) { try write("DELETE FROM threads WHERE key = ?", [.text(k)]) }
                    try write("INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
                              [.text(newKey), .text(text), thread[1], thread[2].text != nil ? eventOn : thread[2], thread[3], thread[4], thread[5]])
                }
                for k in Set([key, newKey]) { try write("DELETE FROM fact_source WHERE key = ?", [.text(k)]) }
                try write("INSERT INTO fact_source (key, turn_id, source) VALUES (?, ?, 'person')",
                          [.text(newKey), .text("fix:\(Int(at))")])
            }
        }
        if planning { try work() } else { try atomically { try work() } }
        return (plan, true)
    }
}

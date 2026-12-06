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

    /// How many of the person's turns went with it.
    public var turns: Int { rows["turns"]?.count ?? 0 }
}

/// One fact as the memory screen shows it: what she knows, when, and the words it came from (nil: not known).
public struct MemoryEntry: Sendable, Equatable, Identifiable {
    public enum Group: String, Sendable, CaseIterable {
        case toldHer, workedOut, people, comingUp
    }
    public var id: String { key }
    public let key: String
    public let kind: String
    public let text: String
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
    static let forgetSchema = """
        CREATE TABLE IF NOT EXISTS fact_source (key TEXT NOT NULL, turn_id TEXT NOT NULL, source TEXT NOT NULL,
            UNIQUE (key, turn_id));
        CREATE TABLE IF NOT EXISTS flagged_turns (turn_id TEXT PRIMARY KEY);
        CREATE TABLE IF NOT EXISTS forgotten_turns (turn_id TEXT PRIMARY KEY);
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
        ("facts", "id, key, kind, text, at, event_on, person, vec"),
        ("fact_history", "id, key, kind, text, at, replaced_at"),
        ("threads", "id, key, text, said_at, event_on, state, asked_at, settled_at"),
        ("turns", "id, turn_id, at, kind, user_text, reply_text, reply_raw"),
        ("fact_source", "key, turn_id, source"),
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
    /// CrisisScreen.pairWindow of the write): the "She learned" card. A fact only said again is not in it.
    public func keptBy(turnId: String) throws -> [MemoryEntry] {
        lock.lock(); defer { lock.unlock() }
        let keys = Set(try read("SELECT t.key FROM takeback t JOIN facts f ON f.key = t.key WHERE t.tbl = 'facts' AND t.turn_id = ? "
                                + "AND (t.existed = 0 OR t.text IS NOT f.text)", [.text(Py.prefix(turnId, 80))]).compactMap { $0[0].text })
        guard !keys.isEmpty else { return [] }
        return try entries().filter { keys.contains($0.key) }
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

    /// Forget on the screen: the fact under `key` and everything that holds its words goes, then the log is emptied.
    /// Returns what went (for Undo, in memory only), or nil when she holds nothing under `key`.
    @discardableResult
    public func forget(key: String) throws -> MemoryForgotten? {
        lock.lock(); defer { lock.unlock() }
        let held = try read("SELECT text FROM facts WHERE key = ? UNION ALL SELECT text FROM threads WHERE key = ?",
                            [.text(key), .text(key)])
        if held.isEmpty { return nil }
        let words = held.compactMap { $0[0].text }
            + (try read("SELECT text FROM fact_history WHERE key = ?", [.text(key)])).compactMap { $0[0].text }
        let out = try atomically { try unrecorded { try forgetRows(key: key, words: words) } }
        forgetWords()
        return out
    }

    /// Fix on the screen: the fact under `key` says `text` from now on. The old words are not kept beside the new
    /// ones: they leave every row as at Forget (history, the turns that held them, the take-back record), and the
    /// fact is written again under its key, with its kind, day and person, as the person's own ("person"). Recall
    /// gives the new words from the next message. Returns false when she holds nothing under `key` or `text` is empty.
    @discardableResult
    public func fix(key: String, text rawText: String) throws -> Bool {
        lock.lock(); defer { lock.unlock() }
        let text = MemoryRules.oneLine(rawText)
        guard !text.isEmpty, let row = try read("SELECT kind, text, event_on, person FROM facts WHERE key = ?", [.text(key)]).first
        else { return false }
        if row[1].text == text { return true }
        let at = clock()
        let words = [row[1].text ?? ""] + (try read("SELECT text FROM fact_history WHERE key = ?", [.text(key)])).compactMap { $0[0].text }
        try atomically { try unrecorded {
            // the new words must not be taken for the old (a fix that only adds a word keeps the turn's other facts)
            let old = words.filter { Self.fold(text).contains(Self.fold($0)) == false }
            _ = try forgetRows(key: key, words: old)
            try write("DELETE FROM facts WHERE key = ?", [.text(key)])
            try write("INSERT INTO facts (key, kind, text, at, event_on, person, vec) VALUES (?, ?, ?, ?, ?, ?, NULL)",
                      [.text(key), row[0], .text(text), .real(at), row[2], row[3]])
            try write("DELETE FROM fact_source WHERE key = ?", [.text(key)])
            try write("INSERT INTO fact_source (key, turn_id, source) VALUES (?, ?, 'person')",
                      [.text(key), .text("fix:\(Int(at))")])
        } }
        forgetWords()
        return true
    }

    /// "Forget that" (MemoryStore.forgetThread, `forgetsTranscript`): the turns that held the thread's words go, in
    /// its transaction, before its fact and history do. The log is emptied once that transaction commits.
    func forgetTurns(ofKey key: String, words: [String]) throws {
        _ = try forgetRows(key: key, words: words, turnsOnly: true)
    }

    /// Undo within the screen's 10 seconds: the rows go back as they were (their ids too).
    public func restore(_ forgotten: MemoryForgotten) throws {
        lock.lock(); defer { lock.unlock() }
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

    /// The words a forgotten fact leaves in another turn or fact: each sentence of it, and its whole words, compared
    /// with case ignored, white space folded and end marks dropped, on word boundaries. Only distinctive ones
    /// (`distinctive`): a short or common value never reaches a turn that is not one of the fact's source turns.
    static func forgetNeedles(_ words: [String]) -> [String] {
        var out: [String] = []
        for w in words {
            for p in MemoryRules.sentences(w) + [w] {
                let n = fold(p)
                if distinctive(n), !out.contains(n) { out.append(n) }
            }
        }
        return out
    }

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
    func forgetTurnIds(key: String, words: [String]) throws -> (source: Set<String>, mentions: Set<String>) {
        var source = Set(try read("SELECT turn_id FROM fact_source WHERE key = ?", [.text(key)]).compactMap { $0[0].text })
        source.formUnion(try read("SELECT turn_id FROM takeback WHERE key = ? AND tbl IN ('facts', 'threads') AND turn_id IS NOT NULL",
                                  [.text(key)]).compactMap { $0[0].text })
        var mentions = Set<String>()
        let needles = Self.forgetNeedles(words)
        if !needles.isEmpty {
            for row in try read("SELECT turn_id, user_text, reply_text, reply_raw FROM turns") {
                guard let id = row[0].text, !source.contains(id) else { continue }
                if row[1...3].contains(where: { Self.holds($0.text ?? "", needles) }) { mentions.insert(id) }
            }
        }
        // a source turn id that names no kept turn is not counted as a line of talk
        return (source, mentions)
    }

    /// For the confirm, before anything is deleted: how many lines of talk beyond the fact's own turns go with it.
    public func forgetPreview(key: String) throws -> Int {
        lock.lock(); defer { lock.unlock() }
        let words = try read("SELECT text FROM facts WHERE key = ? UNION ALL SELECT text FROM threads WHERE key = ? "
                             + "UNION ALL SELECT text FROM fact_history WHERE key = ?", [.text(key), .text(key), .text(key)])
            .compactMap { $0[0].text }
        return try forgetTurnIds(key: key, words: words).mentions.count
    }

    /// Inside a transaction, with nothing recorded: removes and returns the rows. `turnsOnly`: the turns (and the
    /// sources pointing at them) only; the fact, thread and history are forgetThread's own to delete.
    private func forgetRows(key: String, words: [String], turnsOnly: Bool = false) throws -> MemoryForgotten {
        let needles = Self.forgetNeedles(words)
        var rows: [String: [[MemoryValue]]] = [:]
        func take(_ table: String, _ condition: String, _ params: [MemoryValue]) throws {
            let columns = MemoryStore.forgetColumns.first { $0.table == table }!.columns
            let found = try read("SELECT \(columns) FROM \(table) WHERE \(condition)", params)
            guard !found.isEmpty else { return }
            rows[table, default: []] += found
            try write("DELETE FROM \(table) WHERE \(condition)", params)
        }
        // The turns it came from (by id), and the other turns that mention its distinctive words.
        let found = try forgetTurnIds(key: key, words: words)
        let turnIds = found.source.union(found.mentions)
        let ids = turnIds.sorted()
        for id in ids {
            try write("INSERT OR IGNORE INTO forgotten_turns (turn_id) VALUES (?)", [.text(id)])
            try take("turns", "turn_id = ?", [.text(id)])
            try write("DELETE FROM owed WHERE turn_id = ?", [.text(id)])
            try write("DELETE FROM takeback WHERE turn_id = ?", [.text(id)])
        }
        try take("fact_source", "key = ?", [.text(key)])
        if !turnsOnly {
            try take("facts", "key = ?", [.text(key)])
            try take("fact_history", "key = ?", [.text(key)])
            try take("threads", "key = ?", [.text(key)])
            // Another fact, thread or history row that holds its words goes too (with its sources).
            if !needles.isEmpty {
                for (table, column) in [("facts", "text"), ("fact_history", "text"), ("threads", "text")] {
                    for row in try read("SELECT id, key, \(column) FROM \(table)") where Self.holds(row[2].text ?? "", needles) {
                        try take(table, "id = ?", [row[0]])
                        if table != "fact_history", let other = row[1].text { try take("fact_source", "key = ?", [.text(other)]) }
                    }
                }
            }
            try write("DELETE FROM takeback WHERE key = ? AND tbl IN ('facts', 'threads')", [.text(key)])
        }
        // What the take-back record still holds of these words (a "before" row of another write) goes too.
        if !needles.isEmpty {
            for row in try read("SELECT rowid, text FROM takeback WHERE text IS NOT NULL") where Self.holds(row[1].text ?? "", needles) {
                try write("DELETE FROM takeback WHERE rowid = ?", [row[0]])
            }
        }
        forgetOwed = true
        return MemoryForgotten(key: key, turnIds: ids, rows: rows)
    }

    /// After the outermost transaction that forgot something has committed: every page of the log goes into the file
    /// (secure_delete has zeroed the deleted cells) and the log is cut to nothing. Busy (another connection reading):
    /// tried again after the next write. Returns whether the log was emptied.
    @discardableResult
    func settleForget() -> Bool {
        guard forgetOwed else { return true }
        guard let result = try? read("PRAGMA wal_checkpoint(TRUNCATE)").first, (result.first?.int ?? 1) == 0 else { return false }
        forgetOwed = false
        return true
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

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

/// The words of a forgotten fact, as other lines are matched against them: a line goes when it holds one of the
/// distinctive sentences, or the distinctive words of one of its texts (two of them, or the one when it has one).
public struct ForgetNeedles: Sendable, Equatable {
    var phrases: [String] = []
    var groups: [[String]] = []

    public var isEmpty: Bool { phrases.isEmpty && groups.isEmpty }

    public func matches(_ text: String) -> Bool {
        if isEmpty || text.isEmpty { return false }
        if MemoryStore.holds(text, phrases) { return true }
        guard !groups.isEmpty else { return false }
        let words = Set(MemoryStore.fold(text).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
        return groups.contains { group in group.filter(words.contains).count >= min(2, group.count) }
    }
}

/// Who hears of a Forget once it has committed (the app: Chat's cache, the Watch's lines, a booked line). One per
/// store; the call comes after the outermost transaction, under the store's lock, so it must only hand work off.
final class ForgetListeners: @unchecked Sendable {
    static let shared = ForgetListeners()
    private let lock = NSLock()
    private struct Entry { weak var store: MemoryStore?; var handler: (@Sendable (MemoryForgotten) -> Void)?; var pending: [MemoryForgotten] }
    private var entries: [ObjectIdentifier: Entry] = [:]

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
    /// memory-see's tables, outside `tables` (and the parity dump): ids and keys only, never the person's words. They
    /// travel in Keep her memory's file and come back with it (importForget).
    public static let forgetTables = ["fact_source", "flagged_turns", "forgotten_turns"]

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
        // Undo puts these back too: a turn's crisis take-back record and its owed mark (review finding 5).
        ("takeback", "wid, written_at, turn_id, source, recorded_at, tbl, key, existed, rid, kind, text, at, event_on, "
            + "person, vec, state, asked_at, settled_at"),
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
        guard !text.isEmpty, let row = try read("SELECT kind, text, event_on, person, at FROM facts WHERE key = ?", [.text(key)]).first
        else { return false }
        if row[1].text == text { return true }
        let at = clock()
        let words = [row[1].text ?? ""] + (try read("SELECT text FROM fact_history WHERE key = ?", [.text(key)])).compactMap { $0[0].text }
        try atomically { try unrecorded {
            // the new words must not be taken for the old (a fix that only adds a word keeps the turn's other facts)
            // Only the old sentences go, not its single words: what the fix keeps is still true (review finding 4).
            let old = words.filter { Self.fold(text).contains(Self.fold($0)) == false }
            let thread = try read("SELECT text, said_at, event_on, state, asked_at, settled_at FROM threads WHERE key = ?",
                                  [.text(key)]).first
            _ = try forgetRows(key: key, words: old, keywords: false)
            // The day goes with the words: "Friday" fixed to "Sunday" is Sunday, counted from when it was first said.
            var eventOn = row[2]
            if row[2].text != nil, let said = row[4].real,
               let day = MemoryRules.eventDay(text, said: self.day(said)) { eventOn = .text(day.iso) }
            try write("DELETE FROM facts WHERE key = ?", [.text(key)])
            try write("INSERT INTO facts (key, kind, text, at, event_on, person, vec) VALUES (?, ?, ?, ?, ?, ?, NULL)",
                      [.text(key), row[0], .text(text), .real(at), eventOn, row[3]])
            // Her open question on it stays, in the new words and on the new day.
            if let thread {
                try write("DELETE FROM threads WHERE key = ?", [.text(key)])
                try write("INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
                          [.text(key), .text(text), thread[1], thread[2].text != nil ? eventOn : thread[2], thread[3], thread[4], thread[5]])
            }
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

    /// What a forgotten fact leaves in another turn or fact (ForgetNeedles): each distinctive sentence of it, and
    /// its distinctive words. Only distinctive ones (`distinctive`): a short or common value never reaches a turn
    /// that is not one of the fact's source turns.
    static func forgetNeedles(_ words: [String], keywords withWords: Bool = true) -> ForgetNeedles {
        var out = ForgetNeedles()
        for w in words {
            for p in MemoryRules.sentences(w) + [w] {
                let n = fold(p)
                if distinctive(n), !out.phrases.contains(n) { out.phrases.append(n) }
            }
            let keys = withWords ? keywords(w) : []
            if !keys.isEmpty, !out.groups.contains(keys) { out.groups.append(keys) }
        }
        return out
    }

    /// A text's distinctive single words: five letters or more, all letters, not common (the lead's rule for one
    /// word). `He said: "..."` and "X is his cousin." wrappers leave nothing of their own.
    static func keywords(_ text: String) -> [String] {
        var out: [String] = []
        for w in fold(text).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        where w.count >= 5 && w.allSatisfy(\.isLetter) && !commonWords.contains(w) && !out.contains(w) {
            out.append(w)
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
    func forgetTurnIds(key: String, words: [String], keywords: Bool = true) throws -> (source: Set<String>, mentions: Set<String>) {
        var source = Set(try read("SELECT turn_id FROM fact_source WHERE key = ?", [.text(key)]).compactMap { $0[0].text })
        source.formUnion(try read("SELECT turn_id FROM takeback WHERE key = ? AND tbl IN ('facts', 'threads') AND turn_id IS NOT NULL",
                                  [.text(key)]).compactMap { $0[0].text })
        var mentions = Set<String>()
        let needles = Self.forgetNeedles(words, keywords: keywords)
        if !needles.isEmpty {
            for row in try read("SELECT turn_id, user_text, reply_text, reply_raw FROM turns") {
                guard let id = row[0].text, !source.contains(id) else { continue }
                if row[1...3].contains(where: { needles.matches($0.text ?? "") }) { mentions.insert(id) }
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
    private func forgetRows(key: String, words: [String], turnsOnly: Bool = false, keywords: Bool = true) throws -> MemoryForgotten {
        let needles = Self.forgetNeedles(words, keywords: keywords)
        var rows: [String: [[MemoryValue]]] = [:]
        func take(_ table: String, _ condition: String, _ params: [MemoryValue]) throws {
            let columns = MemoryStore.forgetColumns.first { $0.table == table }!.columns
            let found = try read("SELECT \(columns) FROM \(table) WHERE \(condition)", params)
            guard !found.isEmpty else { return }
            rows[table, default: []] += found
            try write("DELETE FROM \(table) WHERE \(condition)", params)
        }
        // The turns it came from (by id), and the other turns that mention its distinctive words.
        let found = try forgetTurnIds(key: key, words: words, keywords: keywords)
        let turnIds = found.source.union(found.mentions)
        let ids = turnIds.sorted()
        for id in ids {
            try write("INSERT OR IGNORE INTO forgotten_turns (turn_id) VALUES (?)", [.text(id)])
            try take("turns", "turn_id = ?", [.text(id)])
            try take("owed", "turn_id = ?", [.text(id)])
            try take("takeback", "turn_id = ?", [.text(id)])
        }
        // The person's own words in the turns that went: a fact or thread that copies a sentence of them goes too,
        // whichever fact it is filed under (review finding 2: a second fact from the same turn).
        var copies = ForgetNeedles()
        for row in rows["turns"] ?? [] {
            for p in MemoryRules.sentences(row[4].text ?? "") where Self.distinctive(Self.fold(p)) {
                copies.phrases.append(Self.fold(p))
            }
        }
        try take("fact_source", "key = ?", [.text(key)])
        if !turnsOnly {
            try take("facts", "key = ?", [.text(key)])
            try take("fact_history", "key = ?", [.text(key)])
            try take("threads", "key = ?", [.text(key)])
            // Another fact, thread or history row that holds its words goes too (with its sources).
            if !needles.isEmpty || !copies.isEmpty {
                for (table, column) in [("facts", "text"), ("fact_history", "text"), ("threads", "text")] {
                    for row in try read("SELECT id, key, \(column) FROM \(table)")
                    where needles.matches(row[2].text ?? "") || copies.matches(row[2].text ?? "") {
                        try take(table, "id = ?", [row[0]])
                        if table != "fact_history", let other = row[1].text { try take("fact_source", "key = ?", [.text(other)]) }
                    }
                }
            }
            try take("takeback", "key = ? AND tbl IN ('facts', 'threads')", [.text(key)])
        }
        // What the take-back record still holds of these words (a "before" row of another write) goes too.
        if !needles.isEmpty {
            for row in try read("SELECT rowid, text FROM takeback WHERE text IS NOT NULL") where needles.matches(row[1].text ?? "") {
                try take("takeback", "rowid = ?", [row[0]])
            }
        }
        forgetOwed = true
        var out = MemoryForgotten(key: key, turnIds: ids, rows: rows)
        out.needles = needles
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

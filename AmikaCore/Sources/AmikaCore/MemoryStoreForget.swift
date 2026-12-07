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
    /// One text of the fact: its content terms, and which of them are distinctive.
    struct Group: Sendable, Equatable {
        var words: [String]
        var marked: Set<String>
    }
    var phrases: [String] = []
    var groups: [Group] = []
    /// Terms that only name someone: the people she knows of and the role words ("cousin", "dog").
    var naming: Set<String> = []

    public var isEmpty: Bool { phrases.isEmpty && groups.isEmpty }

    public func matches(_ text: String) -> Bool {
        if isEmpty || text.isEmpty { return false }
        if MemoryStore.holds(text, phrases) { return true }
        guard !groups.isEmpty else { return false }
        let line = Set(MemoryStore.terms(text).map(\.term))
        return groups.contains { group in
            let hits = group.words.filter { MemoryStore.shares($0, line) }
            if hits.contains(where: MemoryStore.saysAlone) { return true }
            // one term alone: a distinctive word, a time or a day; a bare number of two digits never ("38")
            if group.words.count == 1 { return hits.count == 1 && group.marked.contains(hits[0]) && !hits[0].allSatisfy(\.isNumber) }
            guard hits.count >= 2, hits.contains(where: group.marked.contains) else { return false }
            // name and role only: naming them, not saying the fact (MS-3), unless that is all the fact says
            return group.words.allSatisfy(naming.contains) || hits.contains { !naming.contains($0) }
        }
    }

    /// The distinctive term of the fact that `text` holds (it may only mention it: such a fact stays, and the
    /// confirm says so): a name, a thing, a number, a time or a day.
    public func names(_ text: String) -> String? {
        let line = Set(MemoryStore.terms(text).map(\.term))
        for group in groups { if let w = group.words.first(where: { group.marked.contains($0) && MemoryStore.shares($0, line) }) { return w } }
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
    /// first when it does.
    public var reachesBeyond: Bool { lines.contains { !$0.own } || !facts.isEmpty }
    /// Other things she remembers that go with it: they copy the words of the same turn.
    public var facts: [String] = []
    /// Other things she remembers that mention it and stay.
    public var staying: [String] = []
    /// The word they mention it by, as written in the first of them ("Ottoline").
    public var name: String?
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
    /// CrisisScreen.pairWindow of the write): the "She learned" card. A fact only said again is not in it.
    public func keptBy(turnId: String) throws -> [MemoryEntry] {
        lock.lock(); defer { lock.unlock() }
        // nothing from a flagged turn (either half of a flagged pair) is offered (MS-4)
        if try flaggedTurns().contains(Py.prefix(turnId, 80)) { return [] }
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
        guard let words = try forgetWords(key: key) else { return nil }
        let out = try atomically { try unrecorded { try forgetRows(key: key, words: words) } }
        forgetWords()
        return out
    }

    /// The confirm's tap: Forget of `key` only when what it removes is still what the person was shown (`shown`, from
    /// forgetPlan). The plan is worked out again under the same lock as the Forget, so a learn call landing between
    /// the sheet and the tap, a second Forget or Delete All cannot make the tap remove anything unshown: then nothing
    /// is removed and the new plan comes back to show (nil: she holds nothing under it any more).
    public func forget(key: String, shown: ForgetPlan) throws -> ForgetOutcome {
        lock.lock(); defer { lock.unlock() }
        let now = try forgetPlan(key: key)
        guard let now, now == shown else { return .changed(now) }
        guard let gone = try forget(key: key) else { return .changed(nil) }
        return .forgotten(gone)
    }

    /// Fix on the screen: the fact under `key` says `text` from now on, and so does every other thing she remembers
    /// that states its old value (MemoryStoreFix.swift). Returns false when she holds nothing under `key` or `text`
    /// is empty.
    @discardableResult
    public func fix(key: String, text rawText: String) throws -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let done = try fixRows(key: key, typed: rawText, planning: false) else { return false }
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
            let lead = ["He asked you to remember", "He said"].first { old.hasPrefix($0 + ": \"") }
            guard let lead else { return (key, new) }
            var said = Py.strip(new)
            if said.count >= 2, said.hasPrefix("\""), said.hasSuffix("\"") { said = String(said.dropFirst().dropLast()) }
            text = MemoryRules.oneLine("\(lead): \"\(Py.capFirst(said))\"")
        }
        guard let words = MemoryRules.keptWords.fullmatch(text)?.group(1) else { return (key, new) }
        // What she was asked to remember is filed as diet or not by its words, as the rule does.
        var kind = prefix
        if text.hasPrefix("He asked you to remember"), prefix == "asked" || prefix == "diet" {
            kind = MemoryRules.isDiet(words) ? "diet" : "asked"
        }
        return (MemoryRules.keyFor(words, kind), text)
    }

    /// "Forget that" (MemoryStore.forgetThread, `forgetsTranscript`): the turns that held the thread's words go, in
    /// its transaction, before its fact and history do. The log is emptied once that transaction commits.
    func forgetTurns(ofKey key: String, words: [String]) throws {
        _ = try forgetRows(key: key, words: words, turnsOnly: true)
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
            if withWords, let g = group(w), !g.marked.isEmpty, !out.groups.contains(g) { out.groups.append(g) }
        }
        return out
    }

    /// One text's content terms (not function words: `functionWords`) and its distinctive ones.
    static func group(_ text: String) -> ForgetNeedles.Group? {
        var content: [String] = [], marked = Set<String>()
        for t in terms(text) where t.content {
            if !content.contains(t.term) { content.append(t.term) }
            if t.marked { marked.insert(t.term) }
        }
        guard !content.isEmpty else { return nil }
        return ForgetNeedles.Group(words: content, marked: marked)
    }

    /// A text's words, folded, split at every mark ("I'm" is "i" and "m").
    static func words(_ text: String) -> [String] {
        fold(text).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
    }

    /// One term of a text: a word's stem, a number, a time ("t:6:17") or a day of a month ("d:6-13"); `surface` is how
    /// the text writes it.
    struct Term: Equatable {
        let term: String
        let surface: String
        let content: Bool
        let marked: Bool
    }

    /// A text's terms, in order: each word (function words are not content), then each time and each day it names.
    static func terms(_ text: String) -> [Term] {
        let straight = MemoryRules.straight(text)
        var out: [Term] = []
        for raw in straight.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            let surface = String(raw), w = surface.lowercased()
            if w.allSatisfy(\.isNumber) {
                out.append(Term(term: w, surface: surface, content: true, marked: w.count >= 2))
            } else if let digits = ordinal(w) {
                out.append(Term(term: digits, surface: surface, content: true, marked: digits.count >= 2))
            } else if w.contains(where: \.isNumber) {
                out.append(Term(term: w, surface: surface, content: true, marked: w.count >= 3))
            } else {
                let marked = w.count >= 5 && !commonWords.contains(w)
                out.append(Term(term: MemoryRules.stem(w), surface: surface, content: !functionWords.contains(w), marked: marked))
            }
        }
        let ns = straight as NSString
        for m in timePattern.matches(in: straight, range: NSRange(location: 0, length: ns.length)) {
            let h = Int(ns.substring(with: m.range(at: 1))) ?? 0
            out.append(Term(term: "t:\(h):\(ns.substring(with: m.range(at: 2)))", surface: ns.substring(with: m.range),
                            content: true, marked: true))
        }
        for (pattern, monthAt, dayAt) in datePatterns {
            for m in pattern.matches(in: straight, range: NSRange(location: 0, length: ns.length)) {
                let name = ns.substring(with: m.range(at: monthAt)).lowercased().prefix(3)
                guard let month = MemoryRules.months.firstIndex(where: { $0.hasPrefix(name) }),
                      let day = Int(ns.substring(with: m.range(at: dayAt))), (1...31).contains(day) else { continue }
                out.append(Term(term: "d:\(month + 1)-\(day)", surface: ns.substring(with: m.range), content: true, marked: true))
            }
        }
        return out
    }

    /// "13th" is 13; nil for any other word.
    static func ordinal(_ w: String) -> String? {
        for suffix in ["st", "nd", "rd", "th"] where w.hasSuffix(suffix) {
            let digits = String(w.dropLast(2))
            if !digits.isEmpty, digits.allSatisfy(\.isNumber) { return digits }
        }
        return nil
    }

    static let timePattern = try! NSRegularExpression(pattern: #"\b(\d{1,2})[:.](\d{2})\b"#)
    private static let month = #"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"#
    static let datePatterns: [(NSRegularExpression, Int, Int)] = [
        (try! NSRegularExpression(pattern: #"\b"# + month + #"\.?\s+(?:the\s+)?(\d{1,2})(?:st|nd|rd|th)?\b"#, options: .caseInsensitive), 1, 2),
        (try! NSRegularExpression(pattern: #"\b(?:the\s+)?(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?"# + month + #"\b"#, options: .caseInsensitive), 2, 1),
    ]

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
    func forgetTurnIds(key: String, words: [String], keywords: Bool = true) throws -> (source: Set<String>, mentions: Set<String>) {
        var source = Set(try read("SELECT turn_id FROM fact_source WHERE key = ?", [.text(key)]).compactMap { $0[0].text })
        source.formUnion(try read("SELECT turn_id FROM takeback WHERE key = ? AND tbl IN ('facts', 'threads') AND turn_id IS NOT NULL",
                                  [.text(key)]).compactMap { $0[0].text })
        var mentions = Set<String>()
        var needles = Self.forgetNeedles(words, keywords: keywords)
        needles.naming = try namingTerms()
        if !needles.isEmpty {
            for row in try read("SELECT turn_id, user_text, reply_text, reply_raw FROM turns") {
                guard let id = row[0].text, !source.contains(id) else { continue }
                if row[1...3].contains(where: { needles.matches($0.text ?? "") }) { mentions.insert(id) }
            }
        }
        // a source turn id that names no kept turn is not counted as a line of talk
        return (source, mentions)
    }

    /// For the confirm, before anything is deleted: how many lines of talk go with it (`forgetPlan`).
    public func forgetPreview(key: String) throws -> Int { try forgetPlan(key: key)?.lines.count ?? 0 }

    /// For the confirm, before anything is deleted: everything a Forget of `key` would remove beyond the fact itself,
    /// and what stays that mentions it. Worked out by the Forget itself, inside a savepoint that is rolled back, so it
    /// is what the tap removes: nothing goes that the confirm did not show first. nil when she holds nothing under it.
    public func forgetPlan(key: String) throws -> ForgetPlan? {
        lock.lock(); defer { lock.unlock() }
        guard let words = try forgetWords(key: key) else { return nil }
        let own = try forgetTurnIds(key: key, words: words).source
        try write("SAVEPOINT forget_plan")
        defer { _ = try? write("ROLLBACK TO forget_plan"); _ = try? write("RELEASE forget_plan") }
        let gone = try unrecorded { try forgetRows(key: key, words: words, planning: true) }
        let flagged = Set(try read("SELECT turn_id FROM flagged_turns").compactMap { $0[0].text })
        var plan = ForgetPlan(needles: gone.needles)
        plan.lines = (gone.rows["turns"] ?? []).compactMap { row -> ForgetPlan.Line? in
            guard let id = row[1].text else { return nil }
            let at = row[2].real ?? row[2].int.map(Double.init) ?? 0
            // a flagged turn's words are shown nowhere, here too: the line is named, not quoted
            if flagged.contains(id) { return ForgetPlan.Line(id: id, at: at, text: nil, own: own.contains(id)) }
            let text = [row[4], row[5]].compactMap { $0.text }.first { !$0.isEmpty } ?? ""
            return ForgetPlan.Line(id: id, at: at, text: text, own: own.contains(id))
        }.sorted { $0.at < $1.at }
        plan.facts = (gone.rows["facts"] ?? []).filter { $0[1].text != key }.compactMap { $0[3].text }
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

    /// Inside a transaction, with nothing recorded: removes and returns the rows. `turnsOnly`: the turns (and the
    /// sources pointing at them) only; the fact, thread and history are forgetThread's own to delete.
    /// `planning`: inside forgetPlan's savepoint, which is rolled back; nobody hears of it and the log owes nothing.
    func forgetRows(key: String, words: [String], turnsOnly: Bool = false, keywords: Bool = true,
                    planning: Bool = false, alsoTurns: Set<String> = [], alsoKeys: [String] = []) throws -> MemoryForgotten {
        var needles = Self.forgetNeedles(words, keywords: keywords)
        needles.naming = try namingTerms()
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
        if !turnsOnly {
            try take("facts", "key = ?", [.text(key)])
            try take("fact_history", "key = ?", [.text(key)])
            try take("threads", "key = ?", [.text(key)])
            // Fix: the other facts that state the old value go; the fixed one says it from now on (MS-2).
            for other in alsoKeys where other != key {
                for table in ["facts", "fact_history", "threads", "fact_source"] { try take(table, "key = ?", [.text(other)]) }
                try take("takeback", "key = ? AND tbl IN ('facts', 'threads')", [.text(other)])
            }
            // A fact filed again from a line that says it (the same fact in other words, under another key): every
            // source it has is a turn going now, and its words say the fact. It goes with its thread and history.
            let going = Set(ids)
            if !needles.isEmpty {
                for row in try read("SELECT key, text FROM facts WHERE key != ?", [.text(key)]) {
                    guard let other = row[0].text, needles.matches(row[1].text ?? "") else { continue }
                    let its = try read("SELECT turn_id FROM fact_source WHERE key = ?", [.text(other)]).compactMap { $0[0].text }
                    // no source recorded (kept before sources were) is no turn that stays
                    guard Set(its).isSubset(of: going) else { continue }
                    for table in ["facts", "fact_history", "threads", "fact_source"] { try take(table, "key = ?", [.text(other)]) }
                    try take("takeback", "key = ? AND tbl IN ('facts', 'threads')", [.text(other)])
                }
            }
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
            if !needles.isEmpty {
                for row in try read("SELECT id, text FROM fact_history") where needles.matches(row[1].text ?? "") {
                    try take("fact_history", "id = ?", [row[0]])
                }
            }
        }
        // What the take-back record still holds of these words (a "before" row of another write) goes too.
        if !needles.isEmpty {
            for row in try read("SELECT rowid, text FROM takeback WHERE text IS NOT NULL") where needles.matches(row[1].text ?? "") {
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

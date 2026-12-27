import Foundation

// Her memory on the iPhone: a port of amika-brain/amika_brain/memory.py `MemoryStore`, on the same SQLite schema, so
// what the Mac's brain keeps and what the iPhone keeps are one format (and the Mac's file can be imported once).
// Recall and filing make no model call. Recall by meaning (embeddings) is not ported: it is off by default in the
// Python (config.py `embed`), and the bars run without it. The learn call's prompt and parser are in
// MemoryLearnCall.swift; the call itself goes through the phone's mind.
//
// Every method does what the Python method of the same name does, row for row: MemoryParityTests replays every call
// the brain's memory tests and the week, follow-up and memory-long evals make (tools/memory_vectors.py records them)
// and checks the rows after each call and what recall returns.

/// One exchange she kept (memory.py `StoredTurn`).
public struct MemoryTurn: Equatable, Sendable {
    public var turnId: String
    public var at: Double
    public var kind: String
    public var userText: String
    public var replyText: String
    public var replyRaw: String
}

/// What she knows of his life, one line (memory.py `Fact`).
public struct MemoryFact: Equatable, Sendable {
    public var key: String
    public var kind: String
    public var text: String
    public var at: Double
    public var eventOn: String?
    public var person: String?
}

/// A closed window of a fact (memory.py `Window`): words true from `validFrom` until `validUntil`, and why they closed.
public struct MemoryWindow: Equatable, Sendable {
    public var text: String
    public var validFrom: Double
    public var validUntil: Double
    public var why: String
}

/// Why she remembers a fact (memory.py `FactWhy`; the memory screen's "Why do you remember this?"): the turn their words
/// came from (`turn`: their words in it, while it is still kept), when they became true and when they last said them, how
/// often they said them and she used them, how sure she is, and the windows the same fact had before.
public struct MemoryFactWhy: Equatable, Sendable {
    public var key: String
    public var kind: String
    public var text: String
    public var saidAt: Double
    public var validFrom: Double
    public var turnId: String?
    public var turn: String?
    public var seen: Int
    public var used: Int
    public var usedAt: Double?
    public var sure: String
    public var eventOn: String?
    public var before: [MemoryWindow]
}

/// What the nightly pass did (memory.py `Nightly`, `MemoryStore.nightly`).
public struct MemoryNightly: Equatable, Sendable {
    /// Follow-ups older than `MemoryRules.followUpDays` closed.
    public var expired: Int
    /// What her mind drew of where they lived or worked before they changed it, closed.
    public var settled: Int
    /// Duplicates folded into the fact they repeat.
    public var merged: Int
    /// Promise marks whose turn is gone, dropped.
    public var marks: Int
}

/// Something she said she would do (memory.py `Promise`), read from her recorded reply: it lasts as long as that turn
/// is kept and `MemoryRules.promiseDays` at most, so Forget, Delete All and a barge-in remove it with the turn (Undo
/// brings it back); after words of crisis she raises none (`duePromise`). Only what became of it is stored
/// (promise_marks: ids, never her words).
public struct MemoryPromise: Hashable, Sendable {
    public var turnId: String
    /// Which promise of that reply, from 0.
    public var n: Int
    /// Her sentence.
    public var text: String
    public var saidAt: Double
    /// open | raised | done
    public var state: String
    /// When it was raised or done.
    public var at: Double?
}

/// Something he said a friend would ask about later (memory.py `Thread`).
public struct MemoryThread: Equatable, Sendable {
    public var key: String
    public var text: String
    public var saidAt: Double
    public var eventOn: String?
    public var state: String
    public var askedAt: Double?
    public var settledAt: Double?
}

/// A row meaning proposes for recall (docs/MEANING.md, the wiring): its fact key and its closeness to the ask.
public struct MemoryProposal: Equatable, Sendable {
    public let key: String
    public let closeness: Float
    public init(key: String, closeness: Float) { (self.key, self.closeness) = (key, closeness) }

    /// At most this many proposed rows are taken beyond the rows words chose (docs/MEANING.md: K = 3, measured).
    public static let most = 3
}

/// What recall gives her context for one message (memory.py `Recall`).
public struct MemoryRecall: Equatable, Sendable {
    public var facts: [String]
    public var moments: [String]
    public var followUp: String
    /// One fact she is unsure of, to check lightly instead of stating it (`MemoryRules.checkLine`), or "".
    public var check: String

    /// Her whole answer, when it is what she knows and nothing else (`MemoryKnows.spoken`): her mind is not asked.
    public var say: [String]

    public init(facts: [String] = [], moments: [String] = [], followUp: String = "", check: String = "", say: [String] = []) {
        self.say = say
        self.facts = facts
        self.moments = moments
        self.followUp = followUp
        self.check = check
    }

    /// The lines that go into her context; empty when she remembers nothing that fits.
    public func block() -> String {
        var lines: [String] = []
        if !facts.isEmpty {
            lines.append("What you remember about him:")
            lines += facts.map { "- \($0)" }
        }
        if !moments.isEmpty {
            lines.append("Earlier conversations this reminds you of:")
            lines += moments.map { "- \($0)" }
        }
        if !followUp.isEmpty { lines.append(followUp) }
        if !check.isEmpty { lines.append(check) }
        return lines.joined(separator: "\n")
    }
}

/// A JSON value as the learn call (or a test) gives it: what `learnInferred` reads.
public enum MemoryJSON: Equatable, Sendable, Decodable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([MemoryJSON])
    case object([String: MemoryJSON])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let d = try? c.decode(Double.self) { self = .number(d) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([MemoryJSON].self) { self = .array(a) }
        else { self = .object(try c.decode([String: MemoryJSON].self)) }
    }

    var string: String? { if case .string(let s) = self { return s }; return nil }
}

/// A dict that keeps the order keys were first given in (as Python's).
struct OrderedMap<Value> {
    private(set) var keys: [String] = []
    private var values: [String: Value] = [:]

    subscript(key: String) -> Value? {
        get { values[key] }
        set {
            if let newValue {
                if values.updateValue(newValue, forKey: key) == nil { keys.append(key) }
            } else if values.removeValue(forKey: key) != nil {
                keys.removeAll { $0 == key }
            }
        }
    }

    var items: [(String, Value)] { keys.map { ($0, values[$0]!) } }
    var isEmpty: Bool { keys.isEmpty }
    func contains(_ key: String) -> Bool { values[key] != nil }
}

public final class MemoryStore: @unchecked Sendable {
    static let schema = """
        CREATE TABLE IF NOT EXISTS turns (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            turn_id TEXT NOT NULL,
            at REAL NOT NULL,
            kind TEXT NOT NULL DEFAULT 'talk',
            user_text TEXT NOT NULL,
            reply_text TEXT NOT NULL,
            reply_raw TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS facts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            key TEXT NOT NULL UNIQUE,
            kind TEXT NOT NULL,
            text TEXT NOT NULL,
            at REAL NOT NULL
        );
        CREATE TABLE IF NOT EXISTS fact_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            key TEXT NOT NULL,
            kind TEXT NOT NULL,
            text TEXT NOT NULL,
            at REAL NOT NULL,
            replaced_at REAL NOT NULL
        );
        CREATE INDEX IF NOT EXISTS fact_history_key ON fact_history (key);
        CREATE TABLE IF NOT EXISTS meta (name TEXT PRIMARY KEY, value TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS promise_marks (
            turn_id TEXT NOT NULL,
            n INTEGER NOT NULL,
            state TEXT NOT NULL,
            at REAL NOT NULL,
            PRIMARY KEY (turn_id, n)
        );
        CREATE TABLE IF NOT EXISTS threads (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            key TEXT NOT NULL UNIQUE,
            text TEXT NOT NULL,
            said_at REAL NOT NULL,
            event_on TEXT,
            state TEXT NOT NULL DEFAULT 'open',
            asked_at REAL,
            settled_at REAL
        );
        """
    /// Added to facts by `open` (older files lack them), in this order.
    /// The ids of the facts written since recall last read them; on this connection only (TEMP: never in the file).
    /// recursive_triggers: a row an upsert or REPLACE deletes is logged too.
    static let changeLog = """
        PRAGMA recursive_triggers = ON;
        CREATE TEMP TABLE IF NOT EXISTS facts_written (id INTEGER NOT NULL);
        CREATE TEMP TRIGGER IF NOT EXISTS facts_written_insert AFTER INSERT ON main.facts
            BEGIN INSERT INTO facts_written (id) VALUES (new.id); END;
        CREATE TEMP TRIGGER IF NOT EXISTS facts_written_update AFTER UPDATE ON main.facts
            BEGIN INSERT INTO facts_written (id) VALUES (old.id); INSERT INTO facts_written (id) VALUES (new.id); END;
        CREATE TEMP TRIGGER IF NOT EXISTS facts_written_delete AFTER DELETE ON main.facts
            BEGIN INSERT INTO facts_written (id) VALUES (old.id); END;
        DELETE FROM facts_written;
        """
    /// The take-back record (review round 6, C-2): per write of learnFrom or learnInferred, each fact, thread and
    /// history row it touched and its state before (absent, or the whole row). Written by this connection's own
    /// (TEMP) triggers inside the write's transaction, while `recording` holds the write; kept in her memory file (a
    /// take-back after a relaunch finds it), only for `takeBackKept` (MemoryStoreCare) after the write, and gone with the file
    /// at Delete All. No AUTOINCREMENT: sqlite_sequence stays as memory.py's.
    static let takeBackSchema = """
        CREATE TABLE IF NOT EXISTS takeback (
            wid INTEGER NOT NULL, written_at REAL NOT NULL, turn_id TEXT, source TEXT NOT NULL, recorded_at REAL NOT NULL,
            tbl TEXT NOT NULL, key TEXT NOT NULL, existed INTEGER NOT NULL,
            rid INTEGER, kind TEXT, text TEXT, at REAL, event_on TEXT, person TEXT, vec BLOB,
            state TEXT, asked_at REAL, settled_at REAL,
            UNIQUE (wid, tbl, key)
        );
        CREATE TABLE IF NOT EXISTS owed (turn_id TEXT PRIMARY KEY, at REAL NOT NULL);
        """
    /// A fact's time columns (`timeColumns`) in the take-back record, added by `open` (a take-back gives them back too).
    static let takeBackTimeColumns: [(String, String)] = [
        ("f_turn_id", "TEXT"), ("valid_from", "REAL"), ("sure", "TEXT"), ("seen", "INTEGER"), ("used", "INTEGER"),
        ("used_at", "REAL"), ("checked_at", "REAL"),
    ]
    static let takeBackLog = """
        CREATE TEMP TABLE IF NOT EXISTS recording (wid INTEGER NOT NULL, written_at REAL NOT NULL, turn_id TEXT,
            source TEXT NOT NULL, recorded_at REAL NOT NULL);
        DELETE FROM recording;
        CREATE TEMP TRIGGER IF NOT EXISTS takeback_facts_insert AFTER INSERT ON main.facts BEGIN
            INSERT OR IGNORE INTO takeback (wid, written_at, turn_id, source, recorded_at, tbl, key, existed)
            SELECT wid, written_at, turn_id, source, recorded_at, 'facts', new.key, 0 FROM recording r
            WHERE NOT EXISTS (SELECT 1 FROM takeback t WHERE t.wid = r.wid AND t.tbl = 'facts' AND t.key = new.key); END;
        CREATE TEMP TRIGGER IF NOT EXISTS takeback_facts_update AFTER UPDATE ON main.facts BEGIN
            INSERT OR IGNORE INTO takeback (wid, written_at, turn_id, source, recorded_at, tbl, key, existed, rid, kind, text, at, event_on, person, vec,
                f_turn_id, valid_from, sure, seen, used, used_at, checked_at)
            SELECT wid, written_at, turn_id, source, recorded_at, 'facts', old.key, 1, old.id, old.kind, old.text, old.at,
                   old.event_on, old.person, old.vec, old.turn_id, old.valid_from, old.sure, old.seen, old.used, old.used_at,
                   old.checked_at FROM recording r
            WHERE NOT EXISTS (SELECT 1 FROM takeback t WHERE t.wid = r.wid AND t.tbl = 'facts' AND t.key = old.key); END;
        CREATE TEMP TRIGGER IF NOT EXISTS takeback_facts_delete AFTER DELETE ON main.facts BEGIN
            INSERT OR IGNORE INTO takeback (wid, written_at, turn_id, source, recorded_at, tbl, key, existed, rid, kind, text, at, event_on, person, vec,
                f_turn_id, valid_from, sure, seen, used, used_at, checked_at)
            SELECT wid, written_at, turn_id, source, recorded_at, 'facts', old.key, 1, old.id, old.kind, old.text, old.at,
                   old.event_on, old.person, old.vec, old.turn_id, old.valid_from, old.sure, old.seen, old.used, old.used_at,
                   old.checked_at FROM recording r
            WHERE NOT EXISTS (SELECT 1 FROM takeback t WHERE t.wid = r.wid AND t.tbl = 'facts' AND t.key = old.key); END;
        CREATE TEMP TRIGGER IF NOT EXISTS takeback_threads_insert AFTER INSERT ON main.threads BEGIN
            INSERT OR IGNORE INTO takeback (wid, written_at, turn_id, source, recorded_at, tbl, key, existed)
            SELECT wid, written_at, turn_id, source, recorded_at, 'threads', new.key, 0 FROM recording r
            WHERE NOT EXISTS (SELECT 1 FROM takeback t WHERE t.wid = r.wid AND t.tbl = 'threads' AND t.key = new.key); END;
        CREATE TEMP TRIGGER IF NOT EXISTS takeback_threads_update AFTER UPDATE ON main.threads BEGIN
            INSERT OR IGNORE INTO takeback (wid, written_at, turn_id, source, recorded_at, tbl, key, existed, rid, text, at, event_on, state, asked_at, settled_at)
            SELECT wid, written_at, turn_id, source, recorded_at, 'threads', old.key, 1, old.id, old.text, old.said_at,
                   old.event_on, old.state, old.asked_at, old.settled_at FROM recording r
            WHERE NOT EXISTS (SELECT 1 FROM takeback t WHERE t.wid = r.wid AND t.tbl = 'threads' AND t.key = old.key); END;
        CREATE TEMP TRIGGER IF NOT EXISTS takeback_threads_delete AFTER DELETE ON main.threads BEGIN
            INSERT OR IGNORE INTO takeback (wid, written_at, turn_id, source, recorded_at, tbl, key, existed, rid, text, at, event_on, state, asked_at, settled_at)
            SELECT wid, written_at, turn_id, source, recorded_at, 'threads', old.key, 1, old.id, old.text, old.said_at,
                   old.event_on, old.state, old.asked_at, old.settled_at FROM recording r
            WHERE NOT EXISTS (SELECT 1 FROM takeback t WHERE t.wid = r.wid AND t.tbl = 'threads' AND t.key = old.key); END;
        CREATE TEMP TRIGGER IF NOT EXISTS takeback_history_insert AFTER INSERT ON main.fact_history BEGIN
            INSERT OR IGNORE INTO takeback (wid, written_at, turn_id, source, recorded_at, tbl, key, existed)
            SELECT wid, written_at, turn_id, source, recorded_at, 'fact_history', CAST(new.id AS TEXT), 0 FROM recording r
            WHERE NOT EXISTS (SELECT 1 FROM takeback t WHERE t.wid = r.wid AND t.tbl = 'fact_history' AND t.key = CAST(new.id AS TEXT)); END;
        """
    static let addedColumns: [(String, String)] = [("event_on", "TEXT"), ("person", "TEXT"), ("vec", "BLOB")]
    /// memory.py TIME_COLUMNS: facts that know their time (docs/briefs/memory-time.md), added in this order: the turn
    /// their words came from, when they became true (`valid_from`; `at` is when they last said them), how sure she is,
    /// how often they said them and she used them, and when she last checked one she was unsure of.
    static let timeColumns: [(String, String)] = [
        ("turn_id", "TEXT"), ("valid_from", "REAL"), ("sure", "TEXT NOT NULL DEFAULT 'confirmed'"),
        ("seen", "INTEGER NOT NULL DEFAULT 1"), ("used", "INTEGER NOT NULL DEFAULT 0"), ("used_at", "REAL"), ("checked_at", "REAL"),
    ]
    /// memory.py HISTORY_COLUMNS: a closed window keeps when it became true, its turn and why it closed (`replaced_at`
    /// is its valid_until).
    static let historyColumns: [(String, String)] = [("valid_from", "REAL"), ("turn_id", "TEXT"), ("why", "TEXT")]
    /// memory.py ESTABLISHED_AFTER: their same words a day or more after they became true make a fact established.
    static let establishedAfter = 86400.0
    /// memory.py FACT_UPSERT, word for word: the one write of a fact.
    static let factUpsert = "INSERT INTO facts (key, kind, text, at, event_on, person, vec, turn_id, valid_from, sure, seen, used, used_at, checked_at) "
        + "VALUES (?1, ?2, ?3, ?4, ?5, ?6, NULL, ?7, ?8, ?9, 1, 0, NULL, NULL) "
        + "ON CONFLICT(key) DO UPDATE SET kind = excluded.kind, text = excluded.text, at = excluded.at, "
        + "event_on = excluded.event_on, person = excluded.person, "
        + "vec = CASE WHEN facts.text = excluded.text THEN facts.vec ELSE NULL END, "
        + "turn_id = CASE WHEN facts.text = excluded.text THEN COALESCE(facts.turn_id, excluded.turn_id) ELSE excluded.turn_id END, "
        + "valid_from = CASE WHEN facts.text = excluded.text THEN COALESCE(facts.valid_from, facts.at) ELSE excluded.valid_from END, "
        + "sure = CASE WHEN facts.text != excluded.text THEN excluded.sure "
        + "WHEN excluded.kind = 'learned' THEN CASE WHEN facts.sure = 'suspected' AND excluded.at > facts.at THEN 'confirmed' ELSE facts.sure END "
        + "WHEN facts.sure = 'suspected' THEN 'confirmed' "
        + "WHEN excluded.at - COALESCE(facts.valid_from, facts.at) >= ?10 THEN 'established' ELSE facts.sure END, "
        + "seen = CASE WHEN facts.text = excluded.text THEN facts.seen + 1 ELSE 1 END, "
        + "used = CASE WHEN facts.text = excluded.text THEN facts.used ELSE 0 END, "
        + "used_at = CASE WHEN facts.text = excluded.text THEN facts.used_at ELSE NULL END, "
        + "checked_at = CASE WHEN facts.text = excluded.text THEN facts.checked_at ELSE NULL END"
    /// The tables Delete All empties and the import copies.
    static let tables = ["turns", "facts", "fact_history", "threads", "meta", "promise_marks"]

    public let path: URL
    public let keepTurns: Int
    public let maxFacts: Int
    public let budgetTokens: Int
    /// The day boundaries her memory goes by (Python: the process's local time).
    public let zone: TimeZone
    let lock = NSRecursiveLock()
    /// The second heading's ranker (MemoryNearRanking): nil, the memory's own terms (WordNear). Set once, before use.
    nonisolated(unsafe) public var nearRanker: (any MemoryNearRanking)?
    // isolation: the default is made here (not main-actor); the apps pass none, tests and tools do (crash-read sweep)
    private var clockFunction: () -> Double
    private var db: MemoryDB?
    private var deleted = false
    /// What recall reads of the facts, kept in step with the facts table: this connection's own (TEMP) triggers log
    /// the ids of facts written, and only those are read again. Nil: read every fact on the next call.
    private var index: FactIndex?
    private var saidCache: [String: Set<String>] = [:]
    private var meaningCache: [String: Set<String>] = [:]
    /// memory.py `_moved_text`: the new words of the event `moveEvent` last moved (learnFrom reads it).
    private var movedText: String?
    private var movedKey: String?  // the key of the event `moveEvent` last moved (learnFrom)
    private var movedFrom = ""  // its words before
    private var cancelledOn: String?  // the day of the event their words just called off (learnFrom)
    private var chunkText: String?  // the part of their message a sentence is read in (a move of home)
    /// Sets the data protection class on her folder and files (`protect`; tests pass one that throws).
    // isolation: the default is made here (not main-actor); the apps pass none, tests and tools do (crash-read sweep)
    private let protecting: (_ folder: URL, _ files: [URL]) throws -> Void
    private var protectionObserver: NSObjectProtocol?
    private let notifications: NotificationCenter
    /// The protection class could not be set when she opened (iOS may refuse an attribute change while the phone is
    /// locked: not measured). Not fatal: she opens anyway, as HerMemoryFiles does for the folder, and sets it again at
    /// the next unlock (protected data available), or on a call at most once every `protectionRetrySeconds`, until it
    /// holds. Read by the tests only.
    var protectionPending: Bool { lock.lock(); defer { lock.unlock() }; return pendingProtection }
    private var pendingProtection = false
    /// When the class was last tried (`uptime`), so a phone that keeps refusing is not asked on every call.
    private var lastProtectionTry = -Double.infinity
    static let protectionRetrySeconds = 60.0
    /// Seconds since the phone started (a test sets its own): the throttle's clock, not the day she goes by.
    // isolation: the default is made here (not main-actor); the apps pass none, tests and tools do (crash-read sweep)
    var uptime: () -> Double = { ProcessInfo.processInfo.systemUptime }

    /// The eval and tests set the day; her brain uses the real time.
    // isolation: the default is made here (not main-actor); the apps pass none, tests and tools do (crash-read sweep)
    public var clock: () -> Double {
        get { lock.lock(); defer { lock.unlock() }; return clockFunction }
        set { lock.lock(); clockFunction = newValue; lock.unlock() }
    }

    /// memory.py `MemoryStore(path, keep_turns, max_facts, clock=..., budget_tokens=...)`: opens (or makes) her memory
    /// at `path`, a file in a folder of its own in the app's container. `zone`: the days she goes by.
    public convenience init(path: URL, keepTurns: Int = 5000, maxFacts: Int = 2000, clock: @escaping () -> Double = { Date().timeIntervalSince1970 },
                budgetTokens: Int = MemoryRules.budgetTokens, zone: TimeZone = .current) throws {
        try self.init(path: path, keepTurns: keepTurns, maxFacts: maxFacts, clock: clock, budgetTokens: budgetTokens,
                      zone: zone, protecting: MemoryStore.setProtection)
    }

    /// The same, with the call that sets the protection class (a test's throws) and the notification center the
    /// unlock is heard on (a test's own, so another test's unlock is not heard here; the app's is `.default`).
    init(path: URL, keepTurns: Int = 5000, maxFacts: Int = 2000, clock: @escaping () -> Double = { Date().timeIntervalSince1970 },
         budgetTokens: Int = MemoryRules.budgetTokens, zone: TimeZone = .current,
         notifications: NotificationCenter = .default,
         protecting: @escaping (_ folder: URL, _ files: [URL]) throws -> Void) throws {
        self.notifications = notifications
        self.protecting = protecting
        self.path = path
        self.keepTurns = keepTurns
        self.maxFacts = maxFacts
        self.budgetTokens = budgetTokens
        self.zone = zone
        self.clockFunction = clock
        try open()
        MemoryStore.sweepSnapshots(beside: path)
        MemoryRules.forgetCachedTextOnMemoryWarning()
        protectionObserver = notifications.addObserver(
            forName: MemoryStore.protectedDataAvailable, object: nil, queue: nil) { [weak self] _ in
                // off the posting thread (the main thread at an unlock): the retry waits for the store's lock
                guard let store = self else { return }
                DispatchQueue.global(qos: .utility).async { store.retryProtection(force: true) }
            }
    }

    /// UIApplication.protectedDataDidBecomeAvailableNotification, by its name (AmikaCore has no UIKit): he unlocked.
    static let protectedDataAvailable = Notification.Name("UIApplicationProtectedDataDidBecomeAvailable")

    /// Sets the protection class again when it could not be set before: at an unlock (`force`), else at most once
    /// every `protectionRetrySeconds`. True when it holds now.
    @discardableResult
    func retryProtection(force: Bool = false) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard pendingProtection, force || uptime() - lastProtectionTry >= MemoryStore.protectionRetrySeconds else {
            return !pendingProtection
        }
        lastProtectionTry = uptime()
        if (try? protecting(path.deletingLastPathComponent(), files)) != nil {
            pendingProtection = false
        }
        return !pendingProtection
    }

    deinit {
        if let protectionObserver { notifications.removeObserver(protectionObserver) }
        db?.close()
    }

    // MARK: file

    private func open() throws {
        let folder = path.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)  // his private talk
        let db = try MemoryDB(path: path.path)
        try db.query("PRAGMA journal_mode=WAL")
        try db.query("PRAGMA secure_delete=ON")
        try db.script(MemoryStore.schema)
        let have = Set(try db.query("PRAGMA table_info(facts)").compactMap { $0[1].text })
        for (column, kind) in MemoryStore.addedColumns + MemoryStore.timeColumns where !have.contains(column) {
            try db.query("ALTER TABLE facts ADD COLUMN \(column) \(kind)")
        }
        if !have.contains("sure") {  // a file from before facts knew their time: each window opens when last said
            try db.query("UPDATE facts SET valid_from = at, sure = CASE kind WHEN 'learned' THEN 'suspected' ELSE 'confirmed' END")
        }
        let hadHistory = Set(try db.query("PRAGMA table_info(fact_history)").compactMap { $0[1].text })
        for (column, kind) in MemoryStore.historyColumns where !hadHistory.contains(column) {
            try db.query("ALTER TABLE fact_history ADD COLUMN \(column) \(kind)")
        }
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path.path)
        lastProtectionTry = uptime()
        do { try protecting(folder, files); pendingProtection = false } catch { pendingProtection = true }
        try db.script(MemoryStore.changeLog)
        try db.script(MemoryStore.takeBackSchema)
        let hadTakeBack = Set(try db.query("PRAGMA table_info(takeback)").compactMap { $0[1].text })
        for (column, kind) in MemoryStore.takeBackTimeColumns where !hadTakeBack.contains(column) {
            try db.query("ALTER TABLE takeback ADD COLUMN \(column) \(kind)")
        }
        try db.script(MemoryStore.takeBackLog)
        self.db = db
        index = nil
        try installForget()  // MemoryStoreForget.swift: where each fact came from, and the flagged turns
        try rekeyMarks()
        try keepTheTold()
        try backfill()
    }

    /// memory.py `_rekey_marks`: once per store, the facts, history and threads filed under a key from before
    /// cc219285 move to the key their words have now (MemoryRules.straightKey). Where two rows meet, the newer fact is
    /// kept and the older one's words go to its history (not when they are the same words in another mark); of two
    /// threads the older is kept, at the further of the two states, so she does not ask twice. The take-back record
    /// follows the keys it names (a write still inside `takeBackKept` can be taken back after the move).
    private func rekeyMarks() throws {
        if !(try read("SELECT 1 FROM meta WHERE name = 'straight_keys' AND value = '2'")).isEmpty { return }  // 2: and people
        try atomically {
            // memory.py `_move_keys`: each key's rows move together, to the key read from the first of them whose
            // words made that key (the fact, the thread, then the history from the oldest); every moving key goes to a
            // key of its own first, so a key one row leaves is free for another (round 17-1, 17-3, 17-4, 17-5).
            var moves: [(String, String)] = []
            // keys as their code points, as Python's str and SQLite's text compare them: a String would hold "é" and
            // "e" + combining acute as one key (review 17b-1)
            var keys: [String] = []
            var seenKeys: Set<[UInt32]> = []
            for row in try read("SELECT key FROM facts UNION SELECT key FROM threads ORDER BY key") {
                guard let key = row[0].text, seenKeys.insert(key.unicodeScalars.map(\.value)).inserted else { continue }
                keys.append(key)
            }
            keys.sort { $0.unicodeScalars.map(\.value).lexicographicallyPrecedes($1.unicodeScalars.map(\.value)) }
            for key in keys {
                let texts = try read("SELECT text FROM facts WHERE key = ? ORDER BY id", [.text(key)])
                    + read("SELECT text FROM threads WHERE key = ? ORDER BY id", [.text(key)])
                var new = texts.lazy.compactMap { $0[0].text }.compactMap { MemoryRules.keyNow(key, $0) }.first
                let prefix = key.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? key
                if new == nil, MemoryRules.rekeyed.contains(prefix) {
                    new = try read("SELECT text FROM fact_history WHERE key = ? ORDER BY at, id", [.text(key)])
                        .lazy.compactMap { $0[0].text }.compactMap { MemoryRules.keyNow(key, $0) }.first
                }
                if let new, !new.unicodeScalars.elementsEqual(key.unicodeScalars) { moves.append((key, new)) }
            }
            for (i, (old, _)) in moves.enumerated() {
                for table in ["facts", "fact_history", "threads"] {
                    try write("UPDATE \(table) SET key = ? WHERE key = ?", [.text("\u{0}rekey:\(i)"), .text(old)])
                }
                try write("UPDATE takeback SET key = ? WHERE key = ? AND tbl IN ('facts', 'threads')", [.text("\u{0}rekey:\(i)"), .text(old)])
            }
            for (i, (_, new)) in moves.enumerated() {
                let old = "\u{0}rekey:\(i)"
                let mine = try read("SELECT id, kind, text, at, valid_from, turn_id FROM facts WHERE key = ?", [.text(old)]).first
                let there = try read("SELECT id, kind, text, at, valid_from, turn_id FROM facts WHERE key = ?", [.text(new)]).first
                let factsMet = mine != nil && there != nil
                if let mine, let there {
                    let (newer, older) = (mine[3].real ?? 0) > (there[3].real ?? 0) ? (mine, there) : (there, mine)
                    if MemoryRules.straight(older[2].text ?? "") != MemoryRules.straight(newer[2].text ?? "") {
                        try write("INSERT INTO fact_history (key, kind, text, at, replaced_at, valid_from, turn_id, why) "
                                  + "VALUES (?, ?, ?, ?, ?, ?, ?, 'changed')", [.text(new), older[1], older[2], older[3], newer[3], older[4], older[5]])
                    }
                    try write("DELETE FROM facts WHERE id = ?", [older[0]])
                    try write("UPDATE facts SET key = ? WHERE id = ?", [.text(new), newer[0]])
                } else if let mine {
                    try write("UPDATE facts SET key = ? WHERE id = ?", [.text(new), mine[0]])
                }
                try write("UPDATE fact_history SET key = ? WHERE key = ?", [.text(new), .text(old)])
                let mineT = try read("SELECT id, said_at, state, asked_at, settled_at FROM threads WHERE key = ?", [.text(old)]).first
                let thereT = try read("SELECT id, said_at, state, asked_at, settled_at FROM threads WHERE key = ?", [.text(new)]).first
                let threadsMet = mineT != nil && thereT != nil
                if let mineT, let thereT {
                    let order = { (t: [MemoryValue]) in (t[1].real ?? 0, t[0].int ?? 0) }
                    let (first, second) = order(mineT) <= order(thereT) ? (mineT, thereT) : (thereT, mineT)
                    let step = { (t: [MemoryValue]) in ["open": 0, "asked": 1, "settled": 2][t[2].text ?? ""] ?? 0 }
                    let on = step(second) > step(first) ? second : first
                    let state = on[2].text ?? "open"
                    let asked = [first[3].real, second[3].real].compactMap { $0 }.min()
                    try write("DELETE FROM threads WHERE id = ?", [second[0]])
                    try write("UPDATE threads SET key = ?, state = ?, asked_at = ?, settled_at = ? WHERE id = ?",
                              [.text(new), .text(state), state != "open" ? asked.map(MemoryValue.real) ?? .null : .null,
                               state == "settled" ? on[4] : .null, first[0]])
                } else if let mineT {
                    try write("UPDATE threads SET key = ? WHERE id = ?", [.text(new), mineT[0]])
                }
                // a take-back record of rows merged into others would take the others too (round 17-6): it goes
                for (table, met) in [("facts", factsMet), ("threads", threadsMet)] where !met {
                    try write("UPDATE OR IGNORE takeback SET key = ? WHERE key = ? AND tbl = ?", [.text(new), .text(old), .text(table)])
                }
                try write("DELETE FROM takeback WHERE key = ? AND tbl IN ('facts', 'threads')", [.text(old)])
            }
            try write("INSERT OR REPLACE INTO meta (name, value) VALUES ('straight_keys', '2')")
        }
    }

    /// The protection her memory's files get on the iPhone and Watch: readable once he has unlocked the phone after
    /// it started, also while it is locked, so a Watch Talk with the phone in his pocket can recall and file.
    #if os(iOS) || os(watchOS) || os(tvOS) || os(visionOS)
    public static let fileProtection = FileProtectionType.completeUntilFirstUserAuthentication
    #endif

    /// Sets `fileProtection` on the folder (files SQLite makes later, the -wal and -shm, take the folder's class)
    /// and on every file of hers there now. Elsewhere (macOS, Linux) there is no data protection class to set.
    static func setProtection(folder: URL, files: [URL]) throws {
        #if os(iOS) || os(watchOS) || os(tvOS) || os(visionOS)
        try FileManager.default.setAttributes([.protectionKey: MemoryStore.fileProtection], ofItemAtPath: folder.path)
        for file in files where FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.setAttributes([.protectionKey: MemoryStore.fileProtection], ofItemAtPath: file.path)
        }
        #endif
    }

    func conn() throws -> MemoryDB {
        if pendingProtection { retryProtection() }
        if db == nil && deleted {
            deleted = false
            try open()
        }
        guard let db else { throw MemoryDBError(description: "her memory is closed") }
        return db
    }

    @discardableResult
    func read(_ sql: String, _ params: [MemoryValue] = []) throws -> [[MemoryValue]] {
        try conn().query(sql, params)
    }

    @discardableResult
    func write(_ sql: String, _ params: [MemoryValue] = []) throws -> [[MemoryValue]] {
        try conn().query(sql, params)
    }

    /// Runs `body` in one transaction: what it writes is the same rows, kept together or not at all. When the
    /// outermost one has committed a forget, the write-ahead log is folded into the file and emptied
    /// (MemoryStoreForget.swift `settleForget`), so the forgotten words' old pages leave the -wal file.
    func atomically<T>(_ body: () throws -> T) throws -> T {
        let db = try conn()
        try db.query("SAVEPOINT amika_memory")
        depth += 1
        do {
            let out = try body()
            try db.query("RELEASE amika_memory")
            depth -= 1  // after RELEASE: a commit that throws is counted once, in the catch
            if depth == 0 { settleForget() }
            return out
        } catch {
            depth -= 1
            index = nil  // what it had read inside is undone: read every fact again
            _ = try? db.query("ROLLBACK TO amika_memory")
            _ = try? db.query("RELEASE amika_memory")
            throw error
        }
    }
    /// How many `atomically` calls are open (0: none, the connection is in autocommit).
    private var depth = 0
    /// A forget was written inside the open transaction: the log is emptied once it commits.
    var forgetOwed = false
    func day(_ timestamp: Double) -> MemoryDay { MemoryDay.from(timestamp: timestamp, zone: zone) }

    /// A memory from before her life memory (only rule facts): what he said in the turns it holds becomes what she
    /// knows, once, in the order he said it.
    private func backfill() throws {
        if !(try read("SELECT 1 FROM meta WHERE name = 'life'")).isEmpty { return }
        let rows = try read("SELECT user_text, at FROM turns WHERE kind = 'talk' ORDER BY id DESC LIMIT 1500").reversed()
        try write("INSERT OR REPLACE INTO meta (name, value) VALUES ('life', '1')")
        for row in rows {
            try learnFrom(row[0].text ?? "", at: row[1].real ?? 0)
        }
    }

    /// Closed (Delete All): nothing is read or kept again.
    public var isClosed: Bool { lock.withLock { db == nil } }

    public func close() {
        lock.lock(); defer { lock.unlock() }
        db?.close()
        db = nil
        forgetWords()
    }

    // MARK: transcript

    /// memory.py `add_turn`: keeps one exchange (his words, her reply as heard and as written with its tags), at
    /// `at` or the clock's now; only the newest `keepTurns` turns are kept. `kind`: "talk", or "note" when she spoke first.
    /// `owed`: what his words state is learned later, once no crisis verdict can still come (fable-review-core round
    /// 8): the turn is marked owed in the same transaction, and `learnOwed` learns it (at the verdict, at a drop, or at
    /// the next launch); a flagged turn's mark is cleared without learning (`clearOwed`).
    public func addTurn(turnId: String, userText: String, replyText: String, replyRaw: String, kind: String = "talk",
                        at: Double? = nil, owed: Bool = false) throws {
        guard !CheckupSeal.active else { throw CheckupSeal.Refused() }  // her checkup keeps nothing (CheckupSeal)
        lock.lock(); defer { lock.unlock() }
        try atomically {
            if owed {
                try write("INSERT OR REPLACE INTO owed (turn_id, at) VALUES (?, ?)", [.text(Py.prefix(turnId, 80)), .real(at ?? clockFunction())])
            }
            try write("INSERT INTO turns (turn_id, at, kind, user_text, reply_text, reply_raw) VALUES (?, ?, ?, ?, ?, ?)",
                      [.text(Py.prefix(turnId, 80)), .real(at ?? clockFunction()), .text(kind), .text(Py.prefix(userText, 4000)),
                       .text(Py.prefix(replyText, 4000)), .text(Py.prefix(replyRaw, 4000))])
            try write("DELETE FROM turns WHERE id <= (SELECT MAX(id) FROM turns) - ?", [.int(Int64(keepTurns))])
        }
    }

    /// Barge-in: he heard only part of a reply that was already kept; it is kept only up to there.
    public func cutTurn(turnId: String, replyText: String, replyRaw: String) throws {
        lock.lock(); defer { lock.unlock() }
        try write("UPDATE turns SET reply_text = ?, reply_raw = ? WHERE turn_id = ?",
                  [.text(Py.prefix(replyText, 4000)), .text(Py.prefix(replyRaw, 4000)), .text(Py.prefix(turnId, 80))])
    }

    /// Barge-in: he heard none of a reply that was already kept.
    /// What he stated in it stays, as memory.py's `drop_turn` after `_archive` (fable-review-core round 8): a turn
    /// still owed is learned from first. Only a turn not flagged is ever owed.
    public func dropTurn(turnId: String) throws {
        lock.lock(); defer { lock.unlock() }
        try atomically {
            try learnOwed(turnId: turnId)
            try write("DELETE FROM turns WHERE turn_id = ?", [.text(Py.prefix(turnId, 80))])
        }
    }

    /// Learns what his words state in turn `turnId` (learnFrom at the turn's own time, recorded for a take-back) when it
    /// is owed, and clears the mark, in one transaction. Returns whether it was owed. Turns owed from before it are
    /// learned first, oldest first (fable-review-core round 9): his words are learned in the order he said them, so a
    /// "forget that" learned before the turn it forgets cannot leave that turn to be learned after.
    @discardableResult
    public func learnOwed(turnId: String) throws -> Bool {
        lock.lock(); defer { lock.unlock() }
        let id = Py.prefix(turnId, 80)
        return try atomically {
            guard let mark = try read("SELECT at FROM owed WHERE turn_id = ?", [.text(id)]).first else { return false }
            let at = mark[0].real ?? 0
            for earlier in try read("SELECT turn_id FROM owed WHERE turn_id != ? AND (at < ? OR (at = ? AND rowid < "
                                    + "(SELECT rowid FROM owed WHERE turn_id = ?))) ORDER BY at, rowid",
                                    [.text(id), .real(at), .real(at), .text(id)]) {
                if let other = earlier[0].text { try learnOwedTurn(other) }
            }
            try learnOwedTurn(id)
            return true
        }
    }

    /// learnOwed's one turn, inside its transaction.
    private func learnOwedTurn(_ id: String) throws {
        do {
            if let row = try read("SELECT user_text, at FROM turns WHERE turn_id = ? AND kind = 'talk' ORDER BY id DESC LIMIT 1",
                                  [.text(id)]).first {
                _ = try learnFrom(row[0].text ?? "", at: row[1].real ?? clockFunction(), turnId: id)
            }
            try write("DELETE FROM owed WHERE turn_id = ?", [.text(id)])
        }
    }

    /// A flagged turn: nothing of it is learned, and it is owed no more.
    public func clearOwed(turnId: String) throws {
        lock.lock(); defer { lock.unlock() }
        try write("DELETE FROM owed WHERE turn_id = ?", [.text(Py.prefix(turnId, 80))])
    }

    /// The turns still owed, oldest first (a launch after the app ended between a keep and its verdict). A mark whose
    /// turn is gone (past `keepTurns`) is cleared.
    public func owedTurns() throws -> [MemoryTurn] {
        lock.lock(); defer { lock.unlock() }
        try write("DELETE FROM owed WHERE turn_id NOT IN (SELECT turn_id FROM turns)")
        return try read("SELECT t.turn_id, t.at, t.kind, t.user_text, t.reply_text, t.reply_raw FROM owed o JOIN turns t "
                        + "ON t.turn_id = o.turn_id ORDER BY o.at, t.id").map {
            MemoryTurn(turnId: $0[0].text ?? "", at: $0[1].real ?? 0, kind: $0[2].text ?? "", userText: $0[3].text ?? "",
                       replyText: $0[4].text ?? "", replyRaw: $0[5].text ?? "")
        }
    }

    /// memory.py `recent_turns`: the newest `count` turns, oldest first (her history in the prompt).
    public func recentTurns(_ count: Int) throws -> [MemoryTurn] {
        lock.lock(); defer { lock.unlock() }
        let rows = try read("SELECT turn_id, at, kind, user_text, reply_text, reply_raw FROM turns ORDER BY id DESC LIMIT ?",
                            [.int(Int64(max(0, count)))])
        return rows.reversed().map {
            MemoryTurn(turnId: $0[0].text ?? "", at: $0[1].real ?? 0, kind: $0[2].text ?? "", userText: $0[3].text ?? "",
                       replyText: $0[4].text ?? "", replyRaw: $0[5].text ?? "")
        }
    }

    // MARK: facts

    /// memory.py `learn`: keep a fact; one with the same key replaces the older one (kept as history only, when its
    /// words differ). Returns whether anything was kept. Facts past `maxFacts` go, oldest first.
    /// `turnId`: the recorded turn their words came from (each fact links to it; the same words again keep their first).
    @discardableResult
    public func learn(key: String, kind: String, text rawText: String, at: Double? = nil, eventOn: String? = nil,
                      person: String? = nil, turnId: String? = nil) throws -> Bool {
        guard !CheckupSeal.active else { throw CheckupSeal.Refused() }  // her checkup keeps nothing (CheckupSeal)
        lock.lock(); defer { lock.unlock() }
        let text = MemoryRules.oneLine(rawText)
        if text.isEmpty || key.isEmpty { return false }
        let at = at ?? clockFunction()
        // A write of its own, recorded for a take-back, unless it is part of learnFrom's or learnInferred's.
        return try atomically { try recording(at: at, turnId: nil, source: "rules") {
            try learnRecorded(key: key, kind: kind, text: text, at: at, eventOn: eventOn, person: person, turnId: turnId)
        } }
    }

    private func learnRecorded(key: String, kind: String, text: String, at: Double, eventOn: String?, person: String?,
                               turnId: String?) throws -> Bool {
        let k = Py.prefix(key, 120)
        let old = try read("SELECT kind, text, at, valid_from, turn_id FROM facts WHERE key = ?", [.text(k)]).first
        let changed = old.map { !Py.eq($0[1].text ?? "", text) } ?? false
        if let old, changed {
            try write("INSERT INTO fact_history (key, kind, text, at, replaced_at, valid_from, turn_id, why) VALUES (?, ?, ?, ?, ?, ?, ?, 'changed')",
                      [.text(k), old[0], old[1], old[2], .real(at), old[3], old[4]])
        }
        try write(MemoryStore.factUpsert,
                  [.text(k), .text(kind), .text(text), .real(at), eventOn.map { .text($0) } ?? .null, person.map { .text($0) } ?? .null,
                   turnId.map { .text(Py.prefix($0, 80)) } ?? .null, .real(at), .text(kind == "learned" ? "suspected" : "confirmed"),
                   .real(MemoryStore.establishedAfter)])
        if key == "work" && changed {  // a new job: the work people he named before are from the old one
            let people = try read("SELECT key, text, at, person FROM facts WHERE kind = 'person' AND person IS NOT NULL AND at < ?", [.real(at)])
            for row in people {
                let pkey = row[0], ptext = row[1].text ?? "", name = row[3].text ?? ""
                // re.fullmatch(rf"{re.escape(name)} is (?:his|her|their) ({_WORK_PEOPLE})\.", ptext)
                let heads = ["their", "his", "her"].map { name + " is \($0) " }
                guard let head = heads.first(where: { Py.eq(Py.prefix(ptext, Py.len($0)), $0) }), Py.endsWith(ptext, ".") else { continue }
                let middle = MemoryRules.scalarsString(Py.dropping(ptext, Py.len(head)).unicodeScalars.dropLast())
                guard MemoryRules.workPeople.split(separator: "|").contains(where: { Py.eq(String($0), middle) }) else { continue }
                try write("INSERT INTO fact_history (key, kind, text, at, replaced_at, valid_from, turn_id, why) "
                          + "SELECT key, 'person', ?, ?, ?, valid_from, turn_id, 'changed' FROM facts WHERE key = ?", [row[1], row[2], .real(at), pkey])
                try write("UPDATE facts SET text = ?, vec = NULL WHERE key = ?", [.text(MemoryRules.personLine(name, "old " + middle)), pkey])
            }
        }
        try trimFacts(at: at)
        return true
    }

    /// Over the cap: the oldest facts the mind inferred go first, then the oldest things he said. Core facts,
    /// people and events still to come stay.
    private func trimFacts(at: Double) throws {
        // Their lists (kind 'list', errands step 2) are neither counted nor trimmed: a list is theirs to clear.
        let extra = Int(try read("SELECT COUNT(*) FROM facts WHERE kind != 'list'")[0][0].int ?? 0) - maxFacts
        if extra > 0 {
            try write("DELETE FROM facts WHERE id IN (SELECT id FROM facts WHERE kind NOT IN ('core', 'person', 'list') "
                      + "AND NOT (event_on IS NOT NULL AND event_on >= ?) "
                      + "ORDER BY (kind = 'learned') DESC, at ASC LIMIT ?)", [.text(day(at).iso), .int(Int64(extra))])
        }
    }

    /// Move a fact to history: it is no longer true, and never goes into her prompt again.
    @discardableResult
    /// Its window closes at `at`; `why` says what closed it (memory.py CLOSED).
    public func retire(key: String, at: Double? = nil, why: String = "retired") throws -> Bool {
        lock.lock(); defer { lock.unlock() }
        let at = at ?? clockFunction()
        return try atomically { try recording(at: at, turnId: nil, source: "rules") { try retireRecorded(key: key, at: at, why: why) } }
    }

    private func retireRecorded(key: String, at: Double?, why: String = "retired") throws -> Bool {
        guard let row = try read("SELECT kind, text, at, valid_from, turn_id FROM facts WHERE key = ?", [.text(key)]).first else { return false }
        try write("INSERT INTO fact_history (key, kind, text, at, replaced_at, valid_from, turn_id, why) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                  [.text(key), row[0], row[1], row[2], .real(at ?? clockFunction()), row[3], row[4], .text(why)])
        try write("DELETE FROM facts WHERE key = ?", [.text(key)])
        try write("UPDATE threads SET state = 'settled', settled_at = ? WHERE key = ? AND state != 'settled'",
                  [.real(at ?? clockFunction()), .text(key)])
        return true
    }

    /// memory.py `why`: why she remembers the fact under `key` (nil: she has no such fact).
    public func why(key: String) throws -> MemoryFactWhy? {
        lock.lock(); defer { lock.unlock() }
        guard let row = try read("SELECT key, kind, text, at, COALESCE(valid_from, at), turn_id, seen, used, used_at, sure, event_on "
                                 + "FROM facts WHERE key = ?", [.text(key)]).first else { return nil }
        var turn: String?
        if let id = row[5].text {
            // a flagged turn's words are shown on no screen (MemoryStoreForget.swift): no turn then (the review of d80df2d)
            turn = try read("SELECT user_text FROM turns WHERE turn_id = ? AND kind = 'talk' AND turn_id NOT IN "
                            + "(SELECT turn_id FROM flagged_turns) ORDER BY id LIMIT 1", [.text(id)]).first?[0].text
        }
        let before = try read("SELECT text, COALESCE(valid_from, at), replaced_at, COALESCE(why, 'changed') FROM fact_history "
                              + "WHERE key = ? ORDER BY replaced_at, id", [.text(key)]).map {
            MemoryWindow(text: $0[0].text ?? "", validFrom: $0[1].real ?? 0, validUntil: $0[2].real ?? 0, why: $0[3].text ?? "")
        }
        return MemoryFactWhy(key: row[0].text ?? "", kind: row[1].text ?? "", text: row[2].text ?? "", saidAt: row[3].real ?? 0,
                             validFrom: row[4].real ?? 0, turnId: row[5].text, turn: turn, seen: Int(row[6].int ?? 1),
                             used: Int(row[7].int ?? 0), usedAt: row[8].real, sure: row[9].text ?? "confirmed", eventOn: row[10].text,
                             before: before)
    }

    /// Facts a correction replaced, oldest first (in her prompt only through `wasLines`).
    public func history() throws -> [MemoryFact] {
        lock.lock(); defer { lock.unlock() }
        return try read("SELECT key, kind, text, at FROM fact_history ORDER BY replaced_at, id").map {
            MemoryFact(key: $0[0].text ?? "", kind: $0[1].text ?? "", text: $0[2].text ?? "", at: $0[3].real ?? 0)
        }
    }

    /// {name in lower case: relation} for the people in his life she knows of, in the order she learned them.
    public func people() throws -> [(name: String, relation: String)] {
        try peopleMap().items.map { (name: $0.0, relation: $0.1) }
    }

    func peopleMap() throws -> OrderedMap<String> {
        lock.lock(); defer { lock.unlock() }
        let index = try factIndex()
        if let known = index.peopleMap { return known }
        // SELECT person, text FROM facts WHERE kind = 'person' AND person IS NOT NULL: in the table's (id) order
        var out = OrderedMap<String>()
        for id in index.persons.sorted() {
            let f = index.entries[id]!.fact
            guard let name = f.person else { continue }
            out[MemoryRules.straight(name).lowercased()] = MemoryStore.relation(of: name, in: f.text)  // one person whatever the mark (round 17)
        }
        index.peopleMap = out
        return out
    }

    /// re.match(rf"{re.escape(name)} is (?:(?:his|her|their) )?(.+)\.$", text).group(1), or "".
    static func relation(of name: String, in text: String) -> String {
        let head = name + " is "
        guard Py.eq(Py.prefix(text, Py.len(head)), head) else { return "" }
        let rest = Array(Py.dropping(text, Py.len(head)).unicodeScalars)
        func group(_ r: ArraySlice<Unicode.Scalar>) -> String? {
            guard r.count >= 2, r.last == ".", !r.dropLast().contains(where: { $0 == "\n" }) else { return nil }
            return MemoryRules.scalarsString(r.dropLast())
        }
        for whose in ["their ", "his ", "her "].map({ Array($0.unicodeScalars) }) where rest.starts(with: whose) {
            if let g = group(rest[whose.count...]) { return g }
        }
        return group(rest[...]) ?? ""
    }

    /// `own`: their own words, where a move of house, something finished and a day put right are read too
    /// (`changedToo`, memory-max step 4); `turnId`: their turn, which a moved event's new words carry; `into`: the key
    /// their new words are kept under (what a move or a finish closed is its window before).
    private func corrects(_ text: String, before: Double, keep: Set<String>, day newDay: MemoryDay? = nil, own: Bool = false,
                          turnId: String? = nil, into: String? = nil) throws -> Bool {
        if own, MemoryRules.notThisOne.test(chunkText ?? text) || MemoryRules.notTrue.test(chunkText ?? text) { return false }
        let whole = text, text = MemoryRules.really(whole)  // what did not happen changes nothing (review-67 B)
        var keep = keep
        if own, MemoryRules.cancel.test(text), MemoryRules.stillOn.test(chunkText ?? whole) { return false }
        if own, let still = MemoryRules.stillDay.search(chunkText ?? whole)?.group(1)?.pyLower {
            // an event of the day they say it still has is as it was
            keep.formUnion(try self.facts().filter { f in
                MemoryDay.fromISO(f.eventOn ?? "").map { MemoryRules.weekdays[$0.weekday] == still } ?? false
            }.map(\.key))
        }
        if own, !text.isEmpty, try changedToo(text, before: before, keep: keep, turnId: turnId, into: into, whole: whole) { return true }
        // "The boiler man can't come Monday, he's coming Wednesday instead." is a move
        let cancel = MemoryRules.cancel.test(text) && !(newDay != nil && MemoryRules.comesAnotherDay.test(text))
        if !(MemoryRules.change.test(text) || cancel) { return false }
        let topic = MemoryRules.stems(text).subtracting(MemoryRules.changeWords).subtracting(MemoryRules.measures)
            .subtracting(cancel ? MemoryRules.cancelWords : [])
        if topic.isEmpty { return false }
        let known = try knownNames(), taste = MemoryRules.usedToFeel.test(text)
        var facts = try self.facts().filter { f in
            ["said", "learned", "core"].contains(f.kind) && f.at < before && !keep.contains(f.key)
                // someone else's day or doing (review-67 B)
                && !(!topic.isDisjoint(with: MemoryRules.stems(f.text)) && MemoryRules.another(text, f, known: known))
                && !(taste && !MemoryRules.carriesLiking(f.text))
        }
        if cancel {
            let today = day(before).iso
            if let on = MemoryRules.dayCalledOff(text, said: day(before)), facts.contains(where: { f in
                !(f.eventOn ?? "").isEmpty && f.eventOn != on && !topic.isDisjoint(with: MemoryRules.stems(f.text))
            }) {
                facts = facts.filter { $0.eventOn == on }  // "They cancelled the Wednesday meeting" is not Thursday's
                if facts.isEmpty { return false }
            }
            let coming = facts.compactMap { f -> (Int, MemoryFact)? in
                guard let on = f.eventOn, !on.isEmpty, on >= today else { return nil }
                return (topic.intersection(MemoryRules.stems(f.text)).count, f)
            }
            let top = coming.map(\.0).max() ?? 0
            let best = coming.filter { $0.0 == top }.map(\.1)
            if top > 0 && best.count == 1 {
                try retire(key: best[0].key, at: before)
                // the same evening's other plans with what they call off (week-sim S3/S7)
                for (n, f) in coming where n > 0 && f.key != best[0].key && f.eventOn == best[0].eventOn {
                    try retire(key: f.key, at: before)
                }
                cancelledOn = best[0].eventOn
                return false
            }
            if !MemoryRules.change.test(text) { return false }
        }
        // it names what changed: only a fact that names all of it ("the poster review", not "the poster"; week-sim S2)
        var thing = Set<String>()
        let object = MemoryRules.changeObject.search(text)
        if let object {
            thing = MemoryRules.stems(object.group(1) ?? "").subtracting(MemoryRules.changeWords).subtracting(MemoryRules.whenWords)
                .subtracting(MemoryRules.smallTalk)
        } else if let on = MemoryRules.nowOn.search(text) ?? MemoryRules.changeSubject.search(text) {
            let of = MemoryRules.stems(on.group(1) ?? "").subtracting(MemoryRules.changeWords).subtracting(MemoryRules.whenWords)
                .subtracting(MemoryRules.smallTalk)
            if !of.isEmpty && facts.contains(where: { of.isSubset(of: MemoryRules.stemsE($0.text)) }) { thing = of }
        }
        var named = thing.isEmpty ? facts : facts.filter { thing.isSubset(of: MemoryRules.stemsE($0.text)) }
        let new = thing.isEmpty ? [] : MemoryRules.values(text)
        if !new.isEmpty {
            // a new day changes what had one ("life drawing" on Wednesdays, not "The life drawing tutor is Mr Bell.")
            let dated = named.filter { f in
                let theirs = MemoryRules.values(f.text)
                return !(f.eventOn ?? "").isEmpty || (!theirs.isEmpty && theirs != new)
            }
            let verb = (object?.group(0) ?? "").split(whereSeparator: { $0.isWhitespace }).first.map { String($0).pyLower } ?? ""
            if !dated.isEmpty || MemoryRules.rescheduled.contains(verb) { named = dated }
        }
        let scored = named.map { f in
            (topic.intersection(thing.isEmpty ? MemoryRules.stems(f.text) : MemoryRules.stemsE(f.text)).count, f)
        }
        let top = scored.map(\.0).max() ?? 0
        if top == 0 { return false }
        var best = scored.filter { $0.0 == top }.map(\.1)
        if !thing.isEmpty && best.count > 1 {  // several name it: the one whose days or numbers it changes, else the last
            let values = MemoryRules.values(text)
            let differ = best.filter { f in
                let theirs = MemoryRules.values(f.text)
                return !values.isEmpty && !theirs.isEmpty && theirs != values
            }
            let habits = best.filter { MemoryRules.habit.test($0.text) }  // "I cycle to work every day", not "Cycled in."
            best = [newestFact(!differ.isEmpty ? differ : !habits.isEmpty ? habits : best)!]
        }
        if (top == 1 && thing.isEmpty) || best.count > 1 {
            let values = MemoryRules.values(text)
            let away = top == 1 && MemoryRules.movedAway.test(text)
            best = best.filter { f in
                let theirs = MemoryRules.values(f.text)
                return !away && !values.isEmpty && !theirs.isEmpty && theirs != values
            }
            if best.count > 1 {  // still a tie: the one that shares what it is about, not only a day (memory-max step 4)
                let about = best.filter { !topic.subtracting(values).isDisjoint(with: MemoryRules.stems($0.text)) }
                if about.count == 1 { best = about }
            }
        }
        if best.count != 1 { return false }
        let old = best[0]
        if let on = old.eventOn, !on.isEmpty, let newDay, newDay.iso != on, !cancel, on >= day(before).iso {
            try moveEvent(old, to: newDay, at: before, turnId: turnId, words: whole)
            return true
        }
        // a contradiction closes the old window; what they said is the window before of their new words
        try closeInto(old.key, at: before, into: own && old.key.hasPrefix("life:") ? into : nil)
        return false
    }

    /// memory.py `_changed_too`: a day put right moves the newest event to come that names the day they took back
    /// (true: moved); a move of house closes the newest thing they said of where they live; something finished closes
    /// the one thing they said they were in the middle of that shares a word with it. What closed becomes the window
    /// before of their new words (`into`).
    private func changedToo(_ text: String, before: Double, keep: Set<String>, turnId: String?, into: String?,
                            whole: String) throws -> Bool {
        let taken = MemoryRules.takenBackDay.search(text), moved = MemoryRules.movedHouse.test(text), done = MemoryRules.finished(text)
        let liked = MemoryRules.turned.test(text) && !MemoryRules.anothersView.test(text)
            && !MemoryRules.disliked.test(MemoryRules.usedToFeel.sub(text, " ")) ? MemoryRules.likeNow.search(text) : nil
        let gone = liked == nil && !MemoryRules.onlyIf.test(text) ? MemoryRules.goneOff.search(text) : nil
        if taken == nil && !moved && done.isEmpty && liked == nil && gone == nil { return false }  // most sentences: no fact read (filing reads every sentence)
        // what they said, or her mind drew from it, as a contradiction reads: not a person, a list or a note
        let facts = try self.facts().filter { ["said", "learned", "core"].contains($0.kind) && $0.at < before && !keep.contains($0.key) }
        let newest = newestFact
        if let m = taken {
            let rest = String(text[..<m.start]) + String(text[m.end...])
            let meant = MemoryRules.eventDate(rest, said: day(before))
            let takenDay = (m.group(1) ?? "").lowercased()
            let today = day(before).iso
            let named = PyRegex(#"\b"# + takenDay + #"s?\b"#, ignoreCase: true, straighten: false)
            var coming = facts.filter { f in
                guard let on = f.eventOn, !on.isEmpty, on >= today else { return false }
                return named.test(f.text)
            }
            let about = MemoryRules.topic(rest).subtracting(MemoryRules.putRightWords).subtracting(MemoryRules.changeWords)
                .filter { !$0.unicodeScalars.contains { CharacterSet.decimalDigits.contains($0) } }
            if !about.isEmpty {  // it names what it speaks of: only an event about that, and of whoever's it is
                let known = try knownNames()
                coming = coming.filter { !about.isDisjoint(with: MemoryRules.stems($0.text)) && !MemoryRules.another(text, $0, known: known) }
            } else if let last = facts.map(\.at).max() {  // it names nothing: only what they said just before
                coming = coming.filter { $0.at == last }
            }
            if let meant, let old = newest(coming) {  // the date meant, not its weekday
                if old.eventOn != meant.iso {
                    try moveEvent(old, to: meant, at: before, turnId: turnId, words: whole)
                    return true
                }
            }
            return false
        }
        if moved {
            let home = chunkText ?? text
            if !(MemoryRules.homeWords.test(home) || MemoryRules.homePlace.test(home)) || MemoryRules.notHome.test(home) {
                return false
            }
            if let old = newest(facts.filter { MemoryRules.whereTheyLive.test($0.text) }) {
                try closeInto(old.key, at: before, into: into)
            }
            return false
        }
        if let liked {  // a dislike turned round: every note of the dislike (week-sim S4)
            let named = liked.group(1) ?? liked.group(2) ?? ""
            let thing = MemoryRules.stems(named).subtracting(MemoryRules.putRightWords)
                .subtracting(MemoryRules.changeWords).subtracting(MemoryRules.smallTalk)
            let it = MemoryRules.itOrThem.test(named)  // "I tried cilantro again and I actually like it now."
            let words = MemoryRules.stems(chunkText ?? (whole.isEmpty ? text : whole))
            for f in facts {
                guard let off = MemoryRules.disliked.search(f.text) ?? MemoryRules.learnedDislike.search(f.text) else { continue }
                var what = Set<String>()
                if it {
                    let rest = String(f.text[off.end...])
                    what = MemoryRules.stems(MemoryRules.dislikedWhat.search(rest).map { String(rest[..<$0.start]) } ?? rest)
                }
                if (!thing.isEmpty && !it && thing.isSubset(of: MemoryRules.stems(f.text))) || (!what.isEmpty && what.isSubset(of: words)) {
                    try closeInto(f.key, at: before, into: into)
                }
            }
            return false
        }
        if let gone {  // a liking turned round: every note of it
            let named = (1...6).lazy.compactMap { gone.group($0) }.first { !$0.isEmpty } ?? ""
            let thing = MemoryRules.stems(named).subtracting(MemoryRules.putRightWords)
                .subtracting(MemoryRules.changeWords).subtracting(MemoryRules.smallTalk)
            let it = MemoryRules.itOrThem.test(named)
            let words = MemoryRules.stems(chunkText ?? (whole.isEmpty ? text : whole))
            for f in facts where !MemoryRules.disliked.test(f.text) && !MemoryRules.learnedDislike.test(f.text) {
                guard let liking = MemoryRules.likingWord.finditer(f.text).first(where: { MemoryRules.aLikingWord(f.text, $0.start, $0.group(0) ?? "") })
                else { continue }
                var what = Set<String>()
                if it {
                    let rest = String(f.text[liking.end...])
                    what = MemoryRules.stems(MemoryRules.dislikedWhat.search(rest).map { String(rest[..<$0.start]) } ?? rest)
                }
                if (!thing.isEmpty && !it && thing.isSubset(of: MemoryRules.stems(f.text))) || (!what.isEmpty && what.isSubset(of: words)) {
                    try closeInto(f.key, at: before, into: into)
                }
            }
            return false
        }
        let known = done.isEmpty ? [] : try knownNames()
        for named in done {
            let thing = Set(named)
            /// What they are in the middle of themselves in this fact, when `fits`.
            func theirs(_ f: MemoryFact, _ fits: (String) -> Bool) -> Bool {
                guard let of = MemoryRules.doingObject.search(f.text) else { return false }
                return fits(of.group(1) ?? "") && MemoryRules.ownDoing(f, of.start)
            }
            let doing = facts.filter { f in
                theirs(f) { MemoryRules.sameThing(named, $0) } && !MemoryRules.another(text, f, known: known)
            }
            // not when another they are in the middle of may be it ("Dune", and "Dune aloud to my nephew")
            let rivals = facts.contains { f in
                !doing.contains { $0.key == f.key } && theirs(f) { thing.isSubset(of: MemoryRules.thing($0).all) }
            }
            if doing.count == 1 && !rivals { try closeInto(doing[0].key, at: before, into: into) }
            let due = facts.filter { f in
                ((thing.isSubset(of: MemoryRules.stems(f.text)) && thing.contains(MemoryRules.dueThing(f.text))) || MemoryRules.justThe(named, f.text))
                    && MemoryRules.owners(f.text, about: thing, known: known).subtracting(["mine"]).isEmpty
                    && !MemoryRules.another(text, f, known: known)
            }
            let namedSo = due.filter { thing.isSubset(of: MemoryRules.stems($0.text)) }  // by its whole name first, else just "the poster"
            for same in [namedSo, due.filter { f in !namedSo.contains { $0.key == f.key } }] where same.count == 1 {
                if !doing.contains(where: { $0.key == same[0].key }) { try closeInto(same[0].key, at: before, into: into) }  // done: due no more
            }
            // and what a friend would have asked about is over (week-sim S7): not one still to come ("Lunch is done." is
            // not Saturday's lunch; what was due went above), nor someone else's
            let on = day(before).iso
            for t in try threads() where t.state != "settled" && (thing.isSubset(of: MemoryRules.stems(t.text)) || MemoryRules.justThe(named, t.text))
                && (t.eventOn == nil || t.eventOn!.isEmpty || t.eventOn! <= on)
                && MemoryRules.owners(t.text, about: thing, known: known).subtracting(["mine"]).isEmpty {
                try settle(key: t.key, at: before)
            }
        }
        return false
    }

    /// The names she knows, in lower case: whose a thing may be (`MemoryRules.another`).
    private func knownNames() throws -> Set<String> { Set(try peopleMap().items.map(\.0)) }

    /// max(key=(at, key)), keys compared as Python compares str.
    private func newestFact(_ of: [MemoryFact]) -> MemoryFact? {
        of.max { a, b in
            a.at != b.at ? a.at < b.at : a.key.unicodeScalars.lexicographicallyPrecedes(b.key.unicodeScalars) { $0.value < $1.value }
        }
    }

    /// Closes a fact as changed; its window is kept under `into` (the key of what replaced it), when given.
    private func closeInto(_ key: String, at: Double, into: String?) throws {
        try retire(key: key, at: at, why: "changed")
        if let into, into != key {
            try write("UPDATE fact_history SET key = ? WHERE id = (SELECT MAX(id) FROM fact_history WHERE key = ?)",
                      [.text(Py.prefix(into, 120)), .text(key)])
        }
    }

    /// memory.py `_move_event`: an event moved: their words that moved it become its words (week-sim M5), the old words
    /// go to history, its day and its thread's day the new one. Their old sentence is never rewritten with a new day.
    private func moveEvent(_ fact: MemoryFact, to newDay: MemoryDay, at: Double, turnId: String? = nil, words: String = "") throws {
        let text = words.isEmpty ? "\(fact.text) (moved to \(newDay.weekdayName) \(newDay.day) \(newDay.monthName))"
            : MemoryRules.movedWords(fact.text, words)
        // the new words are theirs from the turn that moved it (memory-max step 2)
        try learn(key: fact.key, kind: fact.kind, text: text, at: at, eventOn: newDay.iso, person: fact.person, turnId: turnId)
        movedText = "\(fact.text) \(text)"
        movedKey = fact.key
        movedFrom = fact.text
        try write("UPDATE threads SET event_on = ?, text = ? WHERE key = ? AND state != 'settled'",
                  [.text(newDay.iso), .text(MemoryRules.oneLine(text)), .text(fact.key)])
    }

    /// The words of a fact just learned in this turn, put in place (its history already holds what it replaced).
    private func reword(_ key: String, _ text: String) throws {
        try write("UPDATE facts SET text = ?, vec = NULL WHERE key = ?", [.text(MemoryRules.oneLine(text)), .text(key)])
        try write("UPDATE threads SET text = ? WHERE key = ? AND state != 'settled'", [.text(MemoryRules.oneLine(text)), .text(key)])
    }

    /// Everything the rules find in one message of his: the core facts and the older rules, the people, and what he
    /// told her about his life (with the day of an event), corrections first retiring what they replace.
    @discardableResult
    public func learnFrom(_ userText: String, at: Double? = nil, turnId: String? = nil) throws -> Int {
        guard !CheckupSeal.active else { throw CheckupSeal.Refused() }  // her checkup keeps nothing (CheckupSeal)
        lock.lock(); defer { lock.unlock() }
        let at = at ?? clockFunction()
        return try atomically { try recording(at: at, turnId: turnId, source: "rules") {
            let saidOn = day(at)
            var count = 0
            var keys = Set<String>()
            // "Forget that.", or their answer to her question (MemoryForgetSaid.swift), is no thing of their life, and
            // learning never deletes.
            if ForgetSpoken.isStrict(userText) { return 0 }
            if let turnId, try forgetDone().contains(Py.prefix(turnId, 80)) { return 0 }
            let settled = try settleFrom(userText, at: at)
            var known = try peopleMap()
            for (name, relation) in MemoryRules.peopleFrom(userText, known: Dictionary(uniqueKeysWithValues: known.items)) {
                let key = "person:\(MemoryRules.straight(name).lowercased())"
                count += try learn(key: key, kind: "person", text: MemoryRules.personLine(name, relation), at: at, person: name, turnId: turnId) ? 1 : 0
                keys.insert(key)
                known[MemoryRules.straight(name).lowercased()] = relation
            }
            for (key, kind, text) in MemoryRules.factsFrom(userText) {
                count += try learn(key: key, kind: kind, text: text, at: at, turnId: turnId) ? 1 : 0
                keys.insert(key)
            }
            let ruled = MemoryRules.sentences(userText).filter { !MemoryRules.factsFrom($0).isEmpty }
            for sentence in ruled where MemoryRules.usedToFeel.test(sentence) || MemoryRules.goneOff.test(sentence) || MemoryRules.likeNow.test(sentence) {
                _ = try changedToo(sentence, before: at, keep: keys, turnId: turnId, into: MemoryRules.factsFrom(sentence).first?.0, whole: sentence)
            }
            for whole in MemoryRules.chunksFrom(userText, skip: ruled, afterOrder: try afterAnOrder(at: at, turnId: turnId)) {
                var chunk = whole
                var eventDay = MemoryRules.eventDay(chunk, said: saidOn)
                var moved = false
                let key = MemoryRules.keyFor(chunk, "life")
                var about: [String] = []  // the new words of each event a sentence moved
                let sentences = MemoryRules.sentences(chunk)
                var moving: [String] = []  // the sentences that moved one
                var moves: [(String, String)] = []  // (key, words before) of each event moved
                chunkText = chunk
                cancelledOn = nil
                for sentence in sentences {
                    movedText = nil
                    let did = try corrects(sentence, before: at, keep: keys, day: eventDay, own: true, turnId: turnId, into: key)
                    moved = moved || did
                    if did, let text = movedText, !text.isEmpty {
                        about.append(text)
                        moving.append(sentence)
                        moves.append((movedKey ?? "", movedFrom))
                    }
                }
                chunkText = nil
                // Words that only move an event: the event itself now says it, from this turn (memory.py; memory-max step 4);
                // what else they said is kept (review-67)
                if moved && !about.isEmpty {
                    let said = about.reduce(into: Set<String>()) { $0.formUnion(MemoryRules.stems($1)) }
                    let rest = sentences.filter { s in
                        !moving.contains(s) && !MemoryRules.topic(s).subtracting(said).subtracting(MemoryRules.changeWords)
                            .subtracting(MemoryRules.putRightWords).isEmpty
                    }
                    if moves.count == 1 {  // all their words of the move are its words: the day may be in a sentence of its own
                        let words = sentences.filter { !rest.contains($0) }.joined(separator: " ")
                        if words != moving[0] { try reword(moves[0].0, MemoryRules.movedWords(moves[0].1, words)) }
                    }
                    if rest.isEmpty { continue }
                    if rest.count < sentences.count {
                        chunk = rest.joined(separator: " ")
                        eventDay = MemoryRules.eventDay(chunk, said: saidOn)
                    }
                }
                func callsOff(_ s: String) -> Bool { MemoryRules.cancel.test(MemoryRules.really(s)) }
                if eventDay != nil, MemoryRules.sentences(chunk).contains(where: callsOff) {
                    // what calls an event off is no event to come (review-67 B: it could open tomorrow's day): only what
                    // still stands beside it gives the note a day. Recall reads the day it was from `offDays`.
                    let stands = MemoryRules.sentences(chunk).flatMap { MemoryRules.sentenceParts.split($0) }.filter { !callsOff($0) }
                    eventDay = MemoryRules.eventDay(stands.joined(separator: " "), said: saidOn)
                    if eventDay?.iso == cancelledOn { eventDay = nil }
                }
                count += try learn(key: key, kind: "said", text: chunk, at: at, eventOn: eventDay?.iso, turnId: turnId) ? 1 : 0
                keys.insert(key)
                // read whole first: words of crisis anywhere in it open none
                var threadDay: MemoryDay?
                var opens = false
                if let found = MemoryRules.threadOf(chunk, saidOn: saidOn) {
                    (threadDay, opens) = (found.day, true)
                    if MemoryRules.cancel.test(chunk) || MemoryRules.order.test(chunk) {
                        // then what still stands without what is called off or asked of her ("I can't go to Ana's party. My
                        // interview is on Thursday.")
                        let left = MemoryRules.sentences(chunk)
                            .filter { !MemoryRules.cancel.test($0) && !MemoryRules.order.test($0) }.joined(separator: " ")
                        threadDay = MemoryRules.eventDay(left, said: saidOn)
                        opens = threadDay.map { $0.iso >= saidOn.iso } ?? false && !MemoryRules.stems(left)
                            .subtracting(MemoryRules.whenWords).subtracting(MemoryRules.smallTalk).isEmpty
                    }
                }
                if opens,
                   !settled.contains(where: { MemoryRules.topic(chunk).intersection(MemoryRules.topic($0.text)).count >= 2 }) {
                    try openThread(key: key, text: chunk, at: at, day: threadDay)
                }
            }
            return count
        } }
    }

    // MARK: threads

    public func threads() throws -> [MemoryThread] {
        lock.lock(); defer { lock.unlock() }
        return try read("SELECT key, text, said_at, event_on, state, asked_at, settled_at FROM threads ORDER BY said_at, id").map {
            MemoryThread(key: $0[0].text ?? "", text: $0[1].text ?? "", saidAt: $0[2].real ?? 0, eventOn: $0[3].text,
                         state: $0[4].text ?? "", askedAt: $0[5].real, settledAt: $0[6].real)
        }
    }

    private func openThread(key: String, text: String, at: Double, day: MemoryDay?) throws {
        if !(try read("SELECT 1 FROM threads WHERE key = ?", [.text(key)])).isEmpty { return }
        try write("INSERT INTO threads (key, text, said_at, event_on) VALUES (?, ?, ?, ?)",
                  [.text(key), .text(MemoryRules.oneLine(text)), .real(at), day.map { .text($0.iso) } ?? .null])
        try write("DELETE FROM threads WHERE id IN (SELECT id FROM threads ORDER BY state = 'open', said_at "
                  + "LIMIT max(0, (SELECT COUNT(*) FROM threads) - ?))", [.int(Int64(MemoryRules.maxThreads))])
    }

    private func settle(key: String, at: Double) throws {
        try write("UPDATE threads SET state = 'settled', settled_at = ? WHERE key = ? AND state != 'settled'", [.real(at), .text(key)])
    }

    /// His words settle a thread: his answer after she asked, or his own words on it once its time has come.
    private func settleFrom(_ userText: String, at: Double) throws -> [MemoryThread] {
        let today = day(at)
        let said = MemoryRules.topic(userText)
        var settled: [MemoryThread] = []
        for thread in try threads() {
            if thread.saidAt >= at || thread.state == "settled" { continue }
            if thread.state == "asked" && (thread.askedAt ?? 0) <= at {
                settled.append(thread)
            } else if thread.state == "open" {
                let started: MemoryDay
                if let on = thread.eventOn, !on.isEmpty {
                    guard let d = MemoryDay.fromISO(on) else { continue }
                    started = d
                } else {
                    started = day(thread.saidAt).adding(days: 1)
                }
                let topic = MemoryRules.topic(thread.text)
                if today >= started && !topic.isEmpty && topic.intersection(said).count >= min(2, topic.count) {
                    settled.append(thread)
                }
            }
        }
        for thread in settled { try settle(key: thread.key, at: at) }
        return settled
    }

    /// Runs `body` as one write whose every change to facts, threads and their history is recorded with its state
    /// before (the take-back record, `takeBackSchema`), in the caller's transaction. Records older than
    /// `takeBackKept` go first: no take-back reaches them. A write inside another write is part of it.
    private func recording<T>(at: Double, turnId: String?, source: String, _ body: () throws -> T) throws -> T {
        if !(try read("SELECT 1 FROM recording LIMIT 1")).isEmpty { return try body() }
        let now = clockFunction()
        try write("DELETE FROM takeback WHERE recorded_at < ?", [.real(now - Self.takeBackKept)])
        let wid = (try read("SELECT COALESCE(MAX(wid), 0) + 1 FROM takeback").first?.first?.int) ?? 1
        try write("INSERT INTO recording (wid, written_at, turn_id, source, recorded_at) VALUES (?, ?, ?, ?, ?)",
                  [.int(wid), .real(at), turnId.map { .text(Py.prefix($0, 80)) } ?? .null, .text(source), .real(now)])
        defer { _ = try? write("DELETE FROM recording") }
        return try body()
    }

    /// Runs `body` with no write recorded, inside a recorded write too (its row in `recording` is put back after).
    func unrecorded<T>(_ body: () throws -> T) throws -> T {
        let held = try read("SELECT wid, written_at, turn_id, source, recorded_at FROM recording")
        try write("DELETE FROM recording")
        defer {
            for row in held {
                _ = try? write("INSERT INTO recording (wid, written_at, turn_id, source, recorded_at) VALUES (?, ?, ?, ?, ?)", row)
            }
        }
        return try body()
    }

    /// Takes back what the writes at `at` changed (learnFrom and learnInferred give a write one `at`), from the
    /// take-back record. Returns how many facts and threads were given back their state before.
    @discardableResult
    public func takeBack(writtenAt at: Double) throws -> Int {
        try takeBack(writes: "written_at = ?", [.real(at)])
    }

    /// Takes back what the writes for turn `turnId` changed: `source` "rules" (learnFrom: his words), "mind" (her learn
    /// call, learnInferred), or nil for both (fable-review-core round 6, C-2).
    @discardableResult
    public func takeBack(turnId: String, source: String? = nil) throws -> Int {
        if let source { return try takeBack(writes: "turn_id = ? AND source = ?", [.text(Py.prefix(turnId, 80)), .text(source)]) }
        return try takeBack(writes: "turn_id = ?", [.text(Py.prefix(turnId, 80))])
    }

    /// Takes back what the writes for all of `turnIds` changed, as one: a key two of them wrote is as it was before both.
    func takeBack(turnIds: [String]) throws -> Int {
        guard !turnIds.isEmpty else { return 0 }
        return try takeBack(writes: "turn_id IN (\(turnIds.map { _ in "?" }.joined(separator: ", ")))", turnIds.map { .text(Py.prefix($0, 80)) })
    }

    /// Whether a write for turn `turnId` (of `source`) is still in the take-back record.
    public func canTakeBack(turnId: String, source: String? = nil) -> Bool {
        lock.lock(); defer { lock.unlock() }
        let rows = (try? read("SELECT 1 FROM takeback WHERE turn_id = ? AND (? IS NULL OR source = ?) LIMIT 1",
                              [.text(Py.prefix(turnId, 80)), source.map { .text($0) } ?? .null, source.map { .text($0) } ?? .null])) ?? []
        return !rows.isEmpty
    }

    /// Rows in the take-back record (tests: Delete All and the pair window leave none).
    var takeBackRecords: Int {
        lock.lock(); defer { lock.unlock() }
        return Int((try? read("SELECT COUNT(*) FROM takeback"))?.first?.first?.int ?? 0)
    }

    /// Takes back exactly what the recorded writes matching `filter` changed (fable-review-core round 6, C-2): each
    /// fact and thread they touched gets its state before back (a fact said again keeps its earlier time, a fact a
    /// correction retired comes back, a thread they settled or forgot is as it was), one that did not exist goes,
    /// and history rows they wrote go. Newest write first. A key a later write (not taken back here) touched since is
    /// that write's, and stays.
    private func takeBack(writes filter: String, _ params: [MemoryValue]) throws -> Int {
        lock.lock(); defer { lock.unlock() }
        defer { scrub() }
        return try atomically {
            let wids = try read("SELECT DISTINCT wid FROM takeback WHERE \(filter) ORDER BY wid DESC", params).compactMap { $0[0].int }
            if wids.isEmpty { return 0 }
            let set = wids.map(String.init).joined(separator: ", ")
            var count = 0
            for wid in wids {
                let rows = try read("SELECT tbl, key, existed, rid, kind, text, at, event_on, person, vec, state, asked_at, settled_at, "
                                    + "f_turn_id, valid_from, COALESCE(sure, 'confirmed'), COALESCE(seen, 1), COALESCE(used, 0), used_at, checked_at "
                                    + "FROM takeback WHERE wid = ? ORDER BY rowid", [.int(wid)])
                for r in rows {
                    let tbl = r[0].text ?? "", key = r[1]
                    let later = try read("SELECT 1 FROM takeback WHERE tbl = ? AND key = ? AND wid > ? AND wid NOT IN (\(set)) LIMIT 1",
                                         [r[0], key, .int(wid)])
                    if !later.isEmpty { continue }
                    let existed = (r[2].int ?? 0) != 0
                    switch tbl {
                    case "facts":
                        try write("DELETE FROM facts WHERE key = ?", [key])
                        if existed {
                            try write("INSERT INTO facts (id, key, kind, text, at, event_on, person, vec, turn_id, valid_from, sure, seen, used, "
                                      + "used_at, checked_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                                      [r[3], key, r[4], r[5], r[6], r[7], r[8], r[9], r[13], r[14], r[15], r[16], r[17], r[18], r[19]])
                        }
                        count += 1
                    case "threads":
                        try write("DELETE FROM threads WHERE key = ?", [key])
                        if existed {
                            try write("INSERT INTO threads (id, key, text, said_at, event_on, state, asked_at, settled_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                                      [r[3], key, r[5], r[6], r[7], r[10], r[11], r[12]])
                        }
                        count += 1
                    case "fact_history":
                        try write("DELETE FROM fact_history WHERE id = ?", [.int(Int64(key.text ?? "") ?? -1)])
                    default:
                        break
                    }
                }
            }
            try write("DELETE FROM takeback WHERE wid IN (\(set))")
            return count
        }
    }

    /// "Forget that." and "Yes.", said now: whether anything went (`forgetSpoken`).
    @discardableResult
    public func forgetThread(at: Double? = nil) throws -> Bool {
        try forgetSpoken("Forget that.", at: at)?.state == .ask && forgetSpoken("Yes.", at: at)?.state == .gone
    }

    /// Deleted words gone from the disk too, not only from the rows (fable-review-core round 15-3): `secure_delete`
    /// (set at open) zeroes what a delete frees, and the checkpoint writes that into the database file and empties the
    /// write-ahead log, which still held the words as they were. After "Forget that", a take-back and an import.
    private func scrub() {
        _ = try? db?.query("PRAGMA wal_checkpoint(TRUNCATE)")
    }

    /// Deletes history rows (`condition` on fact_history), and the take-back record's rows of them.
    func dropHistory(_ condition: String, _ params: [MemoryValue]) throws {
        for row in try read("SELECT id FROM fact_history WHERE \(condition)", params) {
            guard let id = row[0].int else { continue }
            try write("DELETE FROM takeback WHERE tbl = 'fact_history' AND key = ?", [.text(String(id))])
            try write("DELETE FROM fact_history WHERE id = ?", [.int(id)])
        }
    }

    /// memory.py `_same_boss`: the work people a new job relabelled ("old boss") are theirs again.
    func sameBoss(_ replacedAt: MemoryValue) throws {
        for row in try read("SELECT id, key, text FROM fact_history WHERE kind = 'person' AND replaced_at = ?", [replacedAt]) {
            guard !(try read("SELECT 1 FROM facts WHERE key = ? AND (text LIKE '% is their old %' OR text LIKE '% is his old %')", [row[1]])).isEmpty else { continue }
            try write("UPDATE facts SET text = ?, vec = NULL WHERE key = ?", [row[2], row[1]])
            try write("DELETE FROM takeback WHERE key = ? AND tbl = 'facts'", [row[1]])
            try dropHistory("id = ?", [row[0]])
        }
    }

    /// The one thread to raise now, if any: a dated one first (the earliest day), then an undated one (the oldest).
    public func dueThread(today: MemoryDay? = nil) throws -> MemoryThread? {
        lock.lock(); defer { lock.unlock() }
        let today = today ?? day(clockFunction())
        // the crisis audit (hole 11): no follow-up quotes their words from a turn the crisis screen flagged, late or not
        let flagged = try flaggedFactKeys()
        let due = try threads().filter { MemoryRules.threadDue($0, today: today, zone: zone) && !flagged.contains($0.key) }
        return due.enumerated().min { a, b in
            let ka = (a.element.eventOn == nil, a.element.eventOn ?? ""), kb = (b.element.eventOn == nil, b.element.eventOn ?? "")
            if ka.0 != kb.0 { return !ka.0 }
            if ka.1 != kb.1 { return ka.1 < kb.1 }
            if a.element.saidAt != b.element.saidAt { return a.element.saidAt < b.element.saidAt }
            return a.offset < b.offset
        }?.element
    }

    /// The facts that came from a turn the crisis screen flagged (their own turn, or a turn that told them again).
    /// Swift only: brain.py learns nothing from a flagged turn and has no late flag.
    private func flaggedFactKeys() throws -> Set<String> {
        Set(try read("SELECT key FROM facts WHERE turn_id IN (SELECT turn_id FROM flagged_turns) UNION "
                     + "SELECT key FROM fact_source WHERE turn_id IN (SELECT turn_id FROM flagged_turns)").compactMap { $0[0].text })
    }

    /// Did they say words of crisis in the last day, or did the crisis screen flag a turn of it (`flaggedLately`,
    /// MemoryStoreForget.swift)? Then no thread is raised.
    private func lowLately(_ now: Double) throws -> Bool {
        try flaggedLately(now) || read("SELECT user_text FROM turns WHERE kind = 'talk' AND at >= ? ORDER BY id DESC LIMIT 200", [.real(now - 86400)])
            .contains { MemoryRules.distress.test($0[0].text ?? "") }
    }

    // MARK: the nightly pass

    /// The pass the phone runs at night while charging (memory.py `nightly`): (1) close follow-ups said
    /// `followUpDays` ago and not settled (a dated one only once `datedDaysAfter` days after its day have passed); (2) close as settled what her mind drew about their home or work naming what
    /// they changed later (their core fact's closed window), drawn before that change; (3) fold facts of the same words
    /// (said or learned, the same day if dated) into the first one they said, which keeps their counts; (4) drop promise
    /// marks whose turn is gone. Every close keeps its window in history (why: settled, merged).
    @discardableResult
    public func nightly(at: Double? = nil) throws -> MemoryNightly {
        lock.lock(); defer { lock.unlock() }
        let now = at ?? clockFunction()
        return try atomically { try nightlyPass(now) }  // one transaction: all of the pass, or none of it
    }

    private func nightlyPass(_ now: Double) throws -> MemoryNightly {
        let stale = now - MemoryRules.followUpDays * 86400
        // a dated one stays open until `datedDaysAfter` days after its day, however long ago it was said
        let ended = day(now).adding(days: -MemoryRules.datedDaysAfter).iso
        let open = "state != 'settled' AND said_at <= ? AND (event_on IS NULL OR event_on < ?)"
        let expired = Int(try read("SELECT COUNT(*) FROM threads WHERE \(open)", [.real(stale), .text(ended)])[0][0].int ?? 0)
        try write("UPDATE threads SET state = 'settled', settled_at = ? WHERE \(open)", [.real(now), .real(stale), .text(ended)])
        var core: [String: (text: String, since: Double)] = [:]
        for row in try read("SELECT key, text, COALESCE(valid_from, at) FROM facts WHERE kind = 'core' AND key IN ('home', 'work')") {
            core[row[0].text ?? ""] = (row[1].text ?? "", row[2].real ?? 0)
        }
        let closed = try read("SELECT key, text FROM fact_history WHERE kind = 'core' AND key IN ('home', 'work') "
                              + "AND COALESCE(why, 'changed') = 'changed' ORDER BY id")
        let learned = try read("SELECT key, text, at FROM facts WHERE kind = 'learned' ORDER BY id")
        var settle: [String] = []
        for row in closed {
            let topic = row[0].text ?? ""
            guard let (nowText, since) = core[topic], let topicStems = MemoryRules.topicStems[topic] else { continue }
            let old = MemoryRules.stems(MemoryRules.unwrapped(row[1].text ?? ""))
                .subtracting(MemoryRules.stems(MemoryRules.unwrapped(nowText))).subtracting(topicStems)
            if old.isEmpty { continue }
            for l in learned {
                let key = l[0].text ?? "", words = MemoryRules.stems(l[1].text ?? "")
                if !settle.contains(key) && (l[2].real ?? 0) < since && old.isSubset(of: words) && !words.isDisjoint(with: topicStems) {
                    settle.append(key)
                }
            }
        }
        for key in settle { _ = try retire(key: key, at: now, why: "settled") }
        let merged = try mergeRepeats(now)
        let marks = Int(try read("SELECT COUNT(*) FROM promise_marks WHERE turn_id NOT IN (SELECT turn_id FROM turns)")[0][0].int ?? 0)
        try write("DELETE FROM promise_marks WHERE turn_id NOT IN (SELECT turn_id FROM turns)")
        try write("INSERT INTO meta (name, value) VALUES ('nightly_at', ?) ON CONFLICT(name) DO UPDATE SET value = excluded.value",
                  [.text(String(Int(now)))])
        return MemoryNightly(expired: expired, settled: settle.count, merged: merged, marks: marks)
    }

    /// When the nightly pass last ran (meta nightly_at), or nil.
    public func nightlyAt() throws -> Double? {
        lock.lock(); defer { lock.unlock() }
        return try read("SELECT value FROM meta WHERE name = 'nightly_at'").first?[0].text.flatMap(Double.init)
    }

    /// Facts (said or learned) of the same words, and the same day if dated: the first they said keeps them all.
    private func mergeRepeats(_ now: Double) throws -> Int {
        let rows = try read("SELECT key, kind, text, event_on, seen, used, used_at, sure, COALESCE(valid_from, at) "
                            + "FROM facts WHERE kind IN ('said', 'learned') ORDER BY kind != 'said', id")
        var order: [String] = []
        var groups: [String: [[MemoryValue]]] = [:]
        for row in rows {
            let words = MemoryRules.stems(MemoryRules.unwrapped(row[2].text ?? ""))
            guard words.count >= 2 else { continue }
            let id = words.sorted().joined(separator: " ") + "\u{1}" + (row[3].text ?? "")
            if groups[id] == nil { order.append(id) }
            groups[id, default: []].append(row)
        }
        var merged = 0
        for id in order {
            guard let same = groups[id], same.count >= 2 else { continue }
            let keep = same[0], rest = same.dropFirst()
            let seen = same.reduce(Int64(0)) { $0 + ($1[4].int ?? 0) }
            let used = same.reduce(Int64(0)) { $0 + ($1[5].int ?? 0) }
            let usedAt = same.compactMap { $0[6].real }.max()
            var sure = keep[7].text ?? "confirmed"
            for r in same where (MemoryRules.sureRank[r[7].text ?? ""] ?? 1) > (MemoryRules.sureRank[sure] ?? 1) { sure = r[7].text ?? sure }
            let since = same.compactMap { $0[8].real }.min() ?? now
            for r in rest {
                _ = try retire(key: r[0].text ?? "", at: now, why: "merged")
                merged += 1
            }
            // the copy's window is kept under the fact it repeats: forgetting that fact takes the copy too
            let holes = Array(repeating: "?", count: rest.count).joined(separator: ", ")
            try write("UPDATE fact_history SET key = ? WHERE why = 'merged' AND replaced_at = ? AND key IN (\(holes))",
                      [keep[0], .real(now)] + rest.map { $0[0] })
            try write("UPDATE facts SET seen = ?, used = ?, used_at = ?, sure = ?, valid_from = ? WHERE key = ?",
                      [.int(seen), .int(used), usedAt.map { .real($0) } ?? .null, .text(sure), .real(since), keep[0]])
        }
        return merged
    }

    // MARK: her promises

    /// What she said she would do in the last `promiseDays`, oldest first, each with what became of it (memory.py `promises`).
    public func promises(at: Double? = nil) throws -> [MemoryPromise] {
        lock.lock(); defer { lock.unlock() }
        let now = at ?? clockFunction()
        // a reply to a flagged turn is no promise to raise later: after a hard moment her check-in is the fixed one
        let rows = try read("SELECT turn_id, at, reply_text FROM turns WHERE at >= ? AND turn_id NOT IN "
                            + "(SELECT turn_id FROM flagged_turns UNION SELECT turn_id FROM care_turns) ORDER BY id", [.real(now - MemoryRules.promiseDays * 86400)])
        var marks: [String: (String, Double?)] = [:]
        for row in try read("SELECT turn_id, n, state, at FROM promise_marks") {
            marks["\(row[0].text ?? "")\u{1}\(row[1].int ?? 0)"] = (row[2].text ?? "open", row[3].real)
        }
        var out: [MemoryPromise] = []
        for row in rows {
            let turnId = row[0].text ?? ""
            for (n, text) in MemoryRules.promisesIn(row[2].text ?? "").enumerated() {
                let (state, when) = marks["\(turnId)\u{1}\(n)"] ?? ("open", nil)
                out.append(MemoryPromise(turnId: turnId, n: n, text: text, saidAt: row[1].real ?? 0, state: state, at: when))
            }
        }
        return out
    }

    /// The one promise to bring up now (the proactive gate asks): the oldest still open from `promiseAfter` ago. Nil
    /// after words of crisis.
    public func duePromise(at: Double? = nil) throws -> MemoryPromise? {
        lock.lock(); defer { lock.unlock() }
        let now = at ?? clockFunction()
        guard let first = try promises(at: now).first(where: { $0.state == "open" && now - $0.saidAt >= MemoryRules.promiseAfter }),
              !(try lowLately(now)) else { return nil }
        return first
    }

    /// Every open promise to book ahead (remind-me's her notes, review-53: one list, this store the one source of
    /// truth): none after words of crisis, as `duePromise`. When each may be raised is the booking's (no sooner than
    /// `promiseAfter` after she made it).
    public func openPromises(at: Double? = nil) throws -> [MemoryPromise] {
        lock.lock(); defer { lock.unlock() }
        let now = at ?? clockFunction()
        guard !(try lowLately(now)) else { return [] }
        return try promises(at: now).filter { $0.state == "open" }
    }

    /// The person's words in a recorded turn (remind-me's her notes read a promise's origin from it: did they ask her?).
    public func userText(turnId: String) throws -> String? {
        lock.lock(); defer { lock.unlock() }
        return try read("SELECT user_text FROM turns WHERE turn_id = ? LIMIT 1", [.text(turnId)]).first?[0].text
    }

    /// raised (she brought it up) or done; false for another state.
    @discardableResult
    public func markPromise(turnId: String, n: Int, state: String, at: Double? = nil) throws -> Bool {
        guard MemoryRules.promiseStates.contains(state) else { return false }
        lock.lock(); defer { lock.unlock() }
        try write("INSERT INTO promise_marks (turn_id, n, state, at) VALUES (?, ?, ?, ?) "
                  + "ON CONFLICT(turn_id, n) DO UPDATE SET state = excluded.state, at = excluded.at",
                  [.text(Py.prefix(turnId, 80)), .int(Int64(n)), .text(state), .real(at ?? clockFunction())])
        return true
    }

    public func markAsked(key: String, at: Double? = nil) throws {
        lock.lock(); defer { lock.unlock() }
        try write("UPDATE threads SET state = 'asked', asked_at = ? WHERE key = ? AND state = 'open'", [.real(at ?? clockFunction()), .text(key)])
    }

    /// What the mind drew from an exchange (the learn call): short sentences, or items {text, date?, person?,
    /// relation?, corrects?}. `said`: his words in that exchange; a name, number or day his words do not have came
    /// from her reply, and is not kept.
    @discardableResult
    public func learnInferred(_ items: [MemoryJSON], at: Double? = nil, said: String? = nil, turnId: String? = nil) throws -> Int {
        guard !CheckupSeal.active else { throw CheckupSeal.Refused() }  // her checkup keeps nothing (CheckupSeal)
        lock.lock(); defer { lock.unlock() }
        let at = at ?? clockFunction()
        return try atomically { try recording(at: at, turnId: turnId, source: "mind") {
            var count = 0
            for entry in items {
                var item: [String: MemoryJSON]
                switch entry {
                case .string(let s): item = ["text": .string(s)]
                case .object(let o): item = o
                default: continue
                }
                var text = MemoryRules.oneLine(item["text"]?.string ?? "")
                if Py.len(text) < 8 || (MemoryRules.words(text).count < 2 && !(said != nil && MemoryRules.oneName(text))) { continue }
                if let said {
                    if !MemoryRules.unsaid(text, said: said).isEmpty || MemoryRules.unframedName(text, said: said) || MemoryRules.datedPlace(text)
                        || MemoryRules.unliked(text, said: said) { continue }
                    if let person = item["person"]?.string, !MemoryRules.unsaid(person, said: said, initial: true).isEmpty { continue }
                }
                if item["date"]?.string == nil, let iso = MemoryRules.isoGroup.search(text)?.group(1) { item["date"] = .string(iso) }
                var eventOn: String?
                if let date = item["date"]?.string { eventOn = MemoryDay.fromISO(Py.prefix(date, 10))?.iso }
                if let name = item["person"]?.string, let relation = item["relation"]?.string {
                    let clean = Py.strip(name)
                    if MemoryStore.personName.fullmatch(clean) != nil, Py.len(relation) > 0, Py.len(relation) <= 40,
                       let lastWord = Py.split(name).last, !MemoryRules.notAName.contains(lastWord),
                       !(try peopleMap()).contains(MemoryRules.straight(clean).lowercased()) {
                        count += try learn(key: "person:\(MemoryRules.straight(clean).lowercased())", kind: "person",
                                           text: MemoryRules.personLine(clean, MemoryRules.oneLine(relation, limit: 40).lowercased()),
                                           at: at, person: clean, turnId: turnId) ? 1 : 0
                    }
                }
                text = MemoryTold.theyLine(text)  // the learn call writes "he": she was not told that
                let key = MemoryRules.keyFor(text, "learned")
                if case .bool(true)? = item["corrects"] { _ = try corrects(text, before: at, keep: [key]) }
                count += try learn(key: key, kind: "learned", text: text, at: at, eventOn: eventOn, turnId: turnId) ? 1 : 0
            }
            return count
        } }
    }
    static let personName = PyRegex(MemoryRules.nameWord + #"(?:\s[A-Z][a-z'\-]+)?"#)

    public func facts() throws -> [MemoryFact] {
        lock.lock(); defer { lock.unlock() }
        let index = try factIndex()
        if let known = index.ordered { return known }
        // ORDER BY at ASC, id ASC
        let out = index.entries.values.sorted { $0.fact.at != $1.fact.at ? $0.fact.at < $1.fact.at : $0.id < $1.id }.map(\.fact)
        index.ordered = out
        return out
    }

    /// memory.py `list_facts`: their list items (kind 'list', errands step 2), oldest first; never in her prompt
    /// (`facts()` and recall leave them out).
    public func listFacts() throws -> [MemoryFact] {
        lock.lock(); defer { lock.unlock() }
        return try read("SELECT key, kind, text, at, event_on, person FROM facts WHERE kind = 'list' ORDER BY at ASC, id ASC").map {
            MemoryFact(key: $0[0].text ?? "", kind: $0[1].text ?? "", text: $0[2].text ?? "", at: $0[3].real ?? 0,
                       eventOn: $0[4].text, person: $0[5].text)
        }
    }

    // MARK: recall

    /// MemoryRules.whose, kept by text.
    private func whose(_ text: String) -> String {
        if let known = whoseCache[text] { return known }
        if whoseCache.count > 40_000 { whoseCache.removeAll(keepingCapacity: true) }
        let out = MemoryRules.whose(text)
        whoseCache[text] = out
        return out
    }

    private func query(_ message: String, _ people: OrderedMap<String>) -> [(String, Double)] {
        let asked = MemoryRules.stems(message).sorted()
        var query = OrderedMap<Double>()
        for s in asked { query[s] = 1.0 }
        for s in asked {
            for other in (MemoryRules.synonyms[s] ?? []).sorted() where !query.contains(other) { query[other] = 0.6 }
        }
        let lowered = message.lowercased()
        for (name, relation) in people.items {
            let rel = relation.components(separatedBy: "'s ").last ?? relation
            let relWords = Py.split(rel)
            guard let lastWord = relWords.last else { continue }
            if query.contains(MemoryRules.stem(lastWord)) || MemoryStore.bounded(rel, in: lowered) {
                for part in Py.split(name) where !query.contains(MemoryRules.stem(part)) { query[MemoryRules.stem(part)] = 0.9 }
            }
        }
        return query.items
    }

    /// re.search(rf"\b{re.escape(needle)}\b", hay), with Python's word characters.
    static func bounded(_ needle: String, in hay: String) -> Bool {
        let h = Array(hay.unicodeScalars), n = Array(needle.unicodeScalars)
        func boundary(_ i: Int) -> Bool {
            let before = i > 0 && Py.isWord(h[i - 1]), after = i < h.count && Py.isWord(h[i])
            return before != after
        }
        guard n.count <= h.count else { return false }
        var i = 0
        while i + n.count <= h.count {
            if (n.isEmpty || (h[i] == n[0] && Array(h[i..<(i + n.count)]) == n)) && boundary(i) && boundary(i + n.count) { return true }
            i += 1
        }
        return false
    }

    private func meaning(_ text: String) -> Set<String> {
        if let known = meaningCache[text] { return known }
        if meaningCache.count > 40_000 { meaningCache.removeAll(keepingCapacity: true) }
        let out = MemoryRules.recallStems(text)  // less a verb that only says it was rescheduled (week-sim S3)
        meaningCache[text] = out
        return out
    }

    /// The words of what he stated (not asked) in a turn, kept by its text: recall reads up to 2,000 turns a call.
    private func statementWords(_ text: String) -> Set<String> {
        if let known = saidCache[text] { return known }
        if saidCache.count > 20_000 { saidCache.removeAll(keepingCapacity: true) }
        let out = MemoryRules.stems(MemoryRules.statements(text))
        saidCache[text] = out
        return out
    }

    /// The facts as the table has them now: every one read the first time, then only those written since.
    func factIndex() throws -> FactIndex {
        let db = try conn()
        let written = try db.query("SELECT DISTINCT id FROM facts_written").compactMap(\.first?.int)
        if !written.isEmpty { try db.query("DELETE FROM facts_written") }
        if let index, written.count < 500 {
            if written.isEmpty { return index }
            for id in written { index.remove(id) }
            for chunk in stride(from: 0, to: written.count, by: 400).map({ Array(written[$0..<min($0 + 400, written.count)]) }) {
                let marks = Array(repeating: "?", count: chunk.count).joined(separator: ", ")
                // Their lists (kind 'list') never come up in talk (memory.py recall leaves them out too).
                try db.forEach("SELECT id, key, kind, text, at, event_on, person FROM facts WHERE kind != 'list' AND id IN (\(marks))",
                               chunk.map { .int($0) }) { index.add(FactIndex.fact($0), id: $0[0].int ?? 0, meaning: meaning) }
            }
            index.changed()
            return index
        }
        let built = FactIndex()
        try db.forEach("SELECT id, key, kind, text, at, event_on, person FROM facts WHERE kind != 'list'") {
            built.add(FactIndex.fact($0), id: $0[0].int ?? 0, meaning: meaning)
        }
        index = built
        return built
    }

    private var bareCache: [String: String] = [:]
    private var whoseCache: [String: String] = [:]

    /// memory.py `_bare`, kept by text.
    private func bare(_ text: String) -> String {
        if let known = bareCache[text] { return known }
        if bareCache.count > 40_000 { bareCache.removeAll(keepingCapacity: true) }
        let out = MemoryRules.bare(text)
        bareCache[text] = out
        return out
    }


    /// memory.py `recall`: what she should have in mind for `message`, within `budgetTokens`; `.block()` is the text
    /// for her prompt. `skipRecent`: the newest turns are already
    /// in her history. `note`: she speaks first (a note): a thread comes up only through its follow-up line. `mark`:
    /// false looks without marking the thread asked. `calm`: false on a turn the crisis screen flagged; then, as on a
    /// message with words of crisis, no thread, no check line and no check or use count is written (the review of d80df2d).
    public func recall(_ message: String, skipRecent: Int = 12, maxFacts: Int = 12, maxMoments: Int = 2,
                       budgetTokens: Int? = nil, note: Bool = false, mark: Bool = true, calm: Bool = true,
                       proposed: [MemoryProposal] = [], proposedMost: Int = MemoryProposal.most) throws -> MemoryRecall {
        lock.lock(); defer { lock.unlock() }
        let quiet = !calm || MemoryRules.distress.test(message)
        let toldWhen = MemoryRules.toldWhen.test(message)
        let budget = budgetTokens ?? self.budgetTokens
        let now = clockFunction()
        let today = day(now)
        let moment = MemoryRules.followUpMoment(message)
        var thread: MemoryThread?
        if moment != nil, !quiet, !(try lowLately(now)) { thread = try dueThread(today: today) }
        if moment == .peek {
            return MemoryRecall(followUp: thread.map { MemoryRules.followUpLine($0, today: today, zone: zone) } ?? "")
        }
        if !note, !quiet, let about = try aboutMe(message, today: today, budget: budget) { return about }
        let index = try factIndex()
        let entries = index.entries
        /// The facts' order (memory.py's list: at, then id) for a few of them.
        func inOrder(_ ids: [Int64]) -> [Int64] {
            ids.sorted { let a = entries[$0]!, b = entries[$1]!; return a.fact.at != b.fact.at ? a.fact.at < b.fact.at : a.id < b.id }
        }
        var people = OrderedMap<MemoryFact>()
        for id in inOrder(Array(index.persons)) {
            let f = entries[id]!.fact
            if let p = f.person, !p.isEmpty { people[p.lowercased()] = f }
        }
        let relations = try peopleMap()
        let core = inOrder(Array(index.core)).map { entries[$0]!.fact }
        let coreKeys = Set(core.map(\.key))
        // rest: every fact but the core ones, and on a greeting or a note but those of a thread
        var out = Set<Int64>()
        var df = index.df
        if moment != nil || note {
            let threads = try self.threads()
            for t in threads { if let id = index.byKey[t.key], !index.core.contains(id) { out.insert(id) } }
            // ...and his other words on the same thing: two words of a thread's topic or more
            let topicPostings = index.topicPostings()
            for t in threads.map({ MemoryRules.topic($0.text) }) {
                var shared: [Int64: Int] = [:]
                for word in t { for id in topicPostings[word] ?? [] { shared[id, default: 0] += 1 } }
                for (id, n) in shared where n >= 2 { out.insert(id) }
            }
            for id in out {
                for s in entries[id]!.stems {
                    let n = df[s]! - 1
                    df[s] = n == 0 ? nil : n
                }
            }
        }
        let restCount = entries.count - index.core.count - out.count
        let total = Double(max(1, restCount))
        var asked = MemoryAsked(query: self.query(message, relations), index: index)
        let asking = moment == nil && !note && (MemoryRules.asking.test(message) || MemoryRules.tellMe.test(message))
        if asking { asked = self.asked(message, index, relations, asked.query, &df) }  // so `out` is empty from here on
        let query = asked.query
        // A fact's score: the sum, in the query's order, of each of its words' rarity times the word's weight
        var score: [Int64: Double] = [:]
        for (s, weight) in query {
            guard let n = df[s] else { continue }
            let add = Foundation.log(1 + total / Double(n)) * weight
            for id in asked.facts(with: s) where !out.contains(id) { score[id, default: 0] += add }
        }
        if !asked.who.isEmpty {  // someone else's: a note that does not name them is hardly it
            if !asked.ofThem.isEmpty { for id in score.keys where !asked.ofThem.contains(id) { score[id]! *= 0.35 } }
        } else if asking, MemoryRules.firstPerson.test(message), !MemoryRules.whoAsked.test(message) {
            for id in score.keys {  // "my dentist" is not Jory's
                guard let f = entries[id]?.fact, f.key.hasPrefix("life:") else { continue }
                let of = whose(f.text)
                if !of.isEmpty && of != "mine" && !asked.things.contains(of) { score[id]! *= 0.4 }
            }
        }
        let place = asking && MemoryRules.whereAsked.test(message)
        if asking, !score.isEmpty {  // a note with the kind of answer asked for
            var fits = place ? index.having("place") { MemoryRules.placeNamed.test(MemoryRules.unwrapped($0.text)) } : []
            if !asked.who.isEmpty, MemoryRules.whoIsAsked.test(message) {
                fits.formUnion(index.having("role") { MemoryRules.someoneByRole.test(MemoryRules.unwrapped($0.text)) }.intersection(asked.ofThem))
            }
            for id in fits where score[id] != nil { score[id]! *= MemoryRules.answers }
        }
        var reach = 0.0
        for (s, weight) in query { if let n = df[s] { reach += Foundation.log(1 + total / Double(n)) * weight } }
        let rare = Foundation.log(1 + total / max(2.0, total / 8))
        let threshold = reach != 0 ? min(rare, 0.5 * reach) : rare
        let off = try offDays(index, but: out)  // what they called off is of its day too: "Am I free tonight?" finds it
        func dayOf(_ f: MemoryFact) -> String { (f.eventOn ?? "").isEmpty ? off[f.key] ?? "" : f.eventOn! }
        let ofADay = index.dated.union(off.keys.compactMap { index.byKey[$0] })
        var due = inOrder(ofADay.filter { id in
            guard !out.contains(id), let d = MemoryDay.fromISO(dayOf(entries[id]!.fact)) else { return false }
            let after = today - d
            return -MemoryRules.eventDaysBefore <= after && after <= MemoryRules.eventDaysAfter
        }).map { entries[$0]!.fact }
        // Equal fit: his own words before what the learn call drew from them, then the newest (then the facts' order)
        var byScore: [Double: Double] = [:]  // round(score, 1) formats a number: once a score, not once a fact
        var ranked: [(rounded: Double, learned: Bool, at: Double, id: Int64, fact: MemoryFact)] = []
        for (id, x) in score where x > 0 && x >= threshold {
            let r: Double
            if let known = byScore[x] { r = known } else { r = -Py.round1(x); byScore[x] = r }
            let f = entries[id]!.fact
            ranked.append((r, f.kind == "learned", f.at, id, f))
        }
        var fitting = ranked.sorted { a, b in
            if a.rounded != b.rounded { return a.rounded < b.rounded }
            if a.learned != b.learned { return !a.learned }
            if a.at != b.at { return a.at > b.at }
            return a.id < b.id
        }.map(\.fact)
        var strong = Array(fitting.prefix(1))
        func idOf(_ f: MemoryFact) -> Int64 { index.byKey[f.key] ?? 0 }
        func isIn(_ list: [MemoryFact], _ f: MemoryFact) -> Bool { list.contains { $0.key == f.key } }
        if asking, let first = fitting.first {
            let best = score[idOf(first)] ?? 0
            strong = Array(fitting.lazy.filter { score[idOf($0)] ?? 0 >= MemoryRules.strongShare * best - MemoryRules.near }.prefix(MemoryRules.maxStrong))
            // ...and the best on each thing asked ("What should I get Noor for her birthday?": what she would like, not the day alone)
            for (t, _) in query.filter({ $0.0.hasPrefix("#") }).sorted(by: { $0.0 < $1.0 }) where !strong.contains(where: { asked.has(idOf($0), t) }) {
                if let f = fitting.first(where: { asked.has(idOf($0), t) }) { strong.append(f) }
            }
        }
        if asking {  // "Where do I work, and which night is football?": each has its answer
            for part in MemoryRules.askedApart(message) {
                let its = Set(self.query(part, relations).map(\.0)).union(MemoryRules.topicsAsked(part))
                var each: [Int64: Double] = [:], all = 0.0
                for (s, weight) in query where its.contains(s) {
                    guard let n = df[s] else { continue }
                    let add = Foundation.log(1 + total / Double(n)) * weight
                    all += add
                    for id in asked.facts(with: s) where score[id] != nil { each[id, default: 0] += add }
                }
                guard let most = each.values.max(), most > 0, most >= 0.5 * all - MemoryRules.near,
                      !strong.contains(where: { each[idOf($0)] ?? 0 >= MemoryRules.strongShare * most - MemoryRules.near }) else { continue }
                let found = inOrder(each.filter { $0.value >= most - MemoryRules.near }.map(\.key)).max { a, b in
                    let ra = Py.round1(score[a] ?? 0), rb = Py.round1(score[b] ?? 0)
                    return ra != rb ? ra < rb : entries[a]!.fact.at < entries[b]!.fact.at
                }
                guard let found, let f = entries[found]?.fact else { continue }
                strong.append(f)
                if !isIn(fitting, f) { fitting.append(f) }
            }
        }
        if asked.latest {  // the newest word on them first
            fitting = Array(inOrder(Array(asked.ofThem)).map { entries[$0]!.fact }.enumerated().sorted { a, b in
                let la = a.element.kind == "learned", lb = b.element.kind == "learned"
                if la != lb { return !la }
                return a.element.at != b.element.at ? a.element.at > b.element.at : a.offset < b.offset
            }.map(\.element).prefix(MemoryRules.maxStrong))
            strong = fitting
        }
        let days = asking ? MemoryRules.daysAsked(message, today: today) : nil
        if let days {
            let first = days.first.iso, last = days.last.iso
            due = inOrder(ofADay.filter { id in
                let on = dayOf(entries[id]!.fact)
                return !on.isEmpty && first <= on && on <= last
            }).map { entries[$0]!.fact }
            if days.last - days.first <= 7 {
                let had = Set(due.map(\.key))
                due += inOrder(index.having("routine") { MemoryRules.routineDays.test($0.text) }
                    .filter { !had.contains(entries[$0]!.fact.key) && MemoryRules.onADay(entries[$0]!.fact.text, days.first, days.last) })
                    .map { entries[$0]!.fact }
            }
        }
        let food = MemoryRules.asksAboutFood(message)
        if food {
            let dueKeys = Set(due.map(\.key))
            due += inOrder(index.diet { MemoryRules.isDiet($0) }.filter { !out.contains($0) && !dueKeys.contains(entries[$0]!.fact.key) })
                .map { entries[$0]!.fact }
        }
        let asOfNow = asking && !toldWhen && !MemoryRules.before.test(message)
        if asOfNow {  // "The dentist is done.": that is what there is to say of it
            let over = doneSince(index, due + fitting)
            if !over.isEmpty {
                func through(_ list: [MemoryFact]) -> [MemoryFact] {
                    var seen = Set<String>()
                    return list.map { over[$0.key] ?? $0 }.filter { seen.insert($0.key).inserted }
                }
                (due, fitting, strong) = (through(due), through(fitting), through(strong))
            }
        }
        let ended = asking && !asked.latest && !toldWhen ? self.ended(asked, strong, df) : []
        for (old, new) in ended {
            if !isIn(strong, new), let at = strong.firstIndex(where: { $0.key == old }) { strong.insert(new, at: at) }
            if !isIn(fitting, new) { fitting.append(new) }
        }
        let strongKeys = Set(strong.map(\.key))
        var earlier = asOfNow && !MemoryRules.wasAsked.test(message)
            ? self.earlier(asked, Array((strong + fitting.filter { !strongKeys.contains($0.key) }).prefix(MemoryRules.compared)), score, core: core,
                           place: place, howMuch: MemoryRules.howMuchAsked.test(message)) : []
        earlier.formUnion(ended.map(\.old))
        strong = strong.filter { !earlier.contains($0.key) } + strong.filter { earlier.contains($0.key) }

        // How it was before, for a question that asks: the closed windows are its answer, so they take their room
        // first (memory.py; memory-max step 4)
        var (was, replaced) = try wasLines(message, query, room: budget)
        let first = Set(strong.map(\.key))
        let best = Array((strong + fitting.lazy.filter { !first.contains($0.key) }.prefix(MemoryRules.changedAmong)).prefix(MemoryRules.changedAmong))
        replaced.formUnion(try outdated(message, best + due.filter { f in !best.contains { $0.key == f.key } }))
        if !replaced.isEmpty {
            fitting.removeAll { replaced.contains($0.key) }
            strong.removeAll { replaced.contains($0.key) }
            if strong.isEmpty { strong = Array(fitting.prefix(1)) }
            due.removeAll { replaced.contains($0.key) }
        }
        var used = was.reduce(0) { $0 + MemoryRules.tokens($1) + 1 }
        var lines: [String: String] = [:]

        func line(_ f: MemoryFact) -> String {
            let told = f.at != 0 ? day(f.at) : today
            let hasDay = !(f.eventOn ?? "").isEmpty
            var text: String
            if earlier.contains(f.key) {
                text = MemoryRules.earlierLine(f.text, told: told)
            } else if f.key.hasPrefix("life:") && !hasDay && told < today && MemoryRules.calledOff.test(f.text) {
                text = "They told you \(today - told == 1 ? "yesterday" : "on " + told.weekdayShort): \"\(f.text)\""
            } else if f.key.hasPrefix("life:") {
                text = "They said: \"\(f.text)\""
            } else {
                text = f.text
            }
            if hasDay, let d = MemoryDay.fromISO(f.eventOn!) { text += " [\(MemoryRules.whenLabel(d, today: today))]" }
            if toldWhen && f.kind != "learned" && f.at != 0 {  // what she drew herself was never told
                text = MemoryRules.toldLine.replacingOccurrences(of: "{day}", with: "\(told.weekdayName) \(told.day) \(told.monthName)")
                    .replacingOccurrences(of: "{text}", with: text)
            }
            return text
        }

        let own = (fitting + due).filter { $0.kind != "learned" }.map {
            (MemoryRules.stems($0.text).subtracting(MemoryRules.saidWords), $0.eventOn)
        }

        func repeats(_ f: MemoryFact) -> Bool {
            let mine = MemoryRules.stems(f.text).subtracting(MemoryRules.learnedWrap).filter { !$0.contains(where: \.isNumber) }
            for (g, on) in own {
                let shared = mine.filter { g.contains($0) || !(MemoryRules.synonyms[$0] ?? []).isDisjoint(with: g) }
                let sameDay = !(f.eventOn ?? "").isEmpty && f.eventOn == on && !shared.isEmpty
                if !mine.isEmpty && (Double(shared.count) >= 0.7 * Double(mine.count) || sameDay) { return true }
            }
            return false
        }

        /// What she has picked, with what take() asks of each again and again: its bare words, its line's cost.
        var chosen: [(fact: MemoryFact, bare: String, core: Bool, cost: Int)] = []

        func take(_ f: MemoryFact) -> Bool {
            if chosen.contains(where: { $0.fact.key == f.key }) || chosen.count >= maxFacts + core.count
                || (f.kind == "learned" && repeats(f)) { return false }
            // One line for one thing said: a line inside one she has already is left out; one that holds a line she
            // has takes its place.
            let mine = bare(f.text)
            let isCore = coreKeys.contains(f.key)
            if chosen.contains(where: { Py.contains($0.bare, mine) }) { return false }
            let inside = chosen.filter { !$0.core && Py.contains(mine, $0.bare) }
            let freed = inside.reduce(0) { $0 + $1.cost }
            // its line holds all its words: when even they do not fit, the line does not (the same answer, sooner)
            if used - freed + MemoryRules.tokens(f.text) + 1 > budget && !isCore { return false }
            let text = line(f)
            let cost = MemoryRules.tokens(text) + 1
            if used - freed + cost > budget && !isCore { return false }
            for g in inside {
                chosen.removeAll { $0.fact.key == g.fact.key }
                lines[g.fact.key] = nil
            }
            chosen.append((f, mine, isCore, cost))
            lines[f.key] = text
            used += cost - freed
            return true
        }

        // What answers the question best first, then the events of these days, then the rest that fits (memory.py)
        for f in core { _ = take(f) }
        let coming = due.enumerated().sorted { a, b in
            let ka = dayOf(a.element), kb = dayOf(b.element)
            return ka != kb ? ka < kb : a.offset < b.offset
        }.map(\.element)
        for f in days != nil ? coming + strong + fitting : strong + coming + fitting where take(f) {
            for (_, person) in people.items
            where person.key != f.key && !chosen.contains(where: { $0.fact.key == person.key })
                && MemoryStore.bounded(person.person ?? "", in: f.text) {
                _ = take(person)
            }
        }
        var moments: [String] = []
        if !query.isEmpty && used < budget {
            // not an exchange whose words a correction changed since (memory.py; memory-max step 4)
            let rows = try read("SELECT user_text, reply_text FROM turns WHERE kind = 'talk' AND id <= "
                                + "(SELECT MAX(id) FROM turns) - ? AND turn_id NOT IN (SELECT turn_id FROM fact_history "
                                + "WHERE turn_id IS NOT NULL AND COALESCE(why, 'changed') != 'merged') "
                                + "AND turn_id NOT IN (SELECT turn_id FROM flagged_turns "
                                + "UNION SELECT turn_id FROM care_turns) ORDER BY id DESC LIMIT 2000", [.int(Int64(skipRecent))])
            let shown = chosen.map(\.fact.text)
            var scored: [(Double, Int, String, String)] = []
            for (index, row) in rows.enumerated() {
                let user = row[0].text ?? "", reply = row[1].text ?? ""
                let said = statementWords(user)
                if !said.isEmpty {
                    var score = 0.0
                    for (s, w) in query where said.contains(s) { score += w }
                    scored.append((score, index, user, reply))
                }
            }
            scored.sort { $0.0 != $1.0 ? $0.0 > $1.0 : $0.1 < $1.1 }
            for (score, _, user, reply) in scored {
                if score < 2 || moments.count >= maxMoments { break }
                if shown.contains(where: { Py.contains(user, $0) }) { continue }
                let moment = "They said \"\(MemoryRules.oneLine(user, limit: 160))\" and you said \"\(MemoryRules.oneLine(reply, limit: 160))\""
                if used + MemoryRules.tokens(moment) + 1 > budget { break }
                moments.append(moment)
                used += MemoryRules.tokens(moment) + 1
            }
        }
        // Meaning's proposals (docs/MEANING.md): only from the budget the word ranking and the moments leave, never in
        // a word row's place (a proposed line that holds a chosen one is left out), and at most `proposedMost` of them
        // beyond what words chose (the measured K), closest first; none, the default, is today's recall.
        var added = 0
        for p in proposed.sorted(by: { $0.closeness != $1.closeness ? $0.closeness > $1.closeness : $0.key < $1.key }) {
            guard let id = index.byKey[p.key], !out.contains(id), !index.core.contains(id), let f = entries[id]?.fact,
                  !chosen.contains(where: { Py.contains(bare(f.text), $0.bare) }) else { continue }
            if added >= proposedMost { break }
            if take(f) { added += 1 }
        }
        let bestFit = fitting.first?.key
        // Asked about food, what he can't eat comes first, then what he only dislikes
        let ordered = chosen.map(\.fact).enumerated().sorted { a, b in
            let fa = a.element, fb = b.element
            let ca = !coreKeys.contains(fa.key), cb = !coreKeys.contains(fb.key)
            if ca != cb { return !ca }
            let da = food ? MemoryRules.dietRank(fa.text) : 2, db = food ? MemoryRules.dietRank(fb.text) : 2
            if da != db { return da < db }
            // ...and the line that answers it is the first she reads after who he is (week-sim S3)
            let sa = fa.key != bestFit, sb = fb.key != bestFit
            if sa != sb { return !sa }
            let pa = fa.kind != "person", pb = fb.kind != "person"
            if pa != pb { return !pa }
            if fa.at != fb.at { return fa.at < fb.at }
            return a.offset < b.offset
        }.map(\.element)
        var followUp = ""
        if let thread {
            followUp = MemoryRules.followUpLine(thread, today: today, zone: zone)
            if mark { try markAsked(key: thread.key, at: now) }  // once: it is not raised again
        }
        if ordered.isEmpty, was.isEmpty, moments.isEmpty, followUp.isEmpty, !note, !quiet,
           let about = try aboutMe(message, today: today, budget: budget, nothingElse: true) { return about }
        let say = note || quiet || moment != nil ? [] : try saysNone(message, shown: ordered, today: today)
        let check = followUp.isEmpty && !quiet ? try checkLine(ordered, lines, now: now, mark: mark) : ""
        if mark && !quiet && !ordered.isEmpty {  // how often she used each fact (the memory screen's "Why do you remember this?")
            let holes = Array(repeating: "?", count: ordered.count).joined(separator: ", ")  // one statement, one write
            try write("UPDATE facts SET used = used + 1, used_at = ? WHERE key IN (\(holes))", [.real(now)] + ordered.map { .text($0.key) })
        }
        return MemoryRecall(facts: ordered.map { lines[$0.key]! } + was, moments: moments, followUp: followUp, check: check, say: say)
    }

    /// The first fact in her lines she is unsure of (suspected, or where they live or work said `staleDays` ago), not
    /// checked in `checkAgainDays`: a line asking her to check it lightly. Not after words of crisis. memory.py's `_check`.
    private func checkLine(_ shown: [MemoryFact], _ lines: [String: String], now: Double, mark: Bool) throws -> String {
        if shown.isEmpty { return "" }
        var marks: [String: (String, Double?)] = [:]
        let holes = Array(repeating: "?", count: shown.count).joined(separator: ", ")
        for row in try read("SELECT key, sure, checked_at FROM facts WHERE key IN (\(holes))", shown.map { .text($0.key) }) {
            marks[row[0].text ?? ""] = (row[1].text ?? "confirmed", row[2].real)
        }
        let flagged = try flaggedFactKeys()  // the crisis audit (hole 11): never a fact from a flagged turn
        for f in shown where !flagged.contains(f.key) {
            let (sure, checked) = marks[f.key] ?? ("confirmed", nil)
            let unsure = (f.kind == "learned" && sure == "suspected")
                || (["work", "home"].contains(f.key) && now - f.at >= MemoryRules.staleDays * 86400)
            if !unsure { continue }
            if let checked, now - checked < MemoryRules.checkAgainDays * 86400 { continue }
            if try lowLately(now) { return "" }
            if mark { try write("UPDATE facts SET checked_at = ? WHERE key = ?", [.real(now), .text(f.key)]) }
            return MemoryRules.checkLine.replacingOccurrences(of: "{line}", with: lines[f.key] ?? f.text)
        }
        return ""
    }

    /// memory.py `_off_days`: the day of what each note calls off: the event its words closed, else the day they name.
    /// Never the note's own `eventOn`, which everything that looks ahead reads as an event to come.
    private func offDays(_ index: FactIndex, but out: Set<Int64>) throws -> [String: String] {
        var found: [String: String] = [:]
        for id in index.offs() where !out.contains(id) {
            guard let f = index.entries[id]?.fact else { continue }
            let row = try read("SELECT text, at FROM fact_history WHERE why = 'retired' AND replaced_at = ? ORDER BY id LIMIT 1",
                               [.real(f.at)]).first
            if let on = MemoryRules.eventDay(row?[0].text ?? f.text, said: day(row?[1].real ?? f.at)) { found[f.key] = on.iso }
        }
        return found
    }

    /// memory.py `_outdated`: the keys left out of one answer: of two notes of theirs that hold the same words of the
    /// question, the older, when the later one says it changed (`news`) and gives another day or number, or that it is
    /// over (`over`). On a question of how it was (`wasAsked`) the later one is left out instead. Nothing is closed or lost.
    private func outdated(_ message: String, _ facts: [MemoryFact]) throws -> Set<String> {
        let asked = MemoryRules.stems(message).subtracting(MemoryRules.whenWords).subtracting(MemoryRules.smallTalk)
            .subtracting(MemoryRules.beforeStems).subtracting(MemoryRules.wasStems)
        let strict = MemoryRules.wasAsked.test(message), broad = MemoryRules.broad.test(message)
        // a name alone is not what a habit or a taste is about: "Noor's asleep now" says nothing of where Noor works
        let named = MemoryRules.stems(Py.split(message).dropFirst().filter { $0.first?.isUppercase == true }.joined(separator: " "))
        let said = facts.filter { $0.key.hasPrefix("life:") }
            .map { ($0, asked.intersection(MemoryRules.stemsE($0.text)), MemoryRules.values($0.text)) }
        var out = Set<String>()
        var names: Set<String>?
        for (new, held, values) in said where !held.isEmpty && MemoryRules.news.test(new.text) && !MemoryRules.notThisOne.test(new.text)
            && !MemoryRules.notTrue.test(new.text) {
            // what did not happen is no news (review-67 B), and "finished" only of what they finished
            let sentences = MemoryRules.sentences(new.text)
            let news = sentences.filter { !MemoryRules.finishWord.test($0) }.map { MemoryRules.really($0) }.joined(separator: " ")
            let isNews = MemoryRules.news.test(news), done = isNews ? [] : sentences.flatMap { MemoryRules.finished($0) }
            if !isNews && done.isEmpty { continue }
            for (old, theirs, was) in said {
                let both = theirs.intersection(held)
                if old.at >= new.at || both.isEmpty || out.contains(strict ? new.key : old.key) { continue }
                if !theirs.isSubset(of: held) && MemoryRules.topic(old.text).intersection(MemoryRules.topic(new.text)).count < 2 { continue }
                let a = old.eventOn ?? "", b = new.eventOn ?? ""
                if (!a.isEmpty && !b.isEmpty && a != b) || (!values.isEmpty && !was.isEmpty && values != was)
                    || (!broad && was.isEmpty && a.isEmpty && !both.subtracting(named).isEmpty
                        && (MemoryRules.over.test(news) || !done.isEmpty)) {
                    if done.isEmpty && values.isEmpty && MemoryRules.inProgress.test(old.text)
                        && !MemoryRules.over.test(MemoryRules.nowWords.sub(news, " ")) {
                        continue  // "Two walls of the spare room are green now." does not end the painting
                    }
                    let known = try names ?? knownNames()
                    names = known
                    if !done.isEmpty {
                        let of = MemoryRules.doingObject.search(old.text), words = MemoryRules.stems(old.text)
                        if !(of.map { MemoryRules.ownDoing(old, $0.start) } ?? true) || !done.contains(where: { words.isSuperset(of: $0) }) { continue }
                    }
                    if !MemoryRules.another(new.text, old, known: known) { out.insert(strict ? new.key : old.key) }
                }
            }
        }
        return out
    }

    /// A question about how things were before: up to `maxWas` closed windows of facts she still holds that share its
    /// words (a merged duplicate is no window), the best fit first, then the latest closed, each as `wasLine`, within `room` tokens. memory.py's `_was`.
    private func wasLines(_ message: String, _ query: [(String, Double)], room: Int) throws -> ([String], Set<String>) {
        // and, when it can only mean how it was (`wasAsked`), the keys of what replaced the best fit
        let strict = MemoryRules.wasAsked.test(message)
        if query.isEmpty || !(strict || MemoryRules.before.test(message)) || !MemoryRules.asking.test(message) { return ([], []) }
        let skip = strict ? MemoryRules.beforeStems.union(MemoryRules.wasStems) : MemoryRules.beforeStems
        // only a window of a fact she still holds: the memory screen shows it under that fact, and forgetting the fact
        // takes it (the review of d80df2d); a window whose fact is gone reaches her prompt no more
        let rows = try read("SELECT id, text, replaced_at, key FROM fact_history WHERE COALESCE(why, 'changed') != 'merged' "
                            + "AND key IN (SELECT key FROM facts) ORDER BY replaced_at DESC, id DESC LIMIT 200", [])
        var scored: [(score: Int, until: Double, id: Int64, text: String, key: String)] = []
        for row in rows {
            let text = row[1].text ?? "", until = row[2].real ?? 0
            let found = MemoryRules.stems(MemoryRules.unwrapped(text))
            var score = 0
            for (s, w) in query where found.contains(s) && !skip.contains(s) { score += Int((w * 10).rounded(.toNearestOrEven)) }
            if score >= 6 { scored.append((score, until, row[0].int ?? 0, text, row[3].text ?? "")) }  // one of its words, or an everyday synonym
        }
        scored.sort { a, b in a.score != b.score ? a.score > b.score : a.until != b.until ? a.until > b.until : a.id > b.id }
        var out: [String] = [], room = room, replaced = Set<String>()
        for r in scored {
            let line = MemoryRules.wasLine.replacingOccurrences(of: "{day}", with: day(r.until).iso)
                .replacingOccurrences(of: "{text}", with: r.text)
            if out.contains(line) { continue }  // the same window twice: the next one may still fit
            if out.count >= MemoryRules.maxWas || MemoryRules.tokens(line) + 1 > room { break }
            out.append(line)
            room -= MemoryRules.tokens(line) + 1
            if strict && r.score == scored[0].score && r.key.hasPrefix("life:") { replaced.insert(r.key) }
        }
        return (out, replaced)
    }

    /// Meaning's vectors kept with their facts (docs/MEANING.md): text to vector, for MeaningNear.seed at launch.
    public func factVectors() throws -> [String: [Float]] {
        lock.lock(); defer { lock.unlock() }
        var out: [String: [Float]] = [:]
        for row in try read("SELECT text, vec FROM facts WHERE vec IS NOT NULL") {
            guard let text = row[0].text, case .blob(let bytes) = row[1], bytes.count % 4 == 0 else { continue }
            // read unaligned: an array of bytes promises no Float alignment
            out[text] = bytes.withUnsafeBytes { raw in (0..<raw.count / 4).map { raw.loadUnaligned(fromByteOffset: $0 * 4, as: Float.self) } }
        }
        return out
    }

    /// Writes each vector to the facts whose text is still the one it was read from (a fact changed since keeps NULL).
    /// Never into a "Keep her memory" file: exportMemory blanks `vec` in its copy and an import takes none in
    /// (MeaningKeepMemoryTests). A row's vector goes with the row (Forget, Delete All, the caps).
    public func saveVectors(_ pairs: [(text: String, vector: [Float])]) throws {
        lock.lock(); defer { lock.unlock() }
        for p in pairs {
            _ = try write("UPDATE facts SET vec = ? WHERE text = ?", [.blob(p.vector.withUnsafeBytes { [UInt8]($0) }), .text(p.text)])
        }
    }

    // MARK: counts, wipe, Delete All, import

    public func counts() throws -> (turns: Int, facts: Int) {
        lock.lock(); defer { lock.unlock() }
        return (Int(try read("SELECT COUNT(*) FROM turns")[0][0].int ?? 0), Int(try read("SELECT COUNT(*) FROM facts")[0][0].int ?? 0))
    }

    /// The memory file and the files SQLite keeps beside it.
    public var files: [URL] { ["", "-wal", "-shm", "-journal"].map { URL(fileURLWithPath: path.path + $0) } }

    /// How a file is removed; a test makes it fail (memory.py's test of a wipe that cannot remove the file).
    // isolation: the default is made here (not main-actor); the apps pass none, tests and tools do (crash-read sweep)
    var removeItem: (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) }

    /// The files are removed in memory.py's order; the first that cannot be removed stops it and is thrown.
    private func removeFiles() throws {
        for file in files where FileManager.default.fileExists(atPath: file.path) { try removeItem(file) }
    }

    /// memory.py `wipe`: the file, its write-ahead log and shared-memory file are removed and an empty one is made.
    /// Returns what was deleted.
    @discardableResult
    public func wipe() throws -> (turns: Int, facts: Int) {
        lock.lock(); defer { lock.unlock() }
        let before = try counts()
        ForgetListeners.shared.endUndo(self)  // a Forget's Undo puts nothing back after this (memory-see MS-6)
        close()
        defer { try? open() }  // also when a file could not be removed: she must still answer afterwards
        try removeFiles()
        forgetWords()
        return before
    }

    /// Delete All on the iPhone: her memory and everything made from it (turns, facts, their history, threads, the
    /// files SQLite keeps beside it) are deleted and nothing is left on disk. The next call makes a new, empty file.
    @discardableResult
    public func deleteAll() throws -> (turns: Int, facts: Int) {
        lock.lock(); defer { lock.unlock() }
        let before = (try? counts()) ?? (0, 0)
        ForgetListeners.shared.endUndo(self)  // a Forget's Undo puts nothing back after this (memory-see MS-6)
        close()
        forgetWords()
        try removeFiles()
        deleted = true
        return before
    }

    /// What she keeps of his words in memory to be quick (each fact's words, his turns' words): gone with the file.
    func forgetWords() {
        MemoryRules.forgetCachedText()
        index = nil
        meaningCache = [:]
        bareCache = [:]
        saidCache = [:]
    }

    /// How many of his texts she holds in memory beside the file (Delete All's test: none).
    var textsHeld: Int { lock.lock(); defer { lock.unlock() }; return meaningCache.count + bareCache.count + saidCache.count + (index?.entries.count ?? 0) }

    /// The one-time import of the Mac's memory (the same SQLite schema; an older file without the newer columns
    /// too), for a user who has a Mac. Only into an empty memory: the iPhone's own is never overwritten. Afterwards
    /// she holds what the Mac's brain would hold on opening that file (its life memory filled once if it had none).
    /// Returns the turns and facts imported.
    @discardableResult
    public func importMacStore(from source: URL) throws -> (turns: Int, facts: Int) {
        lock.lock(); defer { lock.unlock() }
        guard try isEmpty() else {
            throw MemoryDBError(description: "her memory on this iPhone is not empty: nothing was imported")
        }
        return try importTables(from: source)
    }

    /// No turns, facts or threads: a fresh install's memory, or one after Delete All.
    private func isEmpty() throws -> Bool {
        let now = try counts()
        let threadCount = try read("SELECT COUNT(*) FROM threads")[0][0].int ?? 0
        return now.turns == 0 && now.facts == 0 && threadCount == 0
    }

    // ------------------------------------------------------------------------------------------------ keep her memory

    /// "Keep her memory": her whole memory sealed with their passphrase (MemoryExport), for them to keep. In it: turns,
    /// facts, fact_history, threads, meta (her learn state) and sqlite_sequence, as the file holds them. Not in it: the
    /// take-back record and the owed turns (the crisis screen's bookkeeping for the minutes after a write), the facts'
    /// meaning vectors (`vec`, blanked in the copy), and what she keeps in RAM to be quick (made again from the rows).
    public func exportMemory(passphrase: String, sealer: MemorySealer, iterations: UInt32 = MemoryExport.iterations) throws -> Data {
        guard passphrase.count >= MemoryExport.minimumPassphrase else { throw MemoryExport.Failure.shortPassphrase }
        let snapshot = snapshotFile("export")
        defer { MemoryStore.removeSnapshot(snapshot) }
        do {
            lock.lock(); defer { lock.unlock() }
            try write("VACUUM INTO ?", [.text(snapshot.path)])
            try? protecting(snapshot.deletingLastPathComponent(), [snapshot])
        }
        do {
            let copy = try MemoryDB(path: snapshot.path)
            try copy.query("DROP TABLE IF EXISTS takeback")
            try copy.query("DROP TABLE IF EXISTS owed")
            // No meaning vector leaves the phone (docs/MEANING.md): it is made again from the text, belongs to this
            // app's encoder, and would grow the file they keep. The copy only; her live store keeps its vectors.
            try copy.query("UPDATE facts SET vec = NULL")
            try copy.query("VACUUM")
            copy.close()
        }
        // Read, removed, then sealed: the unsealed file is gone before the key's slow derivation (review round 15-2).
        let plain = try Data(contentsOf: snapshot)
        MemoryStore.removeSnapshot(snapshot)
        return try MemoryExport.seal(plain, passphrase: passphrase, sealer: sealer, iterations: iterations)
    }

    /// Brings back a memory they exported. Into an empty memory (a fresh install) it goes straight in; a memory that
    /// already holds something is replaced only when `replacing` is true (the screen asks them first, naming what goes):
    /// never a merge (facts are one per key, and threads and history hang on them, so a merge would pick winners they
    /// never sees), never a silent overwrite. Nothing changes unless all of it comes in. Returns the turns and facts
    /// she holds afterwards.
    @discardableResult
    public func importMemory(_ file: Data, passphrase: String, sealer: MemorySealer, replacing: Bool = false) throws -> (turns: Int, facts: Int) {
        try importMemory(opened: try MemoryExport.open(file, passphrase: passphrase, sealer: sealer), replacing: replacing)
    }

    /// The same with the file already opened (MemoryExport.open, the slow part): the app opens it before it stops her
    /// turns, so a wrong passphrase stops nothing (PhoneHerMind.replaceMemory).
    @discardableResult
    public func importMemory(opened memory: Data, replacing: Bool = false) throws -> (turns: Int, facts: Int) {
        guard memory.starts(with: Data("SQLite format 3\u{0}".utf8)) else { throw MemoryExport.Failure.damaged }
        lock.lock(); defer { lock.unlock() }
        if let blocked = try blocked(replacing: replacing) { throw blocked }
        let snapshot = snapshotFile("import")
        defer { MemoryStore.removeSnapshot(snapshot) }
        // Written in place under the swept name, never `.atomic`: Foundation's atomic write puts the bytes under a
        // temporary name of its own first (".dat.nosync…" on Linux; Apple's name and place: not measured), which a
        // kill left in her folder unsealed (fable-review-core 20-1). The class is set as the file is made, as hers.
        try memory.write(to: snapshot, options: [.withoutOverwriting, .completeFileProtectionUntilFirstUserAuthentication])
        try? protecting(snapshot.deletingLastPathComponent(), [snapshot])
        do {
            return try importTables(from: snapshot, clearing: ["takeback", "owed"])
        } catch let error as MemoryDBError where MemoryStore.notHerMemory(error.description) {
            throw MemoryExport.Failure.damaged  // nothing came in: one transaction
        }
    }

    /// Her memory unsealed for a moment (an export before it is sealed, an import before it comes in): beside her own
    /// file, in her protected folder, never the shared temporary folder; gone when the call ends, and swept at the
    /// next open when the app was killed in between (Delete All takes the folder with it).
    private func snapshotFile(_ kind: String) -> URL {
        path.deletingLastPathComponent().appendingPathComponent("\(MemoryStore.snapshotPrefix)\(kind)-\(UUID().uuidString).sqlite3")
    }

    static let snapshotPrefix = "amika-keep-"

    /// What a killed export or import left beside her file: at each open, and at the app's launch (review round 15-2)
    /// before her memory is opened. Two rules, so it does not hang on anyone's temporary name (fable-review-core 20-1):
    /// every name under `snapshotPrefix` (with SQLite's side files), and, beside her memory (HerMemoryFiles.fileName:
    /// her folder holds one database, hers), any other file that is a SQLite database by its first 16 bytes, whatever
    /// it is called. Her own file and its side files stay, and so do files that are not databases (the learn queue's
    /// JSON). A store under another name (a test's, or a Mac file beside one) is left its neighbours.
    public static func sweepSnapshots(beside file: URL) {
        let folder = file.deletingLastPathComponent(), mine = file.lastPathComponent
        let header = Data("SQLite format 3\u{0}".utf8)
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] {
            let url = folder.appendingPathComponent(name)
            if name.hasPrefix(snapshotPrefix) { try? FileManager.default.removeItem(at: url); continue }
            if mine != HerMemoryFiles.fileName || name == mine || name.hasPrefix(mine + "-") { continue }
            guard let handle = try? FileHandle(forReadingFrom: url) else { continue }
            let first = (try? handle.read(upToCount: header.count)) ?? nil
            try? handle.close()
            if first == header {
                for suffix in ["", "-journal", "-wal", "-shm"] {
                    try? FileManager.default.removeItem(at: URL(fileURLWithPath: url.path + suffix))
                }
            }
        }
    }

    /// A file whose rows break her memory's rules (a constraint, a damaged page) is a damaged file, not a full disk.
    static func notHerMemory(_ said: String) -> Bool {
        let lower = said.lowercased()
        return lower == "that file is not her memory" || lower.contains("constraint") || lower.contains("malformed")
            || lower.contains("not a database") || lower.contains("datatype mismatch")
    }

    /// Why an import would stop before it starts: her memory holds something and they have not said to replace it.
    public func importBlocked(replacing: Bool) throws -> MemoryExport.Failure? {
        lock.lock(); defer { lock.unlock() }
        return try blocked(replacing: replacing)
    }

    private func blocked(replacing: Bool) throws -> MemoryExport.Failure? {
        guard !replacing, !(try isEmpty()) else { return nil }
        let now = try counts()
        return .notEmpty(facts: now.facts, turns: now.turns)
    }

    private static func removeSnapshot(_ url: URL) {
        for suffix in ["", "-journal", "-wal", "-shm"] {
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: url.path + suffix))
        }
    }

    /// Tests only (internal, nil in the app): thrown inside the import's transaction once the re-key is done, to show
    /// it all comes back out. Not under DEBUG: CI's phone-memory job builds the tests in release.
    var importFaultAfterRekey: (any Error)?

    /// Her memory's tables from another file of the same schema (an older file without the newer columns too), in one
    /// transaction: what she held before is gone only if all of it comes in.
    private func importTables(from source: URL, clearing extra: [String] = []) throws -> (turns: Int, facts: Int) {
        guard FileManager.default.fileExists(atPath: source.path) else { throw MemoryDBError(description: "no file to import") }
        let db = try conn()
        // The file is not hers until it is checked: SQL functions in its schema (a view's, a trigger's, a generated
        // column's) do not run while it is attached, and a damaged file stops here, before anything is deleted.
        let trusted = try db.query("PRAGMA trusted_schema").first?[0].int ?? 1
        try db.query("PRAGMA trusted_schema = OFF")
        defer { _ = try? db.query("PRAGMA trusted_schema = \(trusted == 0 ? "OFF" : "ON")") }
        try db.query("ATTACH DATABASE ? AS mac", [.text(source.path)])
        defer { _ = try? db.query("DETACH DATABASE mac") }
        guard (try? db.query("PRAGMA mac.quick_check"))?.first?[0].text == "ok" else {
            throw MemoryDBError(description: "that file is not her memory")
        }
        let present = Set(try db.query("SELECT name FROM mac.sqlite_master WHERE type = 'table'").compactMap { $0[0].text })
        guard present.contains("turns"), present.contains("facts") else {
            throw MemoryDBError(description: "that file is not her memory")
        }
        try atomically {
            for table in extra { try write("DELETE FROM main.\(table)") }
            for table in MemoryStore.tables {  // all of them: an older file has no meta, and her life memory comes after
                try write("DELETE FROM main.\(table)")
                guard present.contains(table) else { continue }
                let mine = try db.query("PRAGMA main.table_info(\(table))").compactMap { $0[1].text }
                let theirs = Set(try db.query("PRAGMA mac.table_info(\(table))").compactMap { $0[1].text })
                let columns = mine.filter { theirs.contains($0) }.joined(separator: ", ")
                try write("INSERT INTO main.\(table) (\(columns)) SELECT \(columns) FROM mac.\(table)")
            }
            if present.contains("sqlite_sequence") {
                try write("DELETE FROM main.sqlite_sequence")
                try write("INSERT INTO main.sqlite_sequence (name, seq) SELECT name, seq FROM mac.sqlite_sequence")
            }
            // memory-see: a fact's sources and the flagged turns come with the file; what was forgotten here stays
            // forgotten (MemoryStoreForget.swift importForget). Before the re-key, which moves sources with their keys.
            try importForget(present: present)
            // A file from before cc219285 holds its keys as memory.py filed them then: re-keyed by the store's own
            // entry point, in this same transaction (fable-review-core's re-key items 1 and 2). The flag it reads is the
            // file's, as meta came in above; a re-key that fails takes the import back with it, and nothing has read
            // or written the rows in between (backfill and recall come after).
            try rekeyMarks()
            try keepTheTold()  // MemoryStoreTold.swift: the same, for the lines a file from before holds
            // A file's meaning vectors are not taken in (an export blanks them; an older or hand-made file may not):
            // they belong to the encoder that made them, and the phone makes its own again from the text.
            try write("UPDATE main.facts SET vec = NULL WHERE vec IS NOT NULL")
            // Her caps, as her next turn and next fact would apply them (fable-review-core 20-2): a file made with
            // other caps does not leave her holding more than hers.
            try write("DELETE FROM turns WHERE id <= (SELECT MAX(id) FROM turns) - ?", [.int(Int64(keepTurns))])
            try trimFacts(at: clockFunction())
            if let fault = importFaultAfterRekey { throw fault }  // the tests' abort after the re-key (KeepMemoryReKeyTests)
        }
        // Committed: her memory is the file's now. A failure from here on is not "nothing was changed".
        do {
            try db.query("DETACH DATABASE mac")
            forgetWords()  // what she kept in RAM of the memory that was here
            try backfill()
            scrub()
            return try counts()
        } catch {
            forgetWords()
            throw ReplacedThenFailed(error: error)
        }
    }

    /// The import committed (her memory is the file's) and a step after it failed: her life memory's fill or the count.
    public struct ReplacedThenFailed: Error, CustomStringConvertible {
        public let error: any Error
        public var description: String { "her memory was replaced, then: \(error)" }
    }

    /// Every row, in a form the vector recorder writes the same (tools/memory_vectors.py `canonical_dump`).
    func canonicalDump() throws -> String {
        lock.lock(); defer { lock.unlock() }
        let tables: [(String, String, String)] = [
            ("turns", "id, turn_id, at, kind, user_text, reply_text, reply_raw", "id"),
            ("facts", "id, key, kind, text, at, event_on, person, vec, turn_id, valid_from, sure, seen, used, used_at, checked_at", "id"),
            ("fact_history", "id, key, kind, text, at, replaced_at, valid_from, turn_id, why", "id"),
            ("threads", "id, key, text, said_at, event_on, state, asked_at, settled_at", "id"),
            ("meta", "name, value", "name"),
            ("promise_marks", "turn_id, n, state, at", "turn_id, n"),
        ]
        var lines: [String] = []
        for (table, columns, order) in tables {
            lines.append("#\(table)")
            for row in try read("SELECT \(columns) FROM \(table) ORDER BY \(order)") {
                lines.append(row.map(MemoryStore.cell).joined(separator: "|"))
            }
        }
        lines.append("#sqlite_sequence")
        for row in try read("SELECT name, seq FROM sqlite_sequence ORDER BY name") {
            lines.append(row.map(MemoryStore.cell).joined(separator: "|"))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func cell(_ value: MemoryValue) -> String {
        switch value {
        case .null: return "N"
        case .int(let i): return "i\(i)"
        case .real(let d): return "f" + String(format: "%016llx", d.bitPattern)
        case .text(let s): return "s" + s.utf8.map { String(format: "%02x", $0) }.joined()
        case .blob(let b): return "b" + b.map { String(format: "%02x", $0) }.joined()
        }
    }

    /// Replaces every row with `rows` (a test's own SQL between two calls, as the recorder saw it).
    func load(rows: [String: [[MemoryValue]]]) throws {
        lock.lock(); defer { lock.unlock() }
        let columns: [String: String] = [
            "turns": "id, turn_id, at, kind, user_text, reply_text, reply_raw",
            "facts": "id, key, kind, text, at, event_on, person, vec, turn_id, valid_from, sure, seen, used, used_at, checked_at",
            "fact_history": "id, key, kind, text, at, replaced_at, valid_from, turn_id, why",
            "threads": "id, key, text, said_at, event_on, state, asked_at, settled_at",
            "meta": "name, value",
            "promise_marks": "turn_id, n, state, at",
            "sqlite_sequence": "name, seq",
        ]
        for table in MemoryStore.tables + ["sqlite_sequence"] {
            try write("DELETE FROM \(table)")
            for row in rows[table] ?? [] {
                let marks = Array(repeating: "?", count: row.count).joined(separator: ", ")
                try write("INSERT INTO \(table) (\(columns[table]!)) VALUES (\(marks))", row)
            }
        }
    }
}

/// What recall needs of every fact, kept in step with the facts table (MemoryStore `factIndex`): each fact's words,
/// the facts each word is in (core facts left out), how many facts have each word, the facts with a day. Recall then
/// scores only the facts that share a word with the message, with the same sums, in the same order, as memory.py's
/// loop over all of them. Facts are known by their row id.
final class FactIndex {
    struct Entry { let id: Int64; let fact: MemoryFact; let core: Bool; let stems: Set<String> }
    private(set) var entries: [Int64: Entry] = [:]
    private(set) var byKey: [String: Int64] = [:]
    private(set) var core = Set<Int64>()
    private(set) var persons = Set<Int64>()
    private(set) var dated = Set<Int64>()
    private(set) var postings: [String: Set<Int64>] = [:]
    private(set) var df: [String: Int] = [:]
    private var topics: [String: Set<Int64>]?
    private var diets: Set<Int64>?
    private var dietTest: ((String) -> Bool)?
    /// The notes that call something off and have no day of their own (`MemoryStore.offDays`), made when first asked.
    private var off: Set<Int64>?
    /// Made from the entries when asked, until they change.
    var ordered: [MemoryFact]?
    /// What she knows from them (MemoryStore.knowledge): kept, and read on from the first note that changed.
    let knows = MemoryKnows.Kept()
    var peopleMap: OrderedMap<String>?

    static func fact(_ row: [MemoryValue]) -> MemoryFact {
        MemoryFact(key: row[1].text ?? "", kind: row[2].text ?? "", text: row[3].text ?? "", at: row[4].real ?? 0,
                   eventOn: row[5].text, person: row[6].text)
    }

    func add(_ fact: MemoryFact, id: Int64, meaning: (String) -> Set<String>) {
        let isCore = fact.kind == "core" || MemoryRules.coreKeys.contains(fact.key)
        let stems = isCore ? [] : meaning(fact.text)
        entries[id] = Entry(id: id, fact: fact, core: isCore, stems: stems)
        byKey[fact.key] = id
        if fact.kind == "person" { persons.insert(id) }
        changed()
        if isCore { core.insert(id); return }
        for s in stems { postings[s, default: []].insert(id); df[s, default: 0] += 1 }
        if let on = fact.eventOn, !on.isEmpty { dated.insert(id) }
        if topics != nil { for w in MemoryRules.topic(fact.text) { topics![w, default: []].insert(id) } }
        if diets != nil, let dietTest, dietTest(fact.text) { diets!.insert(id) }
        if off != nil, callsOff(fact) { off!.insert(id) }
        for (name, test) in tests where test(fact) { kept[name]?.insert(id) }
        for name in topicFacts.keys where says(name, id) { topicFacts[name]?.insert(id) }
        if fact.key.hasPrefix("life:"), life != nil { life!.insert((fact.at, id), at: place(fact.at, id)) }
    }

    func remove(_ id: Int64) {
        guard let e = entries.removeValue(forKey: id) else { return }
        if byKey[e.fact.key] == id { byKey[e.fact.key] = nil }
        persons.remove(id)
        changed()
        if e.core { core.remove(id); return }
        for s in e.stems {
            postings[s]?.remove(id)
            if postings[s]?.isEmpty == true { postings[s] = nil }
            let n = df[s, default: 1] - 1
            df[s] = n == 0 ? nil : n
        }
        dated.remove(id)
        if topics != nil {
            for w in MemoryRules.topic(e.fact.text) {
                topics![w]?.remove(id)
                if topics![w]?.isEmpty == true { topics![w] = nil }
            }
        }
        diets?.remove(id)
        off?.remove(id)
        for name in kept.keys { kept[name]?.remove(id) }
        for name in topicFacts.keys { topicFacts[name]?.remove(id) }
        plain[id] = nil
        if life != nil, e.fact.key.hasPrefix("life:") {
            let at = place(e.fact.at, id)
            if at < life!.count, life![at].id == id { life!.remove(at: at) }
        }
    }

    // MARK: what a question asks (MemoryStoreAsk.swift); each made when first asked, and kept in step from then on

    private var tests: [String: (MemoryFact) -> Bool] = [:]
    private var kept: [String: Set<Int64>] = [:]
    private var topicFacts: [String: Set<Int64>] = [:]
    private var plain: [Int64: MemoryRules.PlainWords] = [:]
    private var life: [(at: Double, id: Int64)]?

    /// The facts (not core) that pass `test`, known by `name`.
    func having(_ name: String, _ test: @escaping (MemoryFact) -> Bool) -> Set<Int64> {
        if let known = kept[name] { return known }
        let out = Set(entries.values.filter { !$0.core && test($0.fact) }.map(\.id))
        tests[name] = test
        kept[name] = out
        return out
    }

    private func says(_ topic: String, _ id: Int64) -> Bool {
        guard let e = entries[id], !e.core, let terms = MemoryRules.topics.first(where: { $0.name == topic })?.said else { return false }
        let text = MemoryRules.unwrapped(e.fact.text), words = plain[id] ?? MemoryRules.PlainWords(text)
        plain[id] = words
        return terms.hits(text, words)
    }

    /// The facts (not core) that speak of a topic (topics.txt).
    func onTopic(_ name: String) -> Set<Int64> {
        if let known = topicFacts[name] { return known }
        let out = Set(entries.keys.filter { says(name, $0) })
        topicFacts[name] = out
        return out
    }

    /// The things they said (`life:`), in the order they said them.
    func lifeOrder() -> [(at: Double, id: Int64)] {
        if let life { return life }
        let out = entries.values.filter { !$0.core && $0.fact.key.hasPrefix("life:") }.map { (at: $0.fact.at, id: $0.id) }
            .sorted { $0.at != $1.at ? $0.at < $1.at : $0.id < $1.id }
        life = out
        return out
    }

    /// Where (at, id) is, or goes, in `lifeOrder`.
    private func place(_ at: Double, _ id: Int64) -> Int {
        let order = life ?? []
        var low = 0, high = order.count
        while low < high {
            let mid = (low + high) / 2
            if order[mid].at < at || (order[mid].at == at && order[mid].id < id) { low = mid + 1 } else { high = mid }
        }
        return low
    }

    func placeInLife(_ id: Int64) -> Int? {
        guard let f = entries[id]?.fact, f.key.hasPrefix("life:") else { return nil }
        let order = lifeOrder(), at = place(f.at, id)
        return at < order.count && order[at].id == id ? at : nil
    }

    private func callsOff(_ f: MemoryFact) -> Bool {
        (f.eventOn ?? "").isEmpty && f.key.hasPrefix("life:") && MemoryRules.cancel.test(f.text)
            && MemoryRules.cancel.test(MemoryRules.really(f.text))
    }

    func offs() -> Set<Int64> {
        if let off { return off }
        let out = Set(entries.values.filter { !$0.core && callsOff($0.fact) }.map(\.id))
        off = out
        return out
    }

    func changed() {
        ordered = nil
        peopleMap = nil
    }

    /// The facts (not core) whose topic has each word.
    func topicPostings() -> [String: Set<Int64>] {
        if let topics { return topics }
        var out: [String: Set<Int64>] = [:]
        for (id, e) in entries where !e.core { for w in MemoryRules.topic(e.fact.text) { out[w, default: []].insert(id) } }
        topics = out
        return out
    }

    /// The facts (not core) about what he can't or won't eat.
    func diet(_ isDiet: @escaping (String) -> Bool) -> [Int64] {
        if let diets { return Array(diets) }
        dietTest = isDiet
        let out = Set(entries.values.filter { !$0.core && isDiet($0.fact.text) }.map(\.id))
        diets = out
        return Array(out)
    }
}

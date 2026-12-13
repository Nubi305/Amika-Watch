import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core round 17 on the one-time re-key (4c1116ac; docs/reviews/tests-on-parity-guard/
/// FableRound17RekeyTests.swift on claude/v15-fable-review-core, taken in here). Each store below is the rows memory.py at
/// 17df1ce7 (before cc219285) filed for the made-up lines named in the test, written out as SQL. Twin:
/// amika-brain/tests/test_rekey_review17.py. Made-up text only.
@Suite(.serialized)
struct MemoryRekeyReviewTests {
    static let start = 1796032800.0
    static let day = 86400.0

    /// A store as an old build left it: today's schema, `rows`, and no straight_keys flag.
    static func old(_ rows: [String], then: [String] = []) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("fable17-\(UUID().uuidString)")
        let path = folder.appendingPathComponent("memory.sqlite3")
        try MemoryStore(path: path, clock: { start }, zone: TimeZone(identifier: "UTC")!).close()
        let db = try MemoryDB(path: path.path)
        for sql in rows + ["DELETE FROM meta WHERE name = 'straight_keys'"] + then { try db.query(sql) }
        db.close()
        return path
    }

    static func open(_ path: URL, at: Double = start + day) throws -> MemoryStore {
        try MemoryStore(path: path, clock: { at }, zone: TimeZone(identifier: "UTC")!)
    }

    static func holding(_ store: MemoryStore, _ word: String) throws -> [String] {
        try (store.facts().map(\.text) + store.history().map(\.text) + store.threads().map(\.text)).filter { $0.contains(word) }
    }

    // 17-1. "I’ve got my driving test on Friday." then "Actually my driving test is on Monday now." before the update.
    // The correction kept the key over new words, so the re-key leaves the fact, its history and its thread under the
    // old key. He says the Friday line again and then "Forget that.": a store that was always new holds nothing.
    // D-473 (the lead): the spoken forget takes only what the store ties to the thread. The old correction was filed
    // before sources were kept, so nothing ties it: it stays, and her line counts it (offered, not taken unseen).
    @Test func aCorrectedThreadSaidAgainThenForgottenLeavesNothing() throws {
        let store = try Self.open(try Self.old(Self.corrected))
        defer { store.close() }
        _ = try store.learnFrom("I’ve got my driving test on Friday.", at: Self.start + Self.day + 60)
        let count = try #require(try store.spokenForgetCount("Forget that.", at: Self.start + Self.day + 120))
        _ = try store.learnFrom("Forget that.", at: Self.start + Self.day + 120)
        #expect(try Self.holding(store, "driving") == ["Actually my driving test is on Monday now."])
        #expect(count.stayed + count.others >= 1, "the correction that stays is not counted: \(count)")
    }

    // 17-2, written down, not fixed. One allergy sentence of 258 characters: its `He said: "…"` line was cut at 240, the
    // closing quote is gone, and the words its old key was made from are gone with it: no reading of what is left gives
    // that key, so it stays. Said again, it is held twice (today's behaviour).
    @Test func aLongAllergySentenceCutBeforeItsQuoteIsHeldTwiceWrittenDown() throws {
        let store = try Self.open(try Self.old(Self.long))
        defer { store.close() }
        _ = try store.learnFrom(Self.longLine, at: Self.start + Self.day + 60)
        #expect(try store.facts().filter { $0.key.hasPrefix("diet:") }.count == 2)
    }

    // 17-3. Two different sentences where the new key of the first is the old key of the second: the first is
    // merged into the second's row before that row moves on, and goes to history.
    @Test func twoDifferentSentencesBothStayFacts() throws {
        let store = try Self.open(try Self.old(Self.chain))
        defer { store.close() }
        #expect(try store.facts().filter { $0.text.contains("Angelo") }.count == 2)
        #expect(try store.history().isEmpty)
    }

    // 17-4. The thread holds the words with the mark, the fact was said again without it ("can t", same old key): the
    // fact is moved by the thread's words to a key that is not its own, and the next mention doubles fact and thread.
    @Test func aFactIsNotMovedOffItsOwnWordsKey() throws {
        let store = try Self.open(try Self.old(Self.apart))
        defer { store.close() }
        _ = try store.learnFrom("I can t wait for my exam on Friday.", at: Self.start + Self.day + 60)
        #expect(try store.facts().filter { $0.text.contains("exam") }.count == 1)
        #expect(try store.threads().filter { $0.text.contains("exam") }.count == 1)
    }

    // 17-5. Fact and thread under one old key whose words have two different new keys: both ports read the fact's
    // words first (then the thread's, then the history's), and fact and thread move together.
    @Test func theKeyIsTheFactsOwnWordsInBothPorts() throws {
        let store = try Self.open(try Self.old(Self.twoReadings))
        defer { store.close() }
        #expect(try store.facts().map(\.key) == ["life:114c89466cd31b7e"])
        #expect(try store.threads().map(\.key) == ["life:114c89466cd31b7e"])
    }

    // 17-6. He said the driving test straight, then curly 60 s later (two keys in the old store); the app is updated
    // inside the take-back window and the second saying is taken back. The first saying, which nothing took back, goes too.
    @Test func takingBackTheSecondSayingKeepsTheFirst() throws {
        let record = "INSERT INTO takeback (wid, written_at, turn_id, source, recorded_at, tbl, key, existed) VALUES "
            + "(1, \(Self.start + 60), 't1', 'rules', \(Self.start + 60), 'facts', 'life:a3637609926128d4', 0), "
            + "(1, \(Self.start + 60), 't1', 'rules', \(Self.start + 60), 'threads', 'life:a3637609926128d4', 0)"
        let store = try Self.open(try Self.old(Self.twice, then: [record]), at: Self.start + 120)
        defer { store.close() }
        #expect(try store.facts().filter { $0.text.contains("driving") }.count == 1)
        _ = try store.takeBack(turnId: "t1")
        #expect(try store.facts().filter { $0.text.contains("driving") }.count == 1)
        #expect(try store.threads().filter { $0.text.contains("driving") }.count == 1)
    }

    // Holds: an error part way (after the facts met, at the threads) leaves the store as the old build wrote it, with
    // no flag, and the next open finishes it.
    @Test func anErrorPartWayLeavesTheOldStore() throws {
        let path = try Self.old(Self.twice, then: ["CREATE TRIGGER stop BEFORE DELETE ON threads BEGIN SELECT RAISE(ABORT, 'disk full'); END"])
        let rows = { () throws -> [[String]] in
            let db = try MemoryDB(path: path.path)
            defer { db.close() }
            return try ["facts", "threads", "meta"].flatMap { try db.query("SELECT * FROM \($0) ORDER BY 1").map { $0.map { "\($0)" } } }
        }
        let before = try rows()
        #expect(throws: (any Error).self) { _ = try Self.open(path) }
        #expect(try rows() == before)
        let db = try MemoryDB(path: path.path)
        try db.query("DROP TRIGGER stop")
        db.close()
        let store = try Self.open(path)
        defer { store.close() }
        #expect(try store.facts().count == 1 && store.threads().count == 1)
    }

    // Review (e): at the cap with 50,000 history rows the first open took 7.4 s in a debug build, one history scan a
    // move; the index on fact_history (key) makes it one look-up. Linux; a phone is not measured.
    @Test func aStoreAtTheCapWithALongHistoryOpensQuickly() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("rekey-cap-\(UUID().uuidString)")
        let path = folder.appendingPathComponent("memory.sqlite3")
        try MemoryStore(path: path, clock: { Self.start }, zone: TimeZone(identifier: "UTC")!).close()
        let db = try MemoryDB(path: path.path)
        let syllables = "ba be bi bo bu da de di do du fa fe fi fo fu ga ge gi go gu ka ke ki ko ku la le li lo lu ma me mi mo mu na ne ni no nu pa pe pi po pu".split(separator: " ").map(String.init)
        try db.query("BEGIN")
        for i in 0 ..< 2000 {
            let name = syllables[i % 45] + syllables[i / 45] + "ran"  // made up
            let words = "I’ve got my \(name) exam on Friday."
            let key = MemoryRules.keyFor(words.replacingOccurrences(of: "’", with: " "), "life")
            try db.query("INSERT INTO facts (key, kind, text, at) VALUES (?, 'said', ?, ?)", [.text(key), .text(words), .real(Self.start)])
            for j in 0 ..< 25 {
                try db.query("INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES (?, 'said', ?, ?, ?)",
                             [.text(key), .text("I’ve got my \(name) exam on Friday, take \(j)."), .real(Self.start - Double(j)), .real(Self.start)])
            }
        }
        try db.query("DELETE FROM meta WHERE name = 'straight_keys'")
        try db.query("COMMIT")
        db.close()
        let began = Date()
        let store = try Self.open(path)
        let took = Date().timeIntervalSince(began)
        defer { store.close() }
        #expect(try store.facts().count == 2000)
        #expect(took < 4.0, "the first open took \(took) s")
    }

    static let longLine = "I’m allergic to peanuts and also to shellfish and my doctor said that I shouldn’t eat anything with sesame in it because the last time that happened I ended up in the emergency room for the whole night and my sister had to drive me home in the morning after."

    static let corrected: [String] = [
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:a3637609926128d4', 'said', 'I’ve got my driving test on Monday.', 1796032860.0, '2026-11-30', NULL)"#,
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:1e8470364ecde98a', 'said', 'Actually my driving test is on Monday now.', 1796032860.0, '2026-11-30', NULL)"#,
        #"INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES ('life:a3637609926128d4', 'said', 'I’ve got my driving test on Friday.', 1796032800.0, 1796032860.0)"#,
        #"INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:a3637609926128d4', 'I’ve got my driving test on Monday.', 1796032800.0, '2026-11-30', 'open', NULL, NULL)"#,
    ]
    static let long: [String] = [
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('diet:9b5ef1a0e58415e1', 'said', 'He said: "I’m allergic to peanuts and also to shellfish and my doctor said that I shouldn’t eat anything with sesame in it because the last time that happened I ended up in the emergency room for the whole night and my sister had to drive m', 1796032800.0, NULL, NULL)"#,
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:ce2ba443f57f7197', 'said', 'I’m allergic to peanuts and also to shellfish and my doctor said that I shouldn’t eat anything with sesame in it because the last time that happened I ended up in the emergency room for the whole nigh', 1796032800.0, NULL, NULL)"#,
    ]
    static let apart: [String] = [
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:2ed89a34eb9125e7', 'said', 'I can t wait for my exam on Friday.', 1796032860.0, '2026-12-04', NULL)"#,
        #"INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES ('life:2ed89a34eb9125e7', 'said', 'I can’t wait for my exam on Friday.', 1796032800.0, 1796032860.0)"#,
        #"INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:2ed89a34eb9125e7', 'I can’t wait for my exam on Friday.', 1796032800.0, '2026-12-04', 'open', NULL, NULL)"#,
    ]
    static let chain: [String] = [
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:bdaa6a4e7b397b9d', 'said', 'We can’t go to the D Angelo show in Corvane.', 1796032800.0, NULL, NULL)"#,
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:3c75d33a03415113', 'said', 'We can''t go to the D’Angelo show in Corvane.', 1796032860.0, NULL, NULL)"#,
    ]
    static let twoReadings: [String] = [
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:c5a902a987b94ddd', 'said', 'We can’t see the dog s vet on Friday, I won t go.', 1796032860.0, '2026-12-04', NULL)"#,
        #"INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES ('life:c5a902a987b94ddd', 'said', 'We can t see the dog s vet on Friday, I won’t go.', 1796032800.0, 1796032860.0)"#,
        #"INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:c5a902a987b94ddd', 'We can t see the dog s vet on Friday, I won’t go.', 1796032800.0, '2026-12-04', 'open', NULL, NULL)"#,
    ]
    static let twice: [String] = [
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:d0c011ce4f46006c', 'said', 'I''ve got my driving test on Friday.', 1796032800.0, '2026-12-04', NULL)"#,
        #"INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:a3637609926128d4', 'said', 'I’ve got my driving test on Friday.', 1796032860.0, '2026-12-04', NULL)"#,
        #"INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:d0c011ce4f46006c', 'I''ve got my driving test on Friday.', 1796032800.0, '2026-12-04', 'open', NULL, NULL)"#,
        #"INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:a3637609926128d4', 'I’ve got my driving test on Friday.', 1796032860.0, '2026-12-04', 'open', NULL, NULL)"#,
    ]
}

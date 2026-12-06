import Foundation
import Testing
@testable import AmikaCore

/// Round 16 (lead): her memory filed before every rule read the apostrophe marks straightened (cc219285) is re-keyed
/// once when it opens, so the next mention matches what it holds and "forget that" takes every copy. The store is
/// Fixtures/store_before_straight.sqlite, written by memory.py at 17df1ce7 (tools/straight_keys_fixture.py); the
/// twin of amika-brain/tests/test_straight_keys.py. Made-up text only.
@Suite(.serialized)
struct MemoryStraightKeysTests {
    static let start = 1796032800.0
    static let day = 86400.0
    static let lines = ["You’re allergic, I remember now.", "I’ve got my driving test on Friday.", "I've got my driving test on Friday.",
                        "Please remember that I´m allergic to peanuts.", "My sister’s wedding is on Saturday, I’m nervous.",
                        "I’ve got a job interview at the cannery on Thursday.", "I love my nan‘s cooking.",
                        "Dad’s retiring next month, it’s a big change for him."]

    /// A copy of the fixture; `before` runs SQL on it before the store opens it.
    static func copy(_ before: ((MemoryDB) throws -> Void)? = nil) throws -> URL {
        let fixture = try #require(Bundle.module.url(forResource: "Fixtures/store_before_straight", withExtension: "sqlite"))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("straight-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let path = folder.appendingPathComponent("memory.sqlite3")
        try FileManager.default.copyItem(at: fixture, to: path)
        if let before {
            let db = try MemoryDB(path: path.path)
            try before(db)
            db.close()
        }
        return path
    }

    static func open(_ path: URL) throws -> MemoryStore {
        try MemoryStore(path: path, clock: { start + day }, zone: TimeZone(identifier: "UTC")!)
    }

    static func holding(_ store: MemoryStore, _ word: String) throws -> [String] {
        try (store.facts().map(\.text) + store.history().map(\.text) + store.threads().map(\.text)).filter { $0.contains(word) }
    }

    @Test func theFixtureIsTheOldReading() throws {
        let db = try MemoryDB(path: try Self.copy().path)
        defer { db.close() }
        #expect(try db.query("SELECT COUNT(*) FROM facts")[0][0].int == 8)
        #expect(try db.query("SELECT COUNT(*) FROM threads")[0][0].int == 4)
        #expect(try db.query("SELECT 1 FROM meta WHERE name = 'straight_keys'").isEmpty)
        #expect(try db.query("SELECT key FROM facts WHERE text LIKE '%You’re allergic%'")[0][0].text == "diet:d2b3038e83315f09")
    }

    @Test func openingItMovesEachKeyToItsWordsNow() throws {
        let store = try Self.open(try Self.copy())
        defer { store.close() }
        let keys = Dictionary(try store.facts().map { ($0.text, $0.key) }, uniquingKeysWith: { a, _ in a })
        #expect(keys["He said: \"You’re allergic, I remember now.\""] == MemoryRules.keyFor("You’re allergic, I remember now.", "diet"))
        #expect(keys[Self.lines[5]] == MemoryRules.keyFor(Self.lines[5], "life"))
        #expect(try store.facts().count == 7)
        #expect(try store.threads().count == 3)
        #expect(try store.history().isEmpty)
    }

    @Test func eachThingHeSaidIsOneFactAndOneThreadWhenHeSaysItAgain() throws {
        let store = try Self.open(try Self.copy())
        defer { store.close() }
        for (i, said) in Self.lines.enumerated() { _ = try store.learnFrom(said, at: Self.start + Self.day + 60 * Double(i)) }
        for word in ["allergic, I remember", "driving test", "peanuts", "wedding", "cannery", "nan", "retiring"] {
            #expect(try store.facts().filter { $0.text.contains(word) }.count == 1, "\(word)")
        }
        #expect(try store.threads().filter { $0.text.contains("driving") }.map(\.text) == ["I’ve got my driving test on Friday."])
        #expect(try store.threads().filter { $0.text.contains("cannery") }.map(\.state) == ["settled"])
    }

    @Test func forgetThatLeavesNothingOfTheThreadSheAskedAbout() throws {
        let store = try Self.open(try Self.copy())
        defer { store.close() }
        _ = try store.learnFrom(Self.lines[5], at: Self.start + Self.day)
        #expect(try store.learnFrom("Forget that.", at: Self.start + Self.day + 60) == 0)
        #expect(try Self.holding(store, "cannery").isEmpty)
    }

    @Test func forgetThatOnAThreadFiledTwiceTakesEveryCopy() throws {
        let path = try Self.copy { db in
            try db.query("UPDATE threads SET state = 'asked', asked_at = ? WHERE text LIKE '%driving%'", [.real(Self.start + Self.day)])
        }
        let store = try Self.open(path)
        defer { store.close() }
        #expect(try store.forgetThread(at: Self.start + Self.day + 60))
        #expect(try Self.holding(store, "driving").isEmpty)
    }

    @Test func aNewStoreIsMarkedAndASecondOpenMovesNothing() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("straight-\(UUID().uuidString)")
        let path = folder.appendingPathComponent("memory.sqlite3")
        let first = try MemoryStore(path: path, clock: { Self.start }, zone: TimeZone(identifier: "UTC")!)
        _ = try first.learnFrom("I’ve got my driving test on Friday.", at: Self.start)
        let before = try first.facts().map { [$0.key, $0.text] }
        first.close()
        let db = try MemoryDB(path: path.path)
        #expect(try db.query("SELECT value FROM meta WHERE name = 'straight_keys'").first?.first?.text == "2")
        db.close()
        let again = try MemoryStore(path: path, clock: { Self.start }, zone: TimeZone(identifier: "UTC")!)
        defer { again.close() }
        #expect(try again.facts().map { [$0.key, $0.text] } == before)
    }

    @Test func aKeyNotMadeFromItsWordsStays() {
        let said = "I’ve got my driving test on Friday."
        let key = MemoryRules.keyFor(said.replacingOccurrences(of: "’", with: " "), "life")
        #expect(MemoryRules.straightKey(key, said) == MemoryRules.keyFor(said, "life"))
        #expect(MemoryRules.straightKey(key, "I’ve got my driving test on Monday now.") == nil)
        #expect(MemoryRules.straightKey("home", "He lives in King’s Lynn.") == nil)
        #expect(MemoryRules.straightKey("life:" + String(repeating: "0", count: 16), "No marks here at all.") == nil)
    }

    @Test func twoThreadsMeetAtTheFurtherState() throws {
        let path = try Self.copy { db in
            try db.query("UPDATE threads SET state = 'asked', asked_at = ? WHERE text = ?", [.real(Self.start + 7200), .text(Self.lines[2])])
        }
        let store = try Self.open(path)
        defer { store.close() }
        let thread = try #require(try store.threads().first { $0.text.contains("driving") })
        #expect(thread.text == Self.lines[1] && thread.state == "asked" && thread.askedAt == Self.start + 7200
                && thread.saidAt == Self.start + 60)
    }

    @Test func aMacFileFromBeforeIsReKeyedWhenItIsImported() throws {
        let mac = try Self.copy()
        let phone = try Self.open(mac.deletingLastPathComponent().appendingPathComponent("phone.sqlite3"))
        defer { phone.close() }
        _ = try phone.importMacStore(from: mac)
        #expect(try phone.facts().count == 7)
        #expect(try phone.threads().count == 3)
        #expect(try phone.facts().contains { $0.key == MemoryRules.keyFor("You’re allergic, I remember now.", "diet") })
    }

    @Test func aPersonTypedWithTwoMarksIsOnePerson() throws {
        let path = try Self.copy { db in
            try db.query("INSERT INTO facts (key, kind, text, at, person) VALUES ('person:o’neil', 'person', 'O’Neil is his boss.', ?, 'O’Neil')",
                         [.real(Self.start)])
            try db.query("INSERT INTO facts (key, kind, text, at, person) VALUES ('person:o''neil', 'person', 'O''Neil is his old boss.', ?, 'O''Neil')",
                         [.real(Self.start + 60)])
        }
        let store = try Self.open(path)
        defer { store.close() }
        #expect(try store.facts().filter { $0.kind == "person" }.map { [$0.key, $0.text] } == [["person:o'neil", "O'Neil is his old boss."]])
        #expect(try store.history().map { [$0.key, $0.text] } == [["person:o'neil", "O’Neil is his boss."]])
        #expect(try store.people().map { [$0.name, $0.relation] } == [["o'neil", "old boss"]])
        _ = try store.learnFrom("My boss O’Neil is strict.", at: Self.start + Self.day)
        #expect(try store.facts().filter { $0.kind == "person" }.map(\.key) == ["person:o'neil"])
    }

    @Test func aStoreReKeyedByTheFirstPassGetsThePeoplePass() throws {
        let path = try Self.copy { db in
            try db.query("INSERT INTO meta (name, value) VALUES ('straight_keys', '1')")
            try db.query("INSERT INTO facts (key, kind, text, at, person) VALUES ('person:d’angelo', 'person', 'D’Angelo is his friend.', ?, 'D’Angelo')",
                         [.real(Self.start)])
        }
        let store = try Self.open(path)
        defer { store.close() }
        #expect(try store.facts().filter { $0.kind == "person" }.map(\.key) == ["person:d'angelo"])
    }
}

import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

/// Keep her memory meets parity-guard's re-key (fc1f831e; fable-review-core's re-key items 1 to 3): a file exported
/// before cc219285 holds the old keys and no 'straight_keys' flag, and the import re-keys it in its own transaction.
/// The old file is Fixtures/store_before_straight.sqlite (MemoryStraightKeysTests), sealed as an older app's export
/// would have sealed it. Made-up text only.
@Suite("Keep her memory: an old file is re-keyed as it comes in", .serialized)
struct KeepMemoryReKeyTests {
    struct Fault: Error {}

    /// The old memory as an older app exported it: its rows, sealed (no take-back record or owed turns in it).
    static func oldExport() throws -> Data {
        let path = try MemoryStraightKeysTests.copy { db in
            try db.query("DROP TABLE IF EXISTS takeback")
            try db.query("DROP TABLE IF EXISTS owed")
        }
        defer { try? FileManager.default.removeItem(at: path.deletingLastPathComponent()) }
        return try MemoryExport.seal(try Data(contentsOf: path), passphrase: MemoryExportTests.phrase,
                                     sealer: MemoryExportTests.sealer, iterations: MemoryExportTests.quick)
    }

    /// A phone memory that already holds something, its take-back record and an owed turn included.
    static func phone(_ home: URL) throws -> MemoryStore {
        let store = try MemoryExportTests.store(home, "phone")
        try MemoryExportTests.say(store, "p1", "My made-up cat Biscuit sleeps all day.", "Biscuit has the right idea.")
        try store.addTurn(turnId: "p2", userText: "I start at the made-up bakery on Monday.", replyText: "Good luck.",
                          replyRaw: "Good luck.", owed: true)
        return store
    }

    static func rows(_ store: MemoryStore, _ table: String) throws -> Int64 {
        let db = try MemoryDB(path: store.path.path)
        defer { db.close() }
        return try db.query("SELECT COUNT(*) FROM \(table)")[0][0].int ?? -1
    }

    @Test("the flag comes from the file: an old export is re-keyed, as opening the old store re-keys it")
    func oldExportIsReKeyed() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.phone(home)  // a phone that is already marked: its own flag must not carry over
        defer { store.close() }
        #expect(try Self.rows(store, "meta WHERE name = 'straight_keys'") == 1)
        try store.importMemory(try Self.oldExport(), passphrase: MemoryExportTests.phrase, sealer: MemoryExportTests.sealer, replacing: true)
        let opened = try MemoryStraightKeysTests.open(try MemoryStraightKeysTests.copy())  // the same file opened as a store
        defer { opened.close() }
        #expect(try store.facts().count == 7)
        #expect(try store.threads().count == 3)
        #expect(try Set(store.facts().map(\.key)) == Set(opened.facts().map(\.key)))
        #expect(try Set(store.threads().map(\.key)) == Set(opened.threads().map(\.key)))
        #expect(try store.facts().contains { $0.key == MemoryRules.keyFor("You’re allergic, I remember now.", "diet") })
        #expect(try Self.rows(store, "meta WHERE name = 'straight_keys'") == 1)
    }

    @Test("a failure after the re-key takes the whole import back: what was there is still there, row for row")
    func abortLeavesMemoryAsItWas() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.phone(home)
        defer { store.close() }
        let before = try store.canonicalDump()
        let takeback = try Self.rows(store, "takeback"), owed = try Self.rows(store, "owed")
        #expect(takeback > 0 && owed == 1)
        store.importFaultAfterRekey = Fault()
        #expect(throws: Fault.self) {
            try store.importMemory(try Self.oldExport(), passphrase: MemoryExportTests.phrase, sealer: MemoryExportTests.sealer, replacing: true)
        }
        store.importFaultAfterRekey = nil
        #expect(try store.canonicalDump() == before)
        #expect(try Self.rows(store, "takeback") == takeback && Self.rows(store, "owed") == owed)
        #expect(try store.facts().contains { $0.text.contains("Biscuit") })
    }

    @Test("after an import the take-back record and the owed turns are empty: nothing of the memory that was replaced")
    func takebackAndOwedAreCleared() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.phone(home)
        defer { store.close() }
        #expect(try Self.rows(store, "takeback") > 0 && Self.rows(store, "owed") == 1)
        try store.importMemory(try Self.oldExport(), passphrase: MemoryExportTests.phrase, sealer: MemoryExportTests.sealer, replacing: true)
        #expect(try Self.rows(store, "takeback") == 0)
        #expect(try Self.rows(store, "owed") == 0)
        #expect(try store.owedTurns().isEmpty)
        #expect(try store.takeBack(turnId: "p1") == 0)
    }
}

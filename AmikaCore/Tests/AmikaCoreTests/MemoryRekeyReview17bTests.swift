import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, re-read of the re-key at 3c6a1625 (docs/reviews/tests-on-parity-guard/FableRound17bTests.swift on
/// claude/v15-fable-review-core, taken in here). Made-up text only.
@Suite(.serialized)
struct MemoryRekeyReview17bTests {
    // 17b-1. Two person keys that differ only in how the é is written (one scalar, or e + combining acute), both with
    // a curly mark. memory.py straightens both; Swift collects the keys in a Set<String>, where the two are equal,
    // visits one and leaves the other with its mark (MemoryStore.swift:354).
    @Test func twoSpellingsOfOneLetterAreBothStraightened() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("fable17b-\(UUID().uuidString)")
        let path = folder.appendingPathComponent("memory.sqlite3")
        try MemoryStore(path: path, clock: { 1 }, zone: TimeZone(identifier: "UTC")!).close()
        var db = try MemoryDB(path: path.path)
        try db.query("DELETE FROM meta WHERE name = 'straight_keys'")
        for (key, text) in [("person:jos\u{e9}’", "Jos\u{e9}’ is his friend."), ("person:jose\u{301}’", "Jose\u{301}’ is his mate.")] {
            try db.query("INSERT INTO facts (key, kind, text, at, person) VALUES (?, 'person', ?, 10, 'x')", [.text(key), .text(text)])
        }
        db.close()
        try MemoryStore(path: path, clock: { 2 }, zone: TimeZone(identifier: "UTC")!).close()
        db = try MemoryDB(path: path.path)
        defer { db.close() }
        let marks = try db.query("SELECT COUNT(*) FROM facts WHERE key LIKE '%’%'")[0][0].int
        #expect(marks == 0)
    }
}

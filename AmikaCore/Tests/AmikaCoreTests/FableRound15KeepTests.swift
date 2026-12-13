import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

/// Round 15 (fable-review-core), phone-memory f003add7: "Keep her memory". Made-up text only. Adopted from
/// docs/reviews/tests-on-phone-memory/ (origin/claude/v15-fable-review-core cf703fb4), with "Forget that" and a
/// take-back added to 15-3.
struct FableRound15KeepTests {
    static let phrase = "made-up passphrase 1"
    static let sealer = CryptoMemorySealer()

    /// A cross-implementation vector: these bytes were made by Python's `cryptography` (PBKDF2HMAC, HKDF, AESGCM;
    /// docs/reviews/tests-on-phone-memory/make_vectors.py) for salt 07 x16, nonce 09 x12, 1000 rounds. Passes on
    /// Linux (swift-crypto); run on Apple it pins the CryptoKit path to the same bytes.
    @Test func theSameBytesAsPythonsCryptography() throws {
        let hex = "414d494b414d454d000101000003e807070707070707070707070707070707090909090909090909090909af3f1c477b9892408b196e8420d24bfd3bd2de646c1e9407ace242f2be4b0f9230fbbc9334cc9ba1e3db0f7f40c9d92850c0f5b17e919c41996a4a709c"
        var python = Data()
        var i = hex.startIndex
        while i < hex.endIndex { let j = hex.index(i, offsetBy: 2); python.append(UInt8(hex[i..<j], radix: 16)!); i = j }
        let memory = Data("SQLite format 3\u{0} made-up rows".utf8)
        let mine = try MemoryExport.seal(memory, passphrase: Self.phrase, sealer: Self.sealer, iterations: 1000,
                                         salt: Data(repeating: 7, count: 16), nonce: Data(repeating: 9, count: 12))
        #expect(mine == python)
        #expect(try MemoryExport.open(python, passphrase: Self.phrase, sealer: Self.sealer) == memory)
    }

    /// 15-3. "Replacing deletes them for good": after a replace the old memory's words are still in the files on disk
    /// (the write-ahead log, then free pages). Fails at f003add7.
    @Test func replacedWordsAreNotLeftOnDisk() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("fable15-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        let old = try MemoryExportTests.store(home, "old"), other = try MemoryExportTests.store(home, "other")
        try MemoryExportTests.say(other, "t1", "I live in Thessaly.", "Mm.")
        let file = try other.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: 1000)
        try MemoryExportTests.say(old, "t1", "I live in Corvane with my dog Zephyrine.", "Mm.")
        _ = try old.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        let left = try old.files.filter { FileManager.default.fileExists(atPath: $0.path) }
            .filter { try Data(contentsOf: $0).range(of: Data("Zephyrine".utf8)) != nil }.map(\.lastPathComponent)
        #expect(left.isEmpty, "\(left)")
    }

    /// 15-3's cost: the checkpoint that empties the log, timed on a memory of about 2 MB (printed; Linux, not the
    /// phone). "Forget that" and a replace each end with it; Delete All removes the files, so it needs none.
    @Test func whatTheCheckpointCosts() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("fable15-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try MemoryExportTests.store(home, "big")
        do {  // about 2 MB of made-up turns, written straight into her file
            let db = try MemoryDB(path: store.path.path)
            var sql = "BEGIN;"
            for i in 0..<8000 {
                sql += "INSERT INTO turns (turn_id, at, kind, user_text, reply_text, reply_raw) VALUES ('m\(i)', \(1_794_800_000 + i), 'talk', "
                    + "'\(String(repeating: "made-up words \(i) ", count: 12))', 'Mm.', 'Mm.');"
            }
            try db.script(sql + "COMMIT;")
            db.close()
        }
        let held = try store.counts().turns
        try MemoryExportTests.say(store, "t1", "My made-up sister Quillon moves to Brask on Friday.", "Big week.")
        var start = Date()
        _ = try store.forgetThread()
        let forget = Date().timeIntervalSince(start)
        let size = (try? FileManager.default.attributesOfItem(atPath: store.path.path)[.size] as? Int) ?? 0
        #expect(held >= 8000 && size > 1_800_000, "\(held) turns, \(size) bytes")
        let file = try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: 1000)
        start = Date()
        _ = try store.importMemory(file, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        let replace = Date().timeIntervalSince(start)
        print(String(format: "MEMORY-SCRUB (%.1f MB): Forget that %.3f s, replace %.3f s, with the checkpoint in each",
                     Double(size) / 1_000_000, forget, replace))
        store.close()
    }

    /// The words in any file of the store's folder (the database, its log, anything beside it).
    static func onDisk(_ store: MemoryStore, _ words: String) throws -> [String] {
        let folder = store.path.deletingLastPathComponent()
        return try FileManager.default.contentsOfDirectory(atPath: folder.path).filter {
            (try? Data(contentsOf: folder.appendingPathComponent($0)))?.range(of: Data(words.utf8)) != nil
        }
    }

    /// 15-3, "Forget that": the forgotten thread's words are in no file of her folder once nothing else holds them.
    /// Their turn's own words stay in her turns (Forget that forgets the thread, not the conversation), so the thread is
    /// said in one turn and its words only in the thread and fact rows.
    @Test func forgottenWordsAreNotLeftOnDisk() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("fable15-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try MemoryExportTests.store(home, "mine")
        try MemoryExportTests.say(store, "t1", "My made-up sister Quillon moves to Brask on Friday.", "Big week.")
        let held = try store.threads()
        #expect(held.contains { $0.text.contains("Quillon") })
        do {  // their turn's words changed by a second connection, so the name is only in the thread and fact rows
            let other = try MemoryDB(path: store.path.path)
            try other.script("PRAGMA secure_delete = ON; UPDATE turns SET user_text = 'said', reply_text = 'ok', reply_raw = 'ok';")
            other.close()
        }
        let forgot = try store.forgetThread()
        #expect(forgot)
        let after = try store.threads()
        #expect(!after.contains { $0.text.contains("Quillon") })
        let left = try Self.onDisk(store, "Quillon")
        #expect(left.isEmpty, "\(left)")
        store.close()
    }
}

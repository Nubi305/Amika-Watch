import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

/// Round 15 (fable-review-core), phone-memory f003add7: "Keep her memory". Made-up text only.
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
}

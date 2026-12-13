import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

/// "Keep her memory" and the meaning vectors (docs/MEANING.md, the lead's ruling, round 3): no vector leaves the phone
/// in an export, her live store keeps its own, and an import takes none in (the phone makes them again from the text).
/// Nothing fills `facts.vec` in the app yet, so the vectors here are written by a second connection, made up.
@Suite("Keep her memory: no meaning vector leaves the phone", .serialized)
struct MeaningKeepMemoryTests {
    static let phrase = "made-up passphrase 31"
    static let sealer = CryptoMemorySealer()
    static let quick: UInt32 = 1000
    /// A made-up vector: 384 float32s of one byte pattern, easy to find in a file's bytes.
    static let vector = Data(repeating: 0xA7, count: 1536)

    static func store(_ home: URL, _ name: String) throws -> MemoryStore {
        let file = home.appendingPathComponent("\(name)/memory.sqlite3")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        return try MemoryStore(path: file, clock: { MemoryStoreTests.monday }, zone: MemoryStoreTests.zone)
    }

    /// Her facts, each with the made-up vector, written as a fill would (another connection, her file).
    static func filled(_ home: URL, _ name: String, facts: Int = 40) throws -> MemoryStore {
        let store = try store(home, name)
        for i in 0..<facts {
            try store.learn(key: "made-up:\(i)", kind: "said", text: "He keeps made-up beehive number \(i) by the shed.",
                            at: MemoryStoreTests.monday - Double(100 - i))
        }
        let db = try MemoryDB(path: store.path.path)
        try db.query("UPDATE facts SET vec = ?", [.blob([UInt8](vector))])
        db.close()
        return store
    }

    static func vectors(_ file: URL) throws -> (set: Int64, null: Int64) {
        let db = try MemoryDB(path: file.path)
        defer { db.close() }
        let set = try db.query("SELECT COUNT(*) FROM facts WHERE vec IS NOT NULL")[0][0].int ?? -1
        let null = try db.query("SELECT COUNT(*) FROM facts WHERE vec IS NULL")[0][0].int ?? -1
        return (set, null)
    }

    /// The export opened again: the unsealed SQLite bytes, and the file written to `home` to read its rows.
    static func opened(_ sealed: Data, _ home: URL, _ name: String) throws -> (plain: Data, file: URL) {
        let plain = try MemoryExport.open(sealed, passphrase: phrase, sealer: sealer)
        let file = home.appendingPathComponent("\(name).sqlite3")
        try plain.write(to: file)
        return (plain, file)
    }

    @Test("an exported file holds no vector: every vec NULL, and none of the vector's bytes")
    func theExportHoldsNoVector() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.filled(home, "mine")
        defer { store.close() }
        #expect(try Self.vectors(store.path).set == 40)
        let out = try Self.opened(try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick), home, "out")
        let held = try Self.vectors(out.file)
        #expect(held.set == 0 && held.null == 40, "\(held)")
        #expect(out.plain.range(of: Self.vector.prefix(64)) == nil, "the vector's bytes are in the exported file")
    }

    @Test("an export leaves her live store's vectors as they were")
    func theLiveStoreKeepsItsVectors() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.filled(home, "mine")
        defer { store.close() }
        let before = try store.canonicalDump()
        _ = try store.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        #expect(try Self.vectors(store.path).set == 40)
        #expect(try store.canonicalDump() == before)
    }

    @Test("the export is no larger for a store whose facts all have vectors")
    func theSizeDoesNotGrowWithVectors() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let filled = try Self.filled(home, "filled", facts: 300)
        defer { filled.close() }
        let bare = try Self.store(home, "bare")
        defer { bare.close() }
        for i in 0..<300 {
            try bare.learn(key: "made-up:\(i)", kind: "said", text: "He keeps made-up beehive number \(i) by the shed.",
                           at: MemoryStoreTests.monday - Double(100 - i))
        }
        let a = try filled.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        let b = try bare.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        print("MEANING-EXPORT-SIZE 300 facts: with vectors \(a.count) bytes, without \(b.count) bytes "
              + "(the vectors alone: \(300 * Self.vector.count) bytes)")
        #expect(a.count == b.count, "with vectors \(a.count), without \(b.count)")
    }

    @Test("an import takes no vector in, from a file that holds some: every vec NULL, refilled on the phone")
    func anImportLeavesEveryVectorNull() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let from = try Self.filled(home, "from")
        from.close()  // its write-ahead log folded into the file
        let plain = try Data(contentsOf: from.path)  // a file with vectors (not one an export made), as an older or hand-made one could
        let fileVectors = try Self.vectors(from.path)
        #expect(fileVectors.set == 40)
        let to = try Self.filled(home, "to", facts: 5)  // her own vectors go with the memory that is replaced
        defer { to.close() }
        let got = try to.importMemory(opened: plain, replacing: true)
        #expect(got.facts == 40)
        let after = try Self.vectors(to.path)
        #expect(after.set == 0 && after.null == 40, "\(after)")
        // and her own export's import, the usual way, the same
        let sealed = try to.exportMemory(passphrase: Self.phrase, sealer: Self.sealer, iterations: Self.quick)
        try to.importMemory(sealed, passphrase: Self.phrase, sealer: Self.sealer, replacing: true)
        #expect(try Self.vectors(to.path).set == 0)
    }

    /// The lead's tripwire (MeaningFillTripwireTests) reads exportMemory for this line: it must still find it.
    @Test("the tripwire finds the export's blanking line")
    func theTripwireSeesTheLine() throws {
        let store = try String(contentsOf: MeaningOneGateTests.root
            .appendingPathComponent("AmikaCore/Sources/AmikaCore/MemoryStore.swift"), encoding: .utf8)
        #expect(MeaningFillTripwireTests.exportBlanksVectors(store))
    }
}

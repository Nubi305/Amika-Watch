import Foundation
import Testing
@testable import AmikaCore
import AmikaSeal

/// Meaning's hook into her recall and her rows (docs/MEANING.md, the wiring; phone-meaning's patch hook-a, landed by
/// phone-memory). What it must hold: no proposals (or no proposer) is today's recall; a proposal only adds after the
/// word rows, never in one's place; a saved vector reads back, is never written to a fact whose words changed, never
/// leaves in a "Keep her memory" file, and goes with its row at Forget and Delete All. MemoryParityTests asks every
/// recorded recall again with every fact proposed. Made-up words and vectors only.
@Suite("Meaning's recall hook: adds after words, keeps nothing a row does not", .serialized)
struct MeaningRecallHookTests {
    static func store(_ home: URL, _ name: String = "mine") throws -> MemoryStore {
        try MeaningKeepMemoryTests.store(home, name)
    }

    /// A made-up vector whose bytes are unlike any other here: `seed` in every one of its 384 floats.
    static func vector(_ seed: Float) -> [Float] { Array(repeating: seed, count: 384) }
    static func bytes(_ v: [Float]) -> Data { v.withUnsafeBytes { Data($0) } }

    static func onDisk(_ store: MemoryStore, _ data: Data) throws -> [String] {
        let folder = store.path.deletingLastPathComponent()
        return try FileManager.default.contentsOfDirectory(atPath: folder.path).filter {
            (try? Data(contentsOf: folder.appendingPathComponent($0)))?.range(of: data) != nil
        }
    }

    static func say(_ store: MemoryStore) throws {
        for (i, line) in ["My made-up dog Pumpernickel hates the rain.", "I work at the made-up Larkspur bakery.",
                          "My sister Odalys is moving to Tarn next Friday.", "I'm allergic to made-up zibberfruit.",
                          "My made-up neighbour Fennick plays the tuba at night."].enumerated() {
            try MemoryExportTests.say(store, "t\(i)", line, "Mm.")
        }
    }

    @Test("no proposals and no proposer: the same recall as before, line for line, follow-up and moments too")
    func noProposalsIsTodaysRecall() async throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.store(home)
        defer { store.close() }
        try Self.say(store)
        for ask in ["How's my dog?", "What should I cook tonight?", "Anything about my sister?", "Who keeps me up at night?", "Hi"] {
            let words = try store.recall(ask, mark: false)
            #expect(try store.recall(ask, mark: false, proposed: []) == words, "\(ask)")
        }
        let brain = MemoryStoreBrainMemory(store: store)
        #expect(brain.proposer == nil)
        let none = await brain.proposals(for: "How's my dog?", within: .milliseconds(50))
        #expect(none.isEmpty)
        #expect(brain.recall("How's my dog?", maxTurns: 12, note: false, mark: false, proposed: [])
                == brain.recall("How's my dog?", maxTurns: 12, note: false, mark: false))
    }

    @Test("every fact proposed: each word row, moment and follow-up stays, and only rows the words left are added")
    func proposalsOnlyAdd() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.store(home)
        defer { store.close() }
        try Self.say(store)
        let all = try store.facts().map { MemoryProposal(key: $0.key, closeness: 0.5) }
        var added = 0
        for ask in ["How's my dog?", "What should I cook tonight?", "Anything about my sister?", "Hi"] {
            let words = try store.recall(ask, mark: false)
            let more = try store.recall(ask, mark: false, proposed: all)
            #expect(words.facts.allSatisfy { more.facts.contains($0) }, "\(ask): a word row lost to a proposal")
            #expect(more.moments == words.moments && more.followUp == words.followUp, "\(ask)")
            #expect(Set(more.facts).count == more.facts.count, "\(ask): a line twice")
            added += more.facts.count - words.facts.count
        }
        #expect(added > 0, "nothing proposed was ever added")
        // within her budget: a tiny budget leaves room for nothing proposed
        let tight = try store.recall("How's my dog?", budgetTokens: 12, mark: false)
        #expect(try store.recall("How's my dog?", budgetTokens: 12, mark: false, proposed: all) == tight)
        // a key she does not hold is passed over
        #expect(try store.recall("Hi", mark: false, proposed: [MemoryProposal(key: "made-up:none", closeness: 1)])
                == store.recall("Hi", mark: false))
    }

    @Test("a saved vector reads back as written; a fact whose words changed since keeps none")
    func vectorsReadBack() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.store(home)
        defer { store.close() }
        try store.learn(key: "made-up:a", kind: "said", text: "He grows made-up blue tomatoes.")
        try store.learn(key: "made-up:b", kind: "said", text: "He sings in a made-up choir.")
        let a = Self.vector(0.25), b = Self.vector(-1.5)
        try store.learn(key: "made-up:b", kind: "said", text: "He left the made-up choir.")  // changed before the save
        try store.saveVectors([("He grows made-up blue tomatoes.", a), ("He sings in a made-up choir.", b)])
        let back = try store.factVectors()
        #expect(back == ["He grows made-up blue tomatoes.": a], "\(back.keys.sorted())")
        try store.learn(key: "made-up:a", kind: "said", text: "He grows made-up red tomatoes.")  // changed after: its vector goes
        #expect(try store.factVectors().isEmpty)
    }

    @Test("saved vectors never leave in a Keep her memory file, and the live store keeps them")
    func savedVectorsAreNotExported() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.store(home)
        defer { store.close() }
        try Self.say(store)
        let v = Self.vector(7.75)
        try store.saveVectors(try store.facts().map { ($0.text, v) })
        let kept = try store.factVectors().count
        #expect(kept == (try store.facts().count) && kept > 0)
        let sealed = try store.exportMemory(passphrase: MeaningKeepMemoryTests.phrase, sealer: MeaningKeepMemoryTests.sealer,
                                            iterations: MeaningKeepMemoryTests.quick)
        let out = try MeaningKeepMemoryTests.opened(sealed, home, "out")
        #expect(try MeaningKeepMemoryTests.vectors(out.file).set == 0)
        #expect(out.plain.range(of: Self.bytes(v).prefix(64)) == nil)
        #expect(try store.factVectors().count == kept)
    }

    @Test("Forget that takes the forgotten fact's vector with it, from every file of her folder")
    func forgetTakesTheVector() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.store(home)
        defer { store.close() }
        try MemoryExportTests.say(store, "t1", "My made-up sister Quillon moves to Brask on Friday.", "Big week.")
        let forgotten = try store.facts().filter { $0.text.contains("Quillon") }
        #expect(!forgotten.isEmpty)
        let v = Self.vector(31.0625)
        try store.saveVectors(forgotten.map { ($0.text, v) })
        #expect(try store.factVectors().count == forgotten.count)
        #expect(try store.forgetThread())
        #expect(try store.factVectors().isEmpty)
        let left = try Self.onDisk(store, Self.bytes(v).prefix(64))
        #expect(left.isEmpty, "the forgotten fact's vector is still in \(left)")
    }

    @Test("Delete All leaves no vector on disk")
    func deleteAllTakesTheVectors() throws {
        let home = try MemoryStoreTests.folder()
        defer { try? FileManager.default.removeItem(at: home) }
        let store = try Self.store(home)
        try Self.say(store)
        let v = Self.vector(-63.125)
        try store.saveVectors(try store.facts().map { ($0.text, v) })
        try store.deleteAll()
        let folder = store.path.deletingLastPathComponent()
        let left = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter {
            (try? Data(contentsOf: folder.appendingPathComponent($0)))?.range(of: Self.bytes(v).prefix(64)) != nil
        }
        #expect(left.isEmpty, "\(left)")
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// MemoryStoreBrainMemory (the lead's decision): her turn's memory on her MemoryStore does what brain.py `_archive`,
/// `recall` and `recent_turns` do on memory.py. All text here is made up.
@Suite("Her turn's memory on MemoryStore: brain.py _archive")
struct BrainMemoryStoreTests {
    static let zone = TimeZone(identifier: "America/New_York")!
    static let monday = 1794805200.0  // Mon 2026-11-16 00:00 in New York

    static func store() throws -> MemoryStore {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-brain-memory-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { monday + 9 * 3600 }, zone: zone)
    }

    static let said = "My name is Tavi. My sister Wren is moving to Galway on Friday."
    static let talk = BrainKeptTurn(turnId: "t1", text: said, reply: "Tavi! Big week.", raw: "[casual_happy]\"Tavi! Big week.\"")

    @Test("A Talk is add_turn, then learn_from their words, then the name they stated: as by hand on memory.py's port")
    func talkIsArchive() throws {
        let store = try Self.store(), byHand = try Self.store()
        let name = MemoryStoreBrainMemory(store: store).keep(Self.talk)
        try byHand.addTurn(turnId: "t1", userText: Self.said, replyText: "Tavi! Big week.", replyRaw: "[casual_happy]\"Tavi! Big week.\"")
        #expect(try byHand.learnFrom(Self.said) > 0)
        #expect(name == MemoryRules.statedName(Self.said) && name == "Tavi")
        #expect(try store.facts() == byHand.facts() && !store.facts().isEmpty)
        #expect(try store.threads() == byHand.threads())
        #expect(try store.recentTurns(5) == byHand.recentTurns(5))
    }

    @Test("Her own note is kept as a turn, and nothing is learned from it and no name taken")
    func noteKeepsOnlyTheTurn() throws {
        let store = try Self.store()
        var note = Self.talk
        note.kind = "note"
        #expect(MemoryStoreBrainMemory(store: store).keep(note) == "")
        #expect(try store.counts() == (1, 0))
        #expect(try store.recentTurns(1).first?.kind == "note")
    }

    @Test("Recall and her history read the store: the turns already in her history are skipped, oldest first")
    func recallAndHistory() throws {
        let store = try Self.store()
        let memory = MemoryStoreBrainMemory(store: store)
        _ = memory.keep(Self.talk)
        _ = memory.keep(BrainKeptTurn(turnId: "t2", text: "I had toast.", reply: "Nice.", raw: "Nice."))
        #expect(memory.recentTurns(12).map(\.turnId) == ["t1", "t2"])
        #expect(memory.recentTurns(1).map(\.turnId) == ["t2"])
        let recalled = memory.recall("How is Wren doing?", maxTurns: 0, note: false, mark: false)
        let direct = try store.recall("How is Wren doing?", skipRecent: 0, note: false, mark: false)
        #expect(recalled == BrainRecalled(block: direct.block(), followUp: direct.followUp))
        #expect(recalled.block.contains("Wren"))
    }

    @Test("The store's time for a kept turn is the one given, its clock's now otherwise")
    func keptAt() throws {
        let store = try Self.store()
        try MemoryStoreBrainMemory(store: store).keepOrThrow(Self.talk, at: 1234)
        #expect(try store.recentTurns(1).first?.at == 1234)
        _ = MemoryStoreBrainMemory(store: store).keep(BrainKeptTurn(turnId: "t2", text: "Hi", reply: "Hi.", raw: "Hi."))
        #expect(try store.recentTurns(1).first?.at == Self.monday + 9 * 3600)
    }

    @Test("A store that cannot be written keeps nothing and states no name; she still answers (brain.py: a full disk)")
    func failedWriteIsDropped() throws {
        let store = try Self.store()
        let memory = MemoryStoreBrainMemory(store: store)
        store.close()
        #expect(throws: (any Error).self) { try memory.keepOrThrow(Self.talk) }
        #expect(memory.keep(Self.talk) == "")
        #expect(memory.recall("Wren?", maxTurns: 12, note: false, mark: false) == BrainRecalled())
        #expect(memory.recentTurns(12).isEmpty)
    }
}

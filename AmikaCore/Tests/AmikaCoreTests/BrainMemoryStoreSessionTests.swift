import Foundation
import Testing
@testable import AmikaCore

/// Her whole turn over MemoryStoreBrainMemory (D-352, ported from phone-turn's own adapter): turns kept through a
/// session are recalled in a later turn, the name stated is hers to use, and a restarted session has its history back.
@Suite("Her turn's session on MemoryStore") struct BrainMemoryStoreSessionTests {
    @Test func keepRecallRestore() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("brain-store-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = try MemoryStore(path: dir.appendingPathComponent("memory.db"))
        let memory = MemoryStoreBrainMemory(store: store)
        let model = ReplayModel()
        let clock = { BrainClock(year: 2026, month: 12, day: 3, hour: 10) }
        let persona = try BrainPersona(folder: BrainVectors.personaFolder)
        let session = BrainSession(persona: persona, memory: memory, model: model, maxTurns: 2, clock: clock)
        let said = ["My name is Sam.", "My sister Ines lives in Porto.", "I drive a blue Volvo.", "I have a job interview tomorrow at 10."]
        for (i, text) in said.enumerated() {
            model.deltas = [#"[casual_smile]"Got it.""#]
            _ = await session.turn(text, context: "[Context: time 10:0\(i)]", turnId: "t\(i)")
        }
        #expect(persona.userName == "Sam")
        let counts = try store.counts()
        #expect(counts.turns == 4 && counts.facts >= 2, "\(counts)")
        model.deltas = [#"[casual_smile]"Porto, right?""#]
        let got = await session.turn("Where does my sister live?", context: "[Context: time 10:09]", turnId: "t9")
        let system = got.messages.last?.content ?? ""
        #expect(got.recall.block.contains("Porto") || system.contains("Porto"), "recall: \(got.recall)\nlast: \(system)")
        let restored = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: memory, model: model, maxTurns: 2, clock: clock)
        #expect(restored.history.map(\.turnId) == ["t3", "t9"])
        #expect(restored.history.last?.raw == #"[casual_smile]"Porto, right?""#)
        store.close()
    }
}

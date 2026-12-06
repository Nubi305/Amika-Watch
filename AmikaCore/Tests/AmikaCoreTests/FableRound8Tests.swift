import Foundation
import Testing
@testable import AmikaCore

// Round 8 of the independent review (docs/reviews/fable-core.md): phone-hands' 6e3d7e9 (the turn's epoch; a waiting turn
// dropped when its store is closed), tried in the orders the lead named. Every line of text is made up.

@Suite("Review round 8: Delete All and a turn in flight", .serialized)
struct FableRound8Tests {
    /// Her model: a first sentence, then waits; let go, it writes more and ends.
    final class TwoPartModel: BrainModel, @unchecked Sendable {
        let started = Flag(), release = Flag(), wroteMore = Flag(), end = Flag()
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { go in
                Thread { [started, release, wroteMore, end] in
                    go.yield(#"[casual_smile]"I think so. "#)
                    started.set()
                    while !release.isSet { usleep(2000) }
                    go.yield(#"[casual_smile]"Velmorra played the dulcibrass for you. [casual_smile]"Tell me"#)
                    wroteMore.set()
                    while !end.isSet { usleep(2000) }
                    go.yield(#" more."#)
                    go.finish()
                }.start()
            }
        }
    }

    /// (b) and (d): the turn passed the store-closed check, then Delete All lands while her model writes, and her
    /// memory is opened again at the same path (the next turn makes her mind) while the old turn still runs.
    @Test("A turn her model is still writing at Delete All keeps nothing, in the caches or in the memory opened after")
    func deleteAllWhileHerModelWrites() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("fable-r8-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appendingPathComponent("memory.sqlite3")
        let store = try MemoryStore(path: path)
        let model = TwoPartModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        let turn = BrainPhoneTurn(session: session, screen: BrainPhraseScreen())
        let stream = turn.snapshots("Do you remember my cousin Velmorra and her dulcibrass?", verdict: nil,
                                    context: BrainTalkContext(time: "18:00"), turnId: "w1")
        let reader = Task { for try await _ in stream {} }
        while !model.started.isSet { try await Task.sleep(for: .milliseconds(5)) }
        store.close()                                   // Delete All: the store closed, the caches emptied ...
        try FileManager.default.removeItem(at: path)    // ... its file gone ...
        let next = try MemoryStore(path: path)          // ... and her memory made again for the next turn
        model.release.set()
        while !model.wroteMore.isSet { try await Task.sleep(for: .milliseconds(5)) }
        try await Task.sleep(for: .milliseconds(200))
        let during = ["velmorra", "dulcibrass"].filter { BrainWords.cacheHolds($0) || MemoryRules.cacheHolds($0) }
        model.end.set()
        _ = try? await reader.value
        await turn.settled()
        let after = ["velmorra", "dulcibrass"].filter { BrainWords.cacheHolds($0) || MemoryRules.cacheHolds($0) }
        #expect(during.isEmpty, "cached while her model writes after Delete All: \(during)")
        #expect(after.isEmpty, "cached when the turn ended: \(after)")
        #expect(try next.recentTurns(8).isEmpty, "the old turn is in the memory opened after Delete All")
        #expect(try next.facts().isEmpty, "the old turn's facts are in the memory opened after Delete All")
        next.close()
    }
}

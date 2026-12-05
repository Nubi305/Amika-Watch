import Foundation
import Testing
@testable import AmikaCore

// Round 5 of the independent review (docs/reviews/fable-core.md): the lead's efab6119 and 2bdfeed1 (Delete All empties
// BrainWords' stem cache and MemoryRules' cached text), read against "none of his words left in a cache after
// Delete All". Each test states what should hold. Every line of text is made up.

@Suite("Review round 5: his words after Delete All")
struct FableRound5CacheTests {
    /// Her model: a first sentence, then nothing more until it is let go.
    final class WaitingModel: BrainModel, @unchecked Sendable {
        let started = Flag(), release = Flag()
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { go in
                Thread { [started, release] in
                    go.yield(#"[casual_smile]"I think so. "#)
                    started.set()
                    while !release.isSet { usleep(2000) }
                    go.yield(#"[casual_smile]"Tell me more."#)
                    go.finish()
                }.start()
            }
        }
    }

    /// P-1, still open. Delete All does not stop or wait for a turn in flight (PhoneHerMind.wipe sets `turn = nil` and
    /// goes on). That turn's gates run after the caches were emptied and stem his message again, so his words are
    /// back in BrainWords' cache when Delete All has finished.
    @Test("A turn in flight at Delete All leaves none of his words in the stem caches when it ends")
    func aTurnInFlightLeavesNothing() async throws {
        let store = try BrainMemoryStoreTests.store()
        let model = WaitingModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        let turn = BrainPhoneTurn(session: session, screen: BrainPhraseScreen())
        let stream = turn.snapshots("Do you remember my cousin Velmorra and her dulcibrass?", verdict: nil,
                                    context: BrainTalkContext(time: "18:00"), turnId: "w1")
        let reader = Task { for try await _ in stream {} }
        while !model.started.isSet { try await Task.sleep(for: .milliseconds(5)) }
        store.close()                    // Delete All, as PhoneHerMind.wipe: the store closed (the caches emptied) ...
        MemoryRules.forgetCachedText()   // ... and PhoneMemoryFiles.deleteAll
        model.release.set()              // the turn in flight ends afterwards
        _ = try? await reader.value
        await turn.settled()
        let held = ["velmorra", "dulcibrass"].filter { BrainWords.cacheHolds($0) || MemoryRules.cacheHolds($0) }
        MemoryRules.forgetCachedText()
        #expect(held.isEmpty, "back in a stem cache after Delete All: \(held)")
    }

    /// Privacy, new (app wiring, read here as source). In PhoneModel's on-phone turn the learner is given the turn
    /// (`herMind.replied`) before the check that Delete All came during it (`guard brain.current(id)`). A turn that
    /// outlives Delete All and ends once a new turn has made her mind again hands its exchange, his words from
    /// before Delete All, to the new learner: written to learn-queue.json and learned into the new memory.
    @Test("A turn Delete All came during is not handed to her learner")
    func theFenceComesBeforeTheLearner() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let learner = try #require(source.range(of: "await herMind.replied("), "PhoneModel no longer calls herMind.replied")
        let before = source[..<learner.lowerBound]
        let function = before.range(of: "func ", options: .backwards).map { before[$0.lowerBound...] } ?? before
        #expect(function.contains("guard brain.current(id)"), "herMind.replied is reached before the Delete All check of the turn")
    }
}

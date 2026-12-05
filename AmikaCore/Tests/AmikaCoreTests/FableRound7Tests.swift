import Foundation
import Testing
@testable import AmikaCore

// Round 7 of the independent review (docs/reviews/fable-core.md): phone-hands' f348b8d (a turn in flight at Delete All
// empties the stem caches again when it ends), tried in other orders. Each test states what should hold. Nothing here
// fixes anything. Every line of text is made up.

@Suite("Review round 7: his words after Delete All, other orders", .serialized)
struct FableRound7CacheTests {
    typealias WaitingModel = FableRound5CacheTests.WaitingModel

    static func turn(_ model: BrainModel) throws -> (BrainPhoneTurn, MemoryStore) {
        let store = try BrainMemoryStoreTests.store()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        return (BrainPhoneTurn(session: session, screen: BrainPhraseScreen()), store)
    }

    static func held(_ words: [String]) -> [String] {
        let held = words.filter { BrainWords.cacheHolds($0) || MemoryRules.cacheHolds($0) }
        MemoryRules.forgetCachedText()
        return held
    }

    /// A turn asked before Delete All that waits its place behind the turn in flight. `forgettingAgainIfEmptied`
    /// reads the count when the waiting turn's step starts, which is after Delete All: it sees no emptying, runs
    /// whole (his words from before Delete All go to her model and through her gates) and leaves them cached.
    @Test("A turn that waited behind another through Delete All leaves none of his words")
    func aTurnThatWaitedLeavesNothing() async throws {
        let model = WaitingModel()
        let (turn, store) = try Self.turn(model)
        let context = BrainTalkContext(time: "18:00")
        let stream1 = turn.snapshots("How was the market today?", verdict: nil, context: context, turnId: "a")
        let first = Task { for try await _ in stream1 {} }
        while !model.started.isSet { try await Task.sleep(for: .milliseconds(5)) }
        let stream2 = turn.snapshots("Do you remember my cousin Velmorra and her dulcibrass?", verdict: nil,
                                                              context: context, turnId: "b")
        let second = Task { for try await _ in stream2 {} }
        try await Task.sleep(for: .milliseconds(50))  // the second turn waits its place
        store.close()                    // Delete All
        MemoryRules.forgetCachedText()
        model.release.set()
        _ = try? await first.value
        _ = try? await second.value
        await turn.settled()
        let held = Self.held(["velmorra", "dulcibrass"])
        #expect(held.isEmpty, "in a stem cache after Delete All: \(held)")
    }

    /// Her model: nothing until let go, then a first sentence, then it never ends by itself.
    final class LateThenHungModel: BrainModel, @unchecked Sendable {
        let asked = Flag(), go = Flag(), spoke = Flag(), stop = Flag()
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { out in
                Thread { [asked, go, spoke, stop] in
                    asked.set()
                    while !go.isSet { usleep(2000) }
                    out.yield(#"[casual_smile]"I think so. [casual_smile]"Tell me"#)
                    spoke.set()
                    while !stop.isSet { usleep(2000) }
                    out.finish()
                }.start()
            }
        }
    }

    /// A turn whose model hangs after Delete All: what her turn stems after the emptying stays cached for as long as
    /// the turn does not end. Measured here for 300 ms; on the phone it is until a Stop, the next turn, or the next
    /// emptying.
    @Test("A turn whose model hangs after Delete All holds none of his words while it hangs")
    func aHungTurnHoldsNothing() async throws {
        let model = LateThenHungModel()
        let (turn, store) = try Self.turn(model)
        let stream3 = turn.snapshots("Do you remember my cousin Velmorra and her dulcibrass?", verdict: nil,
                                                              context: BrainTalkContext(time: "18:00"), turnId: "h")
        let reader = Task { for try await _ in stream3 {} }
        while !model.asked.isSet { try await Task.sleep(for: .milliseconds(5)) }
        store.close()                    // Delete All
        MemoryRules.forgetCachedText()
        model.go.set()
        while !model.spoke.isSet { try await Task.sleep(for: .milliseconds(5)) }
        try await Task.sleep(for: .milliseconds(300))
        let held = ["velmorra", "dulcibrass"].filter { BrainWords.cacheHolds($0) || MemoryRules.cacheHolds($0) }
        model.stop.set()
        _ = try? await reader.value
        await turn.settled()
        let after = Self.held(["velmorra", "dulcibrass"])
        #expect(held.isEmpty, "cached while the turn hangs after Delete All: \(held)")
        #expect(after.isEmpty, "cached after it ended: \(after)")
    }

    /// Her learn call's answer on a store Delete All closed.
    @Test("A learn call's answer on a closed store caches none of his words")
    func aLearnAnswerOnAClosedStoreCachesNothing() throws {
        let store = try BrainMemoryStoreTests.store()
        store.close()
        MemoryRules.forgetCachedText()
        _ = try? store.learnInferred([.string("His cousin Velmorra plays the dulcibrass.")], said: "My cousin Velmorra plays the dulcibrass.")
        _ = try? store.learnFrom("My cousin Velmorra plays the dulcibrass.")
        let held = Self.held(["velmorra", "dulcibrass"])
        #expect(held.isEmpty, "cached: \(held)")
    }
}

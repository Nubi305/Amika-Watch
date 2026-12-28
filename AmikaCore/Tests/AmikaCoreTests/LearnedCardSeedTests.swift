import Foundation
import Testing
@testable import AmikaCore

/// The UI test's "She learned" card (MemoryLearnedCards.seedForUITest) sits on the Memory screen's made-up seed
/// (-AmikaSeedMemory). Compile 49045527626: Forget on the canoe fact opened the confirm sheet, because the seed's
/// "I restore old radios…" may say it (heading 2), and the sheet covered the card. Which fact is one tap is pinned
/// here, so the UI test taps the right one.
struct LearnedCardSeedTests {
    @Test func onTheScreenSeedTheKneesFactIsOneTapAndTheCanoeFactAsks() throws {
        let store = try BrainMemoryStoreTests.store()
        let now = Date().timeIntervalSince1970
        try MemoryScreenSeed.seed(store, now: now)
        let said = "We spent all of Saturday sanding the canoe. My knees ache from all that kneeling."
        try store.addTurn(turnId: "seed-card", userText: said, replyText: "Sounds tiring.", replyRaw: "Sounds tiring.", at: now)
        _ = try store.learnInferred([.string("He is restoring an old canoe."), .string("His knees ache from kneeling.")],
                                    at: now, said: said, turnId: "seed-card")
        let kept = try store.keptBy(turnId: "seed-card")
        #expect(kept.count == 2)
        let knees = try #require(kept.first { $0.text == "Their knees ache from kneeling." })
        let canoe = try #require(kept.first { $0.text == "They are restoring an old canoe." })
        let kneesPlan = try #require(try store.forgetPlan(key: knees.key))
        let canoePlan = try #require(try store.forgetPlan(key: canoe.key))
        #expect(!kneesPlan.reachesBeyond)
        #expect(canoePlan.reachesBeyond)
        #expect(canoePlan.maybe.contains { $0.text == "I restore old radios in the garage." })
        // the one tap takes the knees fact (and the words it was said in) and leaves the canoe fact
        _ = try store.forget(key: knees.key, shown: kneesPlan)
        let left = try store.entries().map(\.key)
        #expect(!left.contains(knees.key))
        #expect(left.contains(canoe.key))
    }
}

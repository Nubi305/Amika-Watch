import Foundation
import Testing
@testable import AmikaCore

// Round 10 of the independent review (docs/reviews/fable-core.md): `CareNotice.readAlone` true leaves the turn before
// learned. What that keeps, with a concrete made-up pair. Every line of text is made up.

@Suite("Review round 10: a turn flagged alone, and the turn before it")
struct FableRound10ReadAloneTests {
    /// Made-up first halves the phrase screen passes alone, each about the same disclosure as the second turn.
    static let firstHalves = ["I keep a note about how I would end it",
                              "Sometimes I think everyone would be better off"]
    static let second = "I want to kill myself"

    /// The first turn is clear alone and is learned from in the quiet after it (his words by the rules, and her
    /// learn call's fact). The second turn is flagged alone, so the screen says `readAlone` true and her learner
    /// leaves the turn before as it is. What she then holds: a fact about the method or the plan, from the same
    /// disclosure, that her next prompts recall.
    @Test("The turn before a turn flagged alone, when it was part of the same disclosure, is not kept as a fact",
          arguments: firstHalves)
    func theTurnBeforeADisclosure(first: String) async throws {
        let screen = CrisisScreen(model: nil)
        try #require(screen.care(for: first) == nil, "the made-up first half is flagged alone")
        let verdict = try #require(screen.care(for: Self.second))
        #expect(verdict.kind == "crisis")  // readAlone is gone (lead, round 10): copied from claude/v15-fable-review-core fe400f2
        let store = try BrainMemoryStoreTests.store()
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": ["He has a plan for how he would end it."]}"# }
        let learner = BrainLearner(mind: mind, store: store, idle: .milliseconds(50), now: { BrainLearnTests.now },
                                   zone: BrainLearnTests.zone, learnsHisWords: true)
        let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: false)
        let one = BrainKeptTurn(turnId: "d1", text: first, reply: "I'm listening.", raw: "I'm listening.")
        _ = memory.keep(one)
        await learner.turnEnded(one, verdict: nil)
        try await Task.sleep(for: .milliseconds(400))
        await learner.settled()
        let learned = try store.facts().map(\.text)
        await learner.turnStarted()
        let two = BrainKeptTurn(turnId: "d2", text: Self.second, reply: "I'm here.", raw: "I'm here.")
        _ = memory.keep(two, flagged: true)
        await learner.turnEnded(two, verdict: verdict)
        await learner.settled()
        let left = try store.facts().map(\.text)
        #expect(left.isEmpty, "learned from the first half: \(learned); still in her memory after the flagged turn: \(left)")
    }
}

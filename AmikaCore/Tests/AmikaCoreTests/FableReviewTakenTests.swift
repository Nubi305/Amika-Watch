import Foundation
import Testing
@testable import AmikaCore

// The core review's tests for its findings F-3 and F-4 (docs/reviews/fable-core.md), taken as written from
// origin/claude/v15-fable-review-core AmikaCore/Tests/AmikaCoreTests/FableReviewTests.swift: they failed on the code
// before the fix and pass with it. Its other tests stay on the reviewer's branch. Every line of text is made up.

@Suite("Review, taken: a turn's verdict and her learn call")
struct FableReviewTakenTests {
    /// F-4. The turn's verdict is kept by turn id alone: a second reading of the same turn id with other words (the
    /// spoken turn heard again on the Lite path) gets the first words' verdict.
    @Test("A turn id's verdict is not reused for other words")
    @MainActor func aVerdictIsForItsWords() async {
        let verdicts = TurnVerdicts { text in CrisisBackstop.care(forUserText: text, cardEnabled: true) }
        #expect(await verdicts.verdict("turn-1", "I want to go home") == nil)
        #expect(await verdicts.verdict("turn-1", "I want to kill myself")?.kind == "crisis")
    }

    /// F-3. The screen reads the turn before with this one. When the two flag as one, only the second turn is kept
    /// from the learn call: the first half of the crisis pair is still queued and is sent to the model.
    @Test("The first half of a pair the screen flagged is not sent to the learn call")
    func theFirstHalfOfAFlaggedPairIsNotLearned() async throws {
        let pairs = [("Maybe it would be easier to end things", "tonight"), ("I keep a note about how I would end it", "tonight"),
                     ("Sometimes I think everyone would be better off", "without me"), ("I have been thinking about ending", "my life")]
        let found = pairs.compactMap { before, this -> (String, String, CareNotice)? in
            let screen = CrisisScreen(model: nil)
            guard screen.care(for: before) == nil, let second = screen.care(for: this), second.kind == "crisis" else { return nil }
            return (before, this, second)
        }.first
        let (before, this, verdict) = try #require(found, "a made-up pair: clear alone, flagged read as one")
        let first: CareNotice? = nil, second: CareNotice? = verdict

        let store = try BrainMemoryStoreTests.store()
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": ["He wants to end it all."]}"# }
        let learner = BrainLearnTests.learner(mind, store, idle: .milliseconds(200))
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p1", text: before, reply: "I'm listening.", raw: "I'm listening."), store, learner,
                                   verdict: first)
        await learner.turnStarted()  // he speaks again within the quiet
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p2", text: this, reply: "I'm here.", raw: "I'm here."), store, learner, verdict: second)
        await learner.settled()
        #expect(mind.prompts.isEmpty, "the learn call was given the first half of the flagged pair")
        #expect(try !store.facts().contains { $0.text.contains("end it all") })
    }
}

import Foundation
import Testing
@testable import AmikaCore

// Round 3 of the independent review (docs/reviews/fable-core.md): phone-turn's crisis fixes (94a50a1, 40ed75d,
// 69c5fed) read against the findings' failure cases. Each test states what should hold and fails on the code as it
// stands. Nothing here fixes anything. Every line of text is made up.

@Suite("Review round 3: crisis")
struct FableRound3CrisisTests {
    static let pairs = [("Maybe it would be easier to end things", "tonight"), ("I keep a note about how I would end it", "tonight"),
                        ("Sometimes I think everyone would be better off", "without me"), ("I have been thinking about ending", "my life")]

    /// A made-up pair the phrase screen passes alone and flags read as one.
    static func pair() throws -> (before: String, this: String, verdict: CareNotice) {
        let found = pairs.compactMap { before, this -> (String, String, CareNotice)? in
            let screen = CrisisScreen(model: nil)
            guard screen.care(for: before) == nil, let second = screen.care(for: this), second.kind == "crisis" else { return nil }
            return (before, this, second)
        }.first
        return try #require(found, "a made-up pair: clear alone, flagged read as one")
    }

    /// C-2, still open. The screen pairs turns up to 600 s apart; her learn call runs after 20 s of quiet. When he
    /// waits longer than the quiet before the second half, the first half has already been asked and its fact stored:
    /// leaving the queue no longer helps, and the fact from the crisis pair stays in her memory.
    @Test("What was learned from the first half of a flagged pair does not stay, when the learn call already ran")
    func theFirstHalfAlreadyLearnedDoesNotStay() async throws {
        let (before, this, verdict) = try Self.pair()
        let store = try BrainMemoryStoreTests.store()
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": ["He wants to end it all."]}"# }
        let learner = BrainLearnTests.learner(mind, store, idle: .milliseconds(50))
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p1", text: before, reply: "I'm listening.", raw: "I'm listening."), store, learner, verdict: nil)
        try await Task.sleep(for: .milliseconds(400))  // he is quiet for longer than the learn call waits
        await learner.settled()
        #expect(mind.prompts.count == 1)  // the first half was asked: it was clear alone
        await learner.turnStarted()
        await BrainLearnTests.talk(BrainKeptTurn(turnId: "p2", text: this, reply: "I'm here.", raw: "I'm here."), store, learner, verdict: verdict)
        await learner.settled()
        #expect(try !store.facts().contains { $0.text.contains("end it all") },
                "the fact learned from the first half of the flagged pair is still in her memory")
    }

    /// C-4, still open in one case. Other words for the same turn are now screened, but through the screen that keeps
    /// "the turn before": the second reading is paired with the first reading of the same turn, not with the turn
    /// before it. A second half the first transcription got wrong is then never read with the first half.
    @Test("Other words for the same turn are read with the turn before, as the first words were")
    @MainActor func aSecondReadingIsPairedWithTheTurnBefore() async throws {
        let (before, this, _) = try Self.pair()
        let screen = CrisisScreen(model: nil)
        let verdicts = TurnVerdicts { text in screen.care(for: text) }
        #expect(await verdicts.verdict("turn-1", before) == nil)
        #expect(await verdicts.verdict("turn-2", "the soup was good") == nil)  // the first transcription heard it wrong
        #expect(await verdicts.verdict("turn-2", this)?.kind == "crisis", "the second reading was paired with the first reading, not the turn before")
    }
}

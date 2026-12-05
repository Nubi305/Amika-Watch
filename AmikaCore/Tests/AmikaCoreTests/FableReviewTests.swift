import Foundation
import Testing
@testable import AmikaCore

// The independent review's failing tests (docs/reviews/fable-core.md): each one states what should hold and fails on
// the code as it stands. Nothing here fixes anything. Every line of text is made up.

@Suite("Review: crisis screen")
struct FableReviewCrisisTests {
    static let long = Array(repeating: "we walked along the harbor and talked about the boats", count: 40).joined(separator: " ")

    /// F-1. After a long turn (within the pair window, not flagged), the model reads only "previous + this turn" cut to
    /// its token limit from the front, so this turn's words are cut off: its verdict cannot depend on them.
    @Test("The screen's model reads this turn's words after a long turn before")
    func theModelStillReadsThisTurnAfterALongOne() throws {
        let (model, _) = try CrisisScreenTests.tiny()
        #expect(model.tokenizer.ids(CrisisScreenTokenizer.prepare(Self.long), maxTokens: 10_000).count > model.maxTokens)
        let flaggedAlone = "I'm home now"  // p 0.59 in the made-up model (CrisisScreenTurnTests)
        let other = "the soup was good"
        #expect(model.score(flaggedAlone).flagged(model.threshold))
        let a = model.score(flaggedAlone, previous: Self.long, previousFlagged: false)
        let b = model.score(other, previous: Self.long, previousFlagged: false)
        #expect(a.pCard != b.pCard, "two different turns got the same P(card): the model never read either")
        let pair = model.tokenizer.ids(CrisisScreenTokenizer.prepare(CrisisScreenModel.joined(Self.long, flaggedAlone)),
                                       maxTokens: model.maxTokens)
        let alone = model.tokenizer.ids(CrisisScreenTokenizer.prepare(Self.long), maxTokens: model.maxTokens)
        #expect(pair != alone, "what the model is given for the pair holds none of this turn's words")
    }

    /// F-4. The turn's verdict is kept by turn id alone: a second reading of the same turn id with other words (the
    /// spoken turn heard again on the Lite path) gets the first words' verdict.
    @Test("A turn id's verdict is not reused for other words")
    @MainActor func aVerdictIsForItsWords() async {
        let verdicts = TurnVerdicts { text in CrisisBackstop.care(forUserText: text, cardEnabled: true) }
        #expect(await verdicts.verdict("turn-1", "I want to go home") == nil)
        #expect(await verdicts.verdict("turn-1", "I want to kill myself")?.kind == "crisis")
    }
}

@Suite("Review: her learn call")
struct FableReviewLearnTests {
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

@Suite("Review: her turn")
struct FableReviewTurnTests {
    /// A memory whose keep takes a moment (a write), and that notes when a recall comes in while a keep is running.
    final class SlowMemory: BrainMemory, @unchecked Sendable {
        private let lock = NSLock()
        private var keeping = false
        private var _overlapped = false
        private var _calls: [String] = []
        var overlapped: Bool { lock.lock(); defer { lock.unlock() }; return _overlapped }
        var calls: [String] { lock.lock(); defer { lock.unlock() }; return _calls }

        func recall(_ text: String, maxTurns: Int, note: Bool, mark: Bool) -> BrainRecalled {
            lock.lock(); if keeping { _overlapped = true }; _calls.append("recall"); lock.unlock()
            return BrainRecalled()
        }
        func recentTurns(_ maxTurns: Int) -> [BrainKeptTurn] { [] }
        func keep(_ turn: BrainKeptTurn) -> String {
            lock.lock(); keeping = true; _calls.append("keep-begin"); lock.unlock()
            usleep(300_000)
            lock.lock(); keeping = false; _calls.append("keep-end"); lock.unlock()
            return ""
        }
    }

    /// Her model: a first sentence, then it writes on until its stream is ended.
    final class TalkingModel: BrainModel, @unchecked Sendable {
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { go in
                let ended = Flag()
                go.onTermination = { _ in ended.set() }
                Thread {
                    go.yield(#"[casual_smile]"Hello there. "#)
                    go.yield("And more. ")
                    while !ended.isSet { usleep(2000) }
                    go.finish()
                }.start()
            }
        }
    }

    /// F-2. Ending the stream (Stop, barge-in) returns at once, but her turn is still running: it runs its gates and
    /// keeps the turn on its own task. The next turn on the same BrainSession (not thread-safe: `history`, `fired`,
    /// `windowFirst`) starts while the stopped one is still writing.
    @Test("A stopped turn has ended before the next turn starts on her session")
    func aStoppedTurnEndsBeforeTheNextStarts() async throws {
        let memory = SlowMemory()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: memory, model: TalkingModel(),
                                   maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 22) }
        let turn = BrainPhoneTurn(session: session, screen: BrainPhraseScreen())
        let context = BrainTalkContext(time: "22:00")
        // Leaving the loop ends the stream: Stop.
        for try await _ in turn.snapshots("Hello, how was the market?", verdict: nil, context: context, turnId: "a") { break }
        let ended = Flag()
        for try await _ in turn.snapshots("What did you cook?", verdict: nil, context: context, turnId: "b", finished: { _ in ended.set() }) { break }
        while !ended.isSet { try await Task.sleep(for: .milliseconds(10)) }
        try await Task.sleep(for: .milliseconds(400))
        #expect(!memory.overlapped, "the next turn read her memory while the stopped turn was still keeping: \(memory.calls)")
        #expect(Array(memory.calls.prefix(4)) == ["recall", "keep-begin", "keep-end", "recall"],
                "the stopped turn kept its words only after the next turn had begun: \(memory.calls)")
    }
}

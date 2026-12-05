import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core D-2 and B-4: a reply he stopped or talked over is kept only as far as he heard it, in her memory
/// and in the next prompt, and her turns run one after another on her session. Every line is made up.
@Suite("What he heard of a stopped reply")
struct BrainHeardTests {
    /// Her model: a first sentence, then more until its stream is ended; every prompt it was given is kept.
    final class TalkingModel: BrainModel, @unchecked Sendable {
        private let lock = NSLock()
        private var _prompts: [[BrainMessage]] = []
        var prompts: [[BrainMessage]] { lock.withLock { _prompts } }
        func stream(_ messages: [BrainMessage]) -> AsyncThrowingStream<String, Error> {
            lock.withLock { _prompts.append(messages) }
            return AsyncThrowingStream { go in
                let ended = Flag()
                go.onTermination = { _ in ended.set() }
                Thread {
                    go.yield(#"[casual_smile]"The market was busy today. "#)
                    go.yield(#"[casual_happy]"I found ripe figs and a blue bowl."#)
                    while !ended.isSet { usleep(2000) }
                    go.finish()
                }.start()
            }
        }
    }

    static func turn() throws -> (BrainPhoneTurn, TalkingModel, MemoryStore) {
        let store = try BrainMemoryStoreTests.store()
        let model = TalkingModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: MemoryStoreBrainMemory(store: store),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        return (BrainPhoneTurn(session: session, screen: BrainPhraseScreen()), model, store)
    }

    @Test("Cut by word count, a segment he heard part of keeps that part in its tone")
    func cutByWords() {
        let said = [BrainSegment("The market was busy today.", "casual_smile"), BrainSegment("I found ripe figs.", "casual_happy")]
        #expect(BrainHeard.cut(said, words: 0).isEmpty)
        #expect(BrainHeard.cut(said, words: 5) == [said[0]])
        #expect(BrainHeard.cut(said, words: 7) == [said[0], BrainSegment("I found", "casual_happy")])
        #expect(BrainHeard.cut(said, words: 99) == said)
    }

    @Test("Stopped after her first sentence: memory and the next prompt hold that sentence only")
    func stoppedKeepsWhatHeHeard() async throws {
        let (turn, model, store) = try Self.turn()
        let context = BrainTalkContext(time: "18:00")
        for try await _ in turn.snapshots("How was the market?", verdict: nil, context: context, turnId: "m1") { break }  // Stop
        for try await _ in turn.snapshots("And what did you buy?", verdict: nil, context: context, turnId: "m2") { break }
        await turn.settled()
        let kept = try #require(try store.recentTurns(8).first { $0.turnId == "m1" })
        #expect(kept.replyText == "The market was busy today.", "her memory holds what he heard")
        #expect(!kept.replyRaw.contains("figs"))
        let second = try #require(model.prompts.last)
        let all = second.map(\.content).joined(separator: "\n")
        #expect(all.contains("How was the market?") && all.contains("The market was busy today."),
                "the next prompt holds the stopped exchange")
        #expect(!all.contains("figs"), "the next prompt holds nothing he did not hear")
        #expect(turn.session.history.first { $0.turnId == "m1" }?.reply == "The market was busy today.")
    }

    @Test("The Watch played none of it (the app says so): the turn is forgotten")
    func noneHeard() async throws {
        let (turn, _, store) = try Self.turn()
        let context = BrainTalkContext(time: "18:00")
        for try await _ in turn.snapshots("How was the market?", verdict: nil, context: context, turnId: "m1") { break }
        turn.heard("m1", words: 0)
        await turn.settled()
        #expect(try !store.recentTurns(8).contains { $0.turnId == "m1" })
        #expect(!turn.session.history.contains { $0.turnId == "m1" })
    }

    @Test("More words than she wrote, or a turn she does not have: nothing changes")
    func wholeIsWhole() throws {
        let (turn, _, _) = try Self.turn()
        let segments = [BrainSegment("Hi.", "casual_smile")]
        #expect(BrainHeard.cut(segments, words: 3) == segments)
        #expect(turn.session.heard("nope", words: 1) == .none)
    }
}

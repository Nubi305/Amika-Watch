import Foundation
import Testing
@testable import AmikaCore

// fable-review-core B-4, taken with its fix (docs/reviews/fable-core.md): the reviewer's test as written. Made-up words.
@Suite("Review, taken: her turns one after another")
struct FableReviewTurnTakenTests {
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

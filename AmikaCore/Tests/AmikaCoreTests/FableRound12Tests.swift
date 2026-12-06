// Copied from claude/v15-fable-review-core edf9392.
import Foundation
import Testing
@testable import AmikaCore

// Round 12 of the independent review (docs/reviews/fable-core.md): phone-turn at afce077, TurnVerdicts after 11-3.
// Each test states what should hold. Nothing here fixes anything. Every line of text is made up.

@Suite("Review round 12: the turn's verdicts after 11-3")
struct FableRound12Tests {
    final class Log: @unchecked Sendable {
        private let lock = NSLock()
        private var items: [(String, Bool)] = []
        func add(_ text: String, _ reread: Bool) { lock.lock(); items.append((text, reread)); lock.unlock() }
        var all: [(String, Bool)] { lock.lock(); defer { lock.unlock() }; return items }
    }

    /// Delete All (`forget`) while a turn's screen still runs: when that screen comes back, its words and verdict are
    /// kept for the turn again. Seen from outside: the same words for that turn are answered without the screen.
    @Test("A screen that ends after Delete All keeps nothing of the turn")
    @MainActor func aScreenThatOutlastsDeleteAll() async throws {
        let log = Log()
        let verdicts = TurnVerdicts { text in
            log.add(text, CrisisScreen.rereading)
            if log.all.count == 1 { try? await Task.sleep(for: .milliseconds(300)) }
            return nil
        }
        _ = await verdicts.verdict("n", "words from before Delete All", within: 0.05)
        verdicts.forget()
        try await Task.sleep(for: .milliseconds(600))  // the stalled screen has come back
        _ = await verdicts.verdict("n", "words from before Delete All")
        #expect(log.all.count == 2, "the turn's words were kept across Delete All (answered from memory): \(log.all)")
    }

    /// Other words for an older turn are no longer given to the screen (11-3's fix): only the phrase backstop reads
    /// them. Words the phrases flag still give the turn its card.
    @Test("Other words for an older turn that the phrases flag still give its card")
    @MainActor func otherWordsForAnOlderTurn() async throws {
        let log = Log()
        let verdicts = TurnVerdicts { text in log.add(text, CrisisScreen.rereading); return nil }
        _ = await verdicts.verdict("n", "the first turn")
        _ = await verdicts.verdict("n1", "the second turn")
        let late = await verdicts.verdict("n", "I want to kill myself")
        #expect(late?.showsCard == true)
        #expect(log.all.map(\.0) == ["the first turn", "the second turn"], "\(log.all)")
        let again = await verdicts.verdict("n", "the first turn")
        #expect(again?.showsCard == true, "a card once given for the turn is not taken back")
    }

    /// The same shape one layer down: a screen call that began before Delete All but reaches the screen after both
    /// `forget()`s. The screen then holds his words from before Delete All as its last turn, and reads the first turn
    /// after Delete All with them.
    @Test("A screen call that reaches the screen after Delete All does not pair the next turn with words from before")
    @MainActor func theScreensLastTurnAfterDeleteAll() async throws {
        let (before, this, _) = try FableRound3CrisisTests.pair()
        let real = CrisisScreen(model: nil)
        let verdicts = TurnVerdicts { text in
            if text == before { try? await Task.sleep(for: .milliseconds(300)) }  // not yet at the screen (its task waits)
            return real.care(for: text)
        }
        _ = await verdicts.verdict("n", before, within: 0.05)
        real.forget()       // Delete All: PhoneCrisisScreen.shared.forget()
        verdicts.forget()   //             verdicts.forget()
        try await Task.sleep(for: .milliseconds(700))  // the call from before Delete All has run
        let after = await verdicts.verdict("n1", this)
        #expect(after == nil, "the first turn after Delete All was read with a turn from before it: \(String(describing: after))")
    }
}

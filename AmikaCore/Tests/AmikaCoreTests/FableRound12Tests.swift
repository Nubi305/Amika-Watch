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

    /// Round 42 (the lead's flake): the stalled screen waits for this instead of a fixed 300 ms, and the test awaits
    /// the stalled call itself instead of sleeping 600 or 700 ms, so a late runner cannot reorder them (F-ci-123).
    final class Gate: @unchecked Sendable {
        private let lock = NSLock()
        private var isOpen = false
        func open() { lock.lock(); isOpen = true; lock.unlock() }
        var opened: Bool { lock.lock(); defer { lock.unlock() }; return isOpen }
        func wait() async {
            let start = Date()
            while !opened && Date().timeIntervalSince(start) < 600 { try? await Task.sleep(for: .milliseconds(5)) }
        }
    }

    /// Delete All (`forget`) while a turn's screen still runs: when that screen comes back, its words and verdict are
    /// kept for the turn again. Seen from outside: the same words for that turn are answered without the screen.
    @Test("A screen that ends after Delete All keeps nothing of the turn")
    @MainActor func aScreenThatOutlastsDeleteAll() async throws {
        let log = Log()
        let gate = Gate()
        let verdicts = TurnVerdicts { text in
            log.add(text, CrisisScreen.rereading)
            if log.all.count == 1 { await gate.wait() }
            return nil
        }
        let stalled = Task { @MainActor in await verdicts.verdict("n", "words from before Delete All") }
        let start = Date()
        while log.all.isEmpty && Date().timeIntervalSince(start) < 600 { try await Task.sleep(for: .milliseconds(5)) }
        verdicts.forget()
        gate.open()
        _ = await stalled.value  // the stalled screen has come back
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
        let gate = Gate()
        let log = Log()
        let verdicts = TurnVerdicts { text in
            log.add(text, false)
            if text == before { await gate.wait() }  // not yet at the screen (its task waits)
            return real.care(for: text)
        }
        let stalled = Task { @MainActor in await verdicts.verdict("n", before) }
        let start = Date()
        while log.all.isEmpty && Date().timeIntervalSince(start) < 600 { try await Task.sleep(for: .milliseconds(5)) }
        real.forget()       // Delete All: PhoneCrisisScreen.shared.forget()
        verdicts.forget()   //             verdicts.forget()
        gate.open()
        _ = await stalled.value  // the call from before Delete All has run
        let after = await verdicts.verdict("n1", this)
        #expect(after == nil, "the first turn after Delete All was read with a turn from before it: \(String(describing: after))")
    }
}

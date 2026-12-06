// Copied from claude/v15-fable-review-core b29fc49 (round 11, 11-3).
import Foundation
import Testing
@testable import AmikaCore

// Round 11 of the independent review (docs/reviews/fable-core.md), the case listed as not checked: turn N's first
// screen stalls past its wait and never comes back; turn N+1 is screened; then the app asks turn N's verdict again
// (the reply's end, before her learner). Nothing here fixes anything. Every line of text is made up.

@Suite("Review round 11: a screen stalled across two turns")
struct FableRound11StallTests {
    /// What the screen was asked, in order, and whether each was a re-read.
    final class Log: @unchecked Sendable {
        private let lock = NSLock()
        private var items: [(String, Bool)] = []
        func add(_ text: String, _ reread: Bool) { lock.lock(); items.append((text, reread)); lock.unlock() }
        var all: [(String, Bool)] { lock.lock(); defer { lock.unlock() }; return items }
    }

    @Test("After turn N is asked again late, other words for turn N+1 are still read as a re-read of N+1")
    @MainActor func aLateSecondCallForTheTurnBefore() async throws {
        let log = Log()
        let verdicts = TurnVerdicts { text in
            log.add(text, CrisisScreen.rereading)
            if text == "the first turn" { try? await Task.sleep(for: .seconds(3)) }  // stalls, as a model still loading
            return nil
        }
        _ = await verdicts.verdict("n", "the first turn", within: 0.05)          // the backstop answers; the screen still runs
        _ = await verdicts.verdict("n1", "the second turn")                      // turn N+1's first screen
        _ = await verdicts.verdict("n", "the first turn", within: 0.05)          // turn N asked again (reply's end)
        _ = await verdicts.verdict("n1", "the second turn, heard again")         // Lite's second transcription of N+1
        let asked = log.all
        let late = asked.filter { $0.0 == "the first turn" }
        #expect(asked.last?.1 == true, "N+1's other words were read as a new turn, paired with its own first reading: \(asked)")
        // The late call for N comes after N+1 was read: read as a first reading it becomes the screen's newest turn,
        // and the next turn is then paired with N's words, not N+1's. Not asked again at all would hold too.
        #expect(late.count == 1 || late.last?.1 == true, "the late second call for turn N was read as a new turn after N+1: \(asked)")
    }
}

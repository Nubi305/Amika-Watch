import Foundation
import Testing
@testable import AmikaCore

/// Round 14 (fable-review-core), read on the lead at 672cb778: the Swift port of "Forget that" with restore (012311c).
/// Made-up text only. Uses ForgetThatTests.Said, the lead's own helper. These fail at 672cb778; parity-guard runs them.
struct FableRound14Tests {
    typealias Said = ForgetThatTests.Said

    /// 14-2. The new job said a second time before "Forget that": the fact's time moves to the second saying, the
    /// history row of the old job keeps the first as its replaced_at, so the restore finds nothing. He is left with no
    /// job, and his boss stays "his old boss". memory.py does the same (_unlearn_change, replaced_at = when).
    @Test func theNewJobSaidTwiceThenForgotten() throws {
        let s = try Said()
        try s.tell(ForgetThatTests.oldJob, day: 0)
        let before = try s.facts("work", "person:priya")
        try s.tell(ForgetThatTests.newJob, day: 1)
        try s.tell("I'm starting at Halden next Monday.", day: 1)
        try s.tell("Forget that.", day: 1)  // the second saying, then the first: each is asked about by itself
        try s.tell("Forget that.", day: 1)
        let after = try s.facts("work", "person:priya")
        #expect(after == before, "\(after)")
        #expect(try s.lines("Halden").isEmpty)
    }
    // 14-3 (a sentence about another event deleted with the forgotten thread) is left as the lead decided: it errs
    // toward forgetting, and docs/KNOWN_ISSUES.md says so. Its test stays on claude/v15-fable-review-core.
}


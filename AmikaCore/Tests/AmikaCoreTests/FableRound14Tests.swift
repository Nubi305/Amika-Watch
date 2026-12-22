import Foundation
import Testing
@testable import AmikaCore

/// Round 14 (fable-review-core), read on the lead at 672cb778: the Swift port of "Forget that" with restore (012311c).
/// Made-up text only. Uses ForgetThatTests.Said, the lead's own helper. These fail at 672cb778; parity-guard runs them.
struct FableRound14Tests {
    typealias Said = ForgetThatTests.Said

    /// 14-1. A newer job is current when the older new job's thread is forgotten. The forget drops the older job's
    /// words from history, but the take-back record of the newer job's turn still holds them as that turn's "before".
    /// The newer job's turn taken back (it was the turn before a flagged one) writes the forgotten job back as a fact.
    @Test("A forgotten job does not come back when the newer job's turn is taken back", arguments: [
        "I work at Quill Press.", "I'm starting at Marlow Foods on Friday."])
    func aForgottenJobAndALaterTakeBack(newer: String) throws {
        let s = try Said()
        try s.tell(ForgetThatTests.oldJob, day: 0)
        try s.tell(ForgetThatTests.newJob, day: 1)
        try s.tell(newer, day: 2)                       // t3
        try s.sheAsked(about: "Halden")                 // review 67 A: "that" is then the thread she asked about
        try s.tell("Forget that.", day: 2)              // t4: the Halden thread goes
        #expect(try s.lines("Halden").isEmpty)
        _ = try s.store.takeBack(turnId: "t4")          // t4 flagged after its keep: it and the turn before are taken back
        _ = try s.store.takeBack(turnId: "t3")
        let back = try s.lines("Halden")
        #expect(back.isEmpty, "\(back)")
    }

    /// 14-2. The new job said a second time before "Forget that": the fact's time moves to the second saying, the
    /// history row of the old job keeps the first as its replaced_at, so the restore finds nothing. He is left with no
    /// job, and his boss stays "his old boss". memory.py does the same (_unlearn_change, replaced_at = when).
    @Test func theNewJobSaidTwiceThenForgotten() throws {
        let s = try Said()
        try s.tell(ForgetThatTests.oldJob, day: 0)
        let before = try s.facts("work", "person:priya")
        try s.tell(ForgetThatTests.newJob, day: 1)
        try s.tell("I'm starting at Halden next Monday.", day: 1)
        try s.tell("Forget that.", day: 1)
        let after = try s.facts("work", "person:priya")
        #expect(after == before, "\(after)")
        #expect(try s.lines("Halden").isEmpty)
    }
    // 14-3 (a sentence about another event deleted with the forgotten thread) is left as the lead decided: it errs
    // toward forgetting, and docs/KNOWN_ISSUES.md says so. Its test stays on claude/v15-fable-review-core.
}

/// Round 15 item 5 (the 14-1 leftover): the newer job's turn taken back after the job it replaced was forgotten brings
/// the old job back as it was before the forgotten one: the fact once, with no history row of itself, and his boss is
/// his boss again. The take-back record is the phone's own, so this one has no memory.py twin.
struct TakeBackAfterAForgottenJobTests {
    typealias Said = ForgetThatTests.Said

    @Test("The old job comes back whole when the newer job's turn is taken back", arguments: [
        "I work at Quill Press.", "I'm starting at Marlow Foods on Friday."])
    func theOldJobComesBackWhole(newer: String) throws {
        let s = try Said()
        try s.tell(ForgetThatTests.oldJob, day: 0)
        let before = try s.facts("work", "person:priya"), history = try s.store.history().map(\.text)
        try s.tell(ForgetThatTests.newJob, day: 1)
        try s.tell(newer, day: 2)                       // t3
        try s.sheAsked(about: "Halden")                 // review 67 A: "that" is then the thread she asked about
        try s.tell("Forget that.", day: 2)              // t4: the Halden thread goes
        _ = try s.store.takeBack(turnId: "t4")
        _ = try s.store.takeBack(turnId: "t3")
        #expect(try s.facts("work", "person:priya") == before)
        let after = try s.store.history().map(\.text)
        #expect(after == history, "\(after)")
        #expect(try s.lines("Halden", "Quill", "Marlow", "old boss").isEmpty)
    }
}

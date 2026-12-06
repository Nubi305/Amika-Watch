// Review docs/reviews/fable-app.md, round 6 (fable-review-app), copied from claude/v15-fable-review-app 4d4c8d9.
// Copy into AmikaCore/Tests/AmikaCoreTests/ to run. Made-up words only.
import Testing
import Foundation
@testable import AmikaCore

@Suite struct FableAppReviewRound6Tests {
    private func phoneModel() throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
    }

    // Round 6, new 1 (crisis): her own path reads the verdict once, bounded at 2 s. A screen slower than that on
    // words the phrase list misses leaves the turn's verdict nil for good: no crisis note, no card at the reply's
    // end, hands not held, and her learner is told the turn was not flagged. TurnVerdicts keeps the screen's verdict
    // when it comes (first test: passes); the app never asks again (second test: fails).
    @Test func theLateVerdictIsThereToRead() async {
        let card = CrisisBackstop.care(forUserText: "I want to kill myself", cardEnabled: true)
        let verdicts = await TurnVerdicts { _ in try? await Task.sleep(for: .milliseconds(600)); return card }
        let early = await verdicts.verdict("t1", "made-up words the phrase list does not hold", within: 0.1)
        #expect(early?.showsCard != true)
        // phone-turn: polled up to 600 s (the lead: a slow CI runner took a 60 s wait past its bound, run 47597904829), not one read after 900 ms. Under check_all's full parallel run (check35) the
        // 600 ms screen had not finished by then, and the one read saw nil; the claim tested is unchanged.
        var late: CareNotice?
        for _ in 0..<6000 where late?.showsCard != true {
            try? await Task.sleep(for: .milliseconds(100))
            late = await verdicts.verdict("t1", "made-up words the phrase list does not hold", within: 0.1)
        }
        #expect(late?.showsCard == true)
    }

    @Test func herPathReadsTheVerdictAgainAtTheReplysEnd() throws {
        let reads = try phoneModel().components(separatedBy: "verdicts.verdict(id, heard").count - 1
        #expect(reads >= 2, "answerOnIPhone reads the turn's verdict \(reads) time(s): a verdict that came after the 2 s wait is never used")
    }
}

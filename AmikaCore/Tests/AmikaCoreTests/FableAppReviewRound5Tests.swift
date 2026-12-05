// Review docs/reviews/fable-app.md, round 5 (from claude/v15-fable-review-app). Made-up words only.
import Testing
import Foundation
@testable import AmikaCore

@Suite struct FableAppReviewRound5Tests {
    // Finding 1 (MacNeed.of: talk read as a request for the Mac's tools) is left for round 10, by the lead's order:
    // its test (talkWithNoRequestIsNotTheMacs) stays on claude/v15-fable-review-app until then.

    // Round 5, new 1: answerOnIPhone gives MacAway.careFirst the pocket plan's readiness (herReady) and MacAway.answer
    // the raw one (herMind.ready). A flagged Mac request with the Mac away, her model made but kept unloaded by the
    // plan: no away line, no care-first turn, and the turn leaves answerOnIPhone for Lite.
    @Test func theAwayLineAndCareFirstReadTheSameReadiness() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(!model.contains("herMindReady: herMind.ready"), "MacAway.answer is given herMind.ready, careFirst herReady")
    }
}

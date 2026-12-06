// Review docs/reviews/fable-app.md, round 5 (fable-review-app), whole: its MacNeed sentences closed in round 6.
// Copy into AmikaCore/Tests/AmikaCoreTests/ to run. Made-up words only.
import Testing
import Foundation
@testable import AmikaCore

@Suite struct FableAppReviewRound5Tests {
    // Finding 1, what is left after round 8: talk that holds a request word ("do I have", "find the", "write a",
    // "tell me the", "set a") beside a word of ordinary talk ("meeting", "appointment", "weather") still reads as a
    // request for the Mac. With the Mac away and her mind ready, an unflagged turn opens with the fixed Mac line.
    @Test(arguments: [
        "Do I have to go to this meeting, I feel sick about it",
        "I can't find the words to tell him about the appointment",
        "I want to write a letter to my dad before the meeting",
        "Tell me the truth, was I wrong to cancel the meeting",
        "I set a boundary with her and now the weather in this house is cold",
    ])
    func talkWithNoRequestIsNotTheMacs(words: String) {
        #expect(MacNeed.of(words) == nil, "read as a request for the Mac: \(String(describing: MacNeed.of(words)))")
    }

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

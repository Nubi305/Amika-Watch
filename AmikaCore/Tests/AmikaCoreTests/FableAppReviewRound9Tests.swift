// Copied from claude/v15-fable-review-app ff1749f.
// Review round 9 (docs/reviews/fable-app.md): phone-turn afce077. Made-up sentences only. These fail on afce077 on
// purpose: requests that neither MacNeed nor the iPhone's hands take, so her mind answers them with nothing to go on.
import Testing
@testable import AmikaCore

@Suite("Fable review round 9: requests nobody takes")
struct FableAppReviewRound9Tests {
    @Test(arguments: [
        "Would you put lunch with Dana on my calendar", "We need you to check the weather for Saturday",
        "Let me know if my mom emailed", "Is it going to rain tonight",
    ])
    func aRequestIsTheMacsOrTheHands(words: String) {
        #expect(MacNeed.of(words) != nil || Hands.intent(words) != nil, "nobody takes: \(words)")
    }
}

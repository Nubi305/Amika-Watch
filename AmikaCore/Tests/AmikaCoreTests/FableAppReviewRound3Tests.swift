// Review docs/reviews/fable-app.md, round 3: FAILS on purpose (what is still open after phone-turn's fea1f32).
// Made-up words only.
import Testing
@testable import AmikaCore

@Suite struct FableAppReviewRound3Tests {
    // Finding 1, what is left: talk with no request in it still reads as a request for the Mac, because a few words
    // count by themselves ("open the", "send her", "send it", "look up") or sit beside a request word that is also a
    // word of talk ("what's the", "check", "add"). With her mind ready she now answers, but only after the fixed line
    // "I can't reach your Mac right now, so I can't do that. Ask me again when it's back."
    @Test(arguments: [
        "I couldn't open the door to his room after he died",
        "I wanted to send her a long apology but I'm too scared",
        "I can't send it, I feel so ashamed",
        "I really look up to my grandfather",
        "What's the point of this meeting anymore",
        "I have to check myself before I text her back",
        "To add to a bad week, my meeting went badly",
    ])
    func talkWithNoRequestIsNotTheMacs(words: String) {
        #expect(MacNeed.of(words) == nil, "read as a request for the Mac: \(String(describing: MacNeed.of(words)))")
    }
}

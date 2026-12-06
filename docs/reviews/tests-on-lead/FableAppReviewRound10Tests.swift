// Review round 10 (docs/reviews/fable-app.md): phone-turn db97d32 (code 5d8d63d, the lead's f8990618 merged).
// Made-up sentences only. These fail on db97d32 on purpose.
import Testing
@testable import AmikaCore

@Suite("Fable review round 10: talk that opens like an ask; requests behind a filler")
struct FableAppReviewRound10Tests {
    /// Talk that MacNeed reads as the Mac's on db97d32 (round 9's wider asks: "will it", "is it going to",
    /// "let me know", "would you" + any verb, the new weather words).
    @Test(arguments: [
        "Will it rain on my whole life", "Let me know when the storm in my head passes",
        "Could you be my alarm clock for feelings", "Is it going to storm between me and my dad again",
        "Will it snow in hell before he says sorry", "Would you send me away too",
    ])
    func talkIsNotTheMacs(words: String) {
        #expect(MacNeed.of(words) == nil, "Mac: \(String(describing: MacNeed.of(words)))")
    }

    /// Talk that the iPhone's hands take on db97d32: a reminder, a timer or an alarm would be booked or asked about.
    @Test(arguments: [
        "Please don't set a timer on my grief", "Can you remind me why I'm still here",
        "Wake me up when this year is over", "Remind me that it gets better",
    ])
    func talkIsNotTheHands(words: String) {
        #expect(Hands.intent(words) == nil, "hands: \(String(describing: Hands.intent(words)))")
    }

    /// Requests nobody takes on db97d32 (phone-hands' two known ones, "What do I have on Friday" and "How many
    /// timers are running", are left out).
    @Test(arguments: [
        "Honestly just email my boss that I quit", "If you can, put the dentist on my calendar for Monday",
        "Mind telling me the forecast",
    ])
    func aRequestIsTheMacsOrTheHands(words: String) {
        #expect(MacNeed.of(words) != nil || Hands.intent(words) != nil, "nobody takes: \(words)")
    }
}

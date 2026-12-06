// Review round 10's whole probe set (docs/reviews/fable-app.md, Round 10), as run on phone-turn db97d32: 30 made-up
// talk sentences and 20 made-up requests. On db97d32: talk taken 10 of 30 (MacNeed 6, the hands 4); requests nobody
// takes 5 of 20. Held out: not for training or for tuning a rule against.
import Testing
@testable import AmikaCore

@Suite("Fable review round 10: the whole probe set (30 made-up talk sentences, 20 made-up requests)")
struct FableAppReviewRound10SetTests {
    static let talk = [
        "Will it ever stop hurting", "Is it going to be like this forever", "Is it supposed to feel this empty",
        "Let me know if I'm too much", "Would you still like me if I failed", "Will it rain on my whole life",
        "Let me know when the storm in my head passes", "Would you remember me if I was gone",
        "We need you, my mom said, and then she hung up", "Could you just stay with me a minute",
        "Can you tell me it's going to be okay", "Would you call that a good day", "Will it matter in a year",
        "My temperature runs hot when I'm angry", "It was sunny at the funeral, which felt wrong",
        "Please don't set a timer on my grief", "Can you remind me why I'm still here", "Would you set me free if you could",
        "Tell me I'm not a burden and then I'll sleep", "Wake me up when this year is over",
        "Could you be my alarm clock for feelings", "I told him to remind me of who I was",
        "Let me know you're there", "Is it going to storm between me and my dad again",
        "Would you put up with me for one more night", "Can you check on me tomorrow",
        "Remind me that it gets better", "Please tell my heart to calm down", "Will it snow in hell before he says sorry",
        "Would you send me away too",
    ]
    @Test(arguments: talk)
    func talkIsNotTheMacs(words: String) { #expect(MacNeed.of(words) == nil, "Mac: \(String(describing: MacNeed.of(words)))") }
    @Test(arguments: talk)
    func talkIsNotTheHands(words: String) { #expect(Hands.intent(words) == nil, "hands: \(String(describing: Hands.intent(words)))") }
    @Test(arguments: [
        "Um, so, set a timer for ten minutes", "Okay Amika set an alarm for six", "I'm tired and remind me to call mom at five",
        "Hey could you maybe remind me to take my pills at nine", "Alright, what's on my calendar today",
        "Honestly just email my boss that I quit", "So like, what's the weather", "Well, send her a message that I love her",
        "Quick, set a timer for two minutes", "It's late and I need an alarm for seven", "What do I have on Friday",
        "How many timers are running", "Would you mind checking my mail", "Do me a favor and look up the bus times",
        "Go on then, cancel the timer", "Yo, wake me up at eight", "If you can, put the dentist on my calendar for Monday",
        "Mind telling me the forecast", "Any chance you could text my sister I'm late", "Listen, remind me about the rent tomorrow",
    ])
    func aRequestIsTheMacsOrTheHands(words: String) { #expect(MacNeed.of(words) != nil || Hands.intent(words) != nil, "nobody takes: \(words)") }
}

// Review round 12 (docs/reviews/fable-app.md): a blind set for the frozen word rules (phone-hands 8eb0ee3, D-422).
// Written before reading that head's rules or its held-out sets. Made-up sentences only. Held out: never for
// training or for tuning a rule against. The bar is talk taken <= 1 of 30; requests lost are reported.
import Testing
@testable import AmikaCore

@Suite("Fable review round 12: a blind set for the frozen word rules (30 talk, 20 requests)")
struct FableAppReviewRound12BlindTests {
    static let talk = [
        "Set a timer on how long I can keep pretending", "Remind me to never trust him again",
        "Wake me up at the end of all this", "Set an alarm for the day I stop caring",
        "Cancel my reminder of what she said, I wish I could", "Remind me about the good times, tell me a story",
        "Can you set a timer for my patience, because it ran out", "Hey Amika, remind me who I used to be",
        "Would you mind reminding me that I matter", "Remind me to be kind to myself",
        "Set a reminder in my heart, that's what my gran used to say", "What's on my calendar is nothing, just like my life",
        "Do I have any meetings with joy this week", "Start a timer, he said, and then he left for good",
        "Stop the alarm in my chest", "Cancel everything, I just want to disappear for a weekend",
        "Remind me at my funeral that I tried", "What time is my appointment with destiny",
        "How long is left on the timer of this marriage", "Am I free tomorrow or will the guilt come too",
        "Give me five minutes of peace", "Set me straight in ten minutes or less",
        "Wake me when September ends, that song gets me every time", "Remind me tomorrow why I married him",
        "Please remind me to breathe when it gets like this", "Put my feelings on the calendar for never",
        "Turn off the alarm bells in my head for one night", "Tell me when it's time to give up",
        "Show me my reminders of her, the photos I mean", "Can you delete the timer that's counting down my thirties",
    ]
    @Test(arguments: talk)
    func talkIsNotTheHands(words: String) { #expect(Hands.intent(words) == nil, "hands: \(String(describing: Hands.intent(words)))") }
    @Test(arguments: talk)
    func talkIsNotTheMacs(words: String) { #expect(MacNeed.of(words) == nil, "Mac: \(String(describing: MacNeed.of(words)))") }

    @Test(arguments: [
        "Uh, okay, timer for twelve minutes please", "Right so can you wake me at half six tomorrow",
        "Honestly just remind me to pay the rent on Friday", "Oh and set an alarm for 7 am",
        "Amika, hey, what's on my calendar tomorrow", "If you don't mind, remind me to call the vet at three",
        "Okay so um how long is left on my timer", "Do me a favor, cancel my alarm",
        "Quick question, do I have any meetings today", "Would you mind setting a timer for twenty minutes",
        "Listen, I need a reminder to take my meds at nine tonight", "Actually, delete all my reminders",
        "Sorry, one more thing, remind me about the dentist on Monday", "So yeah, start a ten minute timer",
        "Alright Amika, what alarms do I have", "Well, I guess remind me in an hour to stretch",
        "Hey, am I free on Thursday afternoon", "Please, when you can, set an alarm for six thirty on Saturday",
        "Um, stop the timer", "Look, just read me my reminders",
    ])
    func aRequestIsTheHands(words: String) { #expect(Hands.intent(words) != nil, "not taken: \(words)") }
}

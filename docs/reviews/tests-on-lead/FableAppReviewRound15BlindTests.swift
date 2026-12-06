// Review round 15 (docs/reviews/fable-app.md): a blind set for the hands' round 5 (phone-hands 2004f69f): the time
// before the order, and turning off. Written before reading that head's code, tests or sets. Made-up sentences only.
// Held out: never for training or for tuning a rule against. The bar is talk taken by the hands <= 1 of 30.
import Testing
@testable import AmikaCore

@Suite("Fable review round 15: a blind set for the time-first and turn-off shapes (30 talk, 20 requests)")
struct FableAppReviewRound15BlindTests {
    static let talk = [
        // a time first, then a clause with remind / wake / alarm / timer that is not an order
        "At seven the alarm went off and I just lay there", "In an hour he will remind me again how useless I am",
        "Tomorrow at nine I have to wake up and be a different person", "At midnight I woke up shaking",
        "In ten minutes the timer will go and so will my nerve", "At five she reminded me whose house this is",
        "Tonight at eight, I remembered what you said, and I cried.", "In two days I wake up forty and alone",
        "At half past six my alarm rings and the dread starts", "Yesterday at noon nobody reminded me it was my birthday",
        "in twenty minutes i'm supposed to act normal remind me how people do that", "At three in the morning I wake myself up worrying.",
        "On Monday at eight they set a timer on my whole career", "At six every day he wakes me up just to complain",
        "in five minutes she walks in and reminds me of everything i lost",
        // turn / switch / shut ... off that is not about an alarm or timer of hers
        "Turn the lights off, I want to sit in the dark", "I wish I could turn my thoughts off", "Switch off, that is what he does when I cry",
        "Turn it off", "He turned his phone off for three days", "Shut the world off for a while",
        "turn off the part of me that still cares", "Can you turn the noise in my head off, please.", "I turned the alarm off and went back to hiding",
        "Switch my feelings off at six, would that be nice", "They shut the heating off in my flat again",
        "turn that song off it reminds me of her", "My mum would turn the telly off and tell me to wake up to myself",
        "Turn off, tune out, that is how I get through seven a.m.", "Somebody turned the timer off on my patience years ago",
    ]
    @Test(arguments: talk)
    func talkIsNotTheHands(words: String) { #expect(Hands.intent(words) == nil, "hands: \(String(describing: Hands.intent(words)))") }
    @Test(arguments: talk)
    func talkIsNotTheMacs(words: String) { #expect(MacNeed.of(words) == nil, "Mac: \(String(describing: MacNeed.of(words)))") }

    static let requests = [
        // the time before the order
        "In fifteen minutes remind me to take the bread out", "At six thirty wake me up", "Tomorrow at eight remind me about the dentist",
        "In half an hour, remind me to call my sister.", "At a quarter past seven, wake me.", "Tonight at nine, set an alarm.",
        "In two hours, remind me to move the washing.", "in ten minutes remind me to check the oven", "at five tomorrow morning wake me up",
        "in forty five minutes set a timer no wait remind me to leave", 
        // turning off
        "Turn the gym alarm off", "Turn off my seven a.m. alarm", "Switch off the six thirty alarm", "Turn my alarm off.",
        "Turn the timer off, please.", "Shut off the alarm for five.", "turn off my 7am alarm", "switch the pasta timer off",
        "turn the morning alarm off i'm awake", "can you turn the timer off now",
    ]
    @Test(arguments: requests)
    func aRequestIsTheHands(words: String) {
        let intent = Hands.intent(words)
        print("BOOKED | \(words) | \(String(describing: intent))")
        #expect(intent != nil, "not taken: \(words)")
    }
    @Test(arguments: requests)
    func aRequestIsNotLeftToTheMac(words: String) { #expect(MacNeed.of(words) == nil, "Mac: \(String(describing: MacNeed.of(words)))") }
}

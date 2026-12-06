// Review round 14 (docs/reviews/fable-app.md): a fresh blind set for the word rules on the lead c3ed22e2 (round 4 of
// the hands plus spelled-out numbers, D-422). Written before reading that head's rules or its sets. Made-up sentences
// only. Held out: never for training or for tuning a rule against. The bar is talk taken by the hands <= 1 of 30.
import Testing
@testable import AmikaCore

@Suite("Fable review round 14: a fresh blind set (30 talk, 20 requests), numbers as words and sideways bookings")
struct FableAppReviewRound14BlindTests {
    static let talk = [
        "Twenty minutes, that's all he gave me after twenty years", "It was half past five when she called to say it was over",
        "For one thing, nobody asked me what I wanted", "A quarter to seven and I was still sitting in the car crying",
        "Remind me again why I bother", "I set an alarm for six every day and I still feel late for my own life",
        "He said give it ten minutes and it has been three days", "Remind me of one good thing about today",
        "I keep a timer in my head for how long until she snaps", "In an hour I have to pretend everything is fine",
        "Wake me up when I am someone else", "I need a reminder that people can change",
        "Two hours of sleep, that is what I am running on", "At seven tomorrow I find out if I still have a job",
        "Set the alarm, lock the door, check the stove, that is my whole evening of worry", "Don't remind me about tonight",
        "My mother used to remind me to call at eight and now nobody does", "Five more minutes, I used to beg my dad for that",
        "Remind me in thirty years whether any of this mattered", "I timed it, forty five minutes of him not saying one word",
        "Should I set an alarm on my feelings too", "Tomorrow at noon it will be a year since the funeral",
        "Remind me how to breathe", "The timer went off and I just stood there and cried",
        "Count to ten, they say, as if ten were enough", "I wish someone would wake me at half past never",
        "She reminds me every morning at nine what I did wrong", "Give me a minute, I am not ready to talk about it",
        "What would it take to cancel the whole last year", "My alarm is the only thing that says good morning to me",
    ]
    @Test(arguments: talk)
    func talkIsNotTheHands(words: String) { #expect(Hands.intent(words) == nil, "hands: \(String(describing: Hands.intent(words)))") }
    @Test(arguments: talk)
    func talkIsNotTheMacs(words: String) { #expect(MacNeed.of(words) == nil, "Mac: \(String(describing: MacNeed.of(words)))") }

    static let requests = [
        "Set a timer for twenty minutes", "Wake me at half past five", "Set an alarm for a quarter to seven",
        "Remind me in one hour to call the dentist", "Timer for ten minutes please", "Remind me at eight tonight to take out the bins",
        "Could you get me up at six thirty tomorrow", "Give me a nudge in fifteen minutes about the oven",
        "Put a two minute timer on for the tea", "I need waking at seven", "Don't let me forget the laundry at four",
        "Cancel the timer", "How long is left on the timer", "Set an alarm for five in the morning",
        "In forty five minutes remind me to move the car", "Start a timer, an hour and a half", "Turn off my six o'clock alarm",
        "Remind me tomorrow at noon to ring the bank", "Ping me in twenty to check the pasta", "Three minutes on the clock for the eggs",
    ]
    @Test(arguments: requests)
    func aRequestIsTheHands(words: String) { #expect(Hands.intent(words) != nil, "not taken: \(words)") }
    @Test(arguments: requests)
    func aRequestIsNotLeftToTheMac(words: String) { #expect(MacNeed.of(words) == nil, "Mac: \(String(describing: MacNeed.of(words)))") }
}

// Review round 8's whole probe set, as run on phone-turn 4b91932 (docs/reviews/fable-app.md, Round 8). Made-up
// sentences only. On 4b91932: 29 of 33 requests read as the Mac's; 10 of 18 talk sentences read as a request.
// Three of the four requests not read ("Play some music", "Translate good morning into Spanish", "Turn off the
// lights in the bedroom") are not things MacNeed lists; the plain miss is "Forward the meeting invite to my sister".
import Testing
@testable import AmikaCore
@Suite("Fable review round 8: the whole probe set (33 made-up requests, 18 made-up talk sentences)")
struct FableAppReviewRound8SetTests {
    @Test(arguments: [
        "Check my mail", "What's the weather tomorrow", "Add a meeting on Friday at 3", "Look up the train times",
        "Send her a message that I'm late", "Find the email from my landlord about the rent",
        "Write a reply to the last message from my sister", "Set a meeting with the dentist for next Tuesday afternoon",
        "Cancel my 4pm appointment", "Move my dentist appointment to Thursday", "Read me the newest thing in my inbox",
        "Any news about the storm", "Summarize the long email thread about the meeting",
        "Schedule a call with my brother sometime this weekend on the calendar",
        "Write a quick message to my wife and tell her the meeting ran late", "Tell me the weather", "Is there any new mail",
        "I'm running late, so check my email for the address", "Hey, when you get a second, find the email with the tickets",
        "Do I have to reply to that email from the bank", "Tell me the truth, did the bank send an email",
        "Find the time of the meeting in my email", "It's been a day - send a note to my boss that I'm out tomorrow",
        "Because I forgot, add a meeting with the vet on Monday", "Check the weather and then tell me if I need a coat",
        "Forward the meeting invite to my sister", "Draft a message to the landlord about the heating",
        "Do I have to be anywhere, check my calendar", "Search for a pharmacy that is open now",
        "Play some music", "Translate good morning into Spanish", "Turn off the lights in the bedroom",
        "Find the courage email I wrote myself last year in my notes",
    ])
    func requests(words: String) { #expect(MacNeed.of(words) != nil, "not the Mac's: \(words)") }
    @Test(arguments: [
        "I had to find the strength to face the weather today", "I wrote a letter to her after the meeting and burned it",
        "Did I miss the point of the whole meeting", "Are there any good days left on my calendar",
        "I need to go through this week without a single meeting breaking me", "Is there any hope left for me after that appointment",
        "I can't send another message to him, it hurts too much", "I wanted to write a note to my mom before she passed",
        "I keep wanting to send a message to my dad even though he's gone", "Do I have to answer the email from my ex",
        "My inbox is full and so is my head", "I check the weather just to feel something",
        "I should forward my whole life to someone who wants it", "When is my life going to feel like more than meetings",
        "I set an alarm on my heart years ago", "Any news is bad news in my family",
        "I draft a message to her every night and never send it", "Is there any reason to keep this appointment with myself",
    ])
    func talk(words: String) { #expect(MacNeed.of(words) == nil, "Mac: \(String(describing: MacNeed.of(words)))") }
}

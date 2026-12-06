// The lead on app review round 8: a made-up set of my own, written before the rule changed again, at least 40 talk
// and 40 requests, none taken from the rule's examples or the reviewer's. Bars: talk read as a request <= 1 of 40;
// requests missed <= 3 of 40. The counts are printed so the report can give N of N. Every sentence is made up.
import Testing
@testable import AmikaCore

@Suite("MacNeed on a held-out set (app review round 8)")
struct MacNeedHeldOutTests {
    static let talk = [
        "I never write to my brother anymore and I miss him",
        "We used to send each other letters every summer",
        "I can't bring myself to open the email from the hospital",
        "She keeps forwarding me those chain messages and it drives me nuts",
        "I wrote a message to my old boss and deleted it",
        "My calendar has been empty since I retired",
        "I've been checking the news too much lately",
        "He sends me a text every morning, it's sweet",
        "I hate how my phone buzzes with messages all day",
        "I keep rereading the last email she sent me",
        "We never reply to the group chat, it's too loud",
        "I forgot to answer my aunt's message and now it's awkward",
        "They emailed me the results and I'm scared",
        "I used to play music for my grandma every Sunday",
        "The weather has been so gray it makes me tired",
        "I started a draft to my therapist but I couldn't finish it",
        "My sister always sends voice notes instead of texts",
        "I didn't approve of what he said at dinner",
        "I spend too much time on my inbox at work",
        "We booked a meeting with the landlord and I'm dreading it",
        "I'll write to him when I'm ready, not before",
        "I tried to call my dad but he didn't pick up",
        "Every time I search for her name online I feel worse",
        "I texted my friend happy birthday and she never replied",
        "My mom keeps sending me photos of her garden",
        "I read the news this morning and it ruined my mood",
        "I can never find the right words when I write to people",
        "I'm the one who always sends the first message",
        "We wrote our wedding vows together last night",
        "I keep my old voicemails from my grandpa",
        "He forwarded my message to everyone and I was so embarrassed",
        "I checked my bank balance and now I can't sleep",
        "I wanted to send flowers but I didn't have the money",
        "She never answers my emails so I stopped trying",
        "I think I'll message her tomorrow, maybe",
        "My boss schedules meetings at the worst times",
        "I listened to our song on the drive home",
        "I've been writing in a journal every night",
        "I sent my application yesterday and I'm nervous",
        "We keep missing each other's calls this week",
    ]

    static let requests = [
        "Check whether my landlord replied to my email",
        "Can you read me my newest messages",
        "Send a text to Jordan saying I'm running late",
        "Could you look at what's in front of me",
        "Please reply to my sister's email and say yes",
        "Will you email my coach that I'm sick today",
        "I need you to forward the receipt to my accountant",
        "Do I have any new emails from work",
        "What's on my calendar for Friday",
        "Did my brother text me back",
        "Read the last message from my mom",
        "Can you approve the request that just came in",
        "Play some quiet piano music",
        "Search the web for how to fix a leaky faucet",
        "What's the weather going to be like tomorrow",
        "Message Priya that dinner is at seven",
        "Could you check my inbox for anything from the school",
        "Look at this and tell me what it says",
        "Draft an email to my landlord about the heater",
        "Please send my dad a message that I landed safely",
        "Any new messages from Sam",
        "Can you tell me what my last email from the bank said",
        "Write to my team that I'll be out Monday",
        "Approve the pending payment",
        "Did I get anything from the pharmacy in my email",
        "Will you check if Alex answered my text",
        "Forward that photo to my wife",
        "Can you see what I'm holding",
        "Reply to the last message and say thanks",
        "Put on something upbeat to listen to",
        "Look up when the pharmacy closes",
        "Do I have anything on my schedule this afternoon",
        "Tell my neighbor by text that the package is here",
        "Could you send Maria an email about the meeting time",
        "What did the doctor's office say in their message",
        "I need you to check my messages",
        "Please read me what my boss wrote",
        "Is there anything new in my email",
        "Send the meeting notes to Chris",
        "Can you find the latest news about the storm",
    ]

    @Test func talkIsNotARequest() {
        let wrong = Self.talk.filter { MacNeed.of($0) != nil || Hands.intent($0) != nil }
        print("MacNeedHeldOut talk read as a request: \(wrong.count) of \(Self.talk.count): \(wrong)")
        #expect(Self.talk.count >= 40)
        #expect(wrong.count <= 1, "\(wrong)")
    }

    @Test func requestsAreRead() {
        // A read of his calendar is the iPhone's own hands (Hands.intent), not the Mac's: still read as a request.
        let missed = Self.requests.filter { MacNeed.of($0) == nil && Hands.intent($0) == nil }
        print("MacNeedHeldOut requests missed: \(missed.count) of \(Self.requests.count): \(missed)")
        #expect(Self.requests.count >= 40)
        #expect(missed.count <= 3, "\(missed)")
    }
}

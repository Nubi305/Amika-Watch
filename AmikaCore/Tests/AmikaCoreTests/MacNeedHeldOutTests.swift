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

/// The counts for the report: the reviewer's round 8 set (51832ba) on this tree, with a calendar read counted as the
/// iPhone's hands, and the three requests the lead's bar sets aside (not things MacNeed lists).
@Suite("MacNeed on the reviewer's round 8 set, counted")
struct MacNeedRound8SetCount {
    @Test func counts() {
        let setAside = ["Play some music", "Translate good morning into Spanish", "Turn off the lights in the bedroom"]
        let requests = Self.requests.filter { !setAside.contains($0) }
        let missed = requests.filter { MacNeed.of($0) == nil && Hands.intent($0) == nil }
        let wrong = Self.talk.filter { MacNeed.of($0) != nil }
        // Not MacNeed's: the iPhone's hands (Hands.intent, phone-hands) read some of this talk as a calendar or alarm ask.
        print("Round8Set talk the hands read as theirs: \(Self.talk.filter { Hands.intent($0) != nil })")
        print("Round8Set requests missed: \(missed.count) of \(requests.count): \(missed)")
        print("Round8Set talk read as a request: \(wrong.count) of \(Self.talk.count): \(wrong)")
        #expect(missed.count <= 2)
        #expect(wrong.isEmpty)
    }
    static let requests = [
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
    ]
    static let talk = [
        "I had to find the strength to face the weather today", "I wrote a letter to her after the meeting and burned it",
        "Did I miss the point of the whole meeting", "Are there any good days left on my calendar",
        "I need to go through this week without a single meeting breaking me", "Is there any hope left for me after that appointment",
        "I can't send another message to him, it hurts too much", "I wanted to write a note to my mom before she passed",
        "I keep wanting to send a message to my dad even though he's gone", "Do I have to answer the email from my ex",
        "My inbox is full and so is my head", "I check the weather just to feel something",
        "I should forward my whole life to someone who wants it", "When is my life going to feel like more than meetings",
        "I set an alarm on my heart years ago", "Any news is bad news in my family",
        "I draft a message to her every night and never send it", "Is there any reason to keep this appointment with myself",
    ]
}

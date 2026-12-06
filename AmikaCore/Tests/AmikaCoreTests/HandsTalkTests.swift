import Testing
@testable import AmikaCore

// Fable app review round 8 (lead → phone-hands): Hands.intent took 4 of the reviewer's 18 made-up talk sentences as
// a request, so her hands would answer a calendar or alarm question while he tells her something heavy. The reading
// (phone-turn's for MacNeed): who does the verb. An order to her, or a question put to her about his own things, is
// a request; "I/we" + the verb, a figure of speech, or a question about his life is talk.
//
// The held-out set below was written and committed before the rule changed. Made-up sentences only.

enum HandsTalkSets {
    /// The reviewer's 18 talk sentences (claude/v15-fable-review-app 51832ba,
    /// docs/reviews/tests-on-lead/FableAppReviewRound8SetTests.swift).
    static let reviewerTalk = [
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

    /// The reviewer's 33 requests. Most are the Mac's (mail, weather, writing a calendar); the hands' bar is on talk.
    static let reviewerRequests = [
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

    /// Held-out talk: 40 made-up sentences that carry calendar, alarm, reminder or timer words.
    static let heldOutTalk = [
        "My mom's illness is a reminder of how short life is", "Every birthday is a reminder that I'm alone",
        "I feel like I'm living on a timer", "My body is a ticking timer and I'm scared",
        "The alarm went off and I just lay there crying", "I'm alarmed by how much I've been drinking",
        "My calendar is empty and so is my life", "I cleared my calendar because I couldn't face anyone",
        "My schedule is crushing me", "I missed my appointment because I couldn't get out of bed",
        "The doctor's appointment went badly", "I hate meetings, they make me feel invisible",
        "We had a meeting today and my boss yelled at me", "I didn't need a reminder that she left",
        "Is there any point to my plans anymore", "Do I have any friends left in this town",
        "What is my calendar even for if nobody calls", "When is my turn to be happy, after all these appointments",
        "Am I free of him yet, I keep wondering", "How is my heart supposed to heal on this schedule",
        "What's on my mind is the funeral, not my calendar", "I set an alarm for every hour just to know I'm still here",
        "I keep setting timers so I don't forget to eat", "We used to set alarms together for the sunrise",
        "The timer on the oven reminded me of my grandma", "I forgot the reminder my therapist gave me",
        "My plans for the weekend fell through", "My agenda today was just surviving",
        "Any appointment with the oncologist makes me shake", "My next appointment is the one where they tell me if it spread",
        "Is there anything worse than waiting on an appointment for test results", "What do I have to lose, my calendar is empty anyway",
        "Do I have a reason to get up tomorrow when the alarm rings", "My alarm clock is the only thing that talks to me in the morning",
        "I canceled all my plans this week and I feel guilty", "We never stop the timer on our fights, it just runs",
        "Tell me my life isn't just meetings and bills", "I wish someone would remind me why I keep trying",
        "How does my sister handle her schedule with three kids", "The calendar says it's been a year since dad died",
    ]

    /// Held-out requests: 40 made-up things he asks her hands for, with the kind each should read as.
    static let heldOutRequests: [(String, HandsIntent)] = [
        ("Remind me to call the pharmacy at 5pm", .reminder), ("Remind me in 20 minutes to take the bread out", .reminder),
        ("Can you remind me tomorrow morning to water the plants", .reminder), ("Please remind me at 8 to text Jo", .reminder),
        ("Remind me on Sunday to call my mom", .reminder), ("What reminders do I have", .listReminders),
        ("Do I have any reminders today", .listReminders), ("Cancel my reminders", .cancelReminders),
        ("Delete the reminder about the dentist", .cancelReminders), ("Clear all my reminders", .cancelReminders),
        ("Set a timer for 10 minutes", .timer), ("Start a 5 minute timer", .timer), ("Timer for 25 minutes please", .timer),
        ("Hey, could you set a timer for 3 minutes", .timer), ("How much time is left on my timer", .listTimers),
        ("How many timers are running", .listTimers), ("Cancel the timer", .cancelTimer), ("Stop the timer", .cancelTimer),
        ("Set an alarm for 6:30 am", .alarm), ("Wake me up at 7 tomorrow", .alarm), ("Set an alarm for 7", .alarm),
        ("Ok so wake me up at 5:45", .alarm), ("What alarms do I have", .listAlarms), ("Show me my alarms", .listAlarms),
        ("Turn off my alarm", .cancelAlarm), ("Cancel the 6am alarm", .cancelAlarm),
        ("What's on my calendar today", .calendar), ("Do I have any meetings tomorrow", .calendar),
        ("When is my next appointment", .calendar), ("Am I free this afternoon", .calendar), ("How does my day look", .calendar),
        ("What's my schedule for tomorrow", .calendar), ("Check my calendar", .calendar),
        ("Read me my agenda for today", .calendar), ("Any more meetings today", .calendar),
        ("Where is my next meeting", .calendar), ("What do I have on Friday", .calendar),
        ("Is there anything on my calendar this evening", .calendar), ("Am I busy tomorrow morning", .calendar),
        ("When is my dentist appointment", .calendar),
    ]
}

@Suite("Hands: talk is not a request (fable review round 8)")
struct HandsTalkTests {
    @Test func setsAreTheirSize() {
        #expect(HandsTalkSets.reviewerTalk.count == 18)
        #expect(HandsTalkSets.reviewerRequests.count == 33)
        #expect(HandsTalkSets.heldOutTalk.count == 40)
        #expect(HandsTalkSets.heldOutRequests.count == 40)
    }

    @Test(arguments: HandsTalkSets.reviewerTalk)
    func reviewerTalkIsTalk(words: String) {
        #expect(Hands.intent(words) == nil, "hands took: \(words) → \(String(describing: Hands.intent(words)))")
    }

    @Test func heldOutTalkTakenAtMostOne() {
        let taken = HandsTalkSets.heldOutTalk.filter { Hands.intent($0) != nil }
        #expect(taken.count <= 1, "taken \(taken.count) of 40: \(taken.map { "\($0) → \(Hands.intent($0)!)" })")
    }

    @Test func heldOutRequestsLostAtMostTwo() {
        let lost = HandsTalkSets.heldOutRequests.filter { Hands.intent($0.0) != $0.1 }
        #expect(lost.count <= 2, "lost \(lost.count) of 40: \(lost.map { "\($0.0) → \(String(describing: Hands.intent($0.0)))" })")
    }
}

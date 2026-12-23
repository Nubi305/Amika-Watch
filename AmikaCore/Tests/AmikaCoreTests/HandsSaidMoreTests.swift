import Foundation
import Testing
@testable import AmikaCore

// ask-right step 3: HandsSaidMore, more whole turns read as the plain order the hands know. Made-up lines (D-009),
// none of them a line of evals/ask_right's sets; a fixed clock (R-024). Each kind has its guard shown to bite: the
// same words inside talk are left as said and are no order.

private let t0 = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC
private let clock = HandsClock(now: t0, timeZone: TimeZone(identifier: "UTC")!)

@Suite("Hands: more whole turns said their way (ask-right step 3)")
struct HandsSaidMoreTests {
    static let orders: [(said: String, order: String, intent: HandsIntent)] = [
        ("pasta timer 11 minutes", "set a pasta timer for 11 minutes", .timer),
        ("45 min timer please", "set a timer for 45 min", .timer),
        ("give me a 3 minute timer", "set a timer for 3 minute", .timer),
        ("put 25 minutes on the clock", "set a timer for 25 minutes", .timer),
        ("time me for 90 seconds", "set a timer for 90 seconds", .timer),
        ("hows my timer doing", "how long is left on the timer", .listTimers),
        ("any timers going", "what timers are running", .listTimers),
        ("reminder at 4pm ring the vet", "remind me at 4pm to ring the vet", .reminder),
        ("which reminders are set", "what reminders do i have", .listReminders),
        ("do i still have any reminders", "what reminders do i have", .listReminders),
        ("alarm 7am friday", "set an alarm for 7am friday", .alarm),
        ("i need an alarm at 6:20am", "set an alarm for 6:20am", .alarm),
        ("i wanna get up at 8am on saturday", "set an alarm for 8am saturday", .alarm),
        ("when is my alarm set for", "what alarms do i have", .listAlarms),
        ("what does my day look like", "what do i have going on today", .calendar),
        ("how is friday afternoon looking", "do i have anything friday afternoon", .calendar),
        ("new event choir practice wednesday at 7pm", "add choir practice wednesday at 7pm to my calendar", .calendarAdd),
        ("packing list add sunscreen", "add sunscreen to my packing list", .listAdd),
        ("i need stamps and envelopes on my shopping list", "add stamps and envelopes to my shopping list", .listAdd),
        ("what all is on my shopping list", "whats on my shopping list", .listRead),
        ("start my packing list over", "clear the packing list", .listClear),
        ("any rain friday", "is it going to rain friday", .weather),
        ("whats it like out", "hows the weather today", .weather),
        ("find me a ramen place", "find a ramen place near me", .places),
        ("pause this", "pause the music", .music),
        ("unpause the music", "resume the music", .music),
        ("i want to hear some jazz", "play some jazz", .music),
        ("how many grams in an ounce", "how many grams are in a ounce", .facts),
        ("give Marlo a ring", "call Marlo", .compose),
        ("drop Ines a text saying running late", "send Ines a message saying running late", .compose),
        ("check my heart rate", "what is my heart rate today", .health),
        ("step count today", "how many steps today", .health),
    ]

    @Test func everyPatternCompiles() { #expect(HandsSaidMore.allPatternsCompile) }

    @Test(arguments: orders.indices) func aWholeTurnIsThePlainOrder(_ i: Int) {
        let (said, order, intent) = Self.orders[i]
        #expect(HandsSaidMore.order(said) == order, "\(said)")
        #expect(Hands.intent(said) == intent, "\(said)")
        // the plain order is one the rules already took
        #expect(Hands.intent(order) == intent, "\(order)")
    }

    /// The guard: the forms are whole turns. The same words with talk around them are left as said and are no order.
    @Test func talkThatMentionsTheSameThingsIsLeftAsSaid() {
        let talk = [
            "the pasta timer 11 minutes in started beeping for no reason",
            "they put 25 minutes on the clock and we still lost", "my coach used to time me for 90 seconds at a go",
            "the reminder at 4pm made me jump", "that alarm 7am friday nearly killed my mood",
            "i want to wake up at 8am on saturday but i never do", "the new event space downtown opens at 7pm apparently",
            "i need stamps and envelopes on my desk more than a shopping list", "any rain friday would ruin the fair for everyone",
            "pause for a second and think about it", "i want to hear some good news for once",
            "how many grams in an ounce was the quiz question i missed", "give Marlo a ring and she talks for an hour",
            "my step count today was embarrassing honestly", "did i sleep well? no idea, the baby decided",
        ]
        for line in talk {
            #expect(HandsSaidMore.order(line) == line, "\(line)")
            #expect(Hands.intent(line) == nil, "\(line)")
        }
        // the guard bites: without the talk around it, each of these is an order
        #expect(Hands.intent("put 25 minutes on the clock") == .timer)
        #expect(Hands.intent("pause this") == .music)
        // a bare "pause" stays the stop rule's word, as before (HandsMusicErrandsTests.lookAlikesDoNothing)
        #expect(Hands.intent("pause") != .music)
    }

    /// Every slot is their own words, moved: the length, the name, the time and the person as they said them.
    @Test func theSlotsAreTheirWords() throws {
        let timer = try #require(Hands.reply(to: "pasta timer 11 minutes", intent: .timer, clock: clock, ledger: HandsLedger()))
        guard case .book(let b)? = timer.actions.first else { Issue.record("\(timer)"); return }
        #expect(b.kind == .timer && b.name == "pasta" && Int((b.fireAt - t0.timeIntervalSince1970).rounded()) == 660)
        let call = try #require(Hands.reply(to: "give Marlo a ring", intent: .compose, clock: clock, ledger: HandsLedger()))
        guard case .compose(let order)? = call.actions.first else { Issue.record("\(call)"); return }
        #expect(order.to == "Marlo" && order.kind == .call)
        // a name is a capitalised word as typed: "give me a ring" names nobody and is left as said
        #expect(HandsSaidMore.order("give me a ring") == "give me a ring")
    }

    /// A day cut short is read in full only before a time or a part of the day.
    @Test func aShortDayBeforeATimeIsTheDay() {
        #expect(HandsSaidMore.order("remind me thurs at 4pm to call the bank") == "remind me thursday at 4pm to call the bank")
        #expect(HandsSaidMore.order("we sat at the back and the sun at noon was brutal") == "we sat at the back and the sun at noon was brutal")
    }

    /// The crisis vet reads their own words: a form never carries a flagged turn past it.
    @Test func aFlaggedTurnInAFormBooksNothing() throws {
        let cued = try CrisisBackstopTests.vectors().card.prefix(40)
        for line in cued {
            let said = "reminder at 4pm \(line)"
            #expect(Hands.reply(to: said, intent: .reminder, clock: clock, ledger: HandsLedger()) == nil, "card line \(line.count) chars")
        }
        // the guard bites: an ordinary thing in the same form is booked
        #expect(Hands.reply(to: "reminder at 4pm ring the vet", intent: .reminder, clock: clock, ledger: HandsLedger())?.actions.isEmpty == false)
    }
}

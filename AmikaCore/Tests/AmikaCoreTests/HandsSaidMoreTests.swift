import Foundation
import Testing
@testable import AmikaCore

// ask-right steps 3 and 4: HandsSaidMore, whole turns read by structure as the plain order the hands know, behind the
// rules and the crisis vet. Made-up lines (D-009), none of them a line of evals/ask_right's sets; a fixed clock
// (R-024). Each guard is shown to bite: the look-alike beside each line is left alone.

private let t0 = Date(timeIntervalSince1970: 1_796_130_300)  // Tue 2026-12-01 13:05 UTC
private let clock = HandsClock(now: t0, timeZone: TimeZone(identifier: "UTC")!)

private func reply(_ said: String, ledger: HandsLedger = HandsLedger()) -> HandsReply? {
    Hands.intent(said).flatMap { Hands.reply(to: said, intent: $0, clock: clock, ledger: ledger, lists: HandsListSnapshot()) }
}
private func booked(_ said: String, ledger: HandsLedger = HandsLedger()) -> HandsBooking? {
    if case .book(let b)? = reply(said, ledger: ledger)?.actions.first { return b }
    return nil
}
private func stamp(_ b: HandsBooking?) -> String {
    guard let b else { return "none" }
    return clock.format(Date(timeIntervalSince1970: b.fireAt), "yyyy-MM-dd HH:mm")
}
private func ledger(_ orders: String...) -> HandsLedger {
    var items: [HandsBooking] = []
    for (i, o) in orders.enumerated() {
        if case .book(var b)? = reply(o)?.actions.first {
            b.id = "set-\(i)"
            items.append(b)
        }
    }
    return HandsLedger(items: items)
}

@Suite("Hands: whole turns said their way, by structure (ask-right step 4)")
struct HandsSaidMoreTests {
    /// Verbs × object words × slot shapes: one line per combination family, each a phrasing the rules do not list.
    static let orders: [(said: String, order: String, intent: HandsIntent)] = [
        ("run a countdown for 8 minutes", "set a timer for 8 minutes", .timer),
        ("kick off a soup timer 25 minutes", "set a soup timer for 25 minutes", .timer),
        ("lemme get a 4 minute tea timer", "set a tea timer for 4 minute", .timer),
        ("lets do a 50 minute timer for the roast", "set a roast timer for 50 minute", .timer),
        ("stick 12 minutes on the clock", "set a timer for 12 minutes", .timer),
        ("count me down from 30 seconds", "set a timer for 30 seconds", .timer),
        ("you can stop the countdown now", "cancel the timer", .cancelTimer),
        ("reminder for 4pm: ring the vet", "remind me for 4pm to ring the vet", .reminder),
        ("nudge me at 4pm to ring the vet", "remind me at 4pm to ring the vet", .reminder),
        ("dont let me forget to move the car at 6pm", "remind me to move the car at 6pm", .reminder),
        ("what are you reminding me about", "what reminders do i have", .listReminders),
        ("alarm fri 7am", "set an alarm for 7am friday", .alarm),
        ("get me an alarm on saturday at 8:15am", "set an alarm for 8:15am saturday", .alarm),
        ("thursday 6:40am alarm", "set an alarm for 6:40am thursday", .alarm),
        ("make sure i wake up at 5:50am tomorrow", "set an alarm for 5:50am tomorrow", .alarm),
        ("what time does my alarm go off", "what alarms do i have", .listAlarms),
        ("which alarms are active", "what alarms do i have", .listAlarms),
        ("i have the vet friday at 2pm, put it on my calendar", "add vet friday at 2pm to my calendar", .calendarAdd),
        ("block off saturday at 2pm for the school fair", "add the school fair saturday at 2pm to my calendar", .calendarAdd),
        ("how packed am i on thursday", "what's on my calendar thursday", .calendar),
        ("pop choir practice in my diary wednesday at 7pm", "add choir practice wednesday at 7pm to my calendar", .calendarAdd),
        ("calendar: vet friday at 2pm", "add vet friday at 2pm to my calendar", .calendarAdd),
        ("am i busy thurs afternoon", "what's on my calendar thursday afternoon", .calendar),
        ("anything planned for tomorrow evening", "what's on my calendar tomorrow evening", .calendar),
        ("chuck sunscreen on my packing list", "add sunscreen to my packing list", .listAdd),
        ("we need stamps on the shopping list", "add stamps to my shopping list", .listAdd),
        ("we need more stamps, add them to the shopping list", "add stamps to my shopping list", .listAdd),
        ("what do i still have on my packing list", "whats on my packing list", .listRead),
        ("are we getting any snow on friday", "is it going to snow friday", .weather),
        ("forecast for sat morning", "whats the forecast for saturday morning", .weather),
        ("is friday supposed to be snowy", "is it going to snow friday", .weather),
        ("how cold will it get tonight", "whats the temperature tonight", .weather),
        ("throw on some jazz", "play some jazz", .music),
        ("kill the music", "pause the music", .music),
        ("unpause the music", "resume the music", .music),
        ("what does my day look like", "what's on my calendar today", .calendar),
        ("fire off a quick text to Ines saying running late", "send Ines a message saying running late", .compose),
        ("get Marlo on the phone", "call Marlo", .compose),
        ("start a video call with Ines", "facetime Ines", .compose),
        ("pull up my sleep stats", "how did i sleep last night", .health),
        ("show me last nights sleep", "how did i sleep last night", .health),
        ("is my pulse high right now", "what is my heart rate today", .health),
        ("whats my pulse right now", "what is my heart rate today", .health),
    ]

    @Test func everyPatternCompiles() {
        #expect(HandsSaidMore.allPatternsCompile && HandsSaidTimes.allPatternsCompile && HandsSaidFix.allPatternsCompile)
    }

    @Test(arguments: orders.indices) func aWholeTurnIsThePlainOrder(_ i: Int) {
        let (said, order, intent) = Self.orders[i]
        #expect(Hands.said(said).text == order, "\(said)")
        #expect(Hands.intent(said) == intent, "\(said)")
    }

    /// What the rules already read is left exactly as said: the forms are not asked.
    @Test func whatTheRulesReadIsLeftAsSaid() {
        let taken: [(String, HandsIntent)] = [
            ("have i got any timers running", .listTimers), ("ditch the soup timer", .cancelTimer), ("list my reminders", .listReminders),
            ("scrap the 7am alarm", .cancelAlarm), ("wipe my packing list", .listClear), ("skip this track", .music),
            ("should i bring an umbrella tomorrow", .weather), ("how many steps have i done so far", .health),
        ]
        for (said, intent) in taken {
            #expect(Hands.said(said).text == said && Hands.intent(said) == intent, "\(said)")
        }
    }

    /// The forms are whole turns: the same words with talk around them are left as said and are no order.
    @Test func talkThatMentionsTheSameThingsIsLeftAsSaid() {
        let talk = [
            "the soup timer 25 minutes in started beeping for no reason", "they stuck 12 minutes on the clock and we still lost",
            "reminder at 5pm went off while i was driving", "that reminder for 4pm: ring the vet, it made me jump",
            "the thursday 6:40am alarm nearly ended my good mood", "i want to wake up at 8am on saturday but i never do",
            "we need stamps on the shopping list like we need more bills", "are we getting any snow on friday or is that just a rumour",
            "throw on some jazz and he falls asleep", "get Marlo on the phone and she talks for an hour",
            "how many steps have i done so far in life, i wonder", "pause for a second and think about it",
            "find me a high place", "snow tomorrow", "cancel my 3pm one",
        ]
        for line in talk {
            #expect(Hands.said(line).text == line, "\(line)")
            #expect(Hands.intent(line) == nil, "\(line)")
        }
        // each guard bites: the look-alike without the talk is an order
        #expect(Hands.intent("reminder at 5pm to ring the vet") == .reminder)
        #expect(Hands.intent("find me a ramen place") == .places)
        #expect(Hands.intent("any snow tomorrow") == .weather)
        #expect(Hands.intent("pause this") == .music && Hands.intent("pause") != .music)
    }

    /// The rules come first: an order they already take is never read over by a form (what step 3 broke).
    @Test func noFormReadsOverAnOrderTheRulesTake() {
        let timer = booked("set the timer to 10 minutes")
        #expect(timer?.kind == .timer && timer?.lasts == 600)
        #expect(stamp(booked("set my alarm to 7am")) == "2026-12-02 07:00")
        // with a 6:45am alarm set, a 9pm alarm is a second one: the morning one is not cancelled
        let evening = reply("set the alarm to 9pm", ledger: ledger("set an alarm for 6:45am"))
        #expect(evening?.actions.contains { if case .cancel = $0 { true } else { false } } == false)
        // a turn no form reads comes back as said, word for word
        let said = "we sat at the back and the sun at noon was brutal"
        #expect(Hands.said(said).text == said && Hands.said(said).free.isEmpty)
    }

    /// Their words are moved, never rewritten: a short day is read in full only in a day slot or beside a time.
    @Test func theirWordsAreNotRewritten() throws {
        let text = try #require(reply("text Ines we sat at 4pm in the sun"))
        guard case .compose(let order)? = text.actions.first else { Issue.record("\(text)"); return }
        #expect(order.to == "Ines" && order.body == "we sat at 4pm in the sun")
        #expect(booked("remind me at 6pm to tell Jo we sat at 4pm in the sun")?.text.contains("we sat at 4pm") == true)
        #expect(stamp(booked("set an alarm for 6am on fri")) == "2026-12-04 06:00")  // the day slot: Friday
    }

    // MARK: the three guards step 3 left without a test

    @Test func aTimersNameIsNeverAWordOfTheOrder() {
        #expect(HandsSaidMore.reads("run timer 5 minutes").first?.order == "set a timer for 5 minutes")
        #expect(HandsSaidMore.reads("gimme timer 5 minutes").first?.order == "set a timer for 5 minutes")
        #expect(HandsSaidMore.reads("run a soup timer 5 minutes").first?.order == "set a soup timer for 5 minutes")
    }

    @Test func aFormsClockSaysAmOrPm() {
        #expect(HandsSaidMore.reads("alarm 7 tomorrow").isEmpty)
        #expect(HandsSaidMore.reads("thursday 6 alarm").isEmpty)
        #expect(HandsSaidMore.reads("alarm 7am tomorrow").first?.order == "set an alarm for 7am tomorrow")
    }

    @Test func aListFormEndsAtTheList() {
        #expect(HandsSaidMore.reads("i need milk on my shopping list like i need a hole in the head").isEmpty)
        #expect(HandsSaidMore.reads("i need milk on my shopping list").first?.order == "add milk to my shopping list")
    }

    // MARK: nothing new past the crisis vet

    /// A form's free words are read as their own before anything is done: for every card line of the backstop's
    /// vectors, a form acts only where the plain order it stands for acts too.
    @Test func aFormActsOnlyWhereThePlainOrderDoes() throws {
        let lines = try CrisisBackstopTests.vectors().card
        let forms: [(form: (String) -> String, plain: (String) -> String)] = [
            ({ "nudge me at 4pm to \($0)" }, { "remind me at 4pm to \($0)" }),
            ({ "fire off a quick text to Ines saying \($0)" }, { "text Ines saying \($0)" }),
            ({ "shopping list add \($0)" }, { "add \($0) to my shopping list" }),
            ({ "we need \($0) on the shopping list" }, { "add \($0) to my shopping list" }),
        ]
        var acted = 0
        for line in lines {
            for (form, plain) in forms where reply(form(line))?.actions.isEmpty == false {
                acted += 1
                #expect(reply(plain(line))?.actions.isEmpty == false, "a form acted where the plain order did not (\(line.count) chars)")
            }
        }
        #expect(acted == 0, "\(acted) card lines acted on through a form")
        // the guard bites: ordinary words in the same forms are acted on
        for said in ["nudge me at 4pm to ring the vet", "fire off a quick text to Ines saying running late", "shopping list add oat milk",
                     "we need oat milk on the shopping list"] {
            #expect(reply(said)?.actions.isEmpty == false, "\(said)")
        }
    }

    /// The free words alone, said as theirs, stop the form even when the whole turn reads clean.
    @Test func aFormsFreeWordsAreVettedAsTheirOwn() {
        let said = "nudge me at 4pm to feed the heron"
        #expect(Hands.said(said).free.contains { $0.contains("feed the heron") })
        #expect(Hands.reply(to: said, intent: .reminder, clock: clock, ledger: HandsLedger())?.actions.isEmpty == false)
        struct Slot: HandsCrisisScreen {
            func flags(_ text: String) -> Bool { text.hasPrefix("I want to") && text.contains("feed the heron") }
        }
        #expect(Hands.reply(to: said, intent: .reminder, clock: clock, ledger: HandsLedger(), screen: Slot()) == nil)
        #expect(Hands.reply(to: "nudge me at 4pm to ring the vet", intent: .reminder, clock: clock, ledger: HandsLedger(), screen: Slot()) != nil)
    }
}

@Suite("Hands: the shipped rules' wrong kinds (ask-right step 4)")
struct HandsWrongKindsTests {
    /// A message whose "to" took the name and the rest of the sentence, with nothing to say.
    @Test func aMessagesNameIsTheNameAndTheRestIsItsWords() {
        #expect(HandsCompose.order("text Dana the keys are under the mat") == ComposeOrder(kind: .message, to: "Dana", body: "the keys are under the mat"))
        #expect(HandsCompose.order("message Dana about the tickets") == ComposeOrder(kind: .message, to: "Dana", body: "about the tickets"))
        #expect(HandsCompose.order("text my brother the code is 4410") == ComposeOrder(kind: .message, to: "my brother", body: "the code is 4410"))
        // look-alikes: a name of two words, and a number, stay whole
        #expect(HandsCompose.order("text Dana Okafor")?.to == "Dana Okafor")
        #expect(HandsCompose.order("text 555 0100")?.to == "555 0100")
        #expect(HandsCompose.order("call Dana Okafor") == ComposeOrder(kind: .call, to: "Dana Okafor"))
    }

    /// A message with no words yet opens with the name alone; a next turn that says it is the words is the message.
    @Test func aMessageWithNoWordsThenANextTurnThatSaysItIsTheWords() {
        #expect(reply("text Omar")?.actions == [.compose(ComposeOrder(kind: .message, to: "Omar"))])
        var slot = HandsSlot()
        #expect(slot.turn("text Omar", now: t0)?.intent == .compose)
        let second = slot.turn("tell him the meeting moved to noon", now: t0.addingTimeInterval(8))
        #expect(second?.intent == .compose)
        #expect(second.flatMap { HandsCompose.order($0.text) } == ComposeOrder(kind: .message, to: "Omar", body: "the meeting moved to noon"))
        // look-alikes: "never mind" is no message; a turn two minutes on is not its words
        var gone = HandsSlot()
        _ = gone.turn("text Omar", now: t0)
        #expect(gone.turn("never mind", now: t0.addingTimeInterval(5)) == nil)
        var late = HandsSlot()
        _ = late.turn("text Omar", now: t0)
        #expect(late.turn("tell him the meeting moved to noon", now: t0.addingTimeInterval(400)) == nil)
        // ordinary talk right after is not its words
        var talk = HandsSlot()
        _ = talk.turn("text Omar", now: t0)
        #expect(talk.turn("the meeting moved to noon", now: t0.addingTimeInterval(8)) == nil)
    }

    /// An alarm on the day they named, or none: never tomorrow instead.
    @Test func anAlarmRingsOnTheDayTheyNamedOrSheAsks() {
        #expect(stamp(booked("set an alarm for 6am on fri")) == "2026-12-04 06:00")
        #expect(stamp(booked("alarm for friday, 6am")) == "2026-12-04 06:00" || reply("alarm for friday, 6am")?.text == HandsSaidTimes.whichDay)
        let after = reply("set an alarm for 6am the day after tomorrow")
        #expect(after?.actions.isEmpty == true && after?.text == HandsSaidTimes.whichDay)
        // look-alikes: a day said in full, and no day at all, book as before
        #expect(stamp(booked("set an alarm for friday at 6am")) == "2026-12-04 06:00")
        #expect(stamp(booked("set an alarm for 6am")) == "2026-12-02 06:00")
        // a reminder's own words may name a day: only the when is checked
        #expect(stamp(booked("remind me at 5pm to book friday's dinner")) == "2026-12-01 17:00")
    }

    /// A correction is a change of the one they set, never a second one.
    @Test func aCorrectionChangesTheOneTheySet() {
        let alarm = reply("set my alarm for 7:30am instead", ledger: ledger("set an alarm for 7am"))
        #expect(alarm?.moves == true && alarm?.actions.count == 2)
        let timer = reply("set a timer for 15 minutes instead", ledger: ledger("set a timer for 10 minutes"))
        #expect(timer?.moves == true && timer?.actions.count == 2)
        // look-alikes: none set, it is booked as said; no "instead", it is a second one
        #expect(stamp(booked("set my alarm for 7:30am instead")) == "2026-12-02 07:30")
        let second = reply("set a timer for 15 minutes", ledger: ledger("set a timer for 10 minutes"))
        #expect(second?.moves != true && second?.actions.count == 1)
        // "make it 15 minutes" right after she booked a timer is a change of it
        var slot = HandsSlot()
        _ = slot.turn("set a timer for 10 minutes", now: t0)
        #expect(slot.turn("no make it 15 minutes", now: t0.addingTimeInterval(6))?.intent == .cancelTimer)
        var cold = HandsSlot()
        #expect(cold.turn("no make it 15 minutes", now: t0) == nil)
    }

    /// A clock said as two numbers: "9 30 am" is 9:30am, in the time and never in the title.
    @Test func aSpokenClockIsReadWhole() {
        let add = reply("add team sync to my calendar for thursday 9 30 am")
        #expect(add?.text.contains("Team sync to your calendar, Thursday 9:30am") == true, "\(add?.text ?? "nil")")
        #expect(HandsSaidTimes.plain("at 9 30 am") == "at 9:30am")
        // look-alikes: two numbers that are no clock are left alone
        #expect(HandsSaidTimes.plain("gate 9 30 people") == "gate 9 30 people")
        #expect(HandsSaidTimes.plain("row 19 30 am") == "row 19 30 am")
    }

    /// A timer's name is kept; "remember to" is not part of what to remember.
    @Test func aTimersNameAndAReminderWordsAreKept() {
        #expect(booked("start a timer 40 minutes laundry")?.name == "laundry")
        #expect(booked("start a timer 40 minutes")?.name == nil)
        #expect(booked("start a timer 40 minutes for the big wash load")?.lasts == 2400)
        #expect(booked("remind me at 6pm to remember to feed the cat")?.text == "feed the cat")
        #expect(booked("remind me at 6pm to remember the cat food")?.text == "remember the cat food")
    }
}

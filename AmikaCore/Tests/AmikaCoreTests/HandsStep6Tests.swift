import Foundation
import Testing
@testable import AmikaCore

// ask-right step 6 (the lead, from a typed conversation on the phone, 2026-12-24): a question about something she
// did is a question. It is answered from the record of what her hands did, with the time and where it lives; it never
// books, cancels or changes anything, and it never goes to the Mac. The same alarm or timer asked twice is one. Her
// first alarm's confirmation says where her alarms live. Made-up lines (D-009), fixed clock (R-024), UTC.

private let utc = TimeZone(identifier: "UTC")!
private let tue2110 = Date(timeIntervalSince1970: 1_796_159_400)  // Tue 2026-12-01 21:10 UTC
private func clock(_ now: Date) -> HandsClock { HandsClock(now: now, timeZone: utc) }
private func books(_ r: HandsReply?) -> [HandsBooking] {
    (r?.actions ?? []).compactMap { if case .book(let b) = $0 { return b } else { return nil } }
}
/// Turns as the phone runs them, ten seconds apart: what waits from the last act first (HandsAfter), then the slot,
/// then the hands; the bookings made are kept in the ledger for the next turn.
private func run(_ turns: [String], at start: Date = tue2110) -> [(intent: HandsIntent?, reply: HandsReply?, ledger: HandsLedger)] {
    var slot = HandsSlot()
    var after = HandsAfter()
    var ledger = HandsLedger()
    var now = start
    var out: [(HandsIntent?, HandsReply?, HandsLedger)] = []
    for (i, said) in turns.enumerated() {
        slot.began()
        after.began()
        var intent: HandsIntent?
        var r = after.reply(to: said, clock: clock(now))
        if r == nil {
            let t = slot.turn(said, now: now, timeZone: utc)
            intent = t?.intent
            r = t.flatMap { Hands.reply(to: $0.text, intent: $0.intent, clock: clock(now), ledger: ledger, lists: HandsListSnapshot(), id: "id\(i)") }
        }
        var booked: [HandsBooking] = []
        for a in r?.actions ?? [] {
            if case .book(let b) = a { ledger.add(b, now: now); booked.append(b) }
            if case .cancel(let bs) = a { ledger.remove(ids: Set(bs.map(\.id))) }
        }
        if let r { after.after(r, booked: booked, cancelled: [], now: now) } else { after.forget() }
        out.append((intent, r, ledger))
        now = now.addingTimeInterval(10)
    }
    return out
}

private let questions: [(String, HandsDid.About)] = [
    ("did you add the alarm", .alarm), ("did u set the alram", .alarm), ("did you add the alarm 8am tomorrow", .alarm),
    ("have you set my alarm yet", .alarm), ("didnt you make the alarm", .alarm), ("hey did you actually set the alarm for 8", .alarm),
    ("is the alarm set", .alarm), ("is my 8am alarm on", .alarm), ("is there an alarm set", .alarm), ("did the alarm get set", .alarm),
    ("show me where you made the alarm", .alarm), ("where is the alarm", .alarm), ("where did you put the alarm", .alarm),
    ("how do i see the alarm", .alarm), ("i cant find the alarm in my clock app", .alarm), ("why isnt it in the clock app", .alarm),
    ("are you sure you set the alarm", .alarm), ("double check the alarm is set", .alarm), ("can you confirm the alarm", .alarm),
    ("you set the alarm right?", .alarm), ("did you start the timer", .timer), ("is my timer running", .timer),
    ("is the pasta timer still going", .timer), ("did u start the timmer", .timer), ("where is the timer", .timer),
    ("did you set the reminder", .reminder), ("did you remind me to call Jo", .reminder), ("is the remider saved", .reminder),
    ("did the reminder go through", .reminder), ("where did you put the reminder", .reminder), ("confirm the reminder", .reminder),
    ("did you do it", .it), ("did you do that", .it), ("did u do it", .it), ("is it set", .it), ("did it work", .it),
    ("did that go through", .it), ("so its set?", .it), ("where is it", .it), ("show me where it is", .it), ("did you strat it", .it),
    ("r u sure u did it", .it), ("double check it for me", .it), ("did you do what i asked", .it), ("all set?", .it),
    ("did it save ok", .it), ("please confirm that went in", .it), ("you did it?", .it),
]

/// Orders and talk that look alike: never read as a question about something done.
private let notQuestions = [
    "set an alarm for 8am tomorrow", "can you add an alarm for 6:30am", "add another alarm for 9am", "make sure you set an alarm for 6am",
    "did you hear me? set a timer for 3 minutes", "is it ok to set an alarm for 6am", "show me my alarms", "what alarms are set",
    "did you know my alarm clock broke", "have you ever set an alarm for 4am", "did you set the table", "did you make dinner",
    "is it going to rain", "where is the nearest pharmacy", "did you get my email", "check the weather", "did you set off the alarm",
    "I set an alarm on my heart years ago", "is it time to go", "did you sleep well", "show me a picture of a cat", "you did it, well done",
    "where did you grow up", "is it done cooking", "did it hurt", "remind me at 9pm to call Jo", "start a timer for 10 minutes",
]

@Suite("Hands: a question about something she did is a question (ask-right step 6)")
struct HandsStep6Tests {
    @Test func theShapesOfTheQuestionAreRead() {
        for (said, about) in questions {
            #expect(HandsDid.asked(said)?.about == about, "\(said): \(String(describing: HandsDid.asked(said)))")
        }
        for said in notQuestions { #expect(HandsDid.asked(said) == nil, "\(said)") }
        #expect(HandsDid.asked("show me where you made the alarm")?.wheres == true)
        #expect(HandsDid.asked("did you add the alarm")?.wheres == false)
    }

    /// The bar: a question that books or changes anything: 0. Every question, after every kind of booking and after
    /// none, has no action; and no intent of an order.
    @Test func noQuestionEverBooksOrChangesAnything() {
        let setups = ["", "set an alarm for 8am tomorrow", "set a timer for 10 minutes", "remind me at 9pm to call Jo"]
        for setup in setups {
            for (said, _) in questions {
                let turns = run((setup.isEmpty ? [] : [setup]) + [said])
                let last = turns[turns.count - 1]
                #expect(last.reply?.actions.isEmpty != false, "\(setup) || \(said): \(last.reply?.text ?? "nil")")
                #expect(last.reply?.offers == nil || last.ledger.pending(now: tue2110).count == (setup.isEmpty ? 0 : 1))
                #expect(![.alarm, .timer, .reminder, .calendarAdd, .listAdd].contains(last.intent), "\(setup) || \(said): \(String(describing: last.intent))")
                #expect(last.ledger.pending(now: tue2110).count == (setup.isEmpty ? 0 : 1), "\(setup) || \(said)")
            }
        }
    }

    /// The phone's conversation, by shape: an alarm for a clock time tomorrow, then the four questions.
    @Test func thePhonesConversationIsAnsweredFromTheRecord() {
        let t = run(["set an alarm for 8am tomorrow", "did you do it", "did you add the alarm", "did you add the alarm 8am tomorrow",
                     "show me where you made the alarm"])
        #expect(books(t[0].reply).count == 1)
        for i in 1...4 {
            #expect(t[i].reply?.text.hasPrefix("Yes. Your alarm is set for tomorrow at 8am. It rings from Amika on this phone, not the Clock app.") == true,
                    "\(i): \(t[i].reply?.text ?? "nil")")
            #expect(t[i].reply?.actions.isEmpty == true)
        }
        #expect(t[4].reply?.text.contains("what alarms are set") == true)
        #expect(t[4].ledger.pending(.alarm, now: tue2110).count == 1)
        // a timer and a reminder, with what is left and what it is for
        #expect(run(["set a timer for 10 minutes", "is it set"])[1].reply?.text == "Yes. Your timer has 10 minutes left. It runs in Amika, not the Clock app.")
        #expect(run(["remind me at 9pm to call Jo", "did u set the reminder"])[1].reply?.text
                == "Yes. You have one reminder, tomorrow at 9pm: call Jo. It comes as a notification from Amika, not the Reminders app.")
    }

    /// Nothing on record: she says so plainly and offers; with the time in the question, their whole yes books it.
    @Test func nothingOnRecordIsSaidPlainlyAndOffered() {
        #expect(run(["did you set the alarm"])[0].reply?.text == "No, I have no alarm set right now. Tell me the time and I'll set one.")
        #expect(run(["is my timer running"])[0].reply?.text == "No, there's no timer running right now. Tell me how long and I'll start one.")
        #expect(run(["did you set the reminder"])[0].reply?.text == "No, I have no reminder set right now. Tell me what and when, and I'll set it.")
        let t = run(["did you add the alarm 8am tomorrow", "yes please"])
        #expect(t[0].reply?.text == "No, I have no alarm set right now. Want me to set one for tomorrow at 8am?")
        #expect(t[0].reply?.actions.isEmpty == true && t[0].reply?.offers?.kind == .alarm)
        #expect(books(t[1].reply).map(\.kind) == [.alarm] && t[1].reply?.text.hasPrefix("Okay. Alarm set for tomorrow at 8am.") == true)
        // their no, and anything else, books nothing
        let no = run(["did you add the alarm 8am tomorrow", "no"])
        #expect(no[1].reply?.text == HandsAfter.offerDeclinedLine && no[1].ledger.pending(now: tue2110).isEmpty)
        let other = run(["did you add the alarm 8am tomorrow", "I was only wondering"])
        #expect(other[1].reply == nil && other[1].ledger.pending(now: tue2110).isEmpty)
        // another time than the one on record: not that one, what is set, and the offer
        let wrong = run(["set an alarm for 8am tomorrow", "did you set the alarm for 9am tomorrow"])
        #expect(wrong[1].reply?.text == "Not for tomorrow at 9am. Your alarm is set for tomorrow at 8am. Want me to set one for tomorrow at 9am too?")
        #expect(wrong[1].reply?.actions.isEmpty == true)
    }

    /// Item 2: the same alarm or timer asked twice is one.
    @Test func theSameAlarmOrTimerAskedTwiceIsOne() {
        let a = run(["set an alarm for 8am tomorrow", "set an alarm for 8am tomorrow"])
        #expect(a[1].reply?.text == "Your alarm is already set for tomorrow at 8am. I didn't add a second one." && a[1].reply?.actions.isEmpty == true)
        #expect(a[1].ledger.pending(.alarm, now: tue2110).count == 1)
        let b = run(["set a timer for 10 minutes", "set a timer for 10 minutes"])
        #expect(b[1].reply?.actions.isEmpty == true && b[1].reply?.text.hasPrefix("That timer is already running:") == true)
        // the same length three minutes on is a second timer (two pots), not the same ask twice
        var ledger = HandsLedger()
        let first = Hands.reply(to: "set a timer for 10 minutes", intent: .timer, clock: clock(tue2110), ledger: ledger, id: "a")
        books(first).forEach { ledger.add($0, now: tue2110) }
        let later = tue2110.addingTimeInterval(180)
        #expect(books(Hands.reply(to: "set a timer for 10 minutes", intent: .timer, clock: clock(later), ledger: ledger, id: "b")).count == 1)
        // another time, another length, or "another": a second one is set
        #expect(run(["set an alarm for 8am tomorrow", "set an alarm for 9am tomorrow"])[1].ledger.pending(.alarm, now: tue2110).count == 2)
        #expect(run(["set a timer for 10 minutes", "set a timer for 5 minutes"])[1].ledger.pending(.timer, now: tue2110).count == 2)
        #expect(run(["set a timer for 10 minutes", "set another timer for 10 minutes"])[1].ledger.pending(.timer, now: tue2110).count == 2)
        #expect(run(["set a pasta timer for 10 minutes", "set a rice timer for 10 minutes"])[1].ledger.pending(.timer, now: tue2110).count == 2)
    }

    /// Item 3: her first alarm's confirmation says where it lives and how to hear the list; the next one does not.
    @Test func theFirstAlarmSaysWhereItLives() {
        let t = run(["set an alarm for 8am tomorrow", "set an alarm for 9am tomorrow"])
        #expect(t[0].reply?.text == "Okay. Alarm set for tomorrow at 8am. It rings from Amika, not the Clock app. Ask \"what alarms are set\" to hear them.")
        #expect(t[1].reply?.text == "Okay. Alarm set for tomorrow at 9am.")
        // kept with the ledger as it is stored
        let stored = try? JSONDecoder().decode(HandsLedger.self, from: JSONEncoder().encode(t[0].ledger))
        #expect(stored?.toldAlarmHome == true && HandsLedger().toldAlarmHome == false)
        #expect((try? JSONDecoder().decode(HandsLedger.self, from: Data(#"{"items":[]}"#.utf8)))?.toldAlarmHome == false)
    }

    /// Item 4: "show me where…" about her own bookings never routes to the Mac.
    @Test func whereQuestionsNeverGoToTheMac() {
        for said in ["show me where you made the alarm", "where is the alarm", "show me where it is", "i cant find the alarm in my clock app",
                     "where did you put the reminder", "can you show me where you set the timer"] {
            #expect(MacNeed.of(said) == nil, "\(said)")
        }
        #expect(MacNeed.of("take a look at this") == .look)
        // A real look asked for in the same turn is still a look.
        #expect(MacNeed.of("where is the alarm? look at this") == .look)
    }

    /// "it" is read only on the turn after a booking or a question about one; alone it is her mind's.
    @Test func itNeedsTheTurnBefore() {
        #expect(Hands.intent("did you do it") == nil && Hands.intent("is it set") == nil)
        #expect(run(["did you do it"])[0].reply == nil)
        let t = run(["set a timer for 10 minutes", "did it work", "where is it"])
        #expect(t[1].intent == .listTimers && t[2].intent == .listTimers && t[2].reply?.text.hasPrefix("Yes. Your timer has") == true)
    }

    /// An order of its own in the turn is that order, as before.
    @Test func anOrderInTheTurnIsStillAnOrder() {
        #expect(Hands.intent("did you hear me? set a timer for 3 minutes") == .timer)
        #expect(Hands.intent("can you add an alarm for 6:30am") == .alarm)
        #expect(HandsDid.asked("did you set the alarm? set another for 9am tomorrow") == nil)
        // (read as before step 6: the rules take nothing of this one, and her mind answers; never the record's "Yes")
        #expect(Hands.intent("did you set the alarm? set another for 9am tomorrow") == nil)
        // plain new orders the rules read as a change, or not at all, before step 6
        let made = run(["could you make an alarm for 7:15am tomorrow", "now add a reminder at 10am to call Dana", "save a reminder for 8am to bring my lunch"])
        #expect(made.map { books($0.reply).first?.kind } == [.alarm, .reminder, .reminder], "\(made.map { $0.reply?.text ?? "nil" })")
        #expect(Hands.intent("make an alarm on my heart") == nil)
        #expect(Hands.intent("show me my alarms") == .listAlarms)
        #expect(run(["show me my alarms"])[0].reply?.text == HandsLine.noAlarms)
    }
}

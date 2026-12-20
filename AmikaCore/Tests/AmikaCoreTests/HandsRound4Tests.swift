import Foundation
import Testing
@testable import AmikaCore

// D-422 round 4 (the blind set of fable-review-app round 12 took 5 of 30 talk lines, all reminders): a reminder books
// only with a time and something to book; a spelled-out hour is a clock time in an alarm or reminder order; "I need a
// reminder" is an order; the slot's answer books only with a time, and the slot lives one turn whichever path takes
// it. The reviewer's lines are not here: these are made-up lines of the same shapes, written for this file.

private let r4Now = Date(timeIntervalSince1970: 1_796_148_300)  // 2026-12-01 13:05 in New York (a Tuesday)
private let r4Clock = HandsClock(now: r4Now, timeZone: TimeZone(identifier: "America/New_York")!)

private func r4Reply(_ text: String, intent: HandsIntent? = nil, at now: Date = r4Now) -> HandsReply? {
    guard let intent = intent ?? Hands.intent(text) else { return nil }
    return Hands.reply(to: text, intent: intent, clock: HandsClock(now: now, timeZone: r4Clock.timeZone), ledger: HandsLedger(),
                       id: "r4")
}

private func r4Booked(_ r: HandsReply?) -> [HandsBooking] {
    (r?.actions ?? []).compactMap { if case .book(let b) = $0 { b } else { nil } }
}

private func wall(_ hour: Int, daysAhead: Int = 0) -> TimeInterval {
    r4Clock.wall(daysAhead: daysAhead, hour: hour, minute: 0)!.timeIntervalSince1970
}

@Suite("Hands round 4: a reminder needs a time, spelled hours, the slot's one turn (D-422)")
struct HandsRound4Tests {
    /// Rule 1: no time, or a time that is the thing talked about, or "why/what/how" after the order: talk.
    @Test func aReminderWithNoTimeIsTalk() {
        for talk in ["Remind me to never answer her calls again", "Remind me about the summers at the lake, tell me something nice",
                     "Remind me tomorrow what the point of all this is", "Please remind me to slow down when it gets like this",
                     "Remind me to go easy on myself", "remind me about tonight, it was so rough",
                     "I need a reminder that it gets easier", "Remind me tonight how much she meant to me",
                     "remind me about yesterday, I can't stop thinking about it", "remind me to stretch"] {
            #expect(!HandsReminder.asks(talk), "\(talk)")
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }

    /// ... and with a time and something to book (or nothing but the time), it books.
    @Test func aTimedReminderBooks() throws {
        let cases: [(String, TimeInterval)] = [
            ("Remind me at 4pm to stretch", wall(16)), ("remind me to water the plants at 5", wall(17)),
            ("remind me at 6", wall(18)), ("remind me about the parcel at 3pm", wall(15)),
            ("so I need a reminder to call the pharmacy at eight tonight", wall(20)),
            ("remind me at six to feed the cat", wall(18)), ("Remind me by ten tomorrow to send the form", wall(10, daysAhead: 1)),
            ("hey, I want a reminder at 9pm to lock the back door", wall(21)),
            ("remind me at 4 about Sunday dinner", wall(16)),
        ]
        for (said, fireAt) in cases {
            #expect(Hands.intent(said) == .reminder, "\(said)")
            let b = try #require(r4Booked(r4Reply(said)).first, "\(said)")
            #expect(b.kind == .reminder && b.fireAt == fireAt, "\(said)")
        }
    }

    /// A spelled-out hour is a time only where the hour ends, and only in an alarm or reminder order.
    @Test func spelledHours() throws {
        #expect(HandsReminder.clockWords("for one thing, at one with it, by two votes") == "for one thing, at one with it, by two votes")
        #expect(HandsReminder.clockWords("at nine tonight, for seven, by eight to go") == "at 9 tonight, for 7, by 8 to go")
        for (said, fireAt) in [("It's late and I need an alarm for six", wall(18)), ("Hey, wake me up at seven", wall(7, daysAhead: 1)),
                               ("set an alarm for five tomorrow", wall(5, daysAhead: 1)), ("wake me at eleven tonight", wall(23))] {
            #expect(Hands.intent(said) == .alarm, "\(said)")
            let b = try #require(r4Booked(r4Reply(said)).first, "\(said)")
            #expect(b.kind == .alarm && b.fireAt == fireAt, "\(said)")
        }
        // Not a time: the number word is not an hour, or there is no order.
        for said in ["set an alarm for one thing I keep missing", "I was up at five again, it was awful",
                     "we won by two votes and I set an alarm to celebrate"] {
            #expect(Hands.intent(said) == nil, "\(said)")
        }
    }

    /// "How long is left on my timer" behind fillers is a read of their timers.
    @Test func howLongIsLeftBehindFillers() {
        for said in ["okay so um how long is left on my timer", "uh hey, how much time is left on the timer"] {
            #expect(Hands.intent(said) == .listTimers, "\(said)")
        }
    }

    /// The slot's answer books a reminder only with a time; a time that is the thing talked about is not one.
    @Test func theSlotsAnswerNeedsATime() throws {
        for answer in ["about tonight, it was so rough", "to be kinder to myself", "about yesterday"] {
            var slot = HandsSlot()
            _ = slot.turn("remind me", now: r4Now)
            let r = slot.turn(answer, now: r4Now.addingTimeInterval(5))
            #expect(r4Booked(r.flatMap { r4Reply($0.text, intent: $0.intent, at: r4Now.addingTimeInterval(5)) }).isEmpty, "\(answer)")
        }
        var slot = HandsSlot()
        _ = slot.turn("remind me", now: r4Now)
        let turned = slot.turn("at nine to take my vitamins", now: r4Now.addingTimeInterval(5))
        let r = try #require(turned)
        let b = try #require(r4Booked(r4Reply(r.text, intent: r.intent, at: r4Now.addingTimeInterval(5))).first)
        #expect(b.kind == .reminder && b.fireAt == wall(21) && b.text == "take my vitamins")
        // A spelled-out hour answers an alarm's slot.
        var alarm = HandsSlot()
        _ = alarm.turn("set an alarm", now: r4Now)
        let alarmTurn = alarm.turn("seven", now: r4Now.addingTimeInterval(5))
        let a = try #require(alarmTurn)
        #expect(r4Booked(r4Reply(a.text, intent: a.intent, at: r4Now.addingTimeInterval(5))).first?.fireAt == wall(19))  // the next 7 o'clock, as "at 7"
    }

    /// The slot lives one turn, whichever path takes it: a turn the Mac's path answers (it never reaches `turn`) uses it up.
    @Test func theSlotLivesOneTurnWhicheverPathTakesIt() throws {
        var slot = HandsSlot()
        slot.began()
        _ = slot.turn("set a timer", now: r4Now)
        slot.began()  // the next turn: its answer
        #expect(slot.turn("ten minutes", now: r4Now.addingTimeInterval(5))?.intent == .timer)

        var skipped = HandsSlot()
        skipped.began()
        _ = skipped.turn("set a timer", now: r4Now)
        skipped.began()  // a turn the Mac's path takes: no `turn` call
        skipped.began()  // the turn after it
        #expect(skipped.asked == nil)
        #expect(skipped.turn("ten minutes", now: r4Now.addingTimeInterval(10)) == nil)

        // The app: every turn's entry calls it (PhoneHands.turnBegins -> HandsSlot.began).
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let hands = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        #expect(hands.contains("func turnBegins() { slot.began(); after.began(); agentHeld.began(); remindContext.began(); placeWait.began() }"))
    }

    /// Spelled-out numbers wherever a duration is read: one to fifty-nine, "half an hour", "an hour and a half"; the
    /// duration may come on its own after the thing ("a timer for the rice, eleven minutes").
    @Test func spelledDurations() throws {
        let cases: [(String, TimeInterval)] = [
            ("set a timer for twenty-five minutes", 1500), ("start a timer for forty five seconds", 45),
            ("a timer for the rice, eleven minutes", 660), ("timer for the laundry, an hour and a half", 5400),
            ("set a timer for seventeen minutes please", 1020), ("hey, a timer for the tea. three minutes", 180),
        ]
        for (said, seconds) in cases {
            #expect(Hands.intent(said) == .timer, "\(said)")
            let b = try #require(r4Booked(r4Reply(said)).first, "\(said)")
            #expect(b.kind == .timer && b.fireAt == r4Now.addingTimeInterval(seconds).timeIntervalSince1970, "\(said)")
        }
        let b = try #require(r4Booked(r4Reply("remind me in fifty minutes to move the car")).first)
        #expect(b.fireAt == r4Now.addingTimeInterval(50 * 60).timeIntervalSince1970)
        // Talk: the number is not the duration asked for, or no one asks.
        for talk in ["a timer for the rice, I waited eleven minutes for nothing", "I set a timer for twenty minutes and it didn't help",
                     "set a timer on my patience, it ran out ten minutes ago", "the timer for the bus said fifteen minutes"] {
            #expect(Hands.intent(talk) == nil, "\(talk)")
        }
    }

    /// Spelled-out clock times in an alarm or reminder order: "six thirty", "a quarter to seven", "half past five".
    @Test func spelledClockTimes() throws {
        #expect(HandsReminder.clockWords("at nine oh five, for two twenty-somethings, by half past caring")
                == "at 9:05, for two twenty-somethings, by half past caring")
        let cases: [(String, HandsBooking.Kind, TimeInterval)] = [
            ("wake me at six thirty", .alarm, r4Clock.wall(daysAhead: 1, hour: 6, minute: 30)!.timeIntervalSince1970),  // a wake-up: the morning (round 6)
            ("set an alarm for a quarter to seven", .alarm, r4Clock.wall(daysAhead: 0, hour: 18, minute: 45)!.timeIntervalSince1970),
            ("remind me at half past five to call the vet", .reminder, r4Clock.wall(daysAhead: 0, hour: 17, minute: 30)!.timeIntervalSince1970),
            ("remind me at seven forty-five pm to take the bins out", .reminder, r4Clock.wall(daysAhead: 0, hour: 19, minute: 45)!.timeIntervalSince1970),
        ]
        for (said, kind, fireAt) in cases {
            let b = try #require(r4Booked(r4Reply(said)).first, "\(said)")
            #expect(b.kind == kind && b.fireAt == fireAt, "\(said)")
        }
        #expect(Hands.intent("set an alarm for half past caring") == nil)
    }
}

import Foundation
import Testing
@testable import AmikaCore

// routines, the week-sim round (docs/briefs/week-sim): one thing on its days ("gym Monday, Wednesday and Friday at 6:30 in
// the morning"), a change to a routine she keeps, one day off, the nudge that is theirs, a habit at the time they set.
// Made-up words; fixed days in a fixed zone (R-024).

@Suite("routines week-sim: one thing on its days")
struct RoutineSingleTests {
    static func said(_ text: String) -> String? {
        RoutineTold.parse(text).map { RoutineTold.readBack($0.routine(id: "r", now: RoutineFixture.date(), turnId: "t")) }
    }

    @Test func theWeekSimSentencesReadBackAsOneThing() {
        #expect(Self.said("I go to the gym Monday, Wednesday and Friday at 6:30 in the morning.")
                == "Gym on Mon, Wed and Fri at 6:30. Keep it?")
        #expect(Self.said("I take my vitamins every morning at 8.") == "Vitamins every day at 8am. Keep it?")
        #expect(Self.said("Every Sunday I call my mum at 5.") == "Call your mum on Sundays at 5pm. Keep it?")
    }

    @Test func thePartOfTheDaySaysWhichHour() throws {
        #expect(Self.said("I swim on Tuesdays at 7 in the evening") == "Swim on Tuesdays at 7pm. Keep it?")
        #expect(Self.said("I read every day at 9 at night") == "Read every day at 9pm. Keep it?")
        #expect(Self.said("Every night at 10 I take my pills") == "Pills every day at 10pm. Keep it?")
        #expect(Self.said("I call my brother every Sunday at 4 because he's far away") == "Call your brother on Sundays at 4pm. Keep it?")
        #expect(Self.said("I cook on Thursdays at 6") == "Cook on Thursdays at 6pm. Keep it?")
        #expect(Self.said("I run every Monday, Wednesday and Friday at 6 am") == "Run on Mon, Wed and Fri at 6am. Keep it?")
        let p = try #require(RoutineTold.parse("weekdays I get up at 6 in the morning, then shower"))
        #expect(p.steps.map(\.label) == ["get up", "shower"] && p.steps[0].hour == 6)
    }

    @Test func aFeelingOrAThingThatHappensIsNotOne() {
        for text in ["I feel awful every morning at 8", "I cry every night at 10", "I'm so tired every day at 3",
                     "I love Sundays at 5", "every day at 4 the baby wakes", "I hurt myself every night at 11",
                     "I hate Mondays at 9", "I usually run at 7", "I take too many pills every night at 11",
                     "I do nothing every day at 5", "I take it out on people every morning at 8",
                     "I walk the dog every morning at 7 and every evening at 6"] {
            #expect(RoutineTold.parse(text) == nil, "\(text)")
        }
    }

    @Test func toldAgainAsSheKnowsItSheAsksNothing() {
        var b = RoutineBook()
        func say(_ t: String) -> String? {
            RoutineDoor.turn(t, flagged: false, held: false, book: &b, id: "r", now: RoutineFixture.date(), turnId: t, calendar: RoutineFixture.cal)
        }
        let told = "I go to the gym Monday, Wednesday and Friday at 6:30 in the morning."
        _ = say(told)
        #expect(say("Yes") == "Kept. Gym on Mon, Wed and Fri at 6:30. Want me to set a 6:30 alarm on Mon, Wed and Fri?")
        #expect(say(told) == nil && b.draft == nil && b.routines.count == 1)
    }
}

@Suite("routines week-sim: a change and a day off")
struct RoutineChangeTests {
    let cal = RoutineFixture.cal

    static func gym(alarm: Bool = false) -> Routine {
        var r = Routine(id: "gym", name: "Gym", days: [2, 4, 6], steps: [RoutineStep(id: "step-1", label: "gym", hour: 6, minute: 30)],
                        source: .told, confirmed: true, createdAt: RoutineFixture.date(), turnId: "t0")
        if alarm { r.alarm = RoutineAlarm(hour: 6, minute: 30, turnId: "t0"); r.alarmOffered = true }
        return r
    }

    func say(_ text: String, _ b: inout RoutineBook, at now: Date = RoutineFixture.date(0, 18), flagged: Bool = false,
             turn: String = "t1") -> String? {
        RoutineDoor.turn(text, flagged: flagged, held: false, book: &b, id: "new", now: now, turnId: turn, calendar: cal)
    }

    static func book(_ routines: Routine...) -> RoutineBook {
        var b = RoutineBook()
        for r in routines { b.put(r) }
        return b
    }

    @Test func theWeekSimChangeIsReadBackAndKeptOnYes() {
        var b = Self.book(Self.gym())
        #expect(say("I'm switching the gym to Tuesday and Thursday evenings at 7.", &b)
                == "Gym on Tue and Thu at 7pm instead of Mon, Wed and Fri at 6:30. Keep it?")
        #expect(b.routines[0].days == [2, 4, 6])  // nothing before their yes
        #expect(say("Yes.", &b, turn: "t2")?.hasPrefix("Kept. Gym on Tue and Thu at 7pm.") == true)
        #expect(b.routines.count == 1 && b.routines[0].id == "gym" && b.routines[0].days == [3, 5] && b.routines[0].start?.hour == 19)
    }

    @Test func aNoOrAFlaggedYesLeavesItAsItWas() {
        for (answer, flagged) in [("no", false), ("yes", true), ("I had soup", false)] {
            var b = Self.book(Self.gym())
            _ = say("I moved the gym to Saturdays at 9", &b)
            #expect(b.draft != nil)
            _ = say(answer, &b, flagged: flagged)
            #expect(b.routines == [Self.gym()] && b.draft == nil)
        }
        var b = Self.book(Self.gym())
        #expect(say("I moved the gym to Saturdays at 9", &b, flagged: true) == nil && b.draft == nil)
    }

    @Test func otherWaysToSayAChange() {
        for (text, line) in [("I moved the gym to 7:15", "Gym on Mon, Wed and Fri at 7:15 instead of at 6:30. Keep it?"),
                             ("I'm changing gym to Tuesdays and Saturdays", "Gym on Tue and Sat at 6:30 instead of Mon, Wed and Fri. Keep it?"),
                             ("the gym is on Sundays at 10 am now", "Gym on Sundays at 10am instead of Mon, Wed and Fri at 6:30. Keep it?"),
                             ("Can you move the gym to Tuesdays at 7?", "Gym on Tuesdays at 7am instead of Mon, Wed and Fri at 6:30. Keep it?"),
                             ("My gym days are Tuesday and Thursday now", "Gym on Tue and Thu at 6:30 instead of Mon, Wed and Fri. Keep it?"),
                             ("I go to the gym on Tuesdays at 7 in the evening now", "Gym on Tuesdays at 7pm instead of Mon, Wed and Fri at 6:30. Keep it?")] {
            var b = Self.book(Self.gym())
            #expect(say(text, &b) == line, "\(text)")
        }
    }

    @Test func whatIsNotAChange() {
        for text in ["I'm switching the gym to a cheaper one", "I'm moving to Denver in June", "maybe I'll move the gym to Tuesdays at 7",
                     "should I move the gym to Tuesdays at 7?", "I'm not moving the gym to Tuesdays at 7", "I'm moving the gym to 8 tomorrow", "I'm moving the gym to 8 this week",
                     "I'm moving the gym to Tuesdays at 7?", "I'm moving the gym to Tuesdays at 7 if I can", "the gym is not on Tuesdays now",
                     "I'm moving the piano to Sunday", "my sister is moving the gym to Tuesdays at 7"] {
            var b = Self.book(Self.gym())
            #expect(say(text, &b) == nil && b.draft == nil, "\(text)")
        }
    }

    @Test func aChangeEndsTheOldAlarmAndSaysSo() {
        var b = Self.book(Self.gym(alarm: true))
        _ = say("I'm switching the gym to Tuesday and Thursday evenings at 7", &b)
        #expect(b.routines[0].alarm != nil)
        #expect(RoutineDoor.cancels("yes", book: b, now: RoutineFixture.date(0, 18), calendar: cal))  // waits for the verdict (D-67002)
        #expect(!RoutineDoor.cancels("no", book: b, now: RoutineFixture.date(0, 18), calendar: cal))
        #expect(say("yes", &b, turn: "t2")
                == "Kept. Gym on Tue and Thu at 7pm. The 6:30 alarm is off. Want me to set a 7pm alarm on Tue and Thu?")
        #expect(b.routines[0].alarm == nil)
    }

    @Test func aStepOfALongerRoutine() {
        var b = Self.book(RoutineFixture.morning())
        #expect(say("I'm moving the shower to Sundays", &b) == "Shower is part of your morning routine. You can change it on the memory screen.")
        #expect(say("I'm moving the shower to 7:40", &b)?.contains("shower at 7:40") == true)
        #expect(b.draft?.id == "r-morning" && b.draft?.steps.count == 3)
    }

    // 2027-03-01 is a Monday; said on Monday evening unless given.
    @Test func theWeekSimDayOffTakesOutThatOneDay() {
        var r = Self.gym()
        r.days = [3, 5]
        var b = Self.book(r)
        #expect(say("Tuesday's gym is off this week.", &b) == "Okay, no gym tomorrow.")
        #expect(b.off.map(\.day) == ["2027-03-02"] && b.routines == [r])
        let tuesday = RoutineFixture.date(1, 5)
        #expect(RoutineNext.nudges(b, now: tuesday, calendar: cal).isEmpty)  // Wednesday is not a gym day
        #expect(RoutineNext.answer(b, now: tuesday, calendar: cal)?.contains("gym") != true)
        #expect(RoutineNext.nudges(b, now: RoutineFixture.date(3, 5), calendar: cal).map(\.day) == ["2027-03-04"])
    }

    @Test func otherWaysToSayADayOff() {
        for (text, day) in [("no gym on Wednesday, I've got a late meeting", "2027-03-03"), ("I'm skipping the gym on Friday", "2027-03-05"),
                            ("the gym is cancelled on Friday", "2027-03-05"), ("I can't make the gym on Wednesday", "2027-03-03"),
                            ("there's no gym on Friday", "2027-03-05"), ("the gym's off on Friday", "2027-03-05"),
                            ("I'll miss gym on Friday", "2027-03-05")] {
            var b = Self.book(Self.gym())
            #expect(say(text, &b) != nil && b.off.map(\.day) == [day], "\(text)")
        }
    }

    @Test func whatIsNotADayOff() {
        for text in ["I miss the gym on Fridays", "I miss the gym on Friday", "is the gym off on Friday?", "no gym on Friday?", "no gym on Tuesday", "no milk on Friday",
                     "Friday's gym was fun", "I'm off on Friday", "no gym on Fridays"] {
            var b = Self.book(Self.gym())
            _ = say(text, &b)
            #expect(b.off.isEmpty, "\(text)")
        }
        var b = Self.book(Self.gym())
        #expect(say("no gym on Friday", &b, flagged: true) == nil && b.off.isEmpty)
    }

    @Test func theAlarmSkipsTheDayOffAndComesBackOnALateFlag() {
        var b = Self.book(Self.gym(alarm: true))
        let now = RoutineFixture.date(0, 18)
        let first = b.planAlarms(now: now, calendar: cal)
        #expect(first.book.allSatisfy { $0.once == nil } && first.book.count == 3)
        for s in first.book { b.alarmBooked(s, id: "a\(s.weekday)", way: .alarm) }
        #expect(RoutineDoor.cancels("no gym on Friday", book: b, now: now, calendar: cal))  // waits for the verdict (D-67002)
        #expect(say("no gym on Friday", &b) == "Okay, no gym on Friday. Its alarm skips it too.")
        let skipped = b.planAlarms(now: now, calendar: cal)
        #expect(skipped.withdraw.map(\.id) == ["a6"])
        #expect(skipped.book.map(\.once) == ["2027-03-12", "2027-03-19", "2027-03-26", "2027-04-02", "2027-04-02"])
        b.alarmGone("a6")
        #expect(b.dropTurn("t1").isEmpty && b.off.isEmpty)  // the late flag: the day is back, the routine stays
        #expect(b.planAlarms(now: now, calendar: cal).book.contains { $0.weekday == 6 && $0.once == nil })
    }

    @Test func skippingItTodayTakesTodayOut() {
        var b = Self.book(Self.gym(alarm: true))
        let now = RoutineFixture.date(0, 5)
        #expect(RoutineDoor.cancels("I'm skipping the gym today", book: b, now: now, calendar: cal))
        #expect(say("I'm skipping the gym today", &b, at: now) == "Okay, no gym today. Its alarm skips it too.")
        #expect(b.isOff(b.routines[0], b.routines[0].steps[0], day: "2027-03-01"))
    }

    @Test func oneThingIsNeverTakenOutOfItself() throws {
        var b = Self.book(Self.gym(alarm: true))
        #expect(say("I'm skipping the gym today", &b, at: RoutineFixture.date(0, 5)) != nil)
        #expect(say("I'm skipping the gym today", &b, at: RoutineFixture.date(2, 5)) != nil)
        #expect(say("I'm skipping the gym today", &b, at: RoutineFixture.date(4, 5)) == "Gym hasn't fit lately. Want me to let it go?")
        #expect(RoutineDoor.cancels("yes", book: b, now: RoutineFixture.date(4, 5, 1), calendar: cal))  // its alarm goes too
        #expect(say("yes", &b, at: RoutineFixture.date(4, 5, 1), turn: "t9") == "Okay. I let gym go.")
        #expect(b.routines.isEmpty)
    }

    @Test func herWordsForOneThingReadAsPeopleSayThem() {
        var b = RoutineBook()
        for (told, offer) in [("I take my vitamins every morning at 8", "Want me to set an 8am alarm every day?"),
                              ("Every Sunday I call my mum at 5", "Want me to set a 5pm alarm on Sundays?")] {
            _ = RoutineDoor.turn(told, flagged: false, held: false, book: &b, id: told, now: RoutineFixture.date(0, 5), turnId: told, calendar: cal)
            #expect(say("yes", &b, at: RoutineFixture.date(0, 5))?.hasSuffix(offer) == true)
            _ = say("no", &b, at: RoutineFixture.date(0, 5))
        }
        #expect(say("What's next?", &b, at: RoutineFixture.date(0, 5)) == "Next: vitamins at 8am.")
        #expect(RoutineNext.nudges(b, now: RoutineFixture.date(5, 12), calendar: cal).map(\.text)
                == ["Vitamins in 20 minutes.", "Call your mum in 20 minutes."])
        #expect(say("I'm skipping my coffee with mum today", &b, at: RoutineFixture.date(6, 5)) == nil && b.off.isEmpty)
        #expect(say("no vitamins today", &b, at: RoutineFixture.date(0, 5)) == "Okay, no vitamins today.")
        #expect(say("I can't call my mum on Sunday", &b, at: RoutineFixture.date(0, 5)) == "Okay, I'll skip \"call your mum\" on Sunday.")
        #expect(say("I'm not doing call my mum on Sunday", &b, at: RoutineFixture.date(0, 5)) == "Okay, I'll skip \"call your mum\" on Sunday.")
    }

    @Test func whenIsAnsweredFromTheRoutineSheKeeps() {
        var b = Self.book(Self.gym())
        #expect(say("When do I go to the gym?", &b) == "Gym on Mon, Wed and Fri at 6:30.")
        #expect(say("what time is the gym", &b) == "Gym on Mon, Wed and Fri at 6:30.")
        #expect(say("When do I see the dentist?", &b) == nil && say("When do I go to the gym?", &b, flagged: true) == nil)
    }

    @Test func aChangeToSomethingSheDoesNotKeepIsNotARoutine() {  // the channel week's Wednesday 13:00
        var b = RoutineBook()
        #expect(say("I'm switching the gym to Tuesday and Thursday evenings at 7. The mornings are killing me.", &b) == nil && b.draft == nil)
        b = Self.book(Self.gym())
        #expect(say("I'm switching the gym to Tuesday and Thursday evenings at 7. The mornings are killing me.", &b)
                == "Gym on Tue and Thu at 7pm instead of Mon, Wed and Fri at 6:30. Keep it?")
    }

    @Test func stopTheGymAlarmsFindsItByAnyWord() {
        var r = Self.gym(alarm: true)
        r.name = "Early gym"
        #expect(RoutineAlarms.stopping("stop the gym alarms", in: [r]) == ["gym"])
    }

    @Test func aBookWrittenBeforeDaysOffStillReads() throws {
        let data = try JSONEncoder().encode(Self.book(Self.gym()))
        #expect(!String(decoding: data, as: UTF8.self).contains("offDays"))
        #expect(try JSONDecoder().decode(RoutineBook.self, from: data).off.isEmpty)
    }

    // MARK: nudges and the gate

    @Test func oneThingGetsItsNudgeUnlessItsAlarmRings() {
        let n = RoutineNext.nudges(Self.book(Self.gym()), now: RoutineFixture.date(1, 12), calendar: cal)
        #expect(n.map(\.text) == ["Gym in 20 minutes."] && n.map(\.fireAt) == [RoutineFixture.date(2, 6, 10)])
        #expect(RoutineNext.nudges(Self.book(Self.gym(alarm: true)), now: RoutineFixture.date(1, 12), calendar: cal).isEmpty)
    }

    @Test func aMovedTimeRebooksItsNudge() {
        var b = Self.book(Self.gym())
        let now = RoutineFixture.date(1, 12)
        for n in b.planNudges(now: now, calendar: cal).book { b.nudgeBooked(n, at: n.fireAt) }
        var r = Self.gym()
        r.steps[0].hour = 9
        b.put(r)
        let plan = b.planNudges(now: now, calendar: cal)
        #expect(plan.withdraw.count == 1 && plan.book.map(\.fireAt) == [RoutineFixture.date(2, 9, 10)])
    }

    @Test func aNudgeIsNeverMovedToALaterTime() {
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal)
        let n = RoutineNext.nudges(Self.book(Self.gym()), now: RoutineFixture.date(1, 12), calendar: cal)[0]  // 6:10, in quiet hours
        let v = gate.settle(.routine(n), ledger: ProactiveLedger(), now: RoutineFixture.date(1, 12), careEpisode: false, latest: n.fireAt)
        #expect(v.decision == .skip(.quietHours))
    }

    @Test func aHabitRingsAtTheTimeTheySetAndStillWaitsInCare() {
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal)
        let at = RoutineFixture.date(1, 6, 30), now = RoutineFixture.date(0, 12)
        let habit = ProactiveItem(id: "h", kind: .habit, topic: "habit-made-up", text: "Did you stretch?", at: at)
        guard case .pass(let when, _, _) = gate.check(habit, ledger: ProactiveLedger(), now: now, careEpisode: false).decision else {
            Issue.record("a habit at 6:30 was held"); return
        }
        #expect(when == at)
        #expect(!gate.check(habit, ledger: ProactiveLedger(), now: now, careEpisode: true).passes)
        var hers = habit
        hers.kind = .followUp
        #expect(gate.check(hers, ledger: ProactiveLedger(), now: now, careEpisode: false).reason == .quietHours)
    }
}

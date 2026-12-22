import Foundation
import Testing
@testable import AmikaCore

// routines step 3 (docs/briefs/routines.md): the alarm she offers once, books only on their yes, stops on "stop the
// 7:15 alarms" and skips once on "I'm off tomorrow". Made-up routines; fixed days in a fixed zone, never the real date
// or hour (R-024).

@Suite("routines step 3: alarms she sets")
struct RoutineAlarmTests {
    let cal = RoutineFixture.cal
    static let told = "weekdays I'm up at 7:15, shower, then run"

    /// Told and confirmed on Monday 2027-03-01 at 6am: the offer is waiting.
    func offered() -> RoutineBook {
        var book = RoutineBook()
        _ = RoutineDoor.turn(Self.told, flagged: false, held: false, book: &book, id: "r1", now: RoutineFixture.date(0, 6),
                             turnId: "t1", calendar: cal)
        _ = RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "x", now: RoutineFixture.date(0, 6),
                             turnId: "t2", calendar: cal)
        return book
    }

    /// Books what the plan wants, as alarms, with ids B0, B1, ...
    func bookAll(_ book: inout RoutineBook, at now: Date, from n: Int = 0) {
        let plan = book.planAlarms(now: now, calendar: cal)
        for (i, spec) in plan.book.enumerated() { book.alarmBooked(spec, id: "B\(n + i)", way: .alarm) }
        for old in plan.withdraw { book.alarmGone(old.id) }
    }

    func approved() -> RoutineBook {
        var book = offered()
        _ = RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "x", now: RoutineFixture.date(0, 6),
                             turnId: "t3", calendar: cal)
        return book
    }

    @Test func sheOffersOnceAndBooksNothingBeforeTheirYes() {
        var book = offered()
        #expect(book.alarmOffer == "r1")
        #expect(book.routines[0].alarm == nil && book.routines[0].alarmOffered)
        #expect(book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal).book.isEmpty)
        #expect(book.offerAlarm("r1") == nil)  // never asked twice
    }

    @Test func theirYesBooksOneWeeklyAlarmForEachDayItRuns() {
        var book = offered()
        let said = RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "x", now: RoutineFixture.date(0, 6),
                                    turnId: "t3", calendar: cal)
        #expect(said == "Okay. A 7:15 alarm on weekdays. Say \"stop the 7:15 alarms\" to end them.")
        #expect(book.routines[0].alarm?.turnId == "t3")
        let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
        // review-66 MUST 3: weekly, so it rings with the app closed; never only today and tomorrow
        #expect(plan.book.map(\.weekday) == [2, 3, 4, 5, 6])
        #expect(plan.book.allSatisfy { $0.once == nil && $0.hour == 7 && $0.minute == 15 && $0.routineId == "r1" })
        #expect(plan.withdraw.isEmpty)
    }

    @Test func aNoBooksNothing() {
        var book = offered()
        let said = RoutineDoor.turn("no", flagged: false, held: false, book: &book, id: "x", now: RoutineFixture.date(0, 6),
                                    turnId: "t3", calendar: cal)
        #expect(said == RoutineAlarms.noAlarmLine)
        #expect(book.routines[0].alarm == nil && book.alarmOffer == nil)
        #expect(book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal).book.isEmpty)
    }

    @Test func aFlaggedOrHeldYesApprovesNothing() {
        for (flagged, held) in [(true, false), (false, true)] {
            var book = offered()
            let said = RoutineDoor.turn("yes", flagged: flagged, held: held, book: &book, id: "x",
                                        now: RoutineFixture.date(0, 6), turnId: "t3", calendar: cal)
            #expect(said == nil && book.alarmOffer == nil && book.routines[0].alarm == nil)
            #expect(book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal).book.isEmpty)
        }
    }

    @Test func noOfferWhenItIsKeptInAFlaggedTurn() {
        var book = RoutineBook()
        _ = RoutineDoor.turn(Self.told, flagged: false, held: false, book: &book, id: "r1", now: RoutineFixture.date(), turnId: "t1", calendar: cal)
        let said = RoutineDoor.turn("yes", flagged: true, held: false, book: &book, id: "x", now: RoutineFixture.date(), turnId: "t2", calendar: cal)
        #expect(said == nil && book.routines.isEmpty && book.alarmOffer == nil)
    }

    @Test func whatIsBookedStaysBookedWeekAfterWeek() {
        var book = approved()
        bookAll(&book, at: RoutineFixture.date(0, 6))
        #expect(book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal).book.isEmpty)
        // a week and a half later, with no pass in between: nothing to book again, nothing to withdraw
        let later = book.planAlarms(now: RoutineFixture.date(10, 12), calendar: cal)
        #expect(later.book.isEmpty && later.withdraw.isEmpty && book.alarmsBooked.count == 5)
    }

    @Test func stopTheAlarmsWithdrawsWhatIsBooked() {
        var book = approved()
        bookAll(&book, at: RoutineFixture.date(0, 6))
        #expect(RoutineDoor.cancels("stop the 7:15 alarms", book: book, now: RoutineFixture.date(0, 6), calendar: cal))
        let said = RoutineDoor.turn("stop the 7:15 alarms", flagged: false, held: false, book: &book, id: "x",
                                    now: RoutineFixture.date(0, 6), turnId: "t4", calendar: cal)
        #expect(said == "Okay. I stopped the 7:15 alarms.")
        let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
        #expect(plan.book.isEmpty && Set(plan.withdraw.map(\.id)) == ["B0", "B1", "B2", "B3", "B4"])
        #expect(book.routines.count == 1)  // the routine stays; only its alarm ends
    }

    @Test func stopIsReadByTimeOrNameAndNotOtherwise() {
        let book = approved()
        #expect(RoutineAlarms.stopping("Stop the 7:15 alarms", in: book.routines) == ["r1"])
        #expect(RoutineAlarms.stopping("cancel my morning alarms", in: book.routines) == ["r1"])
        #expect(RoutineAlarms.stopping("turn off my routine alarms", in: book.routines) == ["r1"])
        #expect(RoutineAlarms.stopping("turn off my alarms", in: book.routines).isEmpty)  // her hands' own cancel
        #expect(RoutineAlarms.stopping("stop the 6:00 alarms", in: book.routines).isEmpty)
        #expect(RoutineAlarms.stopping("stop the 7:15 alarm in the kitchen", in: book.routines).isEmpty)
        #expect(RoutineAlarms.stopping("stop the 7:15 alarms", in: RoutineBook().routines).isEmpty)
    }

    /// review-66 SHOULD 3: "stop the 7:15 alarms" with one at 7:15am and one at 7:15pm stops neither and asks which.
    @Test func aStopThatNamesTwoAsksWhich() {
        var book = approved()
        var evening = Routine(id: "r2", name: "Evening routine", days: Routines.weekdays,
                              steps: [RoutineStep(id: "s1", label: "read", hour: 19, minute: 15), RoutineStep(id: "s2", label: "bed")],
                              source: .told, confirmed: true, createdAt: RoutineFixture.date())
        evening.alarm = RoutineAlarm(hour: 19, minute: 15, turnId: nil)
        book.put(evening)
        #expect(!RoutineDoor.cancels("stop the 7:15 alarms", book: book, now: RoutineFixture.date(0, 6), calendar: cal))
        let said = RoutineDoor.turn("stop the 7:15 alarms", flagged: false, held: false, book: &book, id: "x",
                                    now: RoutineFixture.date(0, 6), turnId: "t4", calendar: cal)
        #expect(said == "Which ones: the 7:15am or the 7:15pm alarms?")
        #expect(book.routines.allSatisfy { $0.alarm != nil })
        #expect(RoutineAlarms.stopping("stop the 7:15pm alarms", in: book.routines) == ["r2"])
        #expect(RoutineAlarms.stopping("stop the 7:15am alarms", in: book.routines) == ["r1"])
    }

    @Test func offTomorrowSkipsOnceAndSaysSo() {
        var book = approved()
        bookAll(&book, at: RoutineFixture.date(0, 20))
        #expect(RoutineDoor.cancels("I'm off tomorrow", book: book, now: RoutineFixture.date(0, 20), calendar: cal))
        let said = RoutineDoor.turn("I'm off tomorrow", flagged: false, held: false, book: &book, id: "x",
                                    now: RoutineFixture.date(0, 20), turnId: "t5", calendar: cal)
        #expect(said == "Okay, no 7:15 alarm tomorrow. It rings again the day after.")
        // Monday 8pm: Tuesday's weekly alarm goes; once-only ones for the four Tuesdays after stand in, and the last says so
        let tuesday = book.alarmsBooked.first { $0.spec.weekday == 3 }?.id
        let plan = book.planAlarms(now: RoutineFixture.date(0, 20), calendar: cal)
        #expect(plan.withdraw.map(\.id) == [tuesday].compactMap { $0 })
        let days = ["2027-03-09", "2027-03-16", "2027-03-23", "2027-03-30"]
        #expect(plan.book == days.map { RoutineAlarmSpec(routineId: "r1", weekday: 3, hour: 7, minute: 15, once: $0) }
            + [RoutineAlarmSpec(routineId: "r1", weekday: 3, hour: 7, minute: 15, once: days[3], last: true)])
        for (i, spec) in plan.book.enumerated() { book.alarmBooked(spec, id: "ONCE\(i)", way: spec.isLastWord ? .notification : .alarm) }
        for old in plan.withdraw { book.alarmGone(old.id) }
        // Tuesday 8pm, after the quiet day: the weekly one comes back, and the stand-ins go only once it is booked
        let back = book.planAlarms(now: RoutineFixture.date(1, 20), calendar: cal)
        #expect(back.withdraw.isEmpty)
        #expect(back.book == [RoutineAlarmSpec(routineId: "r1", weekday: 3, hour: 7, minute: 15)])
        book.alarmBooked(back.book[0], id: "WEEKLY", way: .alarm)
        #expect(book.planAlarms(now: RoutineFixture.date(1, 20), calendar: cal).withdraw.map(\.id) == (0..<5).map { "ONCE\($0)" })
        #expect(book.routines[0].alarm?.skips == ["2027-03-02"])  // kept through its own day
        _ = book.planAlarms(now: RoutineFixture.date(2, 20), calendar: cal)
        #expect(book.routines[0].alarm?.skips.isEmpty == true)  // then dropped
    }

    @Test func offOnAFridayNamesMonday() {
        var book = approved()
        let said = RoutineDoor.turn("I'm off tomorrow", flagged: false, held: false, book: &book, id: "x",
                                    now: RoutineFixture.date(3, 20), turnId: "t5", calendar: cal)  // Thursday: Friday off
        #expect(said == "Okay, no 7:15 alarm tomorrow. It rings again Monday.")
        let none = RoutineDoor.turn("I'm off tomorrow", flagged: false, held: false, book: &book, id: "x",
                                    now: RoutineFixture.date(4, 20), turnId: "t6", calendar: cal)  // Friday: no Saturday alarm
        #expect(none == nil)
    }

    @Test func aFlaggedStopOrSkipDoesNothing() {
        var book = approved()
        _ = RoutineDoor.turn("stop the 7:15 alarms", flagged: true, held: false, book: &book, id: "x",
                             now: RoutineFixture.date(0, 6), turnId: "t4", calendar: cal)
        _ = RoutineDoor.turn("I'm off tomorrow", flagged: true, held: false, book: &book, id: "x",
                             now: RoutineFixture.date(0, 6), turnId: "t5", calendar: cal)
        #expect(book.routines[0].alarm?.skips.isEmpty == true)
        #expect(book.routines[0].alarm != nil)
    }

    @Test func aPausedOrForgottenRoutineWithdrawsItsAlarms() {
        for forget in [false, true] {
            var book = approved()
            bookAll(&book, at: RoutineFixture.date(0, 6))
            if forget { _ = book.remove("r1") } else { book.pause("r1", true) }
            let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
            #expect(plan.book.isEmpty && plan.withdraw.count == 5)
        }
    }

    @Test func aLateFlagOnTheYesTurnTakesTheAlarmBack() {
        var book = approved()
        bookAll(&book, at: RoutineFixture.date(0, 6))
        let gone = book.dropTurn("t3")
        #expect(gone.isEmpty && book.routines.count == 1 && book.routines[0].alarm == nil)
        let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
        #expect(plan.book.isEmpty && plan.withdraw.count == 5)
    }

    /// review-66 MUST 1, the reviewer's probe: told t1, yes t2, alarm yes t3, then a late flag on t1. The routine and
    /// every alarm go. The same for a flag on the yes turn t2.
    @Test func aLateFlagOnTheToldTurnAfterTheYesTakesItAllBack() {
        for flaggedTurn in ["t1", "t2"] {
            var book = approved()
            bookAll(&book, at: RoutineFixture.date(0, 6))
            #expect(book.routines[0].turns == ["t1", "t2"])
            let gone = book.dropTurn(flaggedTurn)
            #expect(gone == ["r1"] && book.routines.isEmpty)
            let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
            #expect(plan.book.isEmpty && plan.withdraw.count == 5, "flag on \(flaggedTurn)")
        }
    }

    /// review-66 SHOULD 2 and the re-check's SHOULD 4: a "sure" much later books nothing, and she asks again.
    @Test func aLateYesToTheOfferBooksNothingAndIsAskedAgain() {
        var book = offered()
        let said = RoutineDoor.turn("sure", flagged: false, held: false, book: &book, id: "x",
                                    now: RoutineFixture.date(9, 6), turnId: "t3", calendar: cal)
        #expect(said == "Want me to set a 7:15 alarm on weekdays?" && book.alarmOffer == "r1" && book.routines[0].alarm == nil)
        _ = RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "x",
                             now: RoutineFixture.date(9, 6, 1), turnId: "t4", calendar: cal)
        #expect(book.routines[0].alarm?.turnId == "t4")
    }

    /// review-66 MUST 3: a booking refused on a later pass is kept as trouble until one books.
    @Test func aRefusedBookingIsSaidUntilOneBooks() {
        var book = approved()
        let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
        book.alarmFailed(plan.book[0])
        #expect(book.alarmTrouble == ["r1"])
        #expect(!book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal).book.isEmpty && book.alarmTrouble == ["r1"])
        for spec in plan.book { book.alarmBooked(spec, id: UUID().uuidString, way: .notification) }
        _ = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
        #expect(book.alarmTrouble.isEmpty && book.alarmIsNotification("r1"))
    }

    /// review-66 MUST 2: the line when a notification stands in says so, and the memory screen's alarm row sets it.
    @Test func theStandInLineAndTheAlarmRow() {
        var book = approved()
        let r = book.routines[0]
        #expect(RoutineAlarms.notificationLine(r, r.alarm!).contains("7:15 notification on weekdays"))
        book.setAlarm("r1", hour: nil, minute: nil)
        #expect(book.routines[0].alarm == nil)
        book.setAlarm("r1", hour: 6, minute: 45)
        #expect(book.routines[0].alarm == RoutineAlarm(hour: 6, minute: 45, turnId: nil))
        #expect(book.planAlarms(now: RoutineFixture.date(0, 5), calendar: cal).book.count == 5)
    }

    @Test func aOnceAlarmRingsOnItsDay() throws {
        let spec = RoutineAlarmSpec(routineId: "r1", weekday: 3, hour: 7, minute: 15, once: "2027-03-09")
        let at = try #require(spec.onceAt(calendar: cal))
        #expect(at == RoutineFixture.date(8, 7, 15))
        #expect(RoutineAlarmSpec(routineId: "r1", weekday: 3, hour: 7, minute: 15).onceAt(calendar: cal) == nil)
    }

    @Test func offWords() {
        #expect(RoutineAlarms.off("I'm off tomorrow"))
        #expect(RoutineAlarms.off("i have a day off tomorrow"))
        #expect(RoutineAlarms.off("no alarm tomorrow"))
        #expect(RoutineAlarms.off("I don't need my alarm tomorrow"))
        #expect(!RoutineAlarms.off("my boss is off tomorrow"))
        #expect(!RoutineAlarms.off("set an alarm tomorrow at 7"))
    }
}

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

    @Test func theirYesBooksTodayAndTomorrowAsTheYesTurns() {
        var book = offered()
        let said = RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "x", now: RoutineFixture.date(0, 6),
                                    turnId: "t3", calendar: cal)
        #expect(said == "Okay. A 7:15 alarm on weekdays. Say \"stop the 7:15 alarms\" to end them.")
        let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
        #expect(plan.book.map(\.day) == ["2027-03-01", "2027-03-02"])
        #expect(plan.book.allSatisfy { $0.turnId == "t3" && $0.name == "Morning routine" })
        #expect(plan.book.map { cal.component(.hour, from: $0.fireAt) } == [7, 7])
        let booking = plan.book[0].booking(id: "B1")
        #expect(booking.kind == .alarm && booking.text == "Alarm" && booking.turnId == "t3" && booking.rings)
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

    @Test func booksOnlyWhatIsNotBookedAndOnDaysItRuns() {
        var book = approved()
        let first = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
        for (i, o) in first.book.enumerated() { book.alarmBooked(o, id: "B\(i)") }
        #expect(book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal).book.isEmpty)
        // Friday after 7:15: Saturday and Sunday are off, so nothing more
        let friday = book.planAlarms(now: RoutineFixture.date(4, 8), calendar: cal)
        #expect(friday.book.isEmpty)
        #expect(book.alarmsBooked.isEmpty)  // what rang is gone from the list
    }

    @Test func stopTheAlarmsWithdrawsWhatIsBooked() {
        var book = approved()
        for (i, o) in book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal).book.enumerated() { book.alarmBooked(o, id: "B\(i)") }
        #expect(RoutineDoor.cancels("stop the 7:15 alarms", book: book, now: RoutineFixture.date(0, 6), calendar: cal))
        let said = RoutineDoor.turn("stop the 7:15 alarms", flagged: false, held: false, book: &book, id: "x",
                                    now: RoutineFixture.date(0, 6), turnId: "t4", calendar: cal)
        #expect(said == "Okay. I stopped the 7:15 alarms.")
        let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
        #expect(plan.book.isEmpty && Set(plan.withdraw) == ["B0", "B1"])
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

    @Test func offTomorrowSkipsOnceAndSaysSo() {
        var book = approved()
        for (i, o) in book.planAlarms(now: RoutineFixture.date(0, 20), calendar: cal).book.enumerated() { book.alarmBooked(o, id: "B\(i)") }
        // Monday 8pm: tomorrow (Tuesday) is booked
        #expect(book.alarmsBooked.map(\.day) == ["2027-03-02"])
        #expect(RoutineDoor.cancels("I'm off tomorrow", book: book, now: RoutineFixture.date(0, 20), calendar: cal))
        let said = RoutineDoor.turn("I'm off tomorrow", flagged: false, held: false, book: &book, id: "x",
                                    now: RoutineFixture.date(0, 20), turnId: "t5", calendar: cal)
        #expect(said == "Okay, no 7:15 alarm tomorrow. It rings again the day after.")
        let plan = book.planAlarms(now: RoutineFixture.date(0, 20), calendar: cal)
        #expect(plan.withdraw == ["B0"] && plan.book.isEmpty)
        // Tuesday 8pm: Wednesday books again
        let next = book.planAlarms(now: RoutineFixture.date(1, 20), calendar: cal)
        #expect(next.book.map(\.day) == ["2027-03-03"])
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
            for (i, o) in book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal).book.enumerated() { book.alarmBooked(o, id: "B\(i)") }
            if forget { _ = book.remove("r1") } else { book.pause("r1", true) }
            let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
            #expect(plan.book.isEmpty && Set(plan.withdraw) == ["B0", "B1"])
        }
    }

    @Test func aLateFlagOnTheYesTurnTakesTheAlarmBack() {
        var book = approved()
        for (i, o) in book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal).book.enumerated() { book.alarmBooked(o, id: "B\(i)") }
        let gone = book.dropTurn("t3")
        #expect(gone.isEmpty && book.routines.count == 1 && book.routines[0].alarm == nil)
        let plan = book.planAlarms(now: RoutineFixture.date(0, 6), calendar: cal)
        #expect(plan.book.isEmpty && Set(plan.withdraw) == ["B0", "B1"])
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

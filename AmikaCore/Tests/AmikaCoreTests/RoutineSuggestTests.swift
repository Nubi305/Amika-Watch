import Foundation
import Testing
@testable import AmikaCore

// routines step 5 (docs/briefs/routines.md): a morning routine she suggests from when they first talk to her, kept only
// on their yes. Made-up turn times; fixed days in a fixed zone, never the real date or hour (R-024).

@Suite("routines step 5: suggested routines")
struct RoutineSuggestTests {
    let cal = RoutineFixture.cal
    /// Monday 2027-03-15, 6am: the two weeks before are 1 to 14 March.
    let now = RoutineFixture.date(14, 6)

    /// First words at these minutes past 7 on the weekdays of 1-12 March, and later turns on each of those days.
    func turns(_ minutes: [Int]) -> [Date] {
        let weekdays = [0, 1, 2, 3, 4, 7, 8, 9, 10, 11]
        return zip(weekdays, minutes).flatMap { day, m in
            [RoutineFixture.date(day, 7, m), RoutineFixture.date(day, 13), RoutineFixture.date(day, 21, 30)]
        }
    }

    @Test func mostWeekdaysAroundSevenSuggestAMorningRoutine() throws {
        let s = try #require(RoutineSuggest.wake(turnTimes: turns([5, 0, 10, 55, 2, 8, 12, 0, 59, 4]), now: now, calendar: cal))
        #expect(s.hour == 7 && s.minute == 0 && s.days == Routines.weekdays)
        #expect(RoutineSuggest.line(s) == "You've been up around 7 most weekdays. Want a morning routine?")
    }

    @Test func tooFewOrTooScatteredMorningsSuggestNothing() {
        #expect(RoutineSuggest.wake(turnTimes: turns([5, 0, 10, 2, 8]), now: now, calendar: cal) == nil)
        let scattered = zip([0, 1, 2, 3, 4, 7, 8, 9], [5, 6, 7, 8, 9, 10, 6, 9]).map { RoutineFixture.date($0, $1, 0) }
        #expect(RoutineSuggest.wake(turnTimes: scattered, now: now, calendar: cal) == nil)
        // weekend mornings do not count, nor today's
        let weekends = [5, 6, 12, 13, 14].map { RoutineFixture.date($0, 7, 0) }
        #expect(RoutineSuggest.wake(turnTimes: weekends, now: RoutineFixture.date(14, 9), calendar: cal) == nil)
    }

    @Test func itIsKeptOnlyOnTheirYesAndAskedOnce() {
        var book = RoutineBook()
        #expect(book.maySuggestWake)
        let s = RoutineSuggestion(hour: 7, minute: 0, days: Routines.weekdays)
        book.suggested(s)
        #expect(!book.maySuggestWake && book.routines.isEmpty)
        let said = RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "r", now: now, turnId: "t", calendar: cal)
        #expect(said == "Kept. Add its steps on the memory screen whenever you like.")
        #expect(book.alarmOffer == nil && book.routines[0].alarm == nil)  // no alarm for a routine she learned
        #expect(book.routines.count == 1 && book.routines[0].source == .suggested && book.routines[0].confirmed)
        #expect(book.routines[0].turnId == "t")
    }

    @Test func noOrAnythingElseKeepsNothing() {
        for answer in ["no", "what's the weather"] {
            var book = RoutineBook()
            book.suggested(RoutineSuggestion(hour: 7, minute: 0, days: Routines.weekdays))
            let said = RoutineDoor.turn(answer, flagged: false, held: false, book: &book, id: "r", now: now, turnId: "t", calendar: cal)
            #expect(book.routines.isEmpty && book.suggestion == nil && !book.maySuggestWake)
            #expect(said == (answer == "no" ? RoutineSuggest.noLine : nil))
        }
    }

    @Test func aFlaggedYesKeepsNothing() {
        var book = RoutineBook()
        book.suggested(RoutineSuggestion(hour: 7, minute: 0, days: Routines.weekdays))
        let said = RoutineDoor.turn("yes", flagged: true, held: false, book: &book, id: "r", now: now, turnId: "t", calendar: cal)
        #expect(said == nil && book.routines.isEmpty && book.suggestion == nil)
    }

    @Test func noSuggestionWithAMorningRoutineKept() {
        var book = RoutineBook()
        book.put(RoutineFixture.morning())
        #expect(!book.maySuggestWake)
    }
}

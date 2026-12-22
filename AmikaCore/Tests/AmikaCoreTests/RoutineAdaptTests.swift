import Foundation
import Testing
@testable import AmikaCore

// routines step 6 (docs/briefs/routines.md): three skips of the same step, and she asks once whether to change it.
// Made-up routines; fixed days in a fixed zone (R-024).

@Suite("routines step 6: she adapts")
struct RoutineAdaptTests {
    let cal = RoutineFixture.cal

    func book() -> RoutineBook {
        var b = RoutineBook()
        b.put(RoutineFixture.morning())
        return b
    }

    func say(_ text: String, _ b: inout RoutineBook, day: Int, flagged: Bool = false) -> String? {
        RoutineDoor.turn(text, flagged: flagged, held: false, book: &b, id: "x", now: RoutineFixture.date(day, 6), turnId: "t\(day)", calendar: cal)
    }

    @Test func theThirdSkipAsksAndYesTakesTheStepOut() {
        var b = book()
        #expect(say("skip the run today", &b, day: 0) == "Okay, no run today.")
        #expect(say("skip the run today", &b, day: 0) == "Okay, no run today.")  // the same day counts once
        #expect(say("I'm skipping my run today", &b, day: 1) == "Okay, no run today.")
        #expect(say("no run today", &b, day: 2) == "Run hasn't fit lately. Want me to take it out of your morning routine?")
        #expect(say("yes", &b, day: 2) == "Okay. I took run out of your morning routine.")
        #expect(b.routines[0].steps.map(\.label) == ["get up", "shower"])
        #expect(b.adaptAsk == nil && b.skips.isEmpty)
    }

    @Test func noKeepsItAndTheCountStartsAgain() {
        var b = book()
        for d in 0..<3 { _ = say("skip the run today", &b, day: d) }
        #expect(say("no", &b, day: 2) == "Okay, run stays.")
        #expect(b.routines[0].steps.count == 3)
        #expect(say("skip the run today", &b, day: 3) == "Okay, no run today.")
    }

    @Test func oldSkipsDoNotCount() {
        var b = book()
        _ = say("skip the run today", &b, day: 0)
        _ = say("skip the run today", &b, day: 1)
        // three weeks on (a Monday): the first two are past the window
        let late = RoutineDoor.turn("skip the run today", flagged: false, held: false, book: &b, id: "x",
                                    now: RoutineFixture.date(21, 6), turnId: "t", calendar: cal)
        #expect(late == "Okay, no run today.")
    }

    @Test func aFlaggedTurnNeitherCountsNorAnswers() {
        var b = book()
        for d in 0..<2 { _ = say("skip the run today", &b, day: d) }
        #expect(say("skip the run today", &b, day: 2, flagged: true) == nil)
        #expect(b.skips.count == 2)
        _ = say("skip the run today", &b, day: 2)
        #expect(say("yes", &b, day: 2, flagged: true) == nil)
        #expect(b.routines[0].steps.count == 3 && b.adaptAsk == nil)
    }

    @Test func aSkipOnADayTheRoutineDoesNotRunIsNotOne() {
        var b = book()
        #expect(say("skip the run today", &b, day: 5) == "Run isn't on today anyway.")  // Saturday
        #expect(b.skips.isEmpty)
    }
}

/// review-66: the adapt and suggestion edges.
@Suite("routines review-66: answers wait a while, and a skip is a skip")
struct RoutineReview66Tests {
    let cal = RoutineFixture.cal

    @Test func noPointInTheRunIsNotASkip() {  // SHOULD 4
        var book = RoutineBook()
        book.put(RoutineFixture.morning())
        let now = RoutineFixture.date(0, 9)
        #expect(RoutineAdapt.skipped("no point in the run today", book: book, now: now, calendar: cal) == nil)
        #expect(RoutineAdapt.skipped("no run today", book: book, now: now, calendar: cal)?.1.label == "run")
        #expect(RoutineAdapt.skipped("skipping my run today", book: book, now: now, calendar: cal)?.1.label == "run")
    }

    @Test func aSureNineDaysLaterKeepsNoSuggestion() {  // SHOULD 2
        var book = RoutineBook()
        book.suggested(RoutineSuggestion(hour: 7, minute: 0, days: Routines.weekdays), at: RoutineFixture.date(0, 8))
        // a turn before it rang leaves it waiting
        #expect(RoutineDoor.turn("what's the weather", flagged: false, held: false, book: &book, id: "r", now: RoutineFixture.date(0, 7),
                                 turnId: "t0", calendar: cal) == nil)
        #expect(book.suggestion != nil)
        let said = RoutineDoor.turn("sure", flagged: false, held: false, book: &book, id: "r", now: RoutineFixture.date(9, 8),
                                    turnId: "t1", calendar: cal)
        #expect(said == nil && book.routines.isEmpty && book.suggestion == nil)
    }

    @Test func aYesSoonAfterItRangKeepsIt() {
        var book = RoutineBook()
        book.suggested(RoutineSuggestion(hour: 7, minute: 0, days: Routines.weekdays), at: RoutineFixture.date(0, 8))
        let said = RoutineDoor.turn("yes", flagged: false, held: false, book: &book, id: "r", now: RoutineFixture.date(0, 9),
                                    turnId: "t1", calendar: cal)
        #expect(said == RoutineSuggest.keptLine(book.routines[0]) && book.routines[0].turns == ["t1"])
    }

    @Test func aLateFlagOnTheYesThatTookAStepOutPutsItBack() {  // the re-check's SHOULD 2: only the change goes
        var book = RoutineBook()
        book.put(RoutineFixture.morning(turn: "t1"))
        for day in 0..<3 { _ = book.skip(routineId: "r-morning", stepId: "s3", now: RoutineFixture.date(day, 9), calendar: cal) }
        #expect(book.answerAdapt(true, now: RoutineFixture.date(2, 9), turnId: "t9") != nil)
        #expect(book.routines[0].steps.count == 2)
        #expect(book.dropTurn("t9").isEmpty && book.routines[0].steps.count == 3)
        #expect(book.dropTurn("t1") == ["r-morning"])
    }

    @Test func aLateAnswerToHerQuestionChangesNothing() {  // SHOULD 2
        var book = RoutineBook()
        book.put(RoutineFixture.morning())
        for day in 0..<3 { _ = book.skip(routineId: "r-morning", stepId: "s3", now: RoutineFixture.date(day, 9), calendar: cal) }
        #expect(book.answerAdapt(true, now: RoutineFixture.date(6, 9)) == nil)
        #expect(book.routines[0].steps.count == 3 && book.adaptAsk == nil)
    }
}

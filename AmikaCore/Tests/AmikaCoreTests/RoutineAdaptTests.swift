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
        #expect(say("no run today", &b, day: 2) == "You've skipped run 3 times lately. Want me to take it out of your morning routine?")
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
        #expect(say("skip the run today", &b, day: 5) == nil)  // Saturday
        #expect(b.skips.isEmpty)
    }
}

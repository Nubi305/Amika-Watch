import Foundation
import Testing
@testable import AmikaCore

// routines step 4 (docs/briefs/routines.md): what's next, from the clock, and one nudge per routine and day through
// the one proactive gate. Made-up routines; fixed days in a fixed zone, never the real date or hour (R-024).

@Suite("routines step 4: what's next")
struct RoutineNextTests {
    let cal = RoutineFixture.cal

    func book(_ routines: Routine...) -> RoutineBook {
        var b = RoutineBook()
        for r in routines { b.put(r) }
        return b
    }

    @Test func theNextStepFromTheClock() {
        let b = book(RoutineFixture.morning())  // Mon: get up 7:15, shower 7:25, run 8:05
        #expect(RoutineNext.answer(b, now: RoutineFixture.date(0, 6, 0), calendar: cal)
                == "Next in your morning routine: get up at 7:15.")
        #expect(RoutineNext.answer(b, now: RoutineFixture.date(0, 7, 30), calendar: cal)
                == "You're on shower. Next: run at 8:05, in 35 minutes.")
        #expect(RoutineNext.answer(b, now: RoutineFixture.date(0, 9, 0), calendar: cal)
                == "That's everything in your routines for today.")
        #expect(RoutineNext.answer(b, now: RoutineFixture.date(5, 9, 0), calendar: cal) == "No routine today.")  // Saturday
    }

    @Test func noAnswerWithoutAnActiveRoutine() {
        #expect(RoutineNext.answer(RoutineBook(), now: RoutineFixture.date(), calendar: cal) == nil)
        var paused = RoutineFixture.morning()
        paused.paused = true
        #expect(RoutineNext.answer(book(paused), now: RoutineFixture.date(), calendar: cal) == nil)
        #expect(RoutineNext.answer(book(RoutineFixture.morning(confirmed: false)), now: RoutineFixture.date(), calendar: cal) == nil)
    }

    @Test func theAskIsReadNarrowly() {
        #expect(RoutineNext.asks("what's next?"))
        #expect(RoutineNext.asks("Okay, what's next"))
        #expect(RoutineNext.asks("what do I do next?"))
        #expect(RoutineNext.asks("what's next in my morning routine?"))
        #expect(!RoutineNext.asks("what's next for the company after the merger?"))
        #expect(!RoutineNext.asks("next week I'm away"))
    }

    @Test func theDoorAnswersItButNotInCare() {
        var b = book(RoutineFixture.morning())
        let said = RoutineDoor.turn("what's next?", flagged: false, held: false, book: &b, id: "x",
                                    now: RoutineFixture.date(0, 7, 30), turnId: "t", calendar: cal)
        #expect(said == "You're on shower. Next: run at 8:05, in 35 minutes.")
        for (flagged, held) in [(true, false), (false, true)] {
            let none = RoutineDoor.turn("what's next?", flagged: flagged, held: held, book: &b, id: "x",
                                        now: RoutineFixture.date(0, 7, 30), turnId: "t", calendar: cal)
            #expect(none == nil)
        }
    }

    @Test func oneNudgeBeforeTheStepThatNeedsIt() {
        let b = book(RoutineFixture.morning())
        let nudges = RoutineNext.nudges(b, now: RoutineFixture.date(0, 6), calendar: cal)
        #expect(nudges.map(\.day) == ["2027-03-01", "2027-03-02"])
        #expect(nudges[0].text == "Run in 20 minutes.")
        #expect(cal.dateComponents([.hour, .minute], from: nudges[0].fireAt) == DateComponents(hour: 7, minute: 45))
        #expect(nudges[0].identifier == "amika-routine-r-morning-2027-03-01")
        // after 7:45 today only tomorrow's is left
        #expect(RoutineNext.nudges(b, now: RoutineFixture.date(0, 7, 50), calendar: cal).map(\.day) == ["2027-03-02"])
    }

    @Test func noNudgeForAPausedRoutineOrOneWithNoLaterStep() {
        var paused = RoutineFixture.morning()
        paused.paused = true
        #expect(RoutineNext.nudges(book(paused), now: RoutineFixture.date(0, 6), calendar: cal).isEmpty)
        let short = Routine(id: "s", name: "Routine", days: Routines.everyDay,
                            steps: [RoutineStep(id: "a", label: "tea", hour: 8, duration: 5), RoutineStep(id: "b", label: "news")],
                            source: .told, confirmed: true, createdAt: RoutineFixture.date())
        #expect(RoutineNext.nudges(book(short), now: RoutineFixture.date(0, 6), calendar: cal).isEmpty)
    }

    @Test func theNudgeIsTheirsAndHeldInCare() {
        #expect(!ProactiveKind.routine.counted && ProactiveKind.routineAsk.counted && ProactiveKind.routineAsk.heldInCare)
        #expect(ProactiveKind.routine.heldInCare)
        let n = RoutineNext.nudges(book(RoutineFixture.morning()), now: RoutineFixture.date(0, 6), calendar: cal)[0]
        let item = ProactiveItem.routine(n)
        #expect(item.kind == .routine && item.topic == "routine-r-morning-2027-03-01" && item.text == n.text)
    }

    @Test func theGateHoldsItInCareAndNeverForTheBudget() {
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal)
        let n = RoutineNext.nudges(book(RoutineFixture.morning()), now: RoutineFixture.date(0, 6), calendar: cal)[0]
        let now = RoutineFixture.date(0, 7, 40)
        let free = gate.check(.routine(n), ledger: ProactiveLedger(), now: now, careEpisode: false)
        #expect(free.passes)
        let inCare = gate.check(.routine(n), ledger: ProactiveLedger(), now: now, careEpisode: true)
        if case .skip(.careEpisode) = inCare.decision {} else if case .wait(_, .careEpisode) = inCare.decision {} else {
            Issue.record("not held in care: \(inCare)")
        }
        // the day's 2 spent on her other lines: a routine they said yes to still nudges, her own question about one waits
        var spent = ProactiveLedger()
        for i in 0..<ProactiveGate.dailyBudget {
            let other = ProactiveItem(id: "m\(i)", kind: .followUp, topic: "made-up-\(i)", text: "Made-up line \(i).",
                                      at: RoutineFixture.date(0, 6, i))
            spent.reserve(other, now: RoutineFixture.date(0, 6, i))
            spent.commit(other.id)
        }
        let over = gate.check(.routine(n), ledger: spent, now: now, careEpisode: false)
        #expect(over.passes)
        let ask = ProactiveItem(id: "ask", kind: .routineAsk, topic: "routine-suggest", text: "Made-up question.", at: now)
        #expect(gate.check(ask, ledger: spent, now: now, careEpisode: false).reason == .budget)
    }

    @Test func theBookPlansEachNudgeOnceAndWithdrawsWhatIsNoLongerPlanned() {
        var b = book(RoutineFixture.morning())
        let first = b.planNudges(now: RoutineFixture.date(0, 6), calendar: cal)
        #expect(first.book.count == 2 && first.withdraw.isEmpty)
        for n in first.book { b.nudgeBooked(n, at: n.fireAt) }
        #expect(b.planNudges(now: RoutineFixture.date(0, 6), calendar: cal).book.isEmpty)
        b.pause("r-morning", true)
        let paused = b.planNudges(now: RoutineFixture.date(0, 6), calendar: cal)
        #expect(paused.book.isEmpty && paused.withdraw == ["amika-routine-r-morning-2027-03-01", "amika-routine-r-morning-2027-03-02"])
    }

    @Test func careWithdrawsEveryNudgeNotRung() {
        var b = book(RoutineFixture.morning())
        for n in b.planNudges(now: RoutineFixture.date(0, 6), calendar: cal).book { b.nudgeBooked(n, at: n.fireAt) }
        #expect(b.nudgesInCare(now: RoutineFixture.date(0, 6)).count == 2)
        #expect(b.nudgesBooked.isEmpty)
    }

    @Test func aRoutineNudgeIsNeverARepeatOfYesterdays() {
        #expect(ProactiveKind.routine.repeatsByDesign)
    }
}

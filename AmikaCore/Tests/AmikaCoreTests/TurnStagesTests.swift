import Foundation
import Testing
@testable import AmikaCore

/// crash-hunt stall step 1: the Release probe's stage log. Times are made-up seconds on a hand-moved clock (R-024).
/// Other suites may mark stages (her mind's reply) while a sink is set here: these tests read only their own stages.
@Suite("Turn stages", .serialized)
struct TurnStagesTests {
    final class Lines: @unchecked Sendable {
        private let lock = NSLock()
        private var all: [String] = []
        private var clock = 100.0
        func add(_ line: String) { lock.lock(); all.append(line); lock.unlock() }
        func mine(_ prefix: String) -> [String] { lock.lock(); defer { lock.unlock() }; return all.filter { $0.hasPrefix("STAGE \(prefix)") } }
        var now: Double { lock.lock(); defer { lock.unlock() }; return clock }
        func move(_ seconds: Double) { lock.lock(); clock += seconds; lock.unlock() }
    }

    private func withSink(_ body: (Lines) -> Void) {
        let lines = Lines()
        let (oldSink, oldNow) = (TurnStages.sink, TurnStages.now)
        TurnStages.now = { lines.now }
        TurnStages.sink = { lines.add($0) }
        defer { TurnStages.sink = oldSink; TurnStages.now = oldNow }
        body(lines)
    }

    @Test func noSinkMarksNothing() {
        let old = TurnStages.sink
        TurnStages.sink = nil
        defer { TurnStages.sink = old }
        TurnStages.begin("ts-quiet")  // with no sink, nothing is read or kept
        TurnStages.mark("ts-quiet-stage")
        TurnStages.markOnce("ts-quiet-once")
    }

    @Test func aSlowStepIsMarkedWithItsMillisecondsAndAQuickOneIsNot() {
        withSink { lines in
            TurnStages.begin("ts-slow-turn")
            let quick = TurnStages.started()
            lines.move(0.04)
            TurnStages.markSlow("ts-slow-quick", from: quick)
            let slow = TurnStages.started()
            lines.move(0.25)
            TurnStages.markSlow("ts-slow-step", from: slow, "kind=text")
            #expect(lines.mine("ts-slow-quick").isEmpty)
            #expect(lines.mine("ts-slow-step") == ["STAGE ts-slow-step t=0.290 ms=250 kind=text"])
        }
        let old = TurnStages.sink
        TurnStages.sink = nil
        defer { TurnStages.sink = old }
        #expect(TurnStages.started() == nil)  // no sink: nothing timed
    }

    @Test func marksCountSecondsFromTheTurnsBeginning() {
        withSink { lines in
            TurnStages.begin("ts-turn")
            lines.move(1.5)
            TurnStages.mark("ts-first-token", "n=1")
            lines.move(0.25)
            TurnStages.mark("ts-done")
            #expect(lines.mine("ts-turn") == ["STAGE ts-turn t=0.000"])
            #expect(lines.mine("ts-first-token") == ["STAGE ts-first-token t=1.500 n=1"])
            #expect(lines.mine("ts-done") == ["STAGE ts-done t=1.750"])
        }
    }

    @Test func markOnceMarksTheFirstTimeInATurnOnly() {
        withSink { lines in
            TurnStages.begin("ts-turn-a")
            TurnStages.markOnce("ts-shown")
            lines.move(2)
            TurnStages.markOnce("ts-shown")
            #expect(lines.mine("ts-shown") == ["STAGE ts-shown t=0.000"])
            TurnStages.begin("ts-turn-b")  // a new turn: shown is marked again
            lines.move(3)
            TurnStages.markOnce("ts-shown")
            #expect(lines.mine("ts-shown") == ["STAGE ts-shown t=0.000", "STAGE ts-shown t=3.000"])
        }
    }
}

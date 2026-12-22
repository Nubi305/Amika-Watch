import Foundation
import Testing
@testable import AmikaCore

// Review 52 re-check, MUST 3 (reserve, then commit or release) and ruling D-66001 (one budget; a wait is booked at its
// time). Fixed clocks (R-024); default quiet hours 23:00-07:00; made-up lines (D-009).
@Suite("proactive gate: reserve, then commit or release; one budget")
struct ProactiveReserveTests {
    let ny = newYork()
    var gate: ProactiveGate { ProactiveGate(quiet: QuietHours(), calendar: ny, budget: 2) }  // the cap's mechanics at a budget of 2 (the default is 4 since D-27809)

    func item(_ id: String, _ kind: ProactiveKind = .morning, at: Date) -> ProactiveItem {
        ProactiveItem(id: id, kind: kind, topic: id, text: "made-up line \(id)", at: at)
    }

    @Test func aRefusedLineDoesNotUseUpOneOfTheDaysLines() {
        let now = at(2027, 3, 1, 6, 0, ny)
        var ledger = ProactiveLedger()
        let morning = item("m1", at: at(2027, 3, 1, 8, 0, ny))
        #expect(gate.check(morning, ledger: ledger, now: now, careEpisode: false).passes)
        ledger.reserve(morning, now: now)
        #expect(ledger.spent(on: morning.at, calendar: ny, now: now) == 1)  // counts while it is being booked
        ledger.release(morning.id)  // iOS refused it, or did not answer in time
        #expect(ledger.spent(on: morning.at, calendar: ny, now: now) == 0)
        // the day still has both its places: two more pass and are committed, a third is held by the budget
        for id in ["f1", "f2"] {
            let line = item(id, .followUp, at: at(2027, 3, 1, 18, 10, ny))
            #expect(gate.check(line, ledger: ledger, now: now, careEpisode: false).passes)
            ledger.reserve(line, now: now)
            ledger.commit(id)
        }
        #expect(gate.check(item("f3", .followUp, at: at(2027, 3, 1, 19, 0, ny)), ledger: ledger, now: now, careEpisode: false).reason == .budget)
        // a commit stands: a late release does not undo it
        ledger.release("f1")
        #expect(ledger.spent(on: morning.at, calendar: ny, now: now) == 2)
    }

    @Test func aReservationCountsSoTwoBookingsCannotBothTakeTheLastPlace() {
        let now = at(2027, 3, 1, 6, 0, ny)
        var ledger = ProactiveLedger()
        ledger.reserve(item("a", .followUp, at: at(2027, 3, 1, 9, 0, ny)), now: now)
        ledger.commit("a")
        ledger.reserve(item("b", .followUp, at: at(2027, 3, 1, 10, 0, ny)), now: now)  // not answered yet
        #expect(gate.check(item("c", .followUp, at: at(2027, 3, 1, 11, 0, ny)), ledger: ledger, now: now, careEpisode: false).reason == .budget)
        // a reservation the app never finished stops counting
        let later = now.addingTimeInterval(ProactiveGate.reservationLasts + 1)
        #expect(gate.check(item("c", .followUp, at: at(2027, 3, 1, 11, 0, ny)), ledger: ledger, now: later, careEpisode: false).passes)
    }

    @Test func releasingALineWrittenAgainPutsTheOneBookedBeforeBack() throws {
        let now = at(2027, 3, 1, 6, 0, ny)
        var ledger = ProactiveLedger()
        ledger.reserve(item("m", at: at(2027, 3, 1, 8, 0, ny)), now: now)
        ledger.commit("m")
        ledger.reserve(item("m", at: at(2027, 3, 1, 7, 10, ny)), now: now)  // moved to their waking
        ledger.release("m")  // iOS did not take the move: the 8:00 one is what is booked
        let entry = try #require(ledger.entries.first { $0.id == "m" })
        #expect(entry.at == at(2027, 3, 1, 8, 0, ny) && entry.reservedAt == nil)
        #expect(ledger.entries.count == 1)
        // an older ledger (no reservation fields) reads as committed
        let old = #"{"entries":[{"id":"x","kind":"morning","topic":"x","fingerprint":"f","at":0,"read":false}],"holds":{}}"#
        let decoded = try JSONDecoder().decode(ProactiveLedger.self, from: Data(old.utf8))
        #expect(decoded.live(now: Date(timeIntervalSince1970: 0)).count == 1)
    }

    @Test func oneBudgetWhatTheyAskedForIsNotCounted() {
        #expect(!ProactiveKind.recap.counted && !ProactiveKind.leave.counted)
        // round 3 (the lead): a date she marks is hers, unprompted: counted in the 2
        for kind in [ProactiveKind.morning, .followUp, .asked, .howItWent, .birthday] { #expect(kind.counted) }
        #expect(!ProactiveKind.checkIn.counted, "the check-in is outside the budget (the lead, 2026-12-22)")
        #expect(SpeaksFirstPlan.dailyCap == ProactiveGate.dailyBudget)
        let now = at(2027, 3, 1, 6, 0, ny)
        var ledger = ProactiveLedger()
        for id in ["a", "b"] { ledger.reserve(item(id, .followUp, at: at(2027, 3, 1, 9, 0, ny)), now: now); ledger.commit(id) }
        // the day's two are spent: a recap they switched on still rings, the quiet window and care still hold it
        let recap = ProactiveItem(id: "r", kind: .recap, topic: "recap", text: "Your day.", at: at(2027, 3, 1, 20, 30, ny), recurring: true, need: .low)
        #expect(gate.check(recap, ledger: ledger, now: now, careEpisode: false).passes)
        #expect(gate.check(recap, ledger: ledger, now: now, careEpisode: true).reason == .careEpisode)
        var late = recap
        late.at = at(2027, 3, 1, 23, 30, ny)
        #expect(gate.check(late, ledger: ledger, now: now, careEpisode: false).reason == .quietHours)
    }

    @Test func theSpeaksFirstPlanCountsFromTheGate() {
        // her morning tomorrow; the gate already has both of tomorrow's places (her ledger has none): nothing is planned
        let now = at(2027, 3, 1, 12, 0, ny)
        var settings = AmikaSettings()
        settings.proactiveBudget = 2  // a cap of 2 a day (ProactiveBudget, as the Quiet preset sets it)
        let decide = { (spent: Int) in
            SpeaksFirstPlan.decide(now: now, calendar: self.ny, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                   macCounts: false, eventLines: true, spent: { _ in spent })
        }
        #expect(decide(2).slots.isEmpty)
        #expect(decide(1).slots.map(\.kind) == [.morning])
        // a refused line was released: the gate counts nothing for that day, and the plan offers its morning again
        var ledger = ProactiveLedger()
        let tomorrow = at(2027, 3, 2, 8, 0, ny)
        ledger.reserve(item("m", at: tomorrow), now: now)
        ledger.release("m")
        let again = SpeaksFirstPlan.decide(now: now, calendar: ny, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                           macCounts: false, eventLines: true,
                                           spent: { ledger.spent(on: $0, calendar: self.ny, now: now) })
        #expect(again.slots.map(\.kind) == [.morning])
    }

    // MARK: a wait is booked at its time

    @Test func aWaitIsFollowedToWhenItMayRing() {
        let now = at(2027, 3, 1, 12, 0, ny)
        // in the quiet window: booked at its end, not dropped
        let v = gate.settle(item("q", .followUp, at: at(2027, 3, 1, 23, 30, ny)), ledger: .init(), now: now, careEpisode: false, latest: nil)
        #expect(v.decision == .pass(at: at(2027, 3, 2, 7, 0, ny), interruption: .active, voice: true))
        // over the budget: the next day starts in the quiet window, so its end
        var full = ProactiveLedger()
        for id in ["a", "b"] { full.reserve(item(id, .followUp, at: at(2027, 3, 1, 9, 0, ny)), now: now); full.commit(id) }
        let b = gate.settle(item("c", .followUp, at: at(2027, 3, 1, 18, 0, ny)), ledger: full, now: now, careEpisode: false, latest: nil)
        #expect(b.decision == .pass(at: at(2027, 3, 2, 7, 0, ny), interruption: .active, voice: true))
        // no later than `latest`: past it the line means nothing, skipped for what held it
        let capped = gate.settle(item("c", .followUp, at: at(2027, 3, 1, 18, 0, ny)), ledger: full, now: now, careEpisode: false,
                                 latest: at(2027, 3, 1, 23, 59, ny))
        #expect(capped.decision == .skip(.budget))
        // care is never waited out
        #expect(gate.settle(item("x", at: at(2027, 3, 1, 18, 0, ny)), ledger: .init(), now: now, careEpisode: true, latest: nil).decision
                == .skip(.careEpisode))
    }
}

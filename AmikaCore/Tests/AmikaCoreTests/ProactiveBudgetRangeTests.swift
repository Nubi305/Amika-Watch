import Foundation
import Testing
@testable import AmikaCore

@Suite("her-sense: the person's daily number, 0 to 12 (D-27809)")
struct ProactiveBudgetRangeTests {
    @Test func theNumberIsTheirsFromNoneToTwelve() {
        #expect(ProactiveGate.budgetRange == 0...12)
        #expect(AmikaSettings().dailyBudget == 4)
        for (set, got) in [(-3, 0), (0, 0), (4, 4), (12, 12), (40, 12)] {
            var s = AmikaSettings()
            s.proactiveBudget = set
            #expect(s.dailyBudget == got, "\(set)")
        }
    }

    @Test func zeroMeansNoLineOfHers() {
        var s = AmikaSettings()
        s.proactiveBudget = 0
        let cal = newYork()
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 15, 0), calendar: cal, settings: s, ledger: SpeaksFirstLedger(),
                                       thread: SpeaksFirstThread(key: "k", text: "I have an exam on Tuesday"), macCounts: false,
                                       afterFlag: .checkIn, eventDays: ["2026-12-08"])
        #expect(d.slots.isEmpty)
    }
}

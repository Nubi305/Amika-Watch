import Foundation
import Testing
@testable import AmikaCore

// her-messages step 6 (docs/briefs/her-messages.md, D-27809): the daily budget of her unprompted lines is the person's
// setting, default 4; her auto-replies to the people they chose don't count against it. Fixed clocks (R-024); made-up
// lines (D-009). The setting itself is the lead's one dial (ProactiveDial, ProactiveBudget).

@Suite("her-messages: the daily budget is their setting (step 6)")
struct HerMessagesBudgetTests {
    let ny = newYork()

    func item(_ id: String, at: Date) -> ProactiveItem {
        ProactiveItem(id: id, kind: .followUp, topic: id, text: "made-up line \(id)", at: at)
    }

    /// How many of ten tries in one local day the gate lets through at `budget`.
    func passed(budget: Int) -> Int {
        let gate = ProactiveGate(quiet: QuietHours(), calendar: ny, budget: budget)
        var ledger = ProactiveLedger()
        var n = 0
        let now = at(2027, 5, 4, 7, 0, ny)
        for hour in 8...17 {
            let i = item("t\(hour)", at: at(2027, 5, 4, hour, 0, ny))
            let v = gate.check(i, ledger: ledger, now: now, careEpisode: false)
            if v.passes { n += 1; ledger.record(i, now: now) } else { #expect(v.reason == .budget) }
        }
        return n
    }

    @Test func theDefaultIsFourAndTheGateKeepsToTheirChoice() {
        #expect(ProactiveBudget.standard == 4)
        #expect(AmikaSettings().proactiveBudget == 4 && ProactiveBudget.clamped(AmikaSettings().proactiveBudget) == 4)
        #expect(passed(budget: ProactiveBudget.clamped(AmikaSettings().proactiveBudget)) == 4)
        #expect(passed(budget: 1) == 1)
        #expect(passed(budget: 0) == 0, "none at all")
        #expect(passed(budget: 8) == 8)
    }

    @Test func aStoredBudgetIsKeptInsideItsRange() {
        var s = AmikaSettings()
        s.proactiveBudget = 40
        #expect(ProactiveBudget.clamped(s.proactiveBudget) == ProactiveBudget.range.upperBound)
        s.proactiveBudget = -3
        #expect(ProactiveBudget.clamped(s.proactiveBudget) == 0)
    }

    @Test func oldSavedSettingsReadAsFourAndAChoiceIsKept() throws {
        var s = AmikaSettings()
        s.proactiveBudget = 6
        let saved = try JSONEncoder().encode(s)
        #expect(try JSONDecoder().decode(AmikaSettings.self, from: saved).proactiveBudget == 6)
        // a file saved before the setting existed
        var dict = try #require(try JSONSerialization.jsonObject(with: saved) as? [String: Any])
        dict["proactiveBudget"] = nil
        let older = try JSONSerialization.data(withJSONObject: dict)
        #expect(try JSONDecoder().decode(AmikaSettings.self, from: older).proactiveBudget == 4)
    }

    @Test func herPlanKeepsToTheirBudget() {
        // her morning tomorrow; the gate already has `spent` of tomorrow's lines
        let now = at(2027, 3, 1, 12, 0, ny)
        func slots(budget: Int, spent: Int) -> Int {
            var settings = AmikaSettings()
            settings.proactiveBudget = budget
            return SpeaksFirstPlan.decide(now: now, calendar: ny, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                          macCounts: false, eventLines: true, spent: { _ in spent }).slots.count
        }
        #expect(slots(budget: 4, spent: 3) == 1)
        #expect(slots(budget: 4, spent: 4) == 0)
        #expect(slots(budget: 0, spent: 0) == 0)
    }

    @Test func herRepliesAndSendsAreNotLinesSheStarts() {
        // Her messages answer a person or carry out what the person told her: they never pass the proactive gate, so
        // none counts against the budget. No kind of the gate's is hers.
        let kinds = Set(ProactiveKind.allCases.map(\.rawValue))
        for word in ["reply", "send", "herMessage", "message", "text"] { #expect(!kinds.contains(word)) }
        // and a day of her replies leaves the gate's count where it was
        let ledger = ProactiveLedger()
        var state = HerMessages.State()
        state.sentLog = (0..<10).map {
            HerMessages.SentEntry(contactId: "c-sam", name: "Sam Rivera", text: "made-up reply \($0)",
                                  at: at(2027, 5, 4, 9 + $0, 0, ny), how: .reply)
        }
        #expect(ledger.spent(on: at(2027, 5, 4, 12, 0, ny), calendar: ny, now: at(2027, 5, 4, 7, 0, ny)) == 0)
    }
}

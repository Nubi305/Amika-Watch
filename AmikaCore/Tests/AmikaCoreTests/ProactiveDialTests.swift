import Foundation
import Testing
@testable import AmikaCore

/// One dial for how forward she is (steal sweep #9; D-27809): Quiet, Balanced (the default, 4 a day) or Proactive sets
/// the proactive gate's one budget and its topic cooldown, which the speaks-first plan follows. Care still holds
/// every line but the fixed check-in, whatever the dial says (R-2200). Made-up dates only (R-024).
@Suite struct ProactiveDialTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York") ?? .current
        return c
    }()

    func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2027, month: 3, day: day, hour: hour, minute: minute)) ?? Date(timeIntervalSince1970: 0)
    }

    func item(_ id: String, topic: String, at date: Date, kind: ProactiveKind = .followUp) -> ProactiveItem {
        ProactiveItem(id: id, kind: kind, topic: topic, text: "Line \(id) about \(topic).", at: date, recurring: false, need: .low)
    }

    @Test func balancedIsTheDefaultAtFourADayWithinTheDecisionsRange() {
        #expect(AmikaSettings().proactiveDial == .balanced)
        #expect(ProactiveDial.balanced.budget == 4)
        #expect(ProactiveDial.allCases.map(\.budget) == [2, 4, 8])
        #expect(ProactiveDial.allCases.allSatisfy { (0...12).contains($0.budget) })
        #expect(ProactiveDial.quiet.cooldown > ProactiveDial.balanced.cooldown)
        #expect(ProactiveDial.balanced.cooldown > ProactiveDial.proactive.cooldown)
        #expect(ProactiveDial.balanced.cooldown == ProactiveGate.cooldown)
    }

    @Test func oldSavedSettingsDecodeToBalancedAndTheDialRoundTrips() throws {
        // Settings saved before the dial: everything but the dial's key.
        var saved = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(AmikaSettings())) as? [String: Any])
        #expect(saved.removeValue(forKey: "proactiveDial") != nil)
        let old = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: saved))
        #expect(old.proactiveDial == .balanced)
        var s = AmikaSettings()
        s.proactiveDial = .proactive
        let back = try JSONDecoder().decode(AmikaSettings.self, from: JSONEncoder().encode(s))
        #expect(back.proactiveDial == .proactive)
    }

    @Test func theGatesBudgetIsTheDials() {
        for dial in ProactiveDial.allCases {
            let gate = ProactiveGate(quiet: QuietHours(), calendar: cal, dial: dial)
            let now = at(1, 7)
            func spent(_ n: Int) -> ProactiveLedger {
                var ledger = ProactiveLedger()
                for i in 0..<n {
                    let it = item("x\(i)", topic: "t\(i)", at: at(1, 9 + i))
                    ledger.reserve(it, now: now)
                    ledger.commit(it.id)
                }
                return ledger
            }
            let one = item("more", topic: "new", at: at(1, 21))
            #expect(gate.check(one, ledger: spent(dial.budget), now: now, careEpisode: false).reason == .budget, "\(dial)")
            #expect(gate.check(one, ledger: spent(dial.budget - 1), now: now, careEpisode: false).passes, "\(dial)")
        }
    }

    @Test func theTopicCooldownIsTheDials() {
        for dial in ProactiveDial.allCases {
            let gate = ProactiveGate(quiet: QuietHours(), calendar: cal, dial: dial)
            var ledger = ProactiveLedger()
            let first = item("a", topic: "trip", at: at(2, 9))
            ledger.reserve(first, now: at(2, 8))
            ledger.commit("a")
            let soon = item("b", topic: "trip", at: at(2, 9).addingTimeInterval(dial.cooldown - 60))
            let later = item("c", topic: "trip", at: at(2, 9).addingTimeInterval(dial.cooldown + 60))
            #expect(gate.check(soon, ledger: ledger, now: at(2, 8), careEpisode: false).reason == .cooldown, "\(dial)")
            #expect(gate.check(later, ledger: ledger, now: at(2, 8), careEpisode: false).passes, "\(dial)")
        }
    }

    @Test func careHoldsEveryLineButTheCheckInWhateverTheDial() {
        for dial in ProactiveDial.allCases {
            let gate = ProactiveGate(quiet: QuietHours(), calendar: cal, dial: dial)
            #expect(gate.check(item("m", topic: "m", at: at(3, 9), kind: .morning), ledger: ProactiveLedger(), now: at(3, 8),
                               careEpisode: true).reason == .careEpisode)
            #expect(gate.check(item("c", topic: "c", at: at(3, 9), kind: .checkIn), ledger: ProactiveLedger(), now: at(3, 8),
                               careEpisode: true).passes)
        }
    }

    @Test func theSpeaksFirstPlanFollowsTheDial() {
        let now = at(1, 12)
        for dial in ProactiveDial.allCases {
            var settings = AmikaSettings()
            settings.proactiveDial = dial
            settings.proactiveBudget = dial.budget   // as Settings' dial sets it (dialPreset)
            #expect(SpeaksFirstPlan.dailyCap(settings) == dial.budget)
            let decide = { (spent: Int) in
                SpeaksFirstPlan.decide(now: now, calendar: self.cal, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                       macCounts: false, eventLines: true, spent: { _ in spent })
            }
            #expect(decide(dial.budget).slots.isEmpty, "\(dial): the day is full")
            #expect(decide(dial.budget - 1).slots.map(\.kind) == [.morning], "\(dial): one place left")
        }
    }

    @Test func theBudgetIsAnyCountFromZeroToTwelveDefaultFour() {
        // Review-64 (D-27809): not only the presets' 2, 4 and 8.
        #expect(AmikaSettings().proactiveBudget == 4)
        #expect(ProactiveBudget.range == 0...12)
        #expect(ProactiveBudget.clamped(-3) == 0 && ProactiveBudget.clamped(40) == 12 && ProactiveBudget.clamped(7) == 7)
        // Old saved settings (no budget key) decode as 4.
        var saved = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(AmikaSettings())) as? [String: Any]
        #expect(saved?.removeValue(forKey: "proactiveBudget") != nil)
        let old = saved.flatMap { try? JSONSerialization.data(withJSONObject: $0) }
            .flatMap { try? JSONDecoder().decode(AmikaSettings.self, from: $0) }
        #expect(old?.proactiveBudget == 4)
        let now = at(1, 7)
        for count in [0, 1, 3, 5, 7, 12, 30] {
            var settings = AmikaSettings()
            settings.proactiveBudget = count
            let cap = ProactiveBudget.clamped(count)
            #expect(SpeaksFirstPlan.dailyCap(settings) == cap, "\(count)")
            let gate = ProactiveGate(quiet: QuietHours(), calendar: cal, settings: settings)
            var ledger = ProactiveLedger()
            for i in 0..<cap {
                let it = item("x\(i)", topic: "t\(i)", at: at(1, 8).addingTimeInterval(Double(i) * 600))
                ledger.reserve(it, now: now)
                ledger.commit(it.id)
            }
            let one = item("more", topic: "new", at: at(1, 21))
            #expect(gate.check(one, ledger: ledger, now: now, careEpisode: false).reason == .budget, "\(count): full")
            #expect(ProactiveBudget.line(count).contains(cap == 0 ? "never" : cap == 1 ? "once" : "\(cap) times"))
        }
        // 0 still lets the fixed check-in through.
        var none = AmikaSettings()
        none.proactiveBudget = 0
        let gate = ProactiveGate(quiet: QuietHours(), calendar: cal, settings: none)
        #expect(gate.check(item("c", topic: "c", at: at(3, 9), kind: .checkIn), ledger: ProactiveLedger(), now: at(3, 8),
                           careEpisode: true).passes)
    }
}

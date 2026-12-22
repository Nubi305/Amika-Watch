import Foundation
import Testing
@testable import AmikaCore

@Suite("her-sense: the person's daily number, 0 to 12 (D-27809)")
struct ProactiveBudgetRangeTests {
    @Test func zeroMeansNoLineOfHers() {
        var s = AmikaSettings()
        s.proactiveBudget = 0
        let cal = newYork()
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 15, 0), calendar: cal, settings: s, ledger: SpeaksFirstLedger(),
                                       thread: SpeaksFirstThread(key: "k", text: "I have an exam on Tuesday"), macCounts: false,
                                       afterFlag: .checkIn, eventDays: ["2026-12-08"])
        #expect(d.slots.isEmpty)
    }

    /// R-27805: the check-in after a hard moment is outside the daily number: it comes with the number at 0, and on a
    /// day already full, and it takes no place of that day.
    @Test func theCheckInComesAtZeroAndOnAFullDay() throws {
        let cal = newYork(), flagged = at(2026, 12, 7, 20, 0), now = at(2026, 12, 7, 21, 0)
        for budget in [0, 1] {
            var s = AmikaSettings()
            s.proactiveBudget = budget
            var ledger = SpeaksFirstLedger()
            ledger.turnEnded(.flagged, at: flagged, calendar: cal)
            let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: s, ledger: ledger, thread: nil, macCounts: false,
                                           afterFlag: .checkIn, spent: { _ in 12 })
            let slot = try #require(d.slots.first, "budget \(budget): the check-in is planned")
            #expect(d.slots.count == 1 && slot.kind == .checkIn && cal.isDate(slot.fireDate, inSameDayAs: at(2026, 12, 8, 9, 0)))
            ledger.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: true), now: now, calendar: cal)
            #expect(ledger.hersOn(slot.fireDate, calendar: cal) == 0)
            let gate = ProactiveGate(quiet: s.quietHours, calendar: cal, settings: s)
            let item = ProactiveItem.speaksFirst(slot, text: "Thinking of you.")
            guard case .pass = gate.check(item, ledger: ProactiveLedger(), now: now, careEpisode: true).decision else {
                Issue.record("the gate held the check-in at budget \(budget)"); return
            }
        }
        #expect(!ProactiveKind.checkIn.counted)
    }

    /// Her own lines are on by default, and each still passes the one gate: nothing in a care episode, nothing in quiet
    /// hours, her voice waits on a call and in the car (the card only), and each uses one of the day's places.
    @Test func herDefaultLinesPassTheOneGate() throws {
        #expect(SpeaksFirstPlan.eventLinesDefault)
        let cal = newYork(), now = at(2026, 12, 7, 15, 0), settings = AmikaSettings()
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: SpeaksFirstLedger(),
                                       thread: SpeaksFirstThread(key: "k", text: "I have an exam on Tuesday"), macCounts: false,
                                       afterFlag: .checkIn, eventDays: ["2026-12-08"])
        #expect(!d.slots.isEmpty)
        let gate = ProactiveGate(quiet: settings.quietHours, calendar: cal, settings: settings)
        for slot in d.slots {
            let line = ProactiveItem.speaksFirst(slot, text: "Good luck on your exam.")
            #expect(line.kind.counted)
            #expect(!gate.quiet.contains(slot.fireDate, calendar: cal))
            func check(_ item: ProactiveItem, care: Bool = false, _ presence: ProactivePresence = .free,
                       _ ledger: ProactiveLedger = ProactiveLedger()) -> ProactiveVerdict {
                gate.check(item, ledger: ledger, now: now, careEpisode: care, presence: presence)
            }
            func spoken(_ presence: ProactivePresence) -> Bool? {
                if case .pass(_, _, let voice) = check(line, presence).decision { return voice } else { return nil }
            }
            #expect(spoken(.free) == true)
            #expect(spoken(ProactivePresence(onCall: true)) == false)
            #expect(spoken(ProactivePresence(carPlay: true)) == false)
            #expect(check(line, care: true).reason == .careEpisode)
            var late = line
            late.at = at(2026, 12, 8, 23, 30)
            #expect(check(late).reason == .quietHours)
            // four other lines that day, of any kind she starts: the day is full
            var full = ProactiveLedger()
            for (i, kind) in [ProactiveKind.asked, .howItWent, .birthday, .herNote].enumerated() {
                full.record(ProactiveItem(id: "x\(i)", kind: kind, topic: "t\(i)", text: "Line \(i)",
                                          at: slot.fireDate.addingTimeInterval(Double(i + 1) * 3600)), now: now)
            }
            #expect(check(line, .free, full).reason == .budget)
        }
    }
}

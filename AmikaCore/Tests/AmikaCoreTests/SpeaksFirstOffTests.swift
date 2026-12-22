import Foundation
import Testing
@testable import AmikaCore

// Her lines about a thing of theirs are ON by default (docs/briefs/her-sense.md part 2, which replaces F-rules-01's
// ruling after round 7). The person's one control is the daily number (0 to 12); no second switch on any screen. With
// the path off (phone-eval, `eventLines: false`) only the one fixed check-in after a flagged turn is booked. These
// tests fail if the default flips or a switch comes back. Every clock is fixed; all text is made up.

@Suite("speaks-first: her event lines are on by default (her-sense), and what off means")
struct SpeaksFirstOffTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00, morning on

    @Test func theDefaultIsOnAndFlippingItNeedsANewRuling() {
        // the guard: change this only with a new ruling, and say so in KNOWN_ISSUES
        #expect(SpeaksFirstPlan.eventLinesDefault == true)
    }

    /// A week, every 30 minutes, with a due thread and a dated thing on every day of it: the plan as the app calls it
    /// (no `eventLines` given) books her lines, within the day's number and never in quiet hours; with them off, none.
    @Test func aWeekOfStatesBooksHerLinesInsideTheNumberAndOutsideQuietHours() {
        let thread = SpeaksFirstThread(key: "interview", text: "they have a job interview on thursday")
        let start = at(2026, 12, 7, 0, 0, cal)
        let days = (7...14).compactMap { MemoryDay(year: 2026, month: 12, day: $0)?.iso }
        let ledger = SpeaksFirstLedger()
        var booked = 0, off = 0, states = 0
        for step in 0..<(7 * 48) {
            let now = start.addingTimeInterval(Double(step) * 1800)
            let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: ledger, thread: thread,
                                           macCounts: false, afterFlag: .checkIn, eventDays: days)
            states += 1
            booked += d.slots.count
            for (_, slots) in Dictionary(grouping: d.slots, by: { cal.startOfDay(for: $0.fireDate) }) { #expect(slots.count <= SpeaksFirstPlan.dailyCap(settings)) }
            for slot in d.slots { #expect(!settings.quietHours.contains(slot.fireDate, calendar: cal), "\(slot.fireDate)") }
            off += SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: ledger, thread: thread,
                                          macCounts: false, eventLines: false, afterFlag: .checkIn, eventDays: days).slots.count
        }
        #expect(states == 336)
        #expect(booked > 0 && off == 0)
    }

    @Test func aLineAnEarlierBuildBookedIsTakenBackButTheCheckInIsKept() {
        var ledger = SpeaksFirstLedger()
        let now = at(2026, 12, 7, 15, 0, cal)
        let morning = at(2026, 12, 8, 7, 10, cal)
        ledger.book(SpeaksFirstBooking(identifier: SpeaksFirstPlan.identifier(.morning, on: morning, calendar: cal),
                                       kind: .morning, fireDate: morning, hers: true, text: "How did your exam go?"), now: now)
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: ledger, thread: nil, macCounts: false, eventLines: false)
        #expect(!d.cancelPending && d.slots.isEmpty && d.reason == "event lines off")
        #expect(d.cancel == [SpeaksFirstPlan.identifier(.morning, on: morning, calendar: cal)])
        ledger.cancelPending(at: now, keepingCheckIn: true)
        #expect(ledger.pending(at: now).isEmpty)
    }

    @Test func theCheckInAfterAFlaggedTurnStillComesWithTheDefault() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20, cal))
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 15, 30, cal), calendar: cal, settings: settings, ledger: ledger,
                                       thread: nil, macCounts: false, afterFlag: .checkIn)
        #expect(d.slots.map(\.kind) == [.checkIn])
        #expect(d.slots.first?.fireDate == at(2026, 12, 8, 7, 10, cal))
    }

    @Test func theFooterSaysSheMayBringThingsUpAndHowToStopHer() {
        #expect(SpeaksFirstPlan.footer.contains("may bring up things you told her") && SpeaksFirstPlan.footer.contains("to 0"))
        #expect(SpeaksFirstPlan.footer.contains("check-in") && !SpeaksFirstPlan.footer.contains("doesn't bring up"))
    }

    /// No screen has a switch for her event lines: the app's sources hold neither the old toggle nor a way to turn
    /// them on (only AmikaCore and phone-eval's op name `eventLines`).
    @Test func noScreenHasASwitchForThem() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        var read = 0
        for dir in ["AmikaPhone", "AmikaWatch"] {
            let base = root.appendingPathComponent(dir)
            guard let walk = FileManager.default.enumerator(at: base, includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in walk where url.pathExtension == "swift" {
                let text = try String(contentsOf: url, encoding: .utf8)
                read += 1
                for banned in ["speaksFirstFollowUpsToggle", "She asks how things went", "eventLines:", "eventLinesDefault",
                               "amika.speaksFirst.followUps"] {
                    #expect(!text.contains(banned), "\(url.lastPathComponent) holds \(banned)")
                }
            }
        }
        #expect(read > 20)
    }
}

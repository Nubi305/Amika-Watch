import Foundation
import Testing
@testable import AmikaCore

// The lead's ruling after round 7 (F-rules-01): reading the person's events from free talk and speaking first about
// them is closed. Her lines about a thing of theirs are OFF by default with no switch on any screen; the plumbing
// stays (the lock-screen switch, the route, the ledger) and so does the one fixed check-in after a flagged turn
// (R-2200, D-443). These tests fail if the default flips or a switch comes back. Every clock is fixed; all text is
// made up.

@Suite("speaks-first: her event lines are off by default (F-rules-01)")
struct SpeaksFirstOffTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00, morning on

    @Test func theDefaultIsOffAndFlippingItNeedsANewRuling() {
        // the guard: change this only with a new ruling from the lead, and say so in KNOWN_ISSUES
        #expect(SpeaksFirstPlan.eventLinesDefault == false)
    }

    /// A week, every 30 minutes, with a due thread and a dated thing on every day of it: the plan as the app calls it
    /// (no `eventLines` given) books nothing.
    @Test func aWeekOfStatesBooksNoLineWithTheDefault() {
        let thread = SpeaksFirstThread(key: "interview", text: "they have a job interview on thursday")
        let start = at(2026, 12, 7, 0, 0, cal)
        let days = (7...14).compactMap { MemoryDay(year: 2026, month: 12, day: $0)?.iso }
        var ledger = SpeaksFirstLedger()
        var booked = 0
        var states = 0
        for step in 0..<(7 * 48) {
            let now = start.addingTimeInterval(Double(step) * 1800)
            let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: ledger, thread: thread,
                                           macCounts: false, afterFlag: .checkIn, eventDays: days)
            states += 1
            booked += d.slots.count
            if d.cancelPending { ledger.cancelPending(at: now, keepingCheckIn: true) }
        }
        #expect(states == 336)
        #expect(booked == 0)
        // the same week with the closed path opened books her mornings: the test above is not vacuous
        let open = SpeaksFirstPlan.decide(now: start, calendar: cal, settings: settings, ledger: SpeaksFirstLedger(),
                                          thread: thread, macCounts: false, eventLines: true, afterFlag: .checkIn, eventDays: days)
        #expect(!open.slots.isEmpty)
    }

    @Test func aLineAnEarlierBuildBookedIsTakenBackButTheCheckInIsKept() {
        var ledger = SpeaksFirstLedger()
        let now = at(2026, 12, 7, 15, 0, cal)
        let morning = at(2026, 12, 8, 7, 10, cal)
        ledger.book(SpeaksFirstBooking(identifier: SpeaksFirstPlan.identifier(.morning, on: morning, calendar: cal),
                                       kind: .morning, fireDate: morning, hers: true, text: "How did your exam go?"), now: now)
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: ledger, thread: nil, macCounts: false)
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

    @Test func theFooterSaysSheDoesNotBringThingsUp() {
        #expect(SpeaksFirstPlan.footer.contains("doesn't bring up things you told her"))
        #expect(SpeaksFirstPlan.footer.contains("check-in") && !SpeaksFirstPlan.footer.contains("about something you told her"))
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

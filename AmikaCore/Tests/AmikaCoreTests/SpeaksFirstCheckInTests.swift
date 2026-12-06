import Foundation
import Testing
@testable import AmikaCore

// crisis-reach's rule (the lead: its answer is the rule), point 3: after a flagged turn she may say one fixed,
// non-generated check-in, at most once per flagged episode: the person's morning slot, never in quiet hours, at least
// 8 hours after the flagged turn; not if the person has talked to her since, not with her written-ahead lines off.
// Point 5: the hold lasts until a turn read in full and clear; Delete All clears it. All text here is made up.

@Suite("speaks-first: one fixed check-in after a flagged turn")
struct SpeaksFirstCheckInTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00, morning on

    func decide(_ ledger: SpeaksFirstLedger, now: Date, settings: AmikaSettings? = nil, macCounts: Bool = false) -> SpeaksFirstDecision {
        SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings ?? self.settings, ledger: ledger, thread: nil,
                               macCounts: macCounts, afterFlag: .checkIn)
    }

    /// As the app: the plan's cancel, then each slot booked.
    func run(_ ledger: inout SpeaksFirstLedger, now: Date, settings: AmikaSettings? = nil) -> SpeaksFirstDecision {
        let d = decide(ledger, now: now, settings: settings)
        if d.cancelPending { ledger.cancelPending(at: now, keepingCheckIn: true) }
        for slot in d.slots {
            ledger.book(SpeaksFirstBooking(identifier: slot.identifier, kind: slot.kind, fireDate: slot.fireDate, hers: false,
                                           text: SpeaksFirstCheckIn.text), now: now)
        }
        return d
    }

    @Test func theWordsAreFixedAndHoldNothingOfTheTurn() {
        #expect(SpeaksFirstCheckIn.text == "Thinking of you. I'm here whenever you want to talk.")
        #expect(SpeaksFirstCheckIn.minimumGap == 8 * 3600)
    }

    @Test func itComesTheNextMorningAtLeastEightHoursAfter() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        let d = run(&ledger, now: at(2026, 12, 7, 15, 30))
        #expect(d.cancelPending)
        #expect(d.slots.map(\.kind) == [.checkIn])
        #expect(d.slots.first?.fireDate == at(2026, 12, 8, 7, 10))  // her morning slot, after quiet hours
        #expect(!settings.quietHours.contains(d.slots[0].fireDate, calendar: cal))
    }

    @Test func aMorningUnderEightHoursAwayMovesToTheMorningAfter() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 8, 1, 0))  // the next slot, 07:10, is 6 h 10 min away
        let d = run(&ledger, now: at(2026, 12, 8, 1, 5))
        #expect(d.slots.map(\.fireDate) == [at(2026, 12, 9, 7, 10)])
    }

    @Test func onceAFlaggedEpisode() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        _ = run(&ledger, now: at(2026, 12, 7, 15, 30))
        // Later runs keep it and book no second one.
        let again = run(&ledger, now: at(2026, 12, 7, 21, 0))
        #expect(again.slots.isEmpty)
        #expect(ledger.pending(at: at(2026, 12, 7, 21, 0)).map(\.kind) == [.checkIn])
        // After it rang, the hold still on: no second check-in, the morning after or ever, in this episode.
        #expect(run(&ledger, now: at(2026, 12, 8, 9, 0)).slots.isEmpty)
        #expect(run(&ledger, now: at(2026, 12, 9, 9, 0)).slots.isEmpty)
        // A turn read in full and clear ends the episode; a new flag starts another, which may have its own.
        ledger.turnEnded(.clear, at: at(2026, 12, 9, 12, 0))
        ledger.turnEnded(.flagged, at: at(2026, 12, 10, 12, 0))
        #expect(run(&ledger, now: at(2026, 12, 10, 12, 5)).slots.map(\.kind) == [.checkIn])
    }

    @Test func notIfTheyTalkedToHerSince() throws {
        // Talked before it was booked: none is booked.
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        ledger.turnEnded(.unread, at: at(2026, 12, 7, 15, 25))  // a turn, however it was read
        #expect(ledger.careHold)
        #expect(run(&ledger, now: at(2026, 12, 7, 15, 30)).slots.isEmpty)
        // Talked after it was booked: the booked one goes (its request too), and none comes back.
        let center = FakeCenter()
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        book.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        let d = decide(book.ledger, now: at(2026, 12, 7, 15, 30))
        let slot = try #require(d.slots.first)
        book.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .checkIn, fireDate: slot.fireDate, hers: false,
                                     text: SpeaksFirstCheckIn.text), now: at(2026, 12, 7, 15, 30))
        center.pending[slot.identifier] = SpeaksFirstCheckIn.text
        book.turnEnded(.unread, at: at(2026, 12, 7, 18, 0))
        #expect(book.ledger.pending(at: at(2026, 12, 7, 18, 0)).isEmpty)
        #expect(center.pending[slot.identifier] == nil)
        #expect(decide(book.ledger, now: at(2026, 12, 7, 18, 5)).slots.isEmpty)
    }

    @Test func notWithHerLinesOffOrTheMacCounting() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        var off = settings
        off.momentMorning = false
        #expect(decide(ledger, now: at(2026, 12, 7, 15, 30), settings: off).slots.isEmpty)
        #expect(decide(ledger, now: at(2026, 12, 7, 15, 30), macCounts: true).slots.isEmpty)
    }

    @Test func nothingElseOfHersWhileTheHoldIsOn() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        for day in 0..<4 {
            let d = run(&ledger, now: at(2026, 12, 7 + day, 20, 0))
            #expect(d.slots.allSatisfy { $0.kind == .checkIn })
        }
        #expect(ledger.bookings.map(\.kind) == [.checkIn])
    }

    @Test func deleteAllClearsTheHold() {
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        book.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        #expect(book.ledger.careHold)
        book.forgetAll()
        #expect(!book.ledger.careHold)
    }
}

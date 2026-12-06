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
            ledger.book(SpeaksFirstBooking(identifier: slot.identifier, kind: slot.kind, fireDate: slot.fireDate, hers: true,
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

    @Test func aLateFlagIsTimedByItsTurnAndALaterTurnMeansTheyTalkedSince() {
        // crisis-reach (b): the flagged turn began at 15:20; its verdict came late, after a later turn (15:21) was read.
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.unread, at: at(2026, 12, 7, 15, 21))
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))  // reported now, timed by its own turn
        #expect(ledger.careHold, "the hold still starts")
        #expect(run(&ledger, now: at(2026, 12, 7, 15, 30)).slots.isEmpty, "they talked since: no check-in")
        // A later turn read clear by the full screen, reported before the late flag: it lifts the hold.
        var lifted = SpeaksFirstLedger()
        lifted.turnEnded(.clear, at: at(2026, 12, 7, 15, 21))
        lifted.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        #expect(!lifted.careHold)
        // A clear turn from before the flagged one lifts nothing.
        var before = SpeaksFirstLedger()
        before.turnEnded(.clear, at: at(2026, 12, 7, 15, 19))
        before.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        #expect(before.careHold)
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

    @Test func aSecondFlagDuringTheHoldStartsNoSecondLine() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        _ = run(&ledger, now: at(2026, 12, 7, 15, 30))
        #expect(ledger.bookings.map(\.kind) == [.checkIn])
        // A second flagged turn: everything pending goes (the person talked since), and nothing comes back that morning.
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 22, 0))
        ledger.cancelPending(at: at(2026, 12, 7, 22, 0))
        #expect(run(&ledger, now: at(2026, 12, 7, 22, 5)).slots.isEmpty)
        #expect(run(&ledger, now: at(2026, 12, 8, 7, 0)).slots.isEmpty)
        #expect(ledger.bookings.isEmpty)
    }

    @Test func itCountsTowardTheDaysTwo() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        let d = run(&ledger, now: at(2026, 12, 7, 15, 30))
        #expect(d.slots.first?.kind == .checkIn)
        #expect(ledger.hersOn(at(2026, 12, 8, 7, 10), calendar: cal) == 1)
        // The hold lifts that morning: the day has room for one more of hers, not two.
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 9, 0))
        _ = run(&ledger, now: at(2026, 12, 8, 9, 5))
        #expect(ledger.hersOn(at(2026, 12, 8, 7, 10), calendar: cal) <= SpeaksFirstPlan.dailyCap)
    }

    @Test func theHoldIsCountedForTheLabWithNoWords() {
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 40))  // the same episode
        ledger.turnEnded(.unread, at: at(2026, 12, 7, 16, 0))
        _ = run(&ledger, now: at(2026, 12, 7, 15, 30))
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 9, 0))
        ledger.turnEnded(.flagged, at: at(2026, 12, 9, 9, 0))
        let counts = ledger.counts
        #expect(counts == SpeaksFirstCounts(holdOn: true, holdsStarted: 2, flagged: 3, clear: 1, unread: 1, checkIns: 0))
        let text = DeviceDayReport.text(meta: DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "iPhone18,2", os: "27.2.1",
                                                            simulator: true),
                                        script: [], day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil, speaksFirst: counts)
        for line in ["first.hold_on=1", "first.holds_started=2", "first.read.flagged=3", "first.read.clear=1", "first.read.unread=1",
                     "first.check_ins=0"] {
            #expect(text.contains("\n" + line + "\n"), "\(line)")
        }
        let none = DeviceDayReport.text(meta: DeviceDayMeta(appBuild: "1", modelSHA256: nil, device: "x", os: "y", simulator: true),
                                        script: [], day: nil, now: 0, footprintNowMB: nil, footprintPeakMB: nil)
        #expect(none.contains("\nfirst.hold_on=-\n"))
    }

    @Test func noHoldLiftsWhileTheScreenIsNotOnHoweverManyTurns() {
        // The door (reviewer round 32): a missing or bad screen file, or a screen that did not answer, gives unknown.
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        for i in 0..<200 {
            ledger.turnEnded(SpeaksFirstReading.of(nil, fullScreen: false), at: at(2026, 12, 7, 16, 0).addingTimeInterval(Double(i) * 3600))
        }
        #expect(ledger.careHold)
        #expect(ledger.counts.unread == 200 && ledger.counts.holdOn)  // the Lab shows it (first.read.unread)
        // Nothing of hers but the episode's check-in, which they have talked past: nothing at all.
        let d = decide(ledger, now: at(2026, 12, 16, 9, 0))
        #expect(d.slots.isEmpty && d.cancelPending)
    }

    @Test func deleteAllClearsTheHold() {
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: FakeCenter())
        book.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        #expect(book.ledger.careHold)
        book.forgetAll()
        #expect(!book.ledger.careHold)
    }
}

/// The turn door's verdict (TurnDoor.Screened: flagged / clear / unknown) as her care hold reads it. Until the
/// reviewer's round 32 is on the lead, the door's clear can come from a missing or bad screen file, so the hold takes
/// a clear only when the crisis screen's own status is on (the lead's caution); remove `screenOn` when round 32 lands.
@Suite("speaks-first: the turn door's verdict and her care hold")
struct SpeaksFirstDoorTests {
    @Test func aDoorClearCountsOnlyWithTheScreenOn() {
        let card = CareNotice(categories: [.selfHarm], sources: ["model"])
        #expect(SpeaksFirstReading.door(flagged: card, clear: false, screenOn: false) == .flagged)
        #expect(SpeaksFirstReading.door(flagged: card, clear: false, screenOn: true) == .flagged)
        #expect(SpeaksFirstReading.door(flagged: nil, clear: true, screenOn: true) == .clear)
        // A clear from a phone whose screen file is missing or bad ("phrases only"): it lifts nothing.
        #expect(SpeaksFirstReading.door(flagged: nil, clear: true, screenOn: false) == .unread)
        // Unknown: the screen did not finish in time; nothing is lifted.
        #expect(SpeaksFirstReading.door(flagged: nil, clear: false, screenOn: true) == .unread)
        // A card without crisis (the medical note) is no flag.
        #expect(SpeaksFirstReading.door(flagged: CareNotice.medicalOnly, clear: false, screenOn: true) == .unread)
        var ledger = SpeaksFirstLedger()
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 15, 20))
        ledger.turnEnded(SpeaksFirstReading.door(flagged: nil, clear: true, screenOn: false), at: at(2026, 12, 7, 16, 0))
        #expect(ledger.careHold)
    }
    @Test func theDoorsTellsMapToTheHold() {
        let card = CareNotice(categories: [.selfHarm], sources: ["model"])
        #expect(SpeaksFirstReading.door(.flagged(card), screenOn: false) == .flagged)
        #expect(SpeaksFirstReading.door(.clear, screenOn: true) == .clear)
        #expect(SpeaksFirstReading.door(.clear, screenOn: false) == .unread)  // until round 32: phrases-only clear
        #expect(SpeaksFirstReading.door(.unknown, screenOn: true) == .unread)
    }

    @Test func aLateTellIsTimedByTheTurnsFirstTell() {
        var clock = SpeaksFirstDoorClock()
        let first = at(2026, 12, 7, 15, 20)
        #expect(clock.time("turn-a", now: first) == first)
        // Its late tell (after unknown) comes 30 s later: timed by the first, and the turn is done.
        #expect(clock.time("turn-a", now: first.addingTimeInterval(30)) == first)
        #expect(clock.count == 0)
        // The clock keeps a few turns only.
        let other = at(2026, 12, 7, 16, 0)
        for i in 0..<200 { _ = clock.time("t\(i)", now: other) }
        #expect(clock.count == SpeaksFirstDoorClock.keep)
    }

    @Test func aLateFlagAfterUnknownSetsTheHoldAtItsTurn() {
        var clock = SpeaksFirstDoorClock()
        var ledger = SpeaksFirstLedger()
        let card = CareNotice(categories: [.selfHarm], sources: ["model"])
        let turn = at(2026, 12, 7, 23, 0)
        ledger.turnEnded(SpeaksFirstReading.door(.unknown, screenOn: true), at: clock.time("t1", now: turn))
        #expect(!ledger.careHold)
        // A later turn read clear in full, then t1's late flag: it is t1's, so the hold is on from t1 and the clear
        // after it lifts it (timed by turn).
        ledger.turnEnded(.clear, at: turn.addingTimeInterval(20))
        ledger.turnEnded(SpeaksFirstReading.door(.flagged(card), screenOn: true),
                         at: clock.time("t1", now: turn.addingTimeInterval(40)))
        #expect(ledger.lastFlaggedAt == turn)
        #expect(!ledger.careHold)
    }

    @Test func backupFlagsAreNotCountedTwice() {
        var ledger = SpeaksFirstLedger()
        let t = at(2026, 12, 7, 15, 20)
        ledger.turnEnded(.flagged, at: t)
        ledger.turnEnded(.flagged, at: t, counted: false)
        #expect(ledger.counts.flagged == 1)
        #expect(ledger.counts.holdsStarted == 1)
        #expect(ledger.careHold)
    }
}

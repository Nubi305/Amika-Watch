import Foundation
import Testing
@testable import AmikaCore

// Follow-ups on request only: the delivery (the lead's ruling after round 7). phone-hands' reader reads the ask; these
// pin the slot, the frame, the book and the cancel. Every clock is fixed (New York; quiet hours 23:00-07:00, so her
// morning slot is 07:10); all text is made up.

@Suite("speaks-first: a follow-up they asked for (delivery)")
struct SpeaksFirstAskBackTests {
    let cal = newYork()
    /// The Quiet dial (ProactiveDial: a cap of 2 a day): these tests fill a day to its cap.
    let settings: AmikaSettings = { var s = AmikaSettings(); s.proactiveDial = .quiet; s.proactiveBudget = 2; return s }()

    func ask(_ when: SpeaksFirstAskBack.When, at asked: Date, thing: String = "how the interview went", id: String = "a1",
             threadDays: [String: String] = [:]) -> SpeaksFirstAskBack {
        SpeaksFirstAskBack(id: id, thing: thing, askedAt: asked, when: when, threadDays: threadDays)
    }

    func ring(_ when: SpeaksFirstAskBack.When, at asked: Date) -> Date? {
        SpeaksFirstAskBacks.ringAt(ask(when, at: asked), calendar: cal, settings: settings)
    }

    func thread(_ key: String, _ text: String, saidAt: Date, on: String? = nil, state: String = "open", settledAt: Date? = nil) -> MemoryThread {
        MemoryThread(key: key, text: text, saidAt: saidAt.timeIntervalSince1970, eventOn: on, state: state, askedAt: nil,
                     settledAt: settledAt?.timeIntervalSince1970)
    }

    // MARK: the frame

    @Test func theFrameQuotesTheirWordsUnchanged() {
        #expect(SpeaksFirstAskBacks.line("how the interview went") == "You asked me to check in: \"how the interview went\".")
        #expect(SpeaksFirstAskBacks.line("after my appointment") == "You asked me to check in: \"after my appointment\".")
        // every booked line holds their words string-equal inside the one frame
        for thing in ["how the move went", "if I called my sister back", "after my 3pm meeting", "Mum's results"] {
            let line = SpeaksFirstAskBacks.line(thing)
            #expect(line.hasPrefix("You asked me to check in: \"") && line.hasSuffix("\".") && line.contains("\"" + thing + "\""))
        }
    }

    // MARK: when it rings

    @Test func aClockTimeRingsThenAndAfterAddsTwoHours() {
        let asked = at(2026, 12, 7, 10, 0, cal)
        #expect(ring(.clock(day: "2026-12-08", time: ClockTime(hour: 17, minute: 0)), at: asked) == at(2026, 12, 8, 17, 0, cal))
        #expect(ring(.after(day: "2026-12-11", time: ClockTime(hour: 15, minute: 0)), at: asked) == at(2026, 12, 11, 17, 0, cal))
    }

    @Test func afterThatLandsInQuietHoursRingsHerNextMorning() {
        let asked = at(2026, 12, 7, 10, 0, cal)
        // a 10pm show + 2 h = midnight, in quiet hours: her morning slot after them
        #expect(ring(.after(day: "2026-12-08", time: ClockTime(hour: 22, minute: 0)), at: asked) == at(2026, 12, 9, 7, 10, cal))
        // a clock time inside quiet hours moves the same way
        #expect(ring(.clock(day: "2026-12-08", time: ClockTime(hour: 6, minute: 0)), at: asked) == at(2026, 12, 8, 7, 10, cal))
    }

    @Test func aDayOnlyRingsAtTenPastSixThatEvening() {
        let asked = at(2026, 12, 7, 10, 0, cal)
        #expect(ring(.day("2026-12-11"), at: asked) == at(2026, 12, 11, 18, 10, cal))
        #expect(ring(.day("2026-12-08"), at: asked) == at(2026, 12, 8, 18, 10, cal))
    }

    @Test func tonightRingsAtNineWhenAskedBeforeHalfPastEight() {
        #expect(ring(.tonight, at: at(2026, 12, 7, 20, 29, cal)) == at(2026, 12, 7, 21, 0, cal))
        #expect(ring(.tonight, at: at(2026, 12, 7, 9, 0, cal)) == at(2026, 12, 7, 21, 0, cal))
        #expect(ring(.tonight, at: at(2026, 12, 7, 20, 30, cal)) == at(2026, 12, 8, 7, 10, cal))
        #expect(ring(.tonight, at: at(2026, 12, 7, 22, 15, cal)) == at(2026, 12, 8, 7, 10, cal))
    }

    @Test func aTimeAlreadyPastRingsHerNextMorningAndTooFarIsNotBooked() {
        let asked = at(2026, 12, 7, 19, 0, cal)
        #expect(ring(.day("2026-12-07"), at: asked) == at(2026, 12, 8, 7, 10, cal))  // 18:10 today has passed
        #expect(ring(.day("2026-12-20"), at: asked) == nil)                            // past 8 days: not booked
        #expect(ring(.day("not a day"), at: asked) == at(2026, 12, 8, 7, 10, cal))     // unreadable from the reader: morning
    }

    // MARK: the plan

    @Test func theDefaultIsOffAndBooksNothing() {
        #expect(SpeaksFirstAskBacks.enabledDefault == false)
        var ledger = SpeaksFirstLedger()
        ledger.add(ask(.day("2026-12-08"), at: at(2026, 12, 7, 10, 0, cal)))
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 10, 1, cal), calendar: cal, settings: settings, ledger: ledger,
                                       thread: nil, macCounts: false, eventLines: false)
        #expect(d.slots.isEmpty)
    }

    @Test func onItBooksOneFixedLineEvenWithHerEventLinesOff() {
        var ledger = SpeaksFirstLedger()
        ledger.add(ask(.day("2026-12-08"), at: at(2026, 12, 7, 10, 0, cal)))
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 10, 1, cal), calendar: cal, settings: settings, ledger: ledger,
                                       thread: nil, macCounts: false, eventLines: false, asksOn: true)
        #expect(d.slots.map(\.kind) == [.asked])
        #expect(d.slots.first?.fireDate == at(2026, 12, 8, 18, 10, cal))
        #expect(d.slots.first?.fixed == "You asked me to check in: \"how the interview went\".")
        #expect(d.slots.first?.identifier == "amika-first-asked-a1")
        // booked once: the next plan does not book it again
        ledger.book(SpeaksFirstBooking(identifier: d.slots[0].identifier, kind: .asked, fireDate: d.slots[0].fireDate, hers: true,
                                       text: d.slots[0].fixed ?? ""), now: at(2026, 12, 7, 10, 1, cal))
        let again = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 11, 0, cal), calendar: cal, settings: settings, ledger: ledger,
                                           thread: nil, macCounts: false, eventLines: false, asksOn: true)
        #expect(again.slots.isEmpty && again.cancel.isEmpty)
    }

    @Test func aCareHoldHoldsItAndItComesBackWhenTheHoldLifts() {
        var ledger = SpeaksFirstLedger()
        ledger.add(ask(.day("2026-12-09"), at: at(2026, 12, 7, 10, 0, cal)))
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 12, 0, cal))
        let held = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 12, 5, cal), calendar: cal, settings: settings, ledger: ledger,
                                          thread: nil, macCounts: false, eventLines: false, afterFlag: .checkIn, asksOn: true)
        #expect(held.cancelPending && !held.slots.contains { $0.kind == .asked })
        // none was booked: their first turn after the due morning is her chance to ask, and their answer lifts it
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 9, 0, cal))
        ledger.askedThem(at: at(2026, 12, 8, 9, 1, cal), calendar: cal)
        let asked = SpeaksFirstPlan.decide(now: at(2026, 12, 8, 9, 2, cal), calendar: cal, settings: settings, ledger: ledger,
                                           thread: nil, macCounts: false, eventLines: false, asksOn: true)
        #expect(!asked.slots.contains { $0.kind == .asked }, "asked, not answered yet")
        ledger.turnEnded(.clear, at: at(2026, 12, 8, 9, 4, cal))
        let back = SpeaksFirstPlan.decide(now: at(2026, 12, 8, 9, 5, cal), calendar: cal, settings: settings, ledger: ledger,
                                          thread: nil, macCounts: false, eventLines: false, asksOn: true)
        #expect(back.slots.map(\.fireDate) == [at(2026, 12, 9, 18, 10, cal)])
    }

    @Test func aRingTimeThatPassedWhileHeldDropsTheAsk() {
        var ledger = SpeaksFirstLedger()
        ledger.add(ask(.day("2026-12-08"), at: at(2026, 12, 7, 10, 0, cal)))
        ledger.turnEnded(.flagged, at: at(2026, 12, 7, 12, 0, cal))
        ledger.turnEnded(.clear, at: at(2026, 12, 9, 9, 0, cal))
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 9, 9, 5, cal), calendar: cal, settings: settings, ledger: ledger,
                                       thread: nil, macCounts: false, eventLines: false, asksOn: true)
        #expect(d.slots.isEmpty && d.dropAsks == ["a1"])
    }

    @Test func anAskForSpaceHoldsIt() {
        var ledger = SpeaksFirstLedger()
        ledger.add(ask(.day("2026-12-09"), at: at(2026, 12, 7, 10, 0, cal)))
        ledger.turnEnded(.clear, at: at(2026, 12, 7, 11, 0, cal), asksSpace: true)
        let held = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 11, 5, cal), calendar: cal, settings: settings, ledger: ledger,
                                          thread: nil, macCounts: false, eventLines: false, asksOn: true)
        #expect(held.slots.isEmpty && held.dropAsks.isEmpty)
    }

    @Test func aMacThatCountsDropsEveryAsk() {
        var ledger = SpeaksFirstLedger()
        ledger.add(ask(.day("2026-12-09"), at: at(2026, 12, 7, 10, 0, cal)))
        ledger.add(ask(.tonight, at: at(2026, 12, 7, 10, 0, cal), id: "a2"))
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 10, 5, cal), calendar: cal, settings: settings, ledger: ledger,
                                       thread: nil, macCounts: true, asksOn: true)
        #expect(d.slots.isEmpty && d.dropAsks.sorted() == ["a1", "a2"])
        let gone = ledger.dropAsks(d.dropAsks, at: at(2026, 12, 7, 10, 5, cal))
        #expect(gone.isEmpty && (ledger.asks ?? []).isEmpty)
    }

    @Test func herOwnLineYieldsItsDayToAnAsk() {
        // the closed path opened, so a morning of hers is pending on the day two asks ring
        var ledger = SpeaksFirstLedger()
        let now = at(2026, 12, 7, 10, 0, cal)
        let morning = at(2026, 12, 8, 7, 10, cal)
        ledger.book(SpeaksFirstBooking(identifier: SpeaksFirstPlan.identifier(.morning, on: morning, calendar: cal), kind: .morning,
                                       fireDate: morning, hers: true), now: now)
        ledger.add(ask(.clock(day: "2026-12-08", time: ClockTime(hour: 12, minute: 0)), at: now, id: "a1"))
        ledger.add(ask(.day("2026-12-08"), at: now, thing: "how the dentist went", id: "a2"))
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: ledger, thread: nil, macCounts: false,
                                       eventLines: true, asksOn: true)
        #expect(d.slots.filter { $0.kind == .asked }.count == 2)
        #expect(d.cancel == [SpeaksFirstPlan.identifier(.morning, on: morning, calendar: cal)])
    }

    // MARK: what takes it back

    @Test func theStoreRecordingASettleOrAMoveAfterTheAskTakesItBack() {
        let asked = at(2026, 12, 7, 10, 0, cal)
        let a = ask(.day("2026-12-11"), at: asked, threadDays: ["t1": "2026-12-11"])
        let open = thread("t1", "job interview on friday", saidAt: at(2026, 12, 6, 9, 0, cal), on: "2026-12-11")
        #expect(SpeaksFirstAskBacks.undone(a, threads: [open]) == nil)  // it is still on: still rings
        var moved = open; moved.eventOn = "2026-12-14"
        #expect(SpeaksFirstAskBacks.undone(a, threads: [moved]) == "moved")
        var settled = open; settled.state = "settled"; settled.settledAt = at(2026, 12, 9, 8, 0, cal).timeIntervalSince1970
        #expect(SpeaksFirstAskBacks.undone(a, threads: [settled]) == "settled or called off")
        // settled before the ask: not this ask's business
        var before = open; before.state = "settled"; before.settledAt = at(2026, 12, 6, 12, 0, cal).timeIntervalSince1970
        #expect(SpeaksFirstAskBacks.undone(a, threads: [before]) == nil)
        // a thread that shares no content word: nothing
        let other = thread("t9", "dentist on tuesday", saidAt: asked, on: "2026-12-08", state: "settled", settledAt: at(2026, 12, 8, 9, 0, cal))
        #expect(SpeaksFirstAskBacks.undone(a, threads: [other]) == nil)
    }

    @Test func aLaterLineThatOnlyMentionsTheThingTakesNothingBack() {
        // the lead's ruling: bringing it up again (nervous about it, still thinking about it) leaves the ask to ring
        var ledger = SpeaksFirstLedger()
        let a = ask(.day("2026-12-11"), at: at(2026, 12, 7, 10, 0, cal))
        ledger.add(a)
        ledger.book(SpeaksFirstBooking(identifier: a.identifier, kind: .asked, fireDate: at(2026, 12, 11, 18, 10, cal), hers: true,
                                       text: SpeaksFirstAskBacks.line(a.thing)), now: at(2026, 12, 7, 10, 0, cal))
        for words in ["so nervous about the interview", "still thinking about that interview", "the interview is on my mind"] {
            #expect(ledger.heard(words, at: at(2026, 12, 8, 9, 0, cal), calendar: cal).isEmpty)
        }
        #expect(ledger.asks?.count == 1 && ledger.pending(at: at(2026, 12, 8, 9, 0, cal)).count == 1)
    }

    @Test func deleteAllTakesEveryAskAndItsRequest() {
        let center = FakeCenter()
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        let now = at(2026, 12, 7, 10, 0, cal)
        let a = ask(.day("2026-12-11"), at: now)
        book.add(a)
        book.book(SpeaksFirstBooking(identifier: a.identifier, kind: .asked, fireDate: at(2026, 12, 11, 18, 10, cal), hers: true), now: now)
        center.pending[a.identifier] = "x"
        book.forgetAll()
        #expect(center.pending.isEmpty && book.ledger.asks == nil && book.ledger.bookings.isEmpty)
    }

    @Test func anOrderTakesBackWhatItNamesOrEveryAskWhenItNamesNothing() {
        let asks = [ask(.day("2026-12-11"), at: at(2026, 12, 7, 10, 0, cal), id: "a1"),
                    ask(.day("2026-12-09"), at: at(2026, 12, 7, 11, 0, cal), thing: "how the dentist went", id: "a2")]
        #expect(SpeaksFirstAskBacks.takenBack("the interview", asks: asks) == ["a1"])
        #expect(SpeaksFirstAskBacks.takenBack("the dentist", asks: asks) == ["a2"])
        #expect(SpeaksFirstAskBacks.takenBack("the gym", asks: asks) == [])  // names a thing none of them is about
        #expect(SpeaksFirstAskBacks.takenBack(nil, asks: asks) == ["a1", "a2"])  // "never mind the check-in": all
        #expect(SpeaksFirstAskBacks.takenBack("", asks: asks) == ["a1", "a2"])
        #expect(SpeaksFirstAskBacks.takenBack(nil, asks: []) == [])
    }

    @Test func aPlainCheckInHasItsOwnFixedLine() {
        #expect(SpeaksFirstAskBacks.line(nil) == "You asked me to check in.")
        #expect(SpeaksFirstAskBacks.line("") == "You asked me to check in.")
        var ledger = SpeaksFirstLedger()
        ledger.add(SpeaksFirstAskBacks.make(id: "p1", thing: nil, day: "2026-12-08", at: nil, tonight: false, after: false, part: nil,
                                            askedAt: at(2026, 12, 7, 10, 0, cal), threads: []))
        let d = SpeaksFirstPlan.decide(now: at(2026, 12, 7, 10, 1, cal), calendar: cal, settings: settings, ledger: ledger,
                                       thread: nil, macCounts: false, eventLines: false, asksOn: true)
        #expect(d.slots.map(\.fixed) == ["You asked me to check in."])
        #expect(d.slots.map(\.fireDate) == [at(2026, 12, 8, 18, 10, cal)])
    }

    @Test func theReadersFieldsMapToOneWhen() {
        typealias W = SpeaksFirstAskBack.When
        func w(_ at: String?, tonight: Bool = false, after: Bool = false, part: String? = nil) -> W {
            SpeaksFirstAskBacks.when(day: "2026-12-11", at: at, tonight: tonight, after: after, part: part)
        }
        #expect(w("17:00") == .clock(day: "2026-12-11", time: ClockTime(hour: 17, minute: 0)))
        #expect(w("15:30", after: true) == .after(day: "2026-12-11", time: ClockTime(hour: 15, minute: 30)))
        #expect(w(nil, after: true) == .day("2026-12-11"))  // "after my appointment on Friday": no clock, no + 2 h
        #expect(w(nil, tonight: true) == .tonight)
        #expect(w(nil, part: "morning") == .part(day: "2026-12-11", part: "morning"))
        #expect(w(nil, after: true, part: "evening") == .part(day: "2026-12-11", part: "evening"))
        #expect(w(nil) == .day("2026-12-11"))
        #expect(w("25:00") == .day("2026-12-11"))  // never a time that is not one
    }

    @Test func aPartOfTheDayRingsAtItsOwnTime() {
        let asked = at(2026, 12, 7, 10, 0, cal)
        #expect(ring(.part(day: "2026-12-08", part: "morning"), at: asked) == at(2026, 12, 8, 7, 10, cal))
        #expect(ring(.part(day: "2026-12-08", part: "afternoon"), at: asked) == at(2026, 12, 8, 14, 0, cal))
        #expect(ring(.part(day: "2026-12-08", part: "evening"), at: asked) == at(2026, 12, 8, 18, 10, cal))
        #expect(ring(.part(day: "2026-12-08", part: "night"), at: asked) == at(2026, 12, 8, 21, 0, cal))
        // "this morning" asked after her morning slot: her next morning slot
        #expect(ring(.part(day: "2026-12-07", part: "morning"), at: asked) == at(2026, 12, 8, 7, 10, cal))
    }

    @Test func theBookRemovesTheRequestWhenItIsTakenBackOrUndone() {
        let center = FakeCenter()
        let book = SpeaksFirstBook(defaults: MemoryDefaults(), notifier: center)
        let now = at(2026, 12, 7, 10, 0, cal)
        let a = ask(.day("2026-12-11"), at: now, threadDays: ["t1": "2026-12-11"])
        book.add(a)
        book.add(ask(.day("2026-12-09"), at: now, thing: "how the dentist went", id: "a2"))
        for (id, day) in [(a.identifier, 11), ("amika-first-asked-a2", 9)] {
            book.book(SpeaksFirstBooking(identifier: id, kind: .asked, fireDate: at(2026, 12, day, 18, 10, cal), hers: true), now: now)
            center.pending[id] = "x"
        }
        #expect(book.takeBack("the dentist", now: now) == ["a2"])
        #expect(center.pending["amika-first-asked-a2"] == nil && center.pending[a.identifier] != nil)
        var moved = thread("t1", "job interview on friday", saidAt: at(2026, 12, 6, 9, 0, cal), on: "2026-12-11")
        moved.eventOn = "2026-12-14"
        #expect(book.checkAsks(threads: [moved], now: now) == ["a1"])
        #expect(center.pending.isEmpty && (book.ledger.asks ?? []).isEmpty)
    }

    @Test func anOlderLedgerWithoutAsksStillReads() throws {
        let old = #"{"bookings":[],"askedThreads":[],"droppedTries":{}}"#
        let ledger = try JSONDecoder().decode(SpeaksFirstLedger.self, from: Data(old.utf8))
        #expect(ledger.asks == nil && ledger.waitingAsks(at: Date(timeIntervalSince1970: 0)).isEmpty)
        var withAsk = ledger
        withAsk.add(ask(.after(day: "2026-12-08", time: ClockTime(hour: 15, minute: 0)), at: at(2026, 12, 7, 10, 0, cal)))
        let round = try JSONDecoder().decode(SpeaksFirstLedger.self, from: JSONEncoder().encode(withAsk))
        #expect(round == withAsk)
    }
}

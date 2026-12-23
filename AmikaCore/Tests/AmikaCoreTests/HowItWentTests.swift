import Foundation
import Testing
@testable import AmikaCore

// remind-me item 4: she asks how it went. Made-up reminders on made-up days; every clock is fixed (New York, the default
// quiet hours 23:00-07:00, her evening slot 18:10).

@Suite("remind-me: she asks how it went")
struct HowItWentTests {
    let cal = newYork()
    /// The Quiet dial (ProactiveDial: a cap of 2 a day): these tests fill a day to its cap.
    let settings: AmikaSettings = { var s = AmikaSettings(); s.proactiveDial = .quiet; s.proactiveBudget = 2; return s }()

    func reminder(_ id: String, _ text: String, rang: Date) -> HandsBooking {
        HandsBooking(id: id, kind: .reminder, fireAt: rang.timeIntervalSince1970, text: text)
    }

    func slot(_ fired: [HandsBooking], ledger: SpeaksFirstLedger = SpeaksFirstLedger(), now: Date,
              closed: Set<String> = [], hideWords: Bool = false) -> SpeaksFirstSlot? {
        HowItWent.slot(fired: fired, closed: { closed.contains($0) }, ledger: ledger, now: now, calendar: cal,
                       settings: settings, hideWords: hideWords)
    }

    // MARK: the question

    @Test func theQuestionIsTheirDeedAsked() {
        #expect(HowItWent.question("buy milk") == "Did you get milk?")
        #expect(HowItWent.question("buy the oat milk") == "Did you get the oat milk?")
        #expect(HowItWent.question("call my brother") == "Did you call your brother?")
        #expect(HowItWent.question("water the made-up fern") == "Did you water the made-up fern?")
        #expect(HowItWent.question("pick up the parcel") == "Did you pick up the parcel?")
    }

    @Test func aThingOrAnOddDeedIsNeverAsked() {
        #expect(HowItWent.question("the meeting") == nil)
        #expect(HowItWent.question("my keys") == nil)
        #expect(HowItWent.question("be home by 6") == nil)
        #expect(HowItWent.question("don't forget the bins") == nil)
        #expect(HowItWent.question("call the people about the thing we talked about at length last week") == nil)
    }

    @Test func hiddenWordsKeepTheirWordsOut() {
        #expect(HowItWent.question("buy milk", hideWords: true) == HowItWent.hiddenLine)
        #expect(!HowItWent.hiddenLine.contains("milk"))
    }

    // MARK: when

    @Test func aMorningReminderIsAskedThatEvening() throws {
        let got = try #require(slot([reminder("b1", "call my brother", rang: at(2027, 2, 3, 10, 0, cal))], now: at(2027, 2, 3, 12, 30, cal)))
        #expect(got.kind == .asked)
        #expect(got.fireDate == at(2027, 2, 3, 18, 10, cal))
        #expect(got.fixed == "Did you call your brother?")
        #expect(got.thread?.key == "remind:b1")
        #expect(got.identifier == HowItWent.identifier("b1"))
    }

    @Test func aLateReminderWaitsForTheNextEvening() {
        // rang 17:00: 18:10 is too soon (2 h to settle), so the next day's
        let got = slot([reminder("b1", "call my brother", rang: at(2027, 2, 3, 17, 0, cal))], now: at(2027, 2, 3, 17, 30, cal))
        #expect(got?.fireDate == at(2027, 2, 4, 18, 10, cal))
        #expect(got?.fixed == "Did you call your brother?")
    }

    @Test func tooOldIsNeverAsked() {
        // rang 2 days back: past the look-back
        #expect(slot([reminder("b1", "buy milk", rang: at(2027, 2, 1, 9, 0, cal))], now: at(2027, 2, 3, 12, 0, cal)) == nil)
    }

    // MARK: never

    @Test func closedOrAskedIsNeverAsked() {
        let fired = [reminder("b1", "buy milk", rang: at(2027, 2, 3, 10, 0, cal))]
        let now = at(2027, 2, 3, 12, 0, cal)
        #expect(slot(fired, now: now, closed: ["b1"]) == nil)
        var ledger = SpeaksFirstLedger()
        ledger.asked("remind:b1")
        #expect(slot(fired, ledger: ledger, now: now) == nil)
        // a thing, not a deed
        #expect(slot([reminder("b2", "the dentist", rang: at(2027, 2, 3, 10, 0, cal))], now: now) == nil)
    }

    @Test func neverInACareEpisodeOrAfterAnAskForSpace() {
        let fired = [reminder("b1", "buy milk", rang: at(2027, 2, 3, 10, 0, cal))]
        let now = at(2027, 2, 3, 12, 0, cal)
        var flagged = SpeaksFirstLedger()
        flagged.turnEnded(.flagged, at: now.addingTimeInterval(-600))
        #expect(slot(fired, ledger: flagged, now: now) == nil)
        var space = SpeaksFirstLedger()
        space.turnEnded(.clear, at: now.addingTimeInterval(-600), asksSpace: true)
        #expect(slot(fired, ledger: space, now: now) == nil)
    }

    @Test func atMostOneADay() {
        let now = at(2027, 2, 3, 12, 0, cal)
        let fired = [reminder("b1", "buy milk", rang: at(2027, 2, 3, 9, 0, cal)),
                     reminder("b2", "call my brother", rang: at(2027, 2, 3, 10, 0, cal))]
        let first = slot(fired, now: now)
        #expect(first?.thread?.key == "remind:b1")
        var ledger = SpeaksFirstLedger()
        ledger.book(SpeaksFirstBooking(identifier: first!.identifier, kind: .asked, fireDate: first!.fireDate, hers: true,
                                       threadKey: first!.thread?.key, text: first!.fixed!), now: now)
        // b1 is asked (booked), b2 would ring the same evening: none more that day
        #expect(slot(fired, ledger: ledger, now: now) == nil)
        // the next day, b2's turn has passed the look-back only if it is too old; at 9:00 the next day it is asked then
        let next = slot(fired, ledger: ledger, now: at(2027, 2, 4, 9, 0, cal))
        #expect(next?.thread?.key == "remind:b2")
        #expect(next?.fireDate == at(2027, 2, 4, 18, 10, cal))
    }

    // MARK: its own switch

    @Test func theSwitchIsOnByDefaultAndOffSchedulesNoAsk() {
        #expect(HowItWent.enabled(nil))
        #expect(!HowItWent.enabled(false))
        #expect(HowItWent.switchTitle == "She asks how your errands went")
        let now = at(2027, 2, 3, 12, 0, cal)
        let fired = [reminder("b1", "buy milk", rang: at(2027, 2, 3, 10, 0, cal))]
        let off = HowItWent.slot(fired: fired, closed: { _ in false }, ledger: SpeaksFirstLedger(), now: now, calendar: cal,
                                 settings: settings, on: false)
        #expect(off == nil)
        // nothing reaches the plan, so nothing is booked
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                       macCounts: false, eventLines: false, howItWent: off)
        #expect(d.slots.isEmpty)
        // turned off with an ask already booked: it goes before it rings
        let ledger = booked("b1", at: at(2027, 2, 3, 18, 10, cal), now: now)
        #expect(HowItWent.stale(ledger: ledger, now: now, closed: { _ in false }, on: false) == [HowItWent.identifier("b1")])
        #expect(HowItWent.stale(ledger: ledger, now: now, closed: { _ in false }, on: true).isEmpty)
    }

    // MARK: the plan books it, within the cap

    @Test func thePlanBooksItWhereTheDayHasRoom() throws {
        let now = at(2027, 2, 3, 12, 0, cal)
        let ask = try #require(slot([reminder("b1", "buy milk", rang: at(2027, 2, 3, 10, 0, cal))], now: now))
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                       macCounts: false, eventLines: false, howItWent: ask)
        #expect(d.slots == [ask])
        // two lines of hers already that day: the cap holds, nothing is displaced
        var full = SpeaksFirstLedger()
        for (i, h) in [8, 13].enumerated() {
            full.book(SpeaksFirstBooking(identifier: "amika-first-asked-x\(i)", kind: .asked, fireDate: at(2027, 2, 3, h, 30, cal), hers: true), now: now)
        }
        let capped = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: full, thread: nil,
                                            macCounts: false, eventLines: false, howItWent: ask)
        #expect(!capped.slots.contains(ask))
        #expect(capped.cancel.isEmpty)
        // a care hold: nothing of hers, the ask included
        var held = SpeaksFirstLedger()
        held.turnEnded(.flagged, at: now.addingTimeInterval(-60))
        let care = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: held, thread: nil,
                                          macCounts: false, eventLines: false, howItWent: ask)
        #expect(!care.slots.contains(ask))
        // the Mac counting: its scheduler is the one counter
        #expect(SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                       macCounts: true, howItWent: ask).slots.isEmpty)
    }

    @Test func herMorningLineKeepsTheLastSlotOfTheDayAndTheAskTakesOnlyWhatIsLeft() throws {
        // Early, before her morning: one line of hers is already booked that day, so one slot is left.
        let now = at(2027, 2, 3, 4, 0, cal)
        let morning = try #require(SpeaksFirstPlan.nextMorning(after: now, calendar: cal, settings: settings))
        #expect(cal.isDate(morning, inSameDayAs: now))
        let ask = SpeaksFirstSlot(kind: .asked, fireDate: at(2027, 2, 3, 18, 10, cal), identifier: HowItWent.identifier("b1"),
                                  thread: nil, fixed: "Did you get milk?")
        var one = SpeaksFirstLedger()
        one.book(SpeaksFirstBooking(identifier: "amika-first-asked-x", kind: .asked, fireDate: at(2027, 2, 3, 12, 30, cal), hers: true), now: now)
        let d = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: one, thread: nil,
                                       macCounts: false, eventLines: true, howItWent: ask)
        #expect(d.slots.contains { $0.kind == .morning && $0.fireDate == morning })
        #expect(!d.slots.contains(ask))
        // with the day empty, both fit: her morning first, the ask after
        let both = SpeaksFirstPlan.decide(now: now, calendar: cal, settings: settings, ledger: SpeaksFirstLedger(), thread: nil,
                                          macCounts: false, eventLines: true, howItWent: ask)
        #expect(both.slots.map(\.kind) == [.morning, .asked])
        #expect(both.slots.last == ask)
    }

    // MARK: closed later, and their answer

    func booked(_ id: String, at ring: Date, now: Date) -> SpeaksFirstLedger {
        var ledger = SpeaksFirstLedger()
        ledger.book(SpeaksFirstBooking(identifier: HowItWent.identifier(id), kind: .asked, fireDate: ring, hers: true,
                                       threadKey: HowItWent.key(id), text: "Did you get milk?"), now: now)
        return ledger
    }

    @Test func closingItFromChatTakesTheBookedAskBackAtOnce() {
        // review 52: "push it to 8" (or Done) in her chat closes the reminder, and the ask booked for it goes then
        let now = at(2027, 2, 3, 12, 0, cal)
        let fired = [reminder("b1", "buy milk", rang: at(2027, 2, 3, 10, 0, cal))]
        var list = NeedsYouList()
        list.sync(fired: fired, approvals: nil, now: now)
        let ledger = booked("b1", at: at(2027, 2, 3, 18, 10, cal), now: now)
        #expect(HowItWent.stale(ledger: ledger, now: now, closed: list.closedReminder).isEmpty)
        let moved = list.moved(NeedsYouList.reminderId(fired[0]), now: now)
        #expect(moved)
        #expect(HowItWent.stale(ledger: ledger, now: now, closed: list.closedReminder) == [HowItWent.identifier("b1")])
    }

    @Test func closingTheReminderTakesABookedAskBack() {
        let now = at(2027, 2, 3, 12, 0, cal)
        let ledger = booked("b1", at: at(2027, 2, 3, 18, 10, cal), now: now)
        #expect(HowItWent.stale(ledger: ledger, now: now, closed: { _ in false }).isEmpty)
        #expect(HowItWent.stale(ledger: ledger, now: now, closed: { $0 == "b1" }) == [HowItWent.identifier("b1")])
        // once it has rung it is not pending: nothing to take back
        #expect(HowItWent.stale(ledger: ledger, now: at(2027, 2, 3, 19, 0, cal), closed: { $0 == "b1" }).isEmpty)
    }

    @Test func theirNextTurnAnswersItAndClosesIt() {
        let ring = at(2027, 2, 3, 18, 10, cal)
        let ledger = booked("b1", at: ring, now: at(2027, 2, 3, 12, 0, cal))
        #expect(HowItWent.answered(ledger: ledger, turnAt: at(2027, 2, 3, 17, 0, cal), closed: { _ in false }).isEmpty)
        #expect(HowItWent.answered(ledger: ledger, turnAt: at(2027, 2, 3, 18, 40, cal), closed: { _ in false }) == ["b1"])
        #expect(HowItWent.answered(ledger: ledger, turnAt: at(2027, 2, 3, 18, 40, cal), closed: { $0 == "b1" }).isEmpty)
        #expect(HowItWent.answered(ledger: ledger, turnAt: at(2027, 2, 4, 9, 0, cal), closed: { _ in false }).isEmpty)

        var list = NeedsYouList()
        let fired = [reminder("b1", "buy milk", rang: at(2027, 2, 3, 10, 0, cal))]
        list.sync(fired: fired, approvals: nil, now: at(2027, 2, 3, 18, 40, cal))
        let closed = list.answeredAsk("b1", now: at(2027, 2, 3, 18, 40, cal))
        #expect(closed)
        #expect(list.closedReminder("b1"))
        // closed: never asked about again
        #expect(slot(fired, now: at(2027, 2, 3, 18, 45, cal), closed: list.answered.keys.contains { $0.hasPrefix("reminder:b1:") } ? ["b1"] : []) == nil)
    }
}

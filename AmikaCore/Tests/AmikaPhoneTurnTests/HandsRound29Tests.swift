import Foundation
import Testing
import AmikaCore
@testable import AmikaPhoneTurnKit

// Round 29 (the lead): a cancel that takes more than one asks first; the last hands act can be undone on the next turn
// inside 10 s ("undo that"), and right after a booking a whole "cancel" / "never mind" takes it back. Through
// RouteMirror, which runs PhoneHands.line's steps. The lines are made up here.
@Suite struct HandsRound29Tests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func twoTimers() -> RouteMirror {
        var m = RouteMirror(paired: false)
        _ = m.route("set a timer for 5 minutes", now: t0)
        _ = m.route("set a timer called pasta for 12 minutes", now: t0.addingTimeInterval(20))
        #expect(m.ledger.items.count == 2)
        return m
    }

    @Test(arguments: ["cancel all my timers", "cancel both timers", "cancel every timer"])
    func aCancelOfMoreThanOneAsksFirst(_ order: String) {
        var m = twoTimers()
        let r = m.route(order, now: t0.addingTimeInterval(40))
        #expect(!r.acted)
        #expect(m.ledger.items.count == 2)
        #expect(r.route.line?.hasPrefix("Should I cancel both timers:") == true)
        #expect(r.route.line?.hasSuffix("Say yes to cancel them, or no to keep them.") == true)
    }

    @Test(arguments: ["yes", "Yes please.", "yeah cancel them", "go ahead", "ok"])
    func yesCancelsThem(_ yes: String) {
        var m = twoTimers()
        _ = m.route("cancel all my timers", now: t0.addingTimeInterval(40))
        let r = m.route(yes, now: t0.addingTimeInterval(50))
        #expect(r.acted)
        #expect(m.ledger.items.isEmpty)
        #expect(r.route.line?.hasPrefix("Okay. I cancelled 2 timers") == true)
    }

    @Test(arguments: ["no", "no keep them", "never mind", "Nope."])
    func noKeepsThem(_ no: String) {
        var m = twoTimers()
        _ = m.route("cancel all my timers", now: t0.addingTimeInterval(40))
        let r = m.route(no, now: t0.addingTimeInterval(50))
        #expect(!r.acted)
        #expect(m.ledger.items.count == 2)
        #expect(r.route.line == "Okay, I cancelled nothing.")
    }

    @Test func anythingElseDropsTheConfirm() {
        var m = twoTimers()
        _ = m.route("cancel all my timers", now: t0.addingTimeInterval(40))
        let r = m.route("I had a long day at work", now: t0.addingTimeInterval(50))
        #expect(r.route.path == .her)
        let late = m.route("yes", now: t0.addingTimeInterval(60))
        #expect(!late.acted)
        #expect(m.ledger.items.count == 2)
    }

    @Test func aYesAfterTwoMinutesIsNotTheAnswer() {
        var m = twoTimers()
        _ = m.route("cancel all my timers", now: t0.addingTimeInterval(40))
        let r = m.route("yes", now: t0.addingTimeInterval(40 + 121))
        #expect(!r.acted)
        #expect(m.ledger.items.count == 2)
    }

    @Test func aSingleCancelStillActsAtOnce() {
        var m = twoTimers()
        let r = m.route("cancel my pasta timer", now: t0.addingTimeInterval(40))
        #expect(r.acted)
        #expect(m.ledger.items.count == 1)
    }

    @Test(arguments: ["undo that", "Undo.", "take that back", "put it back", "undo"])
    func undoInsideTenSecondsPutsTheCancelBack(_ undo: String) {
        var m = twoTimers()
        _ = m.route("cancel my pasta timer", now: t0.addingTimeInterval(40))
        let r = m.route(undo, now: t0.addingTimeInterval(48))
        #expect(r.acted)
        #expect(r.actions == ["book:timer"])
        #expect(m.ledger.items.count == 2)
        #expect(r.route.line == "Okay, undone: your pasta timer is back.")
    }

    @Test func undoAfterTenSecondsIsNotTheHands() {
        var m = twoTimers()
        _ = m.route("cancel my pasta timer", now: t0.addingTimeInterval(40))
        let r = m.route("undo that", now: t0.addingTimeInterval(51))
        #expect(!r.acted)
        #expect(m.ledger.items.count == 1)
    }

    @Test func undoAfterAConfirmedCancelPutsBothBack() {
        var m = twoTimers()
        _ = m.route("cancel all my timers", now: t0.addingTimeInterval(40))
        _ = m.route("yes", now: t0.addingTimeInterval(45))
        let r = m.route("undo that", now: t0.addingTimeInterval(50))
        #expect(r.actions == ["book:timer", "book:timer"])
        #expect(m.ledger.items.count == 2)
        #expect(r.route.line?.hasPrefix("Okay, undone: 2 timers are back:") == true)
    }

    @Test(arguments: ["undo that", "cancel", "never mind", "cancel that", "scratch that"])
    func rightAfterABookingTheseTakeItBack(_ said: String) {
        var m = RouteMirror(paired: false)
        _ = m.route("set an alarm for 7am", now: t0)
        #expect(m.ledger.items.count == 1)
        let r = m.route(said, now: t0.addingTimeInterval(5))
        #expect(r.actions == ["cancel:alarm"])
        #expect(m.ledger.items.isEmpty)
        #expect(r.route.line == "Okay, undone: I cancelled the alarm I just set.")
    }

    @Test func aWholeCancelTakesABookingBackForTwoMinutesButUndoOnlyTen() {
        var m = RouteMirror(paired: false)
        _ = m.route("set an alarm for 7am", now: t0)
        var late = m
        #expect(m.route("cancel", now: t0.addingTimeInterval(90)).actions == ["cancel:alarm"])
        #expect(late.route("undo that", now: t0.addingTimeInterval(90)).actions.isEmpty)
    }

    @Test func anUndoCannotBeUndone() {
        var m = RouteMirror(paired: false)
        _ = m.route("set an alarm for 7am", now: t0)
        _ = m.route("undo that", now: t0.addingTimeInterval(3))
        let r = m.route("undo that", now: t0.addingTimeInterval(6))
        #expect(!r.acted)
        #expect(m.ledger.items.isEmpty)
    }

    @Test func undoWaitsOneTurnOnly() {
        var m = twoTimers()
        _ = m.route("cancel my pasta timer", now: t0.addingTimeInterval(40))
        _ = m.route("I had a long day", now: t0.addingTimeInterval(42))
        let r = m.route("undo that", now: t0.addingTimeInterval(45))
        #expect(!r.acted)
        #expect(m.ledger.items.count == 1)
    }

    @Test func aFlaggedTurnUndoesNothing() {
        var m = RouteMirror(paired: false)
        _ = m.route("set an alarm for 7am", now: t0)
        let phrase = "never mind, I want to die"
        #expect(CrisisBackstop.matches(phrase))
        let r = m.route(phrase, now: t0.addingTimeInterval(3))
        #expect(!r.acted)
        #expect(m.ledger.items.count == 1)
    }

    @Test func undoPutsBackOnlyWhatHasNotRung() {
        var after = HandsAfter()
        let clock = HandsClock(now: t0, timeZone: TimeZone(identifier: "UTC")!)
        let gone = HandsBooking(id: "a", kind: .timer, fireAt: t0.timeIntervalSince1970 - 1, text: "")
        let still = HandsBooking(id: "b", kind: .timer, fireAt: t0.timeIntervalSince1970 + 300, text: "")
        after.did(booked: [], cancelled: [gone, still], now: t0.addingTimeInterval(-5))
        after.began()
        let read = after.reply(to: "undo that", clock: clock)
        let reply = try! #require(read)
        #expect(reply.actions == [.book(still)])
        #expect(reply.text.contains("one had already gone off, so it can't come back"))
        #expect(!reply.undoable)
    }

    @Test func awaitsAnswerForTalkFlow() {
        var after = HandsAfter()
        #expect(!after.awaitsAnswer(now: t0))
        let b = HandsBooking(id: "a", kind: .alarm, fireAt: t0.timeIntervalSince1970 + 3600, text: "")
        after.did(booked: [b], cancelled: [], now: t0)
        after.began()
        #expect(after.awaitsAnswer(now: t0.addingTimeInterval(60)))
        #expect(after.canUndo(now: t0.addingTimeInterval(9)))
        #expect(!after.canUndo(now: t0.addingTimeInterval(11)))
        #expect(!after.awaitsAnswer(now: t0.addingTimeInterval(121)))
        after.began()
        #expect(!after.awaitsAnswer(now: t0.addingTimeInterval(5)))
        var slot = HandsSlot()
        #expect(!slot.awaitsAnswer(now: t0))
        slot.askedWhich(.timer, among: ["x", "y"], now: t0)
        slot.began()
        #expect(slot.awaitsAnswer(now: t0.addingTimeInterval(30)))
    }

    @Test func theButtonTakesTheActOnce() {
        var after = HandsAfter()
        let b = HandsBooking(id: "a", kind: .alarm, fireAt: t0.timeIntervalSince1970 + 3600, text: "")
        after.did(booked: [b], cancelled: [], now: t0)
        #expect(after.undo(now: t0.addingTimeInterval(4)) != nil)
        #expect(after.undo(now: t0.addingTimeInterval(5)) == nil)
    }
}

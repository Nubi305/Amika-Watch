import Foundation
import Testing
import AmikaCore
@testable import AmikaPhoneTurnKit

// Round 30 (the lead's Undo bars), through RouteMirror (PhoneHands.line's steps). The orders are made up here.
// - Undo of a cancel puts back exactly what was cancelled (same time, name, kind, text, length): 20/20.
// - Undo of a booking removes exactly what was booked: 20/20.
// - After the 10 s, "undo that" changes nothing and says so.
@Suite struct HandsRound30UndoTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    /// What is set first, then a cancel that takes exactly one of them.
    static let cancels: [([String], String)] = [
        (["set a timer for 5 minutes"], "cancel my timer"),
        (["set a timer called pasta for 12 minutes", "set a timer for 40 minutes"], "cancel the pasta timer"),
        (["set an alarm for 7am"], "cancel my alarm"),
        (["set an alarm called gym for 6am", "set an alarm for 8:30am"], "delete the gym alarm"),
        (["remind me at 5pm to call the bank"], "cancel my reminder"),
        (["remind me tomorrow at 9am to water the plants"], "delete my reminder"),
        (["set a timer for 1 hour"], "stop the timer"),
        (["set a timer called tea for 4 minutes", "set a timer called eggs for 9 minutes"], "cancel the eggs timer"),
        (["set an alarm for 6:45am tomorrow"], "turn off my alarm"),
        (["set an alarm called flight for 5am", "set an alarm called work for 7:30am"], "remove the flight alarm"),
        (["set a timer for 25 minutes"], "remove my timer"),
        (["set an alarm for 10pm"], "delete my alarm"),
        (["remind me at 8pm to take my pills"], "remove my reminder"),
        (["set a timer called laundry for 50 minutes"], "cancel the laundry timer"),
        (["set an alarm called nap for 3pm"], "cancel the nap alarm"),
        (["set a timer for 8 minutes"], "cancel my timer please"),
        (["set an alarm for 11:15pm"], "cancel my alarm please"),
        (["set a timer called oven for 35 minutes", "set a timer for 3 minutes"], "stop the oven timer"),
        (["remind me on Friday at 10am to book the vet"], "cancel my reminder please"),
        (["set an alarm called school run for 7:50am"], "cancel the school run alarm"),
    ]

    func setUp(_ orders: [String]) -> RouteMirror {
        var m = RouteMirror(paired: false)
        for (i, o) in orders.enumerated() { _ = m.route(o, now: t0.addingTimeInterval(Double(i) * 20)) }
        return m
    }

    @Test func undoPutsBackExactlyWhatWasCancelled() {
        var right = 0
        for (orders, cancel) in Self.cancels {
            var m = setUp(orders)
            let before = m.ledger.items
            #expect(before.count == orders.count, "\(orders)")
            let at = t0.addingTimeInterval(100)
            let c = m.route(cancel, now: at)
            #expect(c.acted && m.ledger.items.count == before.count - 1, "\(cancel): \(c.route.line ?? "nil") \(orders)")
            _ = m.route("undo that", now: at.addingTimeInterval(6))
            let same = Set(m.ledger.items.map(\.id)) == Set(before.map(\.id))
                && m.ledger.items.allSatisfy { b in before.contains(b) }
            if same { right += 1 } else { Issue.record("\(cancel): \(m.ledger.items) vs \(before)") }
        }
        #expect(right == 20)
    }

    @Test func undoRemovesExactlyWhatWasBooked() {
        var right = 0
        for (orders, _) in Self.cancels {
            var m = setUp(Array(orders.dropLast()))
            let before = m.ledger.items
            let at = t0.addingTimeInterval(100)
            let b = m.route(orders.last!, now: at)
            #expect(b.acted && m.ledger.items.count == before.count + 1, "\(orders.last!)")
            let u = m.route("undo", now: at.addingTimeInterval(4))
            if u.acted && m.ledger.items == before { right += 1 } else { Issue.record("\(orders.last!): \(u.route.line ?? "nil")") }
        }
        #expect(right == 20)
    }

    @Test(arguments: [11.0, 30, 95, 300])
    func afterTenSecondsUndoChangesNothingAndSaysSo(_ late: Double) {
        var m = setUp(["set a timer called pasta for 12 minutes", "set a timer for 40 minutes"])
        _ = m.route("cancel the pasta timer", now: t0.addingTimeInterval(100))
        let before = m.ledger.items
        let r = m.route("undo that", now: t0.addingTimeInterval(100 + late))
        #expect(!r.acted)
        #expect(m.ledger.items == before)
        #expect(r.route.line?.hasPrefix("It's too late to undo that") == true, "\(r.route.line ?? "nil")")
        #expect(r.route.line?.hasSuffix("To set it again, ask me for it again.") == true)
    }

    @Test func aLateUndoOfABookingSaysItIsStillSet() {
        var m = RouteMirror(paired: false)
        _ = m.route("set an alarm for 7am", now: t0)
        _ = m.route("I had a long day", now: t0.addingTimeInterval(5))
        let r = m.route("undo that", now: t0.addingTimeInterval(8))
        #expect(!r.acted && m.ledger.items.count == 1)
        #expect(r.route.line?.contains("It's still set") == true)
    }

    @Test func longAfterOrAfterAnUndoItIsHerMinds() {
        var m = RouteMirror(paired: false)
        _ = m.route("set an alarm for 7am", now: t0)
        #expect(m.route("undo that", now: t0.addingTimeInterval(601)).route.path == .her)
        var u = RouteMirror(paired: false)
        _ = u.route("set an alarm for 7am", now: t0)
        _ = u.route("undo that", now: t0.addingTimeInterval(3))
        #expect(u.route("undo that", now: t0.addingTimeInterval(20)).route.path == .her)
    }

    @Test func theButtonPressedLateSaysSoAndDeleteAllForgets() {
        var after = HandsAfter()
        let b = HandsBooking(id: "a", kind: .alarm, fireAt: t0.timeIntervalSince1970 + 3600, text: "")
        after.did(booked: [b], cancelled: [], now: t0)
        #expect(after.lateLine(now: t0.addingTimeInterval(5)) == nil)  // in time: the undo, not this
        #expect(after.lateLine(now: t0.addingTimeInterval(12))?.hasPrefix("It's too late to undo that") == true)
        after.wipe()
        #expect(after.lateLine(now: t0.addingTimeInterval(12)) == nil)
    }
}

import Foundation
import Testing
@testable import AmikaCore

@Suite("app-pro: what she has set for them is listed on Home (made-up bookings, a fixed clock)")
struct HomeBookedTests {
    static let utc = TimeZone(identifier: "UTC")!
    /// 2027-01-15 10:00 UTC, a Friday.
    static let now = Date(timeIntervalSince1970: 1_800_007_200)
    static let clock = HandsClock(now: now, timeZone: utc)
    static func at(_ hours: Double) -> TimeInterval { now.timeIntervalSince1970 + hours * 3600 }

    @Test func eachKindIsListedWithItsTimeSoonestFirst() {
        let rows = HomeBooked.rows([
            HandsBooking(id: "r", kind: .reminder, fireAt: Self.at(23), text: "water the ferns"),
            HandsBooking(id: "a", kind: .alarm, fireAt: Self.at(6), text: "Alarm"),
            HandsBooking(id: "t", kind: .timer, fireAt: Self.at(0.25), text: "Timer", name: "pasta", lasts: 900),
        ], clock: Self.clock)
        #expect(rows.map(\.id) == ["t", "a", "r"])
        #expect(rows.map(\.title) == ["Pasta timer", "Alarm", "Water the ferns"])
        #expect(rows.map(\.when) == ["Today at 10:15am", "Today at 4pm", "Tomorrow at 9am"])
        #expect(rows.map(\.symbol) == ["timer", "alarm", "bell"])
        #expect(rows[1].cancelLabel == "Cancel Alarm, Today at 4pm")
    }

    @Test func aLaterDayIsNamedAndANamedAlarmKeepsItsName() {
        let rows = HomeBooked.rows([HandsBooking(id: "g", kind: .alarm, fireAt: Self.at(24 * 3 - 3), text: "Alarm", name: "gym")],
                                   clock: Self.clock)
        #expect(rows.map(\.title) == ["Gym alarm"])
        #expect(rows.map(\.when) == ["Monday at 7am"])
    }

    @Test func whatHasRungIsNotListed() {
        let rows = HomeBooked.rows([
            HandsBooking(id: "old", kind: .reminder, fireAt: Self.at(-1), text: "call the vet"),
            HandsBooking(id: "now", kind: .alarm, fireAt: Self.at(0), text: "Alarm"),
            HandsBooking(id: "next", kind: .alarm, fireAt: Self.at(1), text: "Alarm"),
        ], clock: Self.clock)
        #expect(rows.map(\.id) == ["next"])
    }

    @Test func homesLineSaysNothingTheOneOrHowManyAndTheNext() {
        #expect(HomeBooked.summary([]) == "Nothing is set")
        let one = HomeBooked.rows([HandsBooking(id: "a", kind: .alarm, fireAt: Self.at(6), text: "Alarm")], clock: Self.clock)
        #expect(HomeBooked.summary(one) == "Alarm, today at 4pm")
        let two = HomeBooked.rows([
            HandsBooking(id: "a", kind: .alarm, fireAt: Self.at(6), text: "Alarm"),
            HandsBooking(id: "r", kind: .reminder, fireAt: Self.at(23), text: "water the ferns"),
        ], clock: Self.clock)
        #expect(HomeBooked.summary(two) == "2 set. Next: Alarm, today at 4pm")
    }

    @Test func aBookingWithNoWordsStillHasAName() {
        let rows = HomeBooked.rows([HandsBooking(id: "r", kind: .reminder, fireAt: Self.at(1), text: "  ")], clock: Self.clock)
        #expect(rows.map(\.title) == ["Reminder"])
    }

    /// The list is the ledger's: what her words book shows, and what is cancelled leaves.
    @Test func theListFollowsTheLedger() {
        var ledger = HandsLedger()
        ledger.add(HandsBooking(id: "a", kind: .alarm, fireAt: Self.at(6), text: "Alarm"), now: Self.now)
        ledger.add(HandsBooking(id: "r", kind: .reminder, fireAt: Self.at(2), text: "stretch"), now: Self.now)
        #expect(HomeBooked.rows(ledger.items, clock: Self.clock).map(\.id) == ["r", "a"])
        ledger.remove(ids: ["r"])
        #expect(HomeBooked.rows(ledger.items, clock: Self.clock).map(\.id) == ["a"])
        ledger.remove(ids: ["a"])
        #expect(HomeBooked.summary(HomeBooked.rows(ledger.items, clock: Self.clock)) == HomeBooked.nothing)
    }
}

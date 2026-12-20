import Foundation
import Testing
@testable import AmikaCore

@Suite("reminders that land: Done and Snooze taps on the Lock Screen")
struct ReminderTapsTests {
    let t0 = Date(timeIntervalSince1970: 1_806_000_000)  // a fixed made-up time (R-024)

    @Test func aTapIsKeptUntilDrainedAndTheSameTapOnce() {
        var log = ReminderTapLog()
        log.record(ReminderTap(bookingId: "a", action: .snooze, at: t0))
        log.record(ReminderTap(bookingId: "a", action: .snooze, at: t0.addingTimeInterval(1)))
        let taps = log.drain(now: t0)
        #expect(taps.count == 1)
        #expect(log.drain(now: t0).isEmpty)
    }

    @Test func doneStandsAfterASnoozeAndAfterTheDrain() {
        var log = ReminderTapLog()
        log.record(ReminderTap(bookingId: "a", action: .done, at: t0))
        log.record(ReminderTap(bookingId: "a", action: .snooze, at: t0.addingTimeInterval(5)))
        let taps = log.drain(now: t0.addingTimeInterval(10))
        #expect(taps.map(\.action) == [.done])
        #expect(log.isDone("a"))
        #expect(!log.isDone("b"))
    }

    @Test func doneIsForgottenAfterEightDays() {
        var log = ReminderTapLog()
        log.record(ReminderTap(bookingId: "a", action: .done, at: t0))
        _ = log.drain(now: t0.addingTimeInterval(ReminderTapLog.doneKept + 1))
        #expect(!log.isDone("a"))
    }

    @Test func theNewestFiftyWait() {
        var log = ReminderTapLog()
        for i in 0..<60 { log.record(ReminderTap(bookingId: "r\(i)", action: .snooze, at: t0.addingTimeInterval(Double(i)))) }
        let taps = log.drain(now: t0)
        #expect(taps.count == ReminderTapLog.maxWaiting)
        #expect(taps.first?.bookingId == "r10")
        #expect(taps.last?.bookingId == "r59")
    }

    @Test func roundTripsAndReadsGarbageAsEmpty() {
        var log = ReminderTapLog()
        log.record(ReminderTap(bookingId: "a", action: .done, at: t0))
        #expect(ReminderTapLog.read(log.encoded) == log)
        #expect(ReminderTapLog.read(Data("nope".utf8)) == ReminderTapLog())
        #expect(ReminderTapLog.read(nil) == ReminderTapLog())
    }
}

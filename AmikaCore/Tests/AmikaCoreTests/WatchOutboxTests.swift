import Foundation
import Testing
@testable import AmikaCore

@Suite("reminders that land: the Watch's outbox")
struct WatchOutboxTests {
    let t0 = Date(timeIntervalSince1970: 1_806_000_000)  // a fixed made-up time (R-024)

    func reminder(_ id: String, _ text: String = "Water the made-up fern.") -> WCMessage {
        .reminderSet(ReminderPush(id: id, fireAt: 1_806_003_600, text: text, timestamp: 1_806_000_000))
    }

    @Test func onlyWhatIsStillTrueLaterWaits() {
        #expect(WatchOutbox.key(for: reminder("a")) == "reminder:a")
        #expect(WatchOutbox.key(for: .needsYou(.push(id: "p", timestamp: 1, count: 0, items: []))) == "needs-you")
        #expect(WatchOutbox.key(for: .needsYou(.request(id: "r", timestamp: 1))) == nil)
        #expect(WatchOutbox.key(for: .talkTimeout(id: "t", timestamp: 1)) == nil)
    }

    @Test func aMessageRoundTripsThroughItsPayload() throws {
        let m = reminder("a")
        let payload = try #require(WatchOutbox.payload(m))
        #expect(WatchOutbox.message(payload) == m)
    }

    @Test func theNewestFiftyWaitInOrderAndANewerOneReplacesItsKey() throws {
        var box = WatchOutbox()
        for i in 0..<60 {
            box.keep(key: "reminder:\(i)", payload: try #require(WatchOutbox.payload(reminder("\(i)"))),
                     now: t0.addingTimeInterval(Double(i)))
        }
        box.keep(key: "reminder:59", payload: try #require(WatchOutbox.payload(reminder("59", "Newer."))),
                 now: t0.addingTimeInterval(100))
        #expect(box.entries.count == WatchOutbox.maxKept)
        let sent = box.flush(now: t0.addingTimeInterval(200)).compactMap(WatchOutbox.message)
        #expect(sent.count == WatchOutbox.maxKept)
        #expect(sent.first == reminder("10"))
        #expect(sent.last == reminder("59", "Newer."))
        #expect(box.isEmpty)
    }

    @Test func olderThanADayIsNotSent() throws {
        var box = WatchOutbox()
        box.keep(key: "reminder:old", payload: try #require(WatchOutbox.payload(reminder("old"))), now: t0)
        box.keep(key: "reminder:new", payload: try #require(WatchOutbox.payload(reminder("new"))),
                 now: t0.addingTimeInterval(23 * 3600))
        let sent = box.flush(now: t0.addingTimeInterval(WatchOutbox.maxAge + 60)).compactMap(WatchOutbox.message)
        #expect(sent == [reminder("new")])
    }

    @Test func itIsKeptAcrossALaunch() throws {
        var box = WatchOutbox()
        box.keep(key: "reminder:a", payload: try #require(WatchOutbox.payload(reminder("a"))), now: t0)
        #expect(WatchOutbox.read(box.encoded) == box)
        #expect(WatchOutbox.read(nil).isEmpty)
    }
}

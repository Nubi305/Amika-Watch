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
        let due = box.due(now: t0.addingTimeInterval(200))
        let sent = due.map(\.payload).compactMap(WatchOutbox.message)
        #expect(sent.count == WatchOutbox.maxKept)
        #expect(sent.first == reminder("10"))
        #expect(sent.last == reminder("59", "Newer."))
        for entry in due { box.acked(key: entry.key, at: entry.at) }  // every one answered
        #expect(box.isEmpty)
    }

    @Test func olderThanADayIsNotSent() throws {
        var box = WatchOutbox()
        box.keep(key: "reminder:old", payload: try #require(WatchOutbox.payload(reminder("old"))), now: t0)
        box.keep(key: "reminder:new", payload: try #require(WatchOutbox.payload(reminder("new"))),
                 now: t0.addingTimeInterval(23 * 3600))
        let sent = box.due(now: t0.addingTimeInterval(WatchOutbox.maxAge + 60)).map(\.payload).compactMap(WatchOutbox.message)
        #expect(sent == [reminder("new")])
        #expect(box.entries.map(\.key) == ["reminder:new"])  // the old one went; the new one waits for its ack
    }

    @Test func itIsKeptAcrossALaunch() throws {
        var box = WatchOutbox()
        box.keep(key: "reminder:a", payload: try #require(WatchOutbox.payload(reminder("a"))), now: t0)
        #expect(WatchOutbox.read(box.encoded) == box)
        #expect(WatchOutbox.read(nil).isEmpty)
    }

    // MARK: review 52 re-check, MUST 2: kept until the Watch acks it

    @Test func aFailedSendLeavesItInTheOutbox() throws {
        var box = WatchOutbox()
        box.keep(key: "reminder:a", payload: try #require(WatchOutbox.payload(reminder("a"))), now: t0)
        box.keep(key: "reminder:b", payload: try #require(WatchOutbox.payload(reminder("b"))), now: t0.addingTimeInterval(1))
        let first = box.due(now: t0.addingTimeInterval(10))
        #expect(first.map(\.key) == ["reminder:a", "reminder:b"])
        // both sends failed (no ack): both are still there, in order, and go again next time
        let stored = WatchOutbox.read(box.encoded)
        #expect(stored.entries.map(\.key) == ["reminder:a", "reminder:b"])
        var again = stored
        #expect(again.due(now: t0.addingTimeInterval(20)) == first)
    }

    @Test func anAckRemovesExactlyThatKey() throws {
        var box = WatchOutbox()
        box.keep(key: "reminder:a", payload: try #require(WatchOutbox.payload(reminder("a"))), now: t0)
        box.keep(key: "needs-you", payload: Data([1]), now: t0.addingTimeInterval(1))
        box.keep(key: "reminder:b", payload: try #require(WatchOutbox.payload(reminder("b"))), now: t0.addingTimeInterval(2))
        let due = box.due(now: t0.addingTimeInterval(10))
        let b = try #require(due.first { $0.key == "reminder:b" })
        box.acked(key: b.key, at: b.at)
        #expect(box.entries.map(\.key) == ["reminder:a", "needs-you"])
        // an ack for a needs-you snapshot that a newer one replaced meanwhile leaves the newer one
        let sentSnapshot = try #require(due.first { $0.key == "needs-you" })
        box.keep(key: "needs-you", payload: Data([2]), now: t0.addingTimeInterval(11))
        box.acked(key: sentSnapshot.key, at: sentSnapshot.at)
        #expect(box.entries.map(\.key) == ["reminder:a", "needs-you"])
        #expect(box.entries.last?.payload == Data([2]))
    }
}

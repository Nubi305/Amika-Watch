import Foundation
import Testing
@testable import AmikaCore

// Round 40 (the lead): their answer to "Morning or evening?" (round 39) books the order she asked about. HandsSlot holds
// it for one turn and 2 minutes; only a whole time of day or am/pm completes it (closed grammar, D-434); a flagged turn
// books nothing (D-138); a new order in that turn books its own thing and empties the slot; alarms are untouched. The
// tune set (Fixtures/hands_part_tune.json, made up) is the one amika-watch-bridge/tests/test_part_answer.py reads; it is
// never the reported set (D-450).

@Suite("Hands round 40: the answer to 'Morning or evening?' books the order she asked about")
struct HandsRound40Tests {
    struct Row: Decodable {
        var first: String
        var answer: String
        var want: String?
    }
    struct Set: Decodable {
        var answers: [Row]
        var look_alikes: [Row]
    }

    static func set() throws -> Set {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/hands_part_tune", withExtension: "json"))
        return try JSONDecoder().decode(Set.self, from: Data(contentsOf: url))
    }
    static let now = Date(timeIntervalSince1970: 1_796_148_300)  // Tue 2026-12-01 13:05 New York
    static let zone = TimeZone(identifier: "America/New_York")!
    static func clock(_ at: Date) -> HandsClock { HandsClock(now: at, timeZone: zone) }

    static func wall(_ b: HandsBooking) -> String {
        let at = Date(timeIntervalSince1970: b.fireAt)
        return "\(clock(now).format(at, "yyyy-MM-dd")) \(clock(now).format(at, "HH:mm"))"
    }

    /// One turn through the slot and the hands, as PhoneHands takes it (`care`: the turn's crisis verdict).
    static func take(_ slot: inout HandsSlot, _ said: String, at: Date, care: StreamCare? = nil) -> HandsReply? {
        slot.began()
        guard let read = slot.turn(said, now: at) else { return nil }
        guard let reply = Hands.reply(to: read.text, intent: read.intent, clock: clock(at), ledger: HandsLedger(),
                                      bridge: care, id: "x", among: read.among) else {
            slot.forget(keep: care == nil)
            return nil
        }
        return reply
    }

    static func booked(_ reply: HandsReply?) -> HandsBooking? {
        guard case .book(let b)? = reply?.actions.first else { return nil }
        return b
    }

    @Test func everyTuneAnswerBooksTheRightWallTime() throws {
        for row in try Self.set().answers {
            if HandsReminder.askBack(row.first, clock: Self.clock(Self.now)) != nil {  // speaks-first holds an ask-back
                let order = try #require(HandsReminder.withPart(order: row.first, said: row.answer), "\(row.answer)")
                let got = HandsReminder.askBack(order, clock: Self.clock(Self.now.addingTimeInterval(30)))?.askBack
                #expect(got.map { "\($0.day) \($0.at ?? "-")" } == row.want, "\(row.first) / \(row.answer)")
                continue
            }
            var slot = HandsSlot()
            let first = Self.take(&slot, row.first, at: Self.now)
            #expect(first?.text == HandsReminder.morningOrEvening && first?.actions.isEmpty == true, "\(row.first)")
            let b = Self.booked(Self.take(&slot, row.answer, at: Self.now.addingTimeInterval(30)))
            #expect(b.map(Self.wall) == row.want, "\(row.first) / \(row.answer)")
        }
    }

    @Test func aLookAlikeBooksNotThePendingOrder() throws {
        for row in try Self.set().look_alikes {
            #expect(HandsReminder.withPart(order: row.first, said: row.answer) == nil, "\(row.answer)")
            guard HandsReminder.askBack(row.first, clock: Self.clock(Self.now)) == nil else { continue }
            var slot = HandsSlot()
            _ = Self.take(&slot, row.first, at: Self.now)
            let pending = HandsReminder.askedFor(row.first)
            if let b = Self.booked(Self.take(&slot, row.answer, at: Self.now.addingTimeInterval(30))) {
                #expect(b.text != pending, "\(row.answer) booked the pending \(pending)")
            }
        }
    }

    /// The lead's bar: a new order in the answer turn books its own thing as today and empties the slot.
    @Test func aNewOrderInTheAnswerTurnBooksItsOwnAndEmptiesTheSlot() throws {
        var slot = HandsSlot()
        _ = Self.take(&slot, "remind me tomorrow at 7 to take my pills", at: Self.now)
        #expect(slot.asked?.kind == .part)
        let b = try #require(Self.booked(Self.take(&slot, "remind me at 8pm to stretch", at: Self.now.addingTimeInterval(20))))
        #expect(b.text == "stretch" && Self.wall(b) == "2026-12-01 20:00")
        #expect(slot.asked == nil)
        #expect(Self.booked(Self.take(&slot, "7pm", at: Self.now.addingTimeInterval(40))) == nil)
        var timerSlot = HandsSlot()
        _ = Self.take(&timerSlot, "remind me tomorrow at 6 to water the tomatoes", at: Self.now)
        let timer = try #require(Self.booked(Self.take(&timerSlot, "set a timer for 10 minutes", at: Self.now.addingTimeInterval(20))))
        #expect(timer.kind == .timer && timerSlot.asked == nil)
    }

    /// D-138: a flagged answer turn books nothing; a flagged first turn leaves nothing waiting.
    @Test func aFlaggedTurnBooksNothing() {
        let crisis = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["user"])
        var slot = HandsSlot()
        _ = Self.take(&slot, "remind me tomorrow at 7 to take my pills", at: Self.now)
        #expect(Self.take(&slot, "7pm", at: Self.now.addingTimeInterval(20), care: crisis) == nil)
        #expect(slot.asked == nil)
        #expect(Self.take(&slot, "7pm", at: Self.now.addingTimeInterval(40)) == nil)
        var flaggedFirst = HandsSlot()
        #expect(Self.take(&flaggedFirst, "remind me tomorrow at 7 to take my pills", at: Self.now, care: crisis) == nil)
        #expect(flaggedFirst.asked == nil)
        #expect(Self.booked(Self.take(&flaggedFirst, "7pm", at: Self.now.addingTimeInterval(20))) == nil)
    }

    /// One turn and 2 minutes, as the slot for a bare order.
    @Test func theSlotLastsOneTurnAndTwoMinutes() {
        var late = HandsSlot()
        _ = Self.take(&late, "remind me tomorrow at 7 to take my pills", at: Self.now)
        #expect(Self.booked(Self.take(&late, "7pm", at: Self.now.addingTimeInterval(HandsAsked.lasts + 1))) == nil)
        var other = HandsSlot()
        _ = Self.take(&other, "remind me tomorrow at 7 to take my pills", at: Self.now)
        #expect(Self.take(&other, "what's the weather like?", at: Self.now.addingTimeInterval(10)) == nil)
        #expect(Self.booked(Self.take(&other, "7pm", at: Self.now.addingTimeInterval(20))) == nil)
        var waiting = HandsSlot()
        _ = Self.take(&waiting, "remind me tomorrow at 7 to take my pills", at: Self.now)
        #expect(!waiting.awaitsAnswer(now: Self.now.addingTimeInterval(5)))  // a whole "never mind" stays her mind's
    }

    /// Alarms keep their reading (round 39): no question, nothing waits.
    @Test func alarmsAreUntouched() {
        var slot = HandsSlot()
        let reply = Self.take(&slot, "set an alarm for tomorrow at 7", at: Self.now)
        #expect(Self.booked(reply).map(Self.wall) == "2026-12-02 07:00")
        #expect(slot.asked == nil)
        #expect(HandsReminder.withPart(order: "set an alarm for tomorrow at 7", said: "pm") != nil)  // reader only; the slot never holds it
    }
}

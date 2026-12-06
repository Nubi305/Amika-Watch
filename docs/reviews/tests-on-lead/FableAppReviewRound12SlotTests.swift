// Review round 12 (docs/reviews/fable-app.md): the hands' two-minute slot, phone-hands 8eb0ee3. Made-up sentences only.
// On 8eb0ee3: 1 of 20 talk lines after a bare order books ("remind me" then "about tonight, it was so bad").
import Foundation
import Testing
@testable import AmikaCore
@Suite struct FableAppReviewRound12SlotTests {
    static let t0 = Date(timeIntervalSince1970: 1_000_000)
    @Test(arguments: [
        ("set a timer", "ten minutes ago I lost my job"), ("set a timer", "about five minutes of peace would be nice"),
        ("set a timer", "an hour ago he left"), ("set a timer", "in a minute I'm going to scream"),
        ("set a timer", "never mind"), ("set a timer", "I don't know"), ("set a timer", "for the rest of my life"),
        ("set an alarm", "tomorrow never comes"), ("set an alarm", "for when he comes home drunk"),
        ("set an alarm", "this morning was awful"), ("wake me up", "when it's over"), ("wake me up", "at the end of time"),
        ("remind me", "to stop loving him"), ("remind me", "why I bother"), ("remind me", "that I'm worthless at 5"),
        ("remind me", "tomorrow is another day"), ("remind me", "about tonight, it was so bad"),
        ("remind me", "to breathe"), ("set a reminder", "of her, every day"), ("set a timer", "five"),
    ])
    func talkAfterABareOrderBooksNothing(pair: (String, String)) {
        var slot = HandsSlot()
        _ = slot.turn(pair.0, now: Self.t0)
        let next = slot.turn(pair.1, now: Self.t0.addingTimeInterval(10))
        #expect(next == nil, "booked: \(String(describing: next))")
    }
    @Test func lateAnswerAndInterveningTurn() {
        var slot = HandsSlot()
        _ = slot.turn("set a timer", now: Self.t0)
        #expect(slot.turn("ten minutes", now: Self.t0.addingTimeInterval(121)) == nil)
        _ = slot.turn("set a timer", now: Self.t0)
        _ = slot.turn("I feel awful", now: Self.t0.addingTimeInterval(5))
        #expect(slot.turn("ten minutes", now: Self.t0.addingTimeInterval(10)) == nil)
        _ = slot.turn("set a timer", now: Self.t0)
        #expect(slot.turn("ten minutes", now: Self.t0.addingTimeInterval(10)) != nil)
    }
}

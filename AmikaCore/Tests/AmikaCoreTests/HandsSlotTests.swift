import Foundation
import Testing
@testable import AmikaCore

// D-422 round 3: a bare order reaches her hands, which ask; the one-turn slot (2 minutes) books the next turn's
// duration or time. Made-up sentences only.

private let t0 = Date(timeIntervalSince1970: 1_796_000_000)
private let ny = HandsClock(now: t0, timeZone: TimeZone(identifier: "America/New_York")!)

private func reply(_ r: (intent: HandsIntent, text: String, among: HandsListed?)?, at now: Date = t0, bridge: StreamCare? = nil) -> HandsReply? {
    guard let r else { return nil }
    return Hands.reply(to: r.text, intent: r.intent, clock: HandsClock(now: now, timeZone: ny.timeZone), ledger: HandsLedger(),
                       bridge: bridge, id: "slot1")
}

private func booked(_ r: HandsReply?) -> [HandsBooking] {
    (r?.actions ?? []).compactMap { if case .book(let b) = $0 { b } else { nil } }
}

@Suite("Hands: a bare order asks, and the next turn books (D-422)")
struct HandsSlotTests {
    @Test func patternsCompile() { #expect(HandsSlot.allPatternsCompile) }

    @Test func bareOrdersAsk() {
        let cases: [(String, HandsAsked.Kind, String)] = [
            ("set a timer", .timer, HandsTimer.cannotTimer), ("Could you set an alarm please", .alarm, HandsTimer.cannotAlarm),
            ("remind me", .reminder, HandsReminder.cannotSet), ("wake me up", .alarm, HandsTimer.cannotAlarm),
            ("Hey Amika, start a timer", .timer, HandsTimer.cannotTimer),
        ]
        for (said, kind, line) in cases {
            var slot = HandsSlot()
            let r = slot.turn(said, now: t0)
            #expect(reply(r)?.text == line, "\(said)")
            #expect(booked(reply(r)).isEmpty, "\(said)")
            #expect(slot.asked == HandsAsked(kind: kind, at: t0), "\(said)")
        }
        // Not bare: talk, a negation, or an order with more in it the guard did not take.
        for said in ["Please don't set a timer", "I set a timer", "set a timer on my grief", "remind me that it gets better",
                     "wake me up when this is over"] {
            var slot = HandsSlot()
            #expect(slot.turn(said, now: t0) == nil, "\(said)")
            #expect(slot.asked == nil, "\(said)")
        }
    }

    /// A bare order is the hands', not the Mac's tools (it was before the guard; it stays so).
    @Test func bareOrdersAreNotTheMacs() {
        for said in ["set a timer", "set an alarm", "remind me", "wake me up"] { #expect(MacNeed.of(said) == nil, "\(said)") }
    }

    @Test func theNextTurnBooks() throws {
        let cases: [(String, String, HandsBooking.Kind)] = [
            ("set a timer", "10 minutes", .timer), ("set a timer", "for half an hour", .timer),
            ("set an alarm", "7am", .alarm), ("wake me up", "tomorrow at 6:30", .alarm),
            ("remind me", "at 5pm to call the bank", .reminder), ("remind me", "in 20 minutes", .reminder),
        ]
        // ask-right step 5 (the lead, 2026-12-23 18:00): this row was "at 5 to call the bank", said at 19:53 in New
        // York, and pinned a reminder set silently for 5 in the morning. A bare hour that lands in the night is asked
        // about; with the half said (above) the next turn books as before.
        var bare = HandsSlot()
        _ = bare.turn("remind me", now: t0, timeZone: ny.timeZone)
        let asked = reply(bare.turn("at 5 to call the bank", now: t0.addingTimeInterval(30), timeZone: ny.timeZone), at: t0.addingTimeInterval(30))
        #expect(asked?.text == "5 in the morning or 5 in the evening?" && asked?.actions.isEmpty == true)
        for (order, answer, kind) in cases {
            var slot = HandsSlot()
            _ = slot.turn(order, now: t0)
            let later = t0.addingTimeInterval(30)
            let r = slot.turn(answer, now: later)
            let b = try #require(booked(reply(r, at: later)).first, "\(order) → \(answer)")
            #expect(b.kind == kind, "\(order) → \(answer)")
            #expect(slot.asked == nil, "one turn only")
        }
        var slot = HandsSlot()
        _ = slot.turn("set a timer", now: t0)
        let b = try #require(booked(reply(slot.turn("10 minutes", now: t0.addingTimeInterval(5)), at: t0.addingTimeInterval(5))).first)
        #expect(b.fireAt == t0.addingTimeInterval(5 + 600).timeIntervalSince1970)
    }

    @Test func anythingElseEmptiesTheSlot() {
        var slot = HandsSlot()
        _ = slot.turn("set a timer", now: t0)
        #expect(slot.turn("how was your day", now: t0.addingTimeInterval(10)) == nil)
        #expect(slot.asked == nil)
        #expect(slot.turn("10 minutes", now: t0.addingTimeInterval(20)) == nil, "the slot is gone")
        // Another hands request takes its own turn and empties the slot.
        _ = slot.turn("set an alarm", now: t0)
        #expect(slot.turn("what's on my calendar today", now: t0.addingTimeInterval(5))?.intent == .calendar)
        #expect(slot.turn("7am", now: t0.addingTimeInterval(10)) == nil)
        // A timer's slot does not take a clock time, nor an alarm's a bare duration with no time.
        _ = slot.turn("set a timer", now: t0)
        #expect(slot.turn("7am", now: t0.addingTimeInterval(5)) == nil)
        // Their answer with more words in it is not the answer.
        _ = slot.turn("set a timer", now: t0)
        #expect(slot.turn("10 minutes, I just can't anymore", now: t0.addingTimeInterval(5)) == nil)
        #expect(slot.asked == nil)
    }

    @Test func theSlotLastsTwoMinutes() {
        var slot = HandsSlot()
        _ = slot.turn("set a timer", now: t0)
        #expect(slot.turn("10 minutes", now: t0.addingTimeInterval(HandsAsked.lasts + 1)) == nil)
        _ = slot.turn("set a timer", now: t0)
        #expect(slot.turn("10 minutes", now: t0.addingTimeInterval(HandsAsked.lasts))?.intent == .timer)
    }

    @Test func deleteAllAndAFlaggedTurnEmptyIt() throws {
        var slot = HandsSlot()
        _ = slot.turn("set a timer", now: t0)
        slot.forget()  // PhoneHands.wipe (Delete All) and a flagged turn call it
        #expect(slot.asked == nil)
        #expect(slot.turn("10 minutes", now: t0.addingTimeInterval(5)) == nil)
        // The app: Delete All forgets the slot; a turn the hands do not take (flagged, or the Mac does it) too.
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let app = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        let wipe = try #require(app.range(of: "func wipe()"))
        #expect(app[wipe.upperBound...].prefix(400).contains("slot.forget()"))
        #expect(app.contains("guard var reply = await decide() else { slot.forget(keep: care == nil); after.forget(); return nil }"))
        #expect(app.contains("slot.turn(text, now: Date())"))
    }

    @Test func aFlaggedTurnBooksNothing() {
        let crisis = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["user"])
        // The answer turn, flagged by the turn's verdict: nothing booked, her brain answers with the card.
        var slot = HandsSlot()
        _ = slot.turn("set a timer", now: t0)
        let r = slot.turn("10 minutes", now: t0.addingTimeInterval(5))
        #expect(r?.intent == .timer)
        #expect(reply(r, at: t0.addingTimeInterval(5), bridge: crisis) == nil)
        // The bare order itself flagged: no line, nothing booked.
        var other = HandsSlot()
        #expect(reply(other.turn("set an alarm", now: t0), bridge: crisis) == nil)
        // Words the phrases flag after the order: not a bare order, not an answer.
        var third = HandsSlot()
        _ = third.turn("remind me", now: t0)
        #expect(booked(reply(third.turn("at 4pm to end it all", now: t0.addingTimeInterval(5)), at: t0.addingTimeInterval(5))).isEmpty)
    }

    /// The slot holds the kind asked for and when: no words of theirs.
    @Test func theSlotHoldsNoWords() {
        var slot = HandsSlot()
        _ = slot.turn("Could you set a timer for me please", now: t0)
        let asked = Mirror(reflecting: slot.asked as Any).children.first.map { Mirror(reflecting: $0.value) }
        #expect(asked?.children.map(\.label) == ["kind", "at", "among", "askedAgain", "kept", "thing"])  // among: booking ids she listed (round 18-a), never their words; askedAgain: round 22; kept: round 26; thing: real tasks round 1, below
        // Real tasks round 1 (D-3605): only an untimed errand reminder ("remind me to water the plants") holds
        // what to remind them of, for the slot's 2 minutes; a bare order holds no words.
        #expect(slot.asked?.thing == nil)
        #expect(Mirror(reflecting: slot).children.map(\.label) == ["asked", "begun", "answered", "notPicked", "calendarFollow"])  // calendarFollow: the day word she read and when (real tasks round 2)  // begun: a count of turns; answered: the question their last turn answered (round 22); notPicked: a kind (round 24-c)
    }
}

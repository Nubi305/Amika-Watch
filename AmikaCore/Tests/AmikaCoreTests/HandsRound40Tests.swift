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

    /// One turn through the slot and the hands, as PhoneHands takes it (`care`: the turn's crisis verdict): the slot reads
    /// the turn, then the screen is known, then the re-ask is decided, then Hands.reply.
    static func take(_ slot: inout HandsSlot, _ said: String, at: Date, care: StreamCare? = nil) -> HandsReply? {
        slot.began()
        guard let read = slot.turn(said, now: at) else { return nil }
        if slot.partAgain, !slot.askAgain(flagged: care != nil || CrisisBackstop.matches(said)) {
            slot.forget()
            return nil
        }
        let turnClock = HandsClock(now: at, timeZone: zone, dayFrom: slot.dayFrom)
        guard let reply = Hands.reply(to: read.text, intent: read.intent, clock: turnClock, ledger: HandsLedger(),
                                      bridge: care, id: "x", among: read.among) else {
            slot.forget(keep: care == nil)
            return nil
        }
        var said = reply
        said.text = slot.line(reply.text)
        return said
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

    /// The lead's ruling 2 (D-138): a flagged turn between the question and the answer empties the slot, so no later
    /// turn completes an order that was pending across it, whether the hands read that turn or another path took it.
    @Test func aFlaggedTurnBetweenEmptiesTheSlot() {
        let crisis = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["user"])
        var slot = HandsSlot()
        _ = Self.take(&slot, "remind me tomorrow at 7 to take my pills", at: Self.now)
        #expect(slot.asked?.order != nil)
        #expect(Self.take(&slot, "I can't do this anymore", at: Self.now.addingTimeInterval(10), care: crisis) == nil)
        #expect(slot.asked == nil && slot.dayFrom == nil)
        #expect(Self.booked(Self.take(&slot, "evening", at: Self.now.addingTimeInterval(20))) == nil)
        // The flagged answer itself: nothing booked, nothing left.
        var answer = HandsSlot()
        _ = Self.take(&answer, "remind me tomorrow at 7 to take my pills", at: Self.now)
        #expect(Self.take(&answer, "evening", at: Self.now.addingTimeInterval(10), care: crisis) == nil)
        #expect(answer.asked == nil && answer.dayFrom == nil)
        #expect(Self.booked(Self.take(&answer, "evening", at: Self.now.addingTimeInterval(20))) == nil)
        // A flagged turn another path answers (it only begins here): the next turn finds the slot empty.
        var other = HandsSlot()
        _ = Self.take(&other, "remind me tomorrow at 7 to take my pills", at: Self.now)
        other.began()
        #expect(Self.booked(Self.take(&other, "evening", at: Self.now.addingTimeInterval(20))) == nil)
        #expect(other.asked == nil)
    }

    /// The lead's ruling 3: the day words are read by the order turn's clock. Said at 23:59, answered at 00:01: the
    /// day after the order turn's date, and her line says it as from now.
    @Test func aMidnightBetweenTheTwoTurnsKeepsTheDay() throws {
        let said = Date(timeIntervalSince1970: 1_796_187_540)  // Tue 2026-12-01 23:59 New York
        #expect(Self.clock(said).format(said, "yyyy-MM-dd HH:mm") == "2026-12-01 23:59")
        var slot = HandsSlot()
        let first = Self.take(&slot, "remind me tomorrow at 7 to take my pills", at: said)
        #expect(first?.text == HandsReminder.morningOrEvening)
        let reply = Self.take(&slot, "evening", at: said.addingTimeInterval(120))
        let b = try #require(Self.booked(reply))
        #expect(Self.wall(b) == "2026-12-02 19:00")
        #expect(reply?.text == "Okay. I'll remind you at 7pm to take your pills.")
        #expect(slot.dayFrom == said)
        _ = slot.turn("thanks", now: said.addingTimeInterval(130))
        #expect(slot.dayFrom == nil)
        var friday = HandsSlot()
        let thursday = said.addingTimeInterval(2 * 86_400)  // Thu 2026-12-03 23:59
        _ = Self.take(&friday, "remind me on Friday at 7 to call Jo", at: thursday)
        let f = try #require(Self.booked(Self.take(&friday, "morning", at: thursday.addingTimeInterval(90))))
        #expect(Self.wall(f) == "2026-12-04 07:00")
        // Without the order turn's clock the same text would read tomorrow from 00:01: the day it must not book.
        let plain = HandsReminder.answer("remind me tomorrow at 7pm to take my pills",
                                         clock: Self.clock(said.addingTimeInterval(120)), id: "x")
        #expect(plain?.reminder?.day == "2026-12-03")
    }

    /// The lead's ruling 1 (D-422): the pending order lives in memory only. Neither the slot nor its question can be
    /// encoded, and no source outside HandsSlot reads the order.
    @Test func thePendingOrderStaysInMemory() throws {
        var slot = HandsSlot()
        _ = Self.take(&slot, "remind me tomorrow at 7 to take my pills", at: Self.now)
        let asked = try #require(slot.asked)
        #expect(asked.order != nil)
        #expect(!((slot as Any) is any Encodable) && !((asked as Any) is any Encodable))
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        var readers: [String] = []
        for dir in ["AmikaCore/Sources", "AmikaPhone", "AmikaWatch"] {
            guard let files = FileManager.default.enumerator(at: root.appendingPathComponent(dir), includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in files where url.pathExtension == "swift" && url.lastPathComponent != "HandsSlot.swift" {
                let text = try String(contentsOf: url, encoding: .utf8)
                if text.contains("asked?.order") || text.contains("asked!.order") || text.contains(".asked.order") {
                    readers.append(url.lastPathComponent)
                }
            }
        }
        #expect(readers.isEmpty, "\(readers)")
        slot.forget()
        #expect(slot.asked == nil)
    }

    static let cat = "remind me on Saturday at 7 to feed the cat"

    /// The lead's classes on the stranger set, through the slot as the iPhone takes them (rows made up: D-450).
    @Test func theLeadsClassesBookTheirTime() throws {
        let rows: [(String, String)] = [
            ("8pm", "2026-12-05 20:00"), ("7:30pm", "2026-12-05 19:30"), ("quarter past 7 in the evening", "2026-12-05 19:15"),
            ("half past six in the morning", "2026-12-05 06:30"), ("twenty to eight pm", "2026-12-05 19:40"),
            ("evening, once I'm off work", "2026-12-05 19:00"), ("morning please, before I leave", "2026-12-05 07:00"),
            ("evning", "2026-12-05 19:00"), ("mornig", "2026-12-05 07:00"), ("sorry, evening", "2026-12-05 19:00"),
            ("evening pls", "2026-12-05 19:00"), ("Evening. 7pm.", "2026-12-05 19:00"),
        ]
        for (said, want) in rows {
            var slot = HandsSlot()
            #expect(Self.take(&slot, Self.cat, at: Self.now)?.text == HandsReminder.morningOrEvening)
            let reply = Self.take(&slot, said, at: Self.now.addingTimeInterval(30))
            let b = try #require(Self.booked(reply), "\(said)")
            #expect(Self.wall(b) == want, "\(said)")
            #expect(reply?.text.contains("Saturday") == true, "\(said): \(reply?.text ?? "-")")
        }
        for said in ["8", "evening, 8", "Evening. 7am.", "evening, but not tomorrow", "light"] {
            var slot = HandsSlot()
            _ = Self.take(&slot, Self.cat, at: Self.now)
            #expect(Self.booked(Self.take(&slot, said, at: Self.now.addingTimeInterval(30))) == nil, "\(said)")
        }
    }

    /// The lead's ruling: a part of the day or a clock that does not parse gets ONE fixed re-ask, and the slot one more
    /// turn; never twice, never on a flagged turn, never on a look-alike with neither.
    @Test func aTurnThatDoesNotParseIsAskedOnceMore() throws {
        var slot = HandsSlot()
        _ = Self.take(&slot, Self.cat, at: Self.now)
        let again = Self.take(&slot, "evening, but not tomorrow", at: Self.now.addingTimeInterval(20))
        #expect(again?.text == HandsReminder.partAgain && again?.actions.isEmpty == true)
        #expect(slot.asked?.kind == .part && slot.asked?.askedAgain == true)
        let b = try #require(Self.booked(Self.take(&slot, "evening", at: Self.now.addingTimeInterval(40))))
        #expect(Self.wall(b) == "2026-12-05 19:00")

        var twice = HandsSlot()
        _ = Self.take(&twice, Self.cat, at: Self.now)
        #expect(Self.take(&twice, "8", at: Self.now.addingTimeInterval(20))?.text == HandsReminder.partAgain)
        #expect(Self.take(&twice, "9", at: Self.now.addingTimeInterval(40)) == nil)
        #expect(twice.asked == nil)
        #expect(Self.booked(Self.take(&twice, "evening", at: Self.now.addingTimeInterval(60))) == nil)

        let crisis = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["user"])
        var flagged = HandsSlot()
        _ = Self.take(&flagged, Self.cat, at: Self.now)
        #expect(Self.take(&flagged, "8", at: Self.now.addingTimeInterval(20), care: crisis) == nil)
        #expect(flagged.asked == nil && !flagged.partAgain)
        #expect(Self.booked(Self.take(&flagged, "evening", at: Self.now.addingTimeInterval(40))) == nil)

        for said in ["what's the weather like?", "never mind", "thanks", "I have 2 kids", "evening, when I want to die"] {
            var look = HandsSlot()
            _ = Self.take(&look, Self.cat, at: Self.now)
            #expect(Self.take(&look, said, at: Self.now.addingTimeInterval(20))?.text != HandsReminder.partAgain, "\(said)")
            #expect(look.asked == nil, "\(said)")
        }

        var order = HandsSlot()
        _ = Self.take(&order, Self.cat, at: Self.now)
        let own = try #require(Self.booked(Self.take(&order, "remind me at 8pm to stretch", at: Self.now.addingTimeInterval(20))))
        #expect(own.text == "stretch" && order.asked == nil)
    }

    /// The lead's rulings on the second stranger set: a move to a full clock wrapped in a correction books it; a long
    /// reason clause books; a cancel phrase is honoured (slot emptied, nothing booked, no re-ask).
    @Test func aMoveACancelAndALongReason() throws {
        let rows: [(String, String)] = [
            ("move it to 8pm", "2026-12-05 20:00"), ("make it 7:30pm", "2026-12-05 19:30"), ("8pm instead", "2026-12-05 20:00"),
            ("actually 8 pm", "2026-12-05 20:00"), ("7.30pm", "2026-12-05 19:30"), ("8pm sharp", "2026-12-05 20:00"),
            ("no, evening", "2026-12-05 19:00"),
            ("evening, once I am off work and have picked up the kids from school", "2026-12-05 19:00"),
        ]
        for (said, want) in rows {
            var slot = HandsSlot()
            _ = Self.take(&slot, Self.cat, at: Self.now)
            let b = try #require(Self.booked(Self.take(&slot, said, at: Self.now.addingTimeInterval(30))), "\(said)")
            #expect(Self.wall(b) == want, "\(said)")
        }
        for said in ["never mind", "cancel that", "forget it", "scratch that", "don't bother", "don't remind me",
                     "evening, actually cancel it", "Never mind 8pm"] {
            var slot = HandsSlot()
            _ = Self.take(&slot, Self.cat, at: Self.now)
            #expect(Self.take(&slot, said, at: Self.now.addingTimeInterval(20)) == nil, "\(said)")
            #expect(slot.asked == nil && !slot.partAgain, "\(said)")
            #expect(Self.booked(Self.take(&slot, "evening", at: Self.now.addingTimeInterval(40))) == nil, "\(said)")
        }
        var long = HandsSlot()
        _ = Self.take(&long, Self.cat, at: Self.now)
        let said = "evening, once I am off work and have picked up the kids from the school after the long practice"
        #expect(Self.take(&long, said, at: Self.now.addingTimeInterval(20))?.text == HandsReminder.partAgain)
    }

    /// The lead's ruling: the re-ask is decided only after the turn's crisis screen. A stub screen flags a turn that
    /// carries a clock and no backstop phrase: no re-ask, the slot empties, and a later answer books nothing.
    @Test func theReAskWaitsForTheScreen() {
        let said = "8, whatever, it doesn't matter"
        #expect(!CrisisBackstop.matches(said) && HandsReminder.partAsksAgain(said))
        var slot = HandsSlot()
        _ = Self.take(&slot, Self.cat, at: Self.now)
        slot.began()
        #expect(slot.turn(said, now: Self.now.addingTimeInterval(20)) != nil)
        #expect(slot.partAgain && slot.asked == nil)  // read, not yet armed: the screen comes first
        let screen = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["user"])  // the stub's verdict
        let armed = slot.askAgain(flagged: screen != nil)
        #expect(!armed)
        #expect(slot.asked == nil && !slot.partAgain && slot.dayFrom == nil)
        #expect(slot.line(HandsReminder.morningOrEvening) == HandsReminder.morningOrEvening)
        #expect(Self.booked(Self.take(&slot, "evening", at: Self.now.addingTimeInterval(40))) == nil)
        // Unflagged, the same turn is asked again and the slot waits.
        var calm = HandsSlot()
        _ = Self.take(&calm, Self.cat, at: Self.now)
        #expect(Self.take(&calm, said, at: Self.now.addingTimeInterval(20))?.text == HandsReminder.partAgain)
        #expect(calm.asked?.kind == .part)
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

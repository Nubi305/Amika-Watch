import Foundation
import Testing
@testable import AmikaCore

// Round 39 (the lead): a bare clock with a day, no am/pm, no part of the day: 1-5 pm, 6-7 she asks morning or evening
// and books nothing, 8-11 am, 12 noon. With no day, unchanged. Alarms keep their reading. The made-up set
// (Fixtures/hands_day_rule_set.json) is the one amika-watch-bridge/tests/test_day_rule.py reads.

@Suite("Hands round 39: a bare clock with a day is read pm, am or asked")
struct HandsRound39Tests {
    struct Row: Decodable {
        var `class`: String
        var said: String
        var want: String
    }
    struct Set: Decodable {
        var now: String
        var zone: String
        var reminders: [Row]
        var ask_backs: [Row]
    }

    static func set() throws -> Set {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/hands_day_rule_set", withExtension: "json"))
        return try JSONDecoder().decode(Set.self, from: Data(contentsOf: url))
    }
    static let clock = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: TimeZone(identifier: "America/New_York")!)

    @Test func theClockIsTheSets() throws {
        let s = try Self.set()
        #expect(ISO8601DateFormatter().date(from: s.now) == Self.clock.now)
        #expect(s.zone == Self.clock.timeZone.identifier)
    }

    @Test func remindersReadTheDayRule() throws {
        for row in try Self.set().reminders {
            let got = try #require(HandsReminder.answer(row.said, clock: Self.clock, id: "x"), "\(row.said)")
            #expect(got.kind == .reminder, "\(row.said)")
            if row.want == "ask" {
                #expect(got == HandsReminderAnswer(text: HandsReminder.morningOrEvening), "\(row.said)")
            } else {
                #expect(got.reminder.map { "\($0.day) \($0.at)" } == row.want, "\(row.said): \(got.text)")
            }
        }
    }

    @Test func askBacksReadTheDayRule() throws {
        for row in try Self.set().ask_backs {
            let got = try #require(HandsReminder.askBack(row.said, clock: Self.clock), "\(row.said)")
            #expect(got.kind == .askBack, "\(row.said)")
            if row.want == "ask" {
                #expect(got == HandsReminderAnswer(text: HandsReminder.morningOrEvening, kind: .askBack), "\(row.said)")
            } else {
                #expect(got.askBack.map { "\($0.day) \($0.at ?? "-")" } == row.want, "\(row.said): \(got.text)")
            }
        }
    }

    @Test func everyClassIsInTheSet() throws {
        let s = try Self.set()
        let classes = Swift.Set((s.reminders + s.ask_backs).map(\.class))
        #expect(classes.isSuperset(of: ["1-5 pm", "6-7 ask", "8-11 am", "12 noon", "part of day wins", "am/pm wins", "no day unchanged"]))
    }

    /// Through the hands: "Morning or evening?" and no booking.
    @Test func theHandsAskAndBookNothing() {
        for said in ["remind me next Friday at 7 to call Sam", "remind me tomorrow at 6 to water the tomatoes"] {
            let reply = Hands.reply(to: said, intent: .reminder, clock: Self.clock, ledger: HandsLedger(), bridge: nil)
            #expect(reply?.text == HandsReminder.morningOrEvening, "\(said)")
            #expect(reply?.actions.isEmpty == true, "\(said)")
        }
    }

    /// Alarms keep their reading: the next such hour on that day, the earlier one (round 39 is reminders and ask-backs).
    @Test func alarmsAreUnchanged() {
        let cases = ["set an alarm for tomorrow at 7": "2026-12-02 07:00", "set an alarm for Friday at 3": "2026-12-04 03:00",
                     "set an alarm for tomorrow at 9": "2026-12-02 09:00"]
        for (said, want) in cases {
            let reply = HandsTimer.alarm(said, clock: Self.clock, id: "x")
            guard case .book(let b)? = reply.actions.first else { Issue.record("no booking: \(said) \(reply.text)"); continue }
            let at = Date(timeIntervalSince1970: b.fireAt)
            #expect("\(Self.clock.format(at, "yyyy-MM-dd")) \(Self.clock.format(at, "HH:mm"))" == want, "\(said)")
        }
    }
}

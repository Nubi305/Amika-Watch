import Foundation
import Testing
@testable import AmikaCore

// Round 38 (the lead): an order to her to ask him later, read on the made-up set (Fixtures/hands_ask_back_set.json),
// which amika-watch-bridge/tests/test_ask_back.py reads too. Clock: Tue 2026-12-01 13:05 New York.

@Suite("Hands round 38: an order to ask him later is read with his words and the time he said")
struct HandsAskBackTests {
    struct Row: Decodable {
        var said: String
        var thing: String?
        var day: String
        var at: String?
        var tonight: Bool
        var after: Bool
        var part: String?
    }
    struct Taken: Decodable {
        var said: String
        var thing: String?
    }
    struct Set: Decodable {
        var now: String
        var zone: String
        var asks: [Row]
        var look_alikes: [String]
        var cannot: [String]
        var taken_back: [Taken]
        var taken_back_look_alikes: [String]
    }

    static func set() throws -> Set {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/hands_ask_back_set", withExtension: "json"))
        return try JSONDecoder().decode(Set.self, from: Data(contentsOf: url))
    }
    static let clock = HandsClock(now: Date(timeIntervalSince1970: 1_796_148_300), timeZone: TimeZone(identifier: "America/New_York")!)

    @Test func theClockIsTheSets() throws {
        let s = try Self.set()
        #expect(ISO8601DateFormatter().date(from: s.now) == Self.clock.now)
    }

    /// 40 of 40 asks: the thing string-equal to his words, the time exact.
    @Test func everyAskReadsItsThingAndTime() throws {
        let s = try Self.set()
        var read = 0
        for row in s.asks {
            let got = HandsReminder.askBack(row.said, clock: Self.clock)
            let want = HandsAskBack(thing: row.thing, day: row.day, at: row.at, tonight: row.tonight, after: row.after, part: row.part)
            #expect(got?.kind == .askBack && got?.askBack == want, "\(row.said)")
            if let thing = row.thing { #expect(row.said.contains(thing), "\(row.said)") }
            if got?.askBack == want { read += 1 }
        }
        #expect(read == s.asks.count && read >= 32, "asks read \(read) of \(s.asks.count)")
    }

    @Test func lookAlikesStayTalk() throws {
        let s = try Self.set()
        let read = s.look_alikes.filter { HandsReminder.askBack($0, clock: Self.clock) != nil }
        #expect(read.isEmpty, "look-alikes read: \(read)")
    }

    @Test func aTimeSheCannotKeepSaysSo() throws {
        for said in try Self.set().cannot {
            #expect(HandsReminder.askBack(said, clock: Self.clock) == HandsReminderAnswer(text: HandsReminder.askBackCannot, kind: .askBack), "\(said)")
        }
    }

    @Test func aLaterTakeBackAndItsLookAlikes() throws {
        let s = try Self.set()
        for row in s.taken_back {
            let got = HandsReminder.askBackTakenBack(row.said)
            #expect(got != nil && got?.thing == row.thing, "\(row.said)")
        }
        #expect(s.taken_back_look_alikes.filter { HandsReminder.askBackTakenBack($0) != nil }.isEmpty)
    }

    /// The reminder path is untouched: a reminder is never an ask-back, an ask-back never a reminder or a hands turn.
    @Test func aReminderStaysAReminder() {
        let said = "remind me at 4pm to ask my boss how the review went"
        #expect(HandsReminder.answer(said, clock: Self.clock)?.reminder != nil)
        #expect(HandsReminder.answer(said, clock: Self.clock)?.kind == .reminder)
        #expect(HandsReminder.askBack(said, clock: Self.clock) == nil)
        #expect(HandsReminder.answer("ask me tomorrow how the interview went", clock: Self.clock) == nil)
        #expect(Hands.intent("ask me tomorrow how the interview went") == nil)
    }

    @Test func herLineSaysHisThingAsHers() {
        let got = HandsReminder.askBack("ask me tomorrow how my interview went", clock: Self.clock)
        #expect(got?.text == "Okay. I'll ask you tomorrow how your interview went.")
        #expect(got?.askBack?.thing == "how my interview went")
        #expect(HandsReminder.askBack("please check in with me after my appointment on Friday", clock: Self.clock)?.text
                == "Okay. I'll check in with you after your appointment on Friday.")
    }
}

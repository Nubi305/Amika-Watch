import Foundation
import Testing
@testable import AmikaCore

/// What they told her that is today comes up on their first greeting of the day (MemoryRules.todayLine,
/// docs/briefs/her-voice.md): "good morning" on the appointment's day said nothing of it. The day after is still the
/// follow-up's. The twin of amika-brain/tests/test_today_line.py, which also holds the two wordings to one. Fixed
/// clock (R-024); made-up lines (D-009).
@Suite("her-voice: what they told her is today, on their first greeting of the day")
struct MemoryTodayLineTests {
    typealias Clock = MemoryStoreForgetTests.Clock
    static let evening = MemoryStoreForgetTests.noon + 8 * 3600
    static let told = "I have a dentist appointment tomorrow at 3pm"

    static func store() throws -> (MemoryStore, Clock) {
        let clock = Clock(evening)
        let store = try MemoryStoreForgetTests.store(clock)
        try MemoryStoreForgetTests.say(store, "t1", told, at: evening, reply: "Mm.")
        return (store, clock)
    }

    @Test("A greeting on the day is given the line, and nothing is marked")
    func onTheDay() throws {
        let (store, clock) = try Self.store()
        clock.set(Self.evening + 12 * 3600)  // 8:00 the next morning
        let found = try store.recall("good morning")
        #expect(found.followUp.isEmpty && found.today.hasPrefix("Today is the day of something he told you (on "), "\(found.today)")
        #expect(found.today.contains(", yesterday he said: \"\(Self.told)\").") && found.block().contains(found.today))
        #expect(try store.threads().map(\.state) == ["open"])  // the day after is still the follow-up's
        store.close()
    }

    @Test("Not before the day; the day after it is the follow-up")
    func beforeAndAfter() throws {
        let (store, clock) = try Self.store()
        clock.set(Self.evening + 3600)
        #expect(try store.recall("hey").today.isEmpty)
        clock.set(Self.evening + 36 * 3600)
        let found = try store.recall("good morning")
        #expect(found.today.isEmpty && found.followUp.contains("how it went"))
        store.close()
    }

    @Test("Only a greeting, and only before they have talked that day")
    func onceADay() throws {
        let (store, clock) = try Self.store()
        clock.set(Self.evening + 12 * 3600)
        #expect(try store.recall("what should I have for breakfast?").today.isEmpty)
        #expect(try !store.recall("good morning").today.isEmpty)
        try store.addTurn(turnId: "t2", userText: "good morning", replyText: "Morning.", replyRaw: "Morning.", at: clock.now)
        clock.set(Self.evening + 13 * 3600)
        #expect(try store.recall("hey").today.isEmpty)
        store.close()
    }

    @Test("Not on a flagged turn, not on her own note, never from a turn the crisis screen flagged; a look may see it")
    func quiet() throws {
        let (store, clock) = try Self.store()
        clock.set(Self.evening + 12 * 3600)
        #expect(try store.recall("good morning", calm: false).today.isEmpty)
        #expect(try store.recall("good morning", note: true).today.isEmpty)
        #expect(try !store.recall("good morning", mark: false).today.isEmpty)
        try store.markFlagged(turnId: "t1")
        clock.set(Self.evening + 12 * 3600)
        #expect(try store.recall("good morning", mark: false).today.isEmpty)
        store.close()
    }
}

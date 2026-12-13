import Foundation
import Testing
@testable import AmikaCore

/// Round 24 (lead, item F): every case of Fixtures/round24.json gives in Swift the thread state Python gave ("got",
/// recorded by tools/round24_sets.py; the bars are held by amika-brain/tests/test_round24.py). A thread settles when he
/// tells how its thing went in a closed past form (MemoryRules.toldOutcome), and stays open when he only mentions it.
/// Times are UTC noon to 1 pm. Made-up text only.
@Suite(.serialized)
struct MemoryRound24Tests {
    final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Double
        init(_ value: Double) { self.value = value }
        var now: Double { lock.lock(); defer { lock.unlock() }; return value }
        func set(_ v: Double) { lock.lock(); value = v; lock.unlock() }
    }

    static func sets() throws -> [String: [String: [[String: Any]]]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/round24", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: [[String: Any]]]])
    }

    static func got(_ item: [String: Any]) throws -> String {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-round24-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let clock = Clock(item["open_at"] as! Double)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now },
                                    zone: TimeZone(identifier: "UTC")!)
        var turns: [(Double, String, String)] = [(item["open_at"] as! Double, item["open"] as! String, "Mm.")]
        if let prev = item["prev"] as? [String] { turns.append((item["prev_at"] as! Double, prev[0], prev[1])) }
        turns.append((item["said_at"] as! Double, item["said"] as! String, "Mm."))
        for (i, (at, his, hers)) in turns.enumerated() {
            clock.set(at)
            try store.addTurn(turnId: String(i), userText: his, replyText: hers, replyRaw: hers)
            _ = try store.learnFrom(his)
        }
        return try store.threads().first?.state ?? "no-thread"
    }

    @Test func eachCaseGivesWhatPythonGave() throws {
        let sides = try Self.sets()
        var count = 0
        for (side, classes) in sides {
            for (cls, items) in classes {
                for item in items {
                    count += 1
                    let mine = try Self.got(item)
                    #expect(mine == item["got"] as? String, "\(side)/\(cls): \(item["said"]!) gave \(mine), Python \(item["got"]!)")
                }
            }
        }
        #expect(count == 60)
    }

    @Test(arguments: [
        ("The interview was fine.", "interview bakery", false, true),
        ("It went great, I got it!", "interview", true, true),
        ("It went great, I got it!", "interview", false, false),
        ("Still nervous about the interview.", "interview", false, false),
        ("The interview got moved to next Tuesday.", "interview", false, false),
        ("Was the interview okay, do you think?", "interview", false, false),
        ("I've got the interview at ten.", "interview", false, false),
    ])
    func toldOutcome(_ text: String, _ topic: String, _ named: Bool, _ told: Bool) {
        #expect(MemoryRules.toldOutcome(text, topic: MemoryRules.stems(topic), named: named) == told)
    }

    /// F-1 (lead, MUST): another person's possessive before the thing never settles his thread (test_round24.py `F1`).
    @Test(arguments: [
        ("Dev's interview went well.", "My interview is on Thursday.", false),
        ("Her exam went fine.", "My exam is on Friday.", false),
        ("My sister's exam went fine.", "My exam is on Friday.", false),
        ("Dev's job interview went well.", "My job interview is Friday.", false),
        ("Dev's interview went well, and mine went great too.", "My interview is on Thursday.", true),
        ("Dev's interview went well for me too.", "My interview is on Thursday.", true),
        ("I told her the interview went great.", "My interview is on Thursday.", true),
        ("Today's interview went well.", "My interview is on Thursday.", true),
        ("Monday's interview went well.", "My interview is on Thursday.", true),
        ("The interview went well.", "My interview is on Thursday.", true),
        ("Dev's interview went well.", "Dev's interview is on Friday.", true),
        ("Her exam went fine.", "My sister has her exam on Friday.", true),
        ("Mum's scan was clear.", "Mum has a scan on Wednesday.", true),
        ("My sister's exam went fine.", "My sister's exam is on Friday.", true),
        ("Their wedding was beautiful.", "My cousin's wedding is Saturday.", true),
        ("Their wedding was beautiful.", "Our wedding is Saturday.", false),
    ])
    func anothersThingNeverSettlesHisThread(_ text: String, _ thread: String, _ told: Bool) {
        #expect(MemoryRules.toldOutcome(text, topic: MemoryRules.topic(thread), named: false, thread: thread) == told)
    }

    /// The lead's F (b), memory.py's test of the same name: looking forward to an open thread's day is that thread.
    @Test(arguments: ["Friday cannot come soon enough.", "I can't wait for Friday!", "Counting down to Friday.",
                      "Friday needs to hurry up."])
    func lookingForwardToAnOpenThreadsDayOpensNoSecondThread(_ later: String) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-anticipation-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let start = 1796572800.0  // Sun 2026-12-06 12:00 UTC
        let clock = Clock(start)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now },
                                    zone: TimeZone(identifier: "UTC")!)
        for (n, text) in ["My interview is on Friday.", later].enumerated() {
            clock.set(start + Double(n) * 3600)
            try store.addTurn(turnId: "t\(n)", userText: text, replyText: "Mm.", replyRaw: "Mm.")
            _ = try store.learnFrom(text)
        }
        #expect(try store.threads().filter { $0.state == "open" }.map(\.text) == ["My interview is on Friday."])
    }

    /// The lead's D-467 fix round, memory.py's `test_d467_fix_round`.
    @Test(arguments: [
        ("They moved my audition to next Friday.", false, "open", nil as String?),
        ("They moved my audition to Saturday.", false, "open", "2026-12-12"),
        ("my brother's wedding was great though", true, "asked", "2026-12-10"),
        ("The audition went fine.", true, "settled", "2026-12-10"),
        ("it's not happening anymore", false, "settled", "2026-12-10"),
        ("my mate's audition went badly", true, "asked", "2026-12-10"),
        ("oh mine hasn't happened, but Priya's went great", true, "asked", "2026-12-10"),
        ("my sister ran hers in record time", true, "asked", "2026-12-10"),
    ])
    func d467FixRound(_ later: String, _ asked: Bool, _ state: String, _ day: String?) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-d467-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let start = 1796572800.0  // Sun 2026-12-06 12:00 UTC
        let clock = Clock(start)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now },
                                    zone: TimeZone(identifier: "UTC")!)
        try store.addTurn(turnId: "t0", userText: "My audition is on Thursday.", replyText: "Mm.", replyRaw: "Mm.")
        _ = try store.learnFrom("My audition is on Thursday.")
        let key = try #require(try store.threads().first).key
        clock.set(start + (asked ? 5 : 2) * 86400)
        if asked { try store.markAsked(key: key, at: clock.now - 60) }
        try store.addTurn(turnId: "t1", userText: later, replyText: "Mm.", replyRaw: "Mm.")
        _ = try store.learnFrom(later)
        let got = try store.threads().map { "\($0.text)|\($0.state)|\($0.eventOn ?? "nil")" }
        #expect(got == ["My audition is on Thursday.|\(state)|\(day ?? "nil")"])
    }

    @Test func d467ALowerCaseNameIsAnotherPersons() {
        #expect(!MemoryRules.toldOutcome("sam's audition went great", topic: MemoryRules.topic("My audition is on Thursday."),
                                         named: false, thread: "My audition is on Thursday."))
    }

    /// memory.py `test_d467_a_call_off_opens_a_thread_only_for_his_hurt`.
    @Test(arguments: [
        ("I'm out of the 10k on Sunday, I twisted my ankle.", true),
        ("I'm not going to the 10k on Sunday anymore.", false),
    ])
    func d467ACallOffOpensAThreadOnlyForHisHurt(_ line: String, _ opens: Bool) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-d467h-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { 1796572800.0 },
                                    zone: TimeZone(identifier: "UTC")!)
        try store.addTurn(turnId: "t0", userText: line, replyText: "Mm.", replyRaw: "Mm.")
        _ = try store.learnFrom(line)
        #expect(try !store.threads().isEmpty == opens)
    }

    /// The lead's F2 follow-up, memory.py `test_f2_a_delay_opens_and_settles_nothing_and_a_bare_call_off_retires`.
    @Test(arguments: [
        ("It's off.", false, "settled|2026-12-10"),
        ("They cancelled it.", false, "settled|2026-12-10"),
        ("Called it off.", true, "settled|2026-12-10"),
        ("It was cancelled last year too.", false, "open|2026-12-10"),
        ("I'm not going to the gym anymore.", false, "open|2026-12-10"),
        ("they pushed my callback to next Friday", false, "open|2026-12-10"),
        ("It got moved to next Friday.", true, "asked|2026-12-10"),
        ("Postponed, no new date yet.", true, "asked|2026-12-10"),
        ("They changed my audition to the following Thursday.", false, "open|nil"),
        ("not happening anymore lol", false, "settled|2026-12-10"),
        ("pulled out. done", false, "settled|2026-12-10"),
    ])
    func f2ADelayOpensAndSettlesNothingAndABareCallOffRetires(_ later: String, _ asked: Bool, _ thread: String) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-f2-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let start = 1796572800.0  // Sun 2026-12-06 12:00 UTC
        let clock = Clock(start)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now },
                                    zone: TimeZone(identifier: "UTC")!)
        try store.addTurn(turnId: "t0", userText: "My audition is on Thursday.", replyText: "Mm.", replyRaw: "Mm.")
        _ = try store.learnFrom("My audition is on Thursday.")
        clock.set(start + 2 * 86400)
        if asked { try store.markAsked(key: try #require(try store.threads().first).key, at: clock.now - 60) }
        try store.addTurn(turnId: "t1", userText: later, replyText: "Mm.", replyRaw: "Mm.")
        _ = try store.learnFrom(later)
        let got = try store.threads().map { "\($0.text)|\($0.state)|\($0.eventOn ?? "nil")" }
        #expect(got == ["My audition is on Thursday.|" + thread])
    }

    /// memory.py `test_f2_a_weekday_with_a_date_is_the_date`.
    @Test(arguments: [
        ("viewing's postponed to Wednesday the 16th", "2026-12-16" as String?),
        ("Friday, 18th", "2026-12-18"),
        ("on Friday the 1st", "2027-01-01"),
        ("on Friday", "2026-12-11"),
        ("Friday the 40th", nil),
    ])
    func f2AWeekdayWithADateIsTheDate(_ text: String, _ day: String?) throws {
        let said = try #require(MemoryDay(year: 2026, month: 12, day: 8))
        #expect(MemoryRules.eventDate(text, said: said)?.iso == day)
    }
}

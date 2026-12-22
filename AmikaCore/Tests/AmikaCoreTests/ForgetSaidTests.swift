import Foundation
import Testing
@testable import AmikaCore

/// Review 67 A: "Forget that." is the last thing they told her, whatever kind of note it became, in every store that
/// holds it. The Mac's twin is amika-brain/tests/test_forget_that.py, and both read Fixtures/forget_that.json (50
/// forgets, 20 where she can't tell). Every line here is made up.
@Suite("Forget that: the last thing told, everywhere")
struct ForgetSaidTests {
    static let plan = "I've got my driving test on Friday.", padlock = "My padlock number is 4471."

    final class Her {
        let clock = FableRound11Tests.Clock(FableRound11Tests.noon)
        let store: MemoryStore
        init() throws { store = try FableRound11Tests.store(clock) }
        func tell(_ text: String, _ id: String, reply: String = "Mm.", gap: Double = 60, learn: Bool = true) throws {
            clock.set(clock.now + gap)
            try store.addTurn(turnId: id, userText: text, replyText: reply, replyRaw: reply, at: clock.now)
            if learn { _ = try store.learnFrom(text, at: clock.now, turnId: id) }
        }
        func ask(_ text: String = "Forget that.", id: String? = nil, before: String? = nil) throws -> ForgetSaid? {
            clock.set(clock.now + 20)
            return try store.forgetSpoken(text, at: clock.now, turnId: id, before: before)
        }
        /// Every table and column of the memory file, read raw.
        func holding(_ word: String) throws -> [String] {
            try store.read("SELECT name FROM sqlite_master WHERE type = 'table'").compactMap { $0[0].text }.flatMap { table in
                try store.read("SELECT * FROM \(table)").filter { $0.contains { $0.text?.lowercased().contains(word.lowercased()) == true } }.map { "\(table): \($0)" }
            }
        }
        func texts() throws -> Set<String> {
            Set(try [("facts", "text"), ("fact_history", "text"), ("threads", "text"), ("turns", "user_text")].flatMap { table, column in
                try store.read("SELECT \(column) FROM \(table)").compactMap { $0[0].text.map { "\(table): \($0)" } }
            })
        }
    }

    @Test func anUndatedRemarkGoesAndTheEarlierPlanStays() throws {
        let her = try Her()
        try her.tell(Self.plan, "t1")
        try her.tell(Self.padlock, "t2")
        let said = try #require(try her.ask())
        #expect(said.line == "Okay, I've forgotten what you said about your padlock number.")
        #expect(try her.holding("4471").isEmpty)
        #expect(try her.store.threads().map(\.text) == [Self.plan])
    }

    @Test("The learn queue: a message not learned from yet goes, and is owed no more")
    func aMessageNotLearnedYet() throws {
        let her = try Her()
        try her.tell(Self.plan, "t1")
        try her.tell(Self.padlock, "t2", learn: false)
        #expect(try her.ask(id: "f1")?.turns == ["t2"])
        #expect(try her.holding("4471").isEmpty)
        #expect(try her.store.read("SELECT 1 FROM owed WHERE turn_id = 't2'").isEmpty)
        #expect(!(try her.store.read("SELECT 1 FROM forgotten_turns WHERE turn_id = 't2'").isEmpty))
        let before = try her.store.canonicalDump()
        _ = try her.store.learnFrom("Forget that.", at: her.clock.now, turnId: "f1")  // learned from later: done already
        #expect(try her.store.canonicalDump() == before)
    }

    @Test func aTakeBackAfterItBringsNothingBack() throws {
        let her = try Her()
        try her.tell("I live in York.", "t1")
        try her.tell("I moved to Leeds.", "t2")
        #expect(try her.ask()?.state == .gone)
        _ = try her.store.takeBack(turnId: "t2")
        #expect(try her.holding("Leeds").isEmpty)
        #expect(try her.store.facts().contains { $0.key == "home" && $0.text.contains("York") })
    }

    @Test func aDeleteThatFailsSaysSoAndKeepsEverything() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        let before = try her.store.canonicalDump()
        try her.store.write("CREATE TRIGGER full BEFORE DELETE ON turns BEGIN SELECT RAISE(ABORT, 'disk full'); END")
        let said = try #require(try her.ask())
        #expect(said.state == .failed && said.line.contains("couldn't forget"))
        #expect(try her.store.canonicalDump() == before)
    }

    @Test func aReadThatStillFindsItIsAFailure() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        try her.store.write("CREATE TRIGGER back AFTER DELETE ON turns BEGIN INSERT INTO fact_history (key, kind, text, at, replaced_at) "
                            + "VALUES ('back', 'said', old.user_text, old.at, old.at); END")
        #expect(try her.ask()?.state == .failed)
        #expect(try her.store.facts().contains { $0.text.contains("4471") })
    }

    /// What the app hears (PhoneForget.forgot): the queue for the Mac, Chat, and her booked line.
    @Test func theCopiesOutsideHerMemoryGo() throws {
        let her = try Her(), heard = Box()
        her.store.onForgot { heard.add($0) }
        try her.tell(Self.padlock, "t1")
        try her.tell(Self.plan, "t2")
        let thread = try #require(try her.store.threads().first?.key), now = Date(timeIntervalSince1970: her.clock.now)
        var outbox = PhoneTurnOutbox(), at = ISO8601.string(now, timeZone: .gmt)
        outbox.append(PhoneTurn(turnId: "t1", sessionId: "s", user: Self.padlock, amika: "Mm.",
                                at: ISO8601.string(now.addingTimeInterval(-60), timeZone: .gmt)), now: now)
        outbox.append(PhoneTurn(turnId: "t2", sessionId: "s", user: Self.plan, amika: "Mm.", at: at), now: now)
        let said = try #require(try her.ask(id: "f1"))
        #expect(said.turns == ["t2"] && heard.all.count == 1)
        let gone = try #require(heard.all.first)
        #expect(gone.spokenTurns == ["t2"] && gone.asking == "f1")
        #expect(gone.keys.contains(thread), "her booked line for the thread goes by its key (SpeaksFirstBook.forget)")
        at = ISO8601.string(now.addingTimeInterval(20), timeZone: .gmt)
        outbox.append(PhoneTurn(turnId: "f1", sessionId: "s", user: "Forget that.", amika: said.line, at: at, forgot: said), now: now)
        #expect(outbox.forget(gone, now: now) == 1)
        #expect(outbox.pending.map(\.turnId) == ["t1", "f1"] && outbox.pending.last?.forgot == ["t2"])
        #expect(outbox.pending.last?.amika == said.keptLine, "the Mac is not told what it was")
        #expect(!gone.reaches(turnId: "f1", text: said.line, at: her.clock.now), "her line stays in Chat")
        #expect(gone.reaches(turnId: "t2", text: Self.plan, at: her.clock.now))
    }

    @Test("A booked line of hers for the thread goes, request and words")
    func herBookedLineGoes() throws {
        var ledger = SpeaksFirstLedger()
        let fire = Date(timeIntervalSince1970: FableRound11Tests.noon + 86_400)
        ledger.bookings = [SpeaksFirstBooking(identifier: "a", kind: .followUp, fireDate: fire, hers: true, threadKey: "k1", text: "How did it go?"),
                           SpeaksFirstBooking(identifier: "b", kind: .followUp, fireDate: fire, hers: true, threadKey: "k2", text: "How was the trip?")]
        #expect(ledger.forget(threadKey: "k1") == ["a"])
        #expect(ledger.bookings.map(\.identifier) == ["b"])
    }

    /// The app target is only compiled on the Mac runners, so the calls it makes are read here.
    @Test func theAppPassesItOn() throws {
        func app(_ path: String) throws -> String {
            try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .deletingLastPathComponent().appendingPathComponent("AmikaPhone/" + path), encoding: .utf8)
        }
        let forget = try app("Services/PhoneForget.swift")
        for call in ["SpeaksFirstPhone.book.forget(threadKey: key)", "PhoneHands.shared.forgot(turns: gone.spokenTurns)", "PhoneBirthdays.dropTurn(turn)",
                     "PhoneHabits.shared.dropTurn(turn)", "PhoneHerNotes.dropTurn(turn)", "PhoneBrain.shared.forget(gone)"] {
            #expect(forget.contains(call), "\(call)")
        }
        let model = try app("Models/PhoneModel.swift")
        // Every ask to forget stands inside this one condition: `closing` is nil until it, and it is the only place that asks.
        let guarded = try #require(model.range(of: "var closing: (@Sendable () -> ForgetSaid?)?\n            if turnVerdict?.showsCard != true {\n                let (store, asked) = (PhoneHerMind.shared.memory(), mindHeard)"), "a flagged turn forgets nothing")
        let ask = try #require(model.range(of: "return store.closeForget(asked, turnId: id, before: before)"))
        #expect(guarded.upperBound < ask.lowerBound && model.components(separatedBy: ".closeForget(").count == 2)
        #expect(model.contains("forgot: herEnding.forgot))"))
    }

    // MARK: the bar

    struct Cases: Decodable {
        struct Forget: Decodable { var earlier: [String], told: String, since: [String], say: String, gone: [String] }
        struct Ambiguous: Decodable { var told: [String], since: [String], say: String, raised: Bool }
        var forgets: [Forget], ambiguous: [Ambiguous]
        static func load() throws -> Cases {
            let url = try #require(Bundle.module.url(forResource: "forget_that", withExtension: "json", subdirectory: "Fixtures"))
            return try JSONDecoder().decode(Cases.self, from: Data(contentsOf: url))
        }
    }

    @Test func fiftyForgetsTakeTheRightThingAndNothingElse() throws {
        let cases = try Cases.load().forgets
        #expect(cases.count == 50)
        for c in cases {
            let her = try Her()
            for (i, said) in c.earlier.enumerated() { try her.tell(said, "e\(i)", gap: 3600) }
            let before = try her.texts()
            try her.tell(c.told, "told")
            for (i, said) in c.since.enumerated() { try her.tell(said, "s\(i)") }
            let said = try #require(try her.ask(c.say, id: "forget"), "\(c.told)")
            #expect(said.state == .gone && said.line.contains("forgotten"), "\(c.told): \(said)")
            for word in c.gone { #expect(try her.holding(word).isEmpty, "\(c.told): \(word) left") }
            let after = try her.texts()
            #expect(before.isSubset(of: after), "\(c.told): also gone \(before.subtracting(after))")
        }
    }

    @Test func twentyWhereSheCannotTellAreAskedAndNothingGoes() throws {
        let cases = try Cases.load().ambiguous
        #expect(cases.count == 20)
        for c in cases {
            let her = try Her()
            for (i, said) in c.told.enumerated() { try her.tell(said, "t\(i)", gap: 3600) }
            if c.raised {
                let thread = try #require(try her.store.threads().first { $0.text == c.told[0] }, "\(c.told)")
                try her.store.markAsked(key: thread.key, at: her.clock.now)
            }
            for (i, said) in c.since.enumerated() { try her.tell(said, "s\(i)") }
            let before = try her.texts()
            #expect(try her.ask(c.say, id: "forget")?.state == .ask, "\(c.told) \(c.since)")
            #expect(try her.texts() == before)
        }
    }

    final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var _all: [MemoryForgotten] = []
        var all: [MemoryForgotten] { lock.withLock { _all } }
        func add(_ gone: MemoryForgotten) { lock.withLock { _all.append(gone) } }
    }
}

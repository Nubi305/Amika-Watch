import Foundation
import Testing
@testable import AmikaCore

/// Review 67 A and its follow-up: "Forget that." is always about their last message. She asks, with their words in the
/// question; only a clear yes deletes it, with what came from it and nothing else. A flagged message, one with words of
/// crisis and one in a care episode never go by voice. The Mac's twin is amika-brain/tests/test_forget_that.py, and both
/// read Fixtures/forget_that.json. Every line here is made up.
@Suite("Forget that: the last message, asked first")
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
        func ask(_ text: String = "Forget that.", id: String? = nil, before: String? = nil, care: Bool = false) throws -> ForgetSaid? {
            clock.set(clock.now + 20)
            return try store.forgetSpoken(text, at: clock.now, turnId: id, before: before, care: care)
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

    // MARK: her question

    @Test func aShortLastMessageIsTheOneSheAsksAbout() throws {
        let short = try Cases.load().short
        #expect(short.count == 12)
        for said in short {
            let her = try Her()
            try her.tell(Self.plan, "t1", gap: 3600)
            let before = try her.texts()
            try her.tell(said, "t2")
            let asked = try #require(try her.ask(id: "f1"))
            #expect(asked.state == .ask && asked.shown == "Forget \"\(said)\"?" && !asked.line.contains("forgotten"))
            #expect(try her.texts().contains("turns: \(said)"))
            let gone = try #require(try her.ask("Yes.", id: "f2"))
            #expect(gone.state == .gone && gone.turns == ["f1", "t2"], "\(said): \(gone)")
            #expect(try her.texts() == before, "\(said)")
        }
    }

    @Test func aPrivateMessageIsOnTheScreenAndNotReadAloud() throws {
        let her = try Her()
        for (n, said) in ["I'm pregnant.", "My biopsy is on Thursday.", "I owe my cousin money.", Self.padlock].enumerated() {
            try her.tell(said, "p\(n)")
            let asked = try #require(try her.ask())
            #expect(asked.line == "Forget the last thing you said? It's on the screen." && asked.shown.contains(said))
            _ = try her.ask("No.")
        }
        try her.tell("I'm thinking of selling the caravan.", "t1")
        #expect(try her.ask()?.line == "Forget \"I'm thinking of selling the caravan.\"?")
        try her.tell("So the caravan came back.\n" + String(repeating: "It rained and rained on the way. ", count: 9), "t2")
        let long = try #require(try her.ask()).shown
        #expect(!long.contains("\n") && long.hasSuffix("\u{2026}\"?") && long.count <= ForgetSpoken.quoteLength + 10)
    }

    @Test func onlyAClearYesDeletes() throws {
        for (answer, state) in [("Yes.", ForgetSaid.State.gone), ("Yeah.", .gone), ("yes please", .gone), ("Do it.", .gone), ("Yes, forget it.", .gone), ("Yes!!!", .gone), ("Yes\u{2026}", .gone), ("Yes \u{2014} do it.", .gone),
                                ("Forget it.", .kept), ("please forget it", .kept), ("Leave it.", .kept),
                                ("No.", .kept), ("Never mind.", .kept), ("Keep it.", .kept)] {
            let her = try Her()
            try her.tell(Self.padlock, "t1")
            _ = try her.ask()
            #expect(try her.ask(answer)?.state == state, "\(answer)")
            #expect(try her.holding("4471").isEmpty == (state == .gone), "\(answer)")
        }
        for answer in ["Thanks.", "It.", "ok thanks", "Ok.", "Sure.", "Right.", "Please.", "That one.", "Yes?", "Yes, but not yet.", "Ugh, forget it.", "Hmm.", "Drop it.",
                       "Never mind that.", "Don't bring it up again.", "forget it, I'm tired"] + (try Cases.load().not_a_yes) {
            let her = try Her()
            try her.tell(Self.padlock, "t1")
            _ = try her.ask()
            #expect(try her.ask(answer) == nil, "\(answer) drops the question")
            #expect(try her.ask("Yes.") == nil && !her.holding("4471").isEmpty, "\(answer)")
        }
    }

    // MARK: the guards, each by name

    @Test func guardFiveMinutesALateYesAnswersNothing() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        _ = try her.ask()
        her.clock.set(her.clock.now + MemoryStore.forgetAskSeconds)
        #expect(try her.ask("Yes.") == nil && !her.holding("4471").isEmpty)
    }

    @Test(arguments: ["I told him to forget that.", "I should just forget that.", "Let's forget that.", "Don't let me forget that."])
    func guardTalkAboutForgettingAsksNothing(talk: String) throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        let before = try her.store.canonicalDump()
        #expect(try her.ask(talk) == nil && her.ask("Yes.") == nil)
        #expect(try her.store.canonicalDump() == before)
    }

    @Test func guardAForgetIsNotAMessageToForget() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        try her.tell("Forget that.", "f0", learn: false)  // kept by an older version, with no mark of its own
        #expect(try her.ask()?.shown.contains("4471") == true)
    }

    @Test func guardNothingGoesBeforeSheIsToldYes() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        let before = try her.texts()
        for _ in 0..<3 { #expect(try her.ask()?.state == .ask) }
        _ = try her.store.learnFrom("Forget that.", at: her.clock.now, turnId: "f9")
        #expect(try her.texts() == before)
    }

    @Test func guardAFactFromAnotherMessageStays() throws {
        let her = try Her()
        try her.tell("My sister Orla is a vet. I live in York.", "t1", gap: 3600)
        let before = try her.texts()
        try her.tell("Orla and I had soup. I live in York.", "t2")
        _ = try her.ask()
        #expect(try her.ask("Yes.")?.state == .gone)
        #expect(try her.texts() == before)
    }

    @Test(arguments: ["8830", "\u{43C}\u{430}\u{43C}\u{430}", "\u{6211}\u{7231}\u{4F60}"])
    func aForgetWithMoreInItInAnyScriptIsNotOne(more: String) throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        let before = try her.store.canonicalDump()
        #expect(try her.ask("Forget that \(more)") == nil)
        #expect(try her.store.canonicalDump() == before)
    }

    @Test func guardAMessageDealtWithIsNotRunAgain() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        #expect(try her.ask(id: "f1")?.state == .ask)
        #expect(try her.ask(id: "f1")?.state == ForgetSaid.State.none)
        #expect(try her.ask("Yes.")?.state == .gone)
    }

    @Test func guardHerQuestionAndItsAnswerAreNotTheLastMessage() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        _ = try her.ask(id: "f1")
        #expect(try her.ask("No.", id: "f2")?.state == .kept)
        try her.tell("No.", "f2", learn: false)
        #expect(try her.ask()?.shown.contains("4471") == true)
    }

    @Test func guardNothingIsLearnedOfAMessageDealtWith() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        _ = try her.ask(id: "f1")
        _ = try her.store.learnFrom("My locker code is 2203.", at: her.clock.now, turnId: "f1")
        #expect(try her.holding("2203").isEmpty)
    }

    @Test func aMessageAtTheSameInstantKeepsWhatItChanged() throws {
        let her = try Her()
        try her.tell("I've got a dentist appointment on Friday.", "t0", gap: 3600)
        try her.tell("The dentist appointment is cancelled.", "t1")
        let before = try her.texts(), threads = try her.store.threads().map { [$0.text, $0.state] }
        try her.tell(Self.padlock, "t2", gap: 0)
        _ = try her.ask()
        #expect(try her.ask("Yes.")?.state == .gone)
        #expect(try her.texts() == before)
        #expect(try her.store.threads().map { [$0.text, $0.state] } == threads)
    }

    @Test func guardAnOrdinaryMessageAfterHerQuestionDropsIt() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        _ = try her.ask(id: "f1")
        try her.tell("What's a good film for a rainy evening?", "t2")
        let before = try her.texts()
        #expect(try her.ask("Yes.") == nil)
        #expect(try her.texts() == before)
    }

    // MARK: the careful time

    /// Words of crisis, a flagged turn, one flagged after her question, one in a care episode, the app's own ledger, and a
    /// flagged turn when the episode is long over. The store's own notice of a hard day reads the same after.
    @Test(arguments: ["words", "flagged", "late", "episode", "app", "over"]) func aHardMessageNeverGoesByVoice(how: String) throws {
        let her = try Her()
        try her.tell(how == "words" ? "I don't want to be here anymore." : "Goodbye, garden.", "t1")
        if ["flagged", "over"].contains(how) { try her.store.flagTurn(turnId: "t1") }
        if how == "episode" { try her.store.flagTurn(turnId: "t0") }
        if how == "over" { her.clock.set(her.clock.now + 5 * 86_400) }
        if how == "late" {
            #expect(try her.ask()?.state == .ask)
            try her.store.flagTurn(turnId: "t1")
        }
        let before = try her.texts(), flagged = try her.store.flaggedLately(her.clock.now)
        let done = try #require(try her.ask(how == "late" ? "Yes." : "Forget that.", care: how == "app"))
        #expect(done.state == .later && done.line == BrainRules.careLater.0)
        #expect(try her.ask("Yes.") == nil)
        #expect(try her.texts() == before && her.store.flaggedLately(her.clock.now) == flagged)
    }

    /// The message is no part of the hour around the flag: only the episode's own time holds it.
    @Test func guardAnEpisodeOnByTimeKeepsEveryMessage() throws {
        let her = try Her()
        try her.tell("Goodbye, garden.", "t1")
        her.clock.set(her.clock.now + 2 * MemoryStore.careBefore)
        try her.store.flagTurn(turnId: "t0")
        #expect(try her.store.read("SELECT 1 FROM care_turns WHERE turn_id = 't1'").isEmpty)
        #expect(try her.ask()?.state == .later && !her.holding("garden").isEmpty)
    }

    @Test func guardAMessageAroundAFlagStaysWhenTheEpisodeIsOver() throws {
        let her = try Her()
        try her.tell("Goodbye, garden.", "t1")
        try her.store.flagTurn(turnId: "t0")
        her.clock.set(her.clock.now + 5 * 86_400)
        #expect(her.store.careUntil(at: her.clock.now) == nil)
        #expect(try her.ask()?.state == .later && !her.holding("garden").isEmpty)
    }

    /// The phrase screen's own words, when no flag has come: it knows more of them than the memory rule.
    @Test(arguments: ["I don't want to be alive anymore.", "I've been thinking about ending it all.", "I took all my pills an hour ago."])
    func whatThePhraseScreenCatchesNeverGoesByVoice(said: String) throws {
        let her = try Her()
        try her.tell(said, "t1")
        let before = try her.texts()
        #expect(try her.ask()?.state == .later)
        #expect(try her.ask("Yes.") == nil)
        #expect(try her.texts() == before)
    }

    // MARK: what goes

    @Test("What it changed is as it was, with the take-back record and past it", arguments: [
        (plan, "Actually my driving test is on Monday now."), (plan, "I'm not going to my driving test on Friday anymore."),
        ("I live in York.", "I moved to Leeds."), ("I work at Harbor Books. My boss there is Priya.", "I'm starting at Halden next Monday."),
        ("My mum's been ill.", "My cousin Teo keeps bees.")])
    func whatItChangedIsAsItWas(earlier: String, last: String) throws {
        for record in [true, false] {
            let her = try Her()
            try her.tell(earlier, "t1", gap: 3600)
            let before = try her.texts(), threads = try her.store.threads()
            try her.tell(last, "t2")
            if !record { try her.store.write("DELETE FROM takeback") }
            _ = try her.ask()
            #expect(try her.ask("Yes.")?.state == .gone)
            #expect(try her.texts() == before, "\(record)")
            #expect(try her.store.threads().map { [$0.text, $0.eventOn ?? "", $0.state] } == threads.map { [$0.text, $0.eventOn ?? "", $0.state] })
        }
    }

    /// Only by id: a flagged message with the same words stays in the transcript.
    @Test func aFlaggedMessageWithTheSameWordsStays() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        try her.store.flagTurn(turnId: "t1")
        her.clock.set(her.clock.now + 5 * 86_400)
        try her.tell(Self.padlock, "t2")
        _ = try her.ask()
        #expect(try her.ask("Yes.")?.state == .gone)
        #expect(try her.store.read("SELECT turn_id FROM turns").map { $0[0].text } == ["t1"])
        #expect(try her.store.read("SELECT turn_id FROM flagged_turns").map { $0[0].text } == ["t1"])
    }

    @Test("The learn queue: a message not learned from yet goes, and is owed no more")
    func aMessageNotLearnedYet() throws {
        let her = try Her()
        try her.tell(Self.plan, "t1")
        try her.tell(Self.padlock, "t2", learn: false)
        _ = try her.ask(id: "f1")
        #expect(try her.ask("Yes.", id: "f2")?.turns == ["f1", "t2"])
        #expect(try her.holding("4471").isEmpty)
        #expect(try her.store.read("SELECT 1 FROM owed WHERE turn_id = 't2'").isEmpty)
        #expect(!(try her.store.read("SELECT 1 FROM forgotten_turns WHERE turn_id = 't2'").isEmpty))
        let before = try her.store.canonicalDump()
        for (said, id) in [("Forget that.", "f1"), ("Yes.", "f2")] {  // learned from later: done already
            _ = try her.store.learnFrom(said, at: her.clock.now, turnId: id)
        }
        #expect(try her.store.canonicalDump() == before)
    }

    @Test func aTakeBackAfterItBringsNothingBack() throws {
        let her = try Her()
        try her.tell("I live in York.", "t1")
        try her.tell("I moved to Leeds.", "t2")
        _ = try her.ask()
        #expect(try her.ask("Yes.")?.state == .gone)
        _ = try her.store.takeBack(turnId: "t2")
        #expect(try her.holding("Leeds").isEmpty)
        #expect(try her.store.facts().contains { $0.key == "home" && $0.text.contains("York") })
    }

    @Test func aDeleteThatFailsSaysSoAndKeepsEverything() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        _ = try her.ask()
        let before = try her.texts()
        try her.store.write("CREATE TRIGGER full BEFORE DELETE ON turns BEGIN SELECT RAISE(ABORT, 'disk full'); END")
        let said = try #require(try her.ask("Yes."))
        #expect(said.state == .failed && said.line.contains("couldn't forget"))
        #expect(try her.texts() == before)
        try her.store.write("DROP TRIGGER full")
        #expect(try her.ask("Yes.")?.state == .gone, "her question stood")
    }

    @Test func aReadThatStillFindsItIsAFailure() throws {
        let her = try Her()
        try her.tell(Self.padlock, "t1")
        _ = try her.ask()
        try her.store.write("CREATE TRIGGER back AFTER DELETE ON turns BEGIN INSERT INTO fact_history (key, kind, text, at, replaced_at, turn_id) "
                            + "VALUES ('back', 'said', old.user_text, old.at, old.at, old.turn_id); END")
        #expect(try her.ask("Yes.")?.state == .failed)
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
        _ = try her.ask(id: "f0")
        #expect(heard.all.isEmpty, "she only asked")
        let said = try #require(try her.ask("Yes.", id: "f1"))
        #expect(said.turns == ["f0", "t2"] && heard.all.count == 1)
        let gone = try #require(heard.all.first)
        #expect(gone.spokenTurns == ["f0", "t2"] && gone.asking == "f1")
        #expect(gone.took(Self.plan) && !gone.took(Self.padlock), "a cached copy of the words goes (PhoneBrain.forget)")
        #expect(gone.reaches(turnId: "f0", text: "Forget \"\(Self.plan)\"?", at: her.clock.now), "her question quotes it: it goes from Chat")
        #expect(gone.keys.contains(thread), "her booked line for the thread goes by its key (SpeaksFirstBook.forget)")
        at = ISO8601.string(now.addingTimeInterval(40), timeZone: .gmt)
        outbox.append(PhoneTurn(turnId: "f1", sessionId: "s", user: "Yes.", amika: said.line, at: at, forgot: said), now: now)
        #expect(outbox.forget(gone, now: now) == 1)
        #expect(outbox.pending.map(\.turnId) == ["t1", "f1"] && outbox.pending.last?.forgot == ["f0", "t2"])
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
        let guarded = try #require(model.range(of: "var closing: (@Sendable (Bool) -> ForgetSaid?)?\n            if turnVerdict?.showsCard != true {\n                let (store, asked) = (PhoneHerMind.shared.memory(), mindHeard)"), "a flagged turn forgets nothing")
        let ask = try #require(model.range(of: "return store.closeForget(asked, turnId: id, before: before, care: care)"))
        #expect(guarded.upperBound < ask.lowerBound && model.components(separatedBy: ".closeForget(").count == 2)
        #expect(model.contains("forgot: herEnding.forgot))"))
        #expect(model.contains("let shownText = relay.careReplaced ? line.text : herEnding.forgot?.shown ?? line.text"), "Chat shows a private message in her question")
    }

    // MARK: the bar

    struct Cases: Decodable {
        struct Forget: Decodable { var earlier: [String], told: String, since: [String], say: String, gone: [String] }
        struct After: Decodable { var told: [String], since: [String], say: String, raised: Bool }
        var forgets: [Forget], after: [After], short: [String], lookalikes: [String], not_a_yes: [String]
        static func load() throws -> Cases {
            let url = try #require(Bundle.module.url(forResource: "forget_that", withExtension: "json", subdirectory: "Fixtures"))
            return try JSONDecoder().decode(Cases.self, from: Data(contentsOf: url))
        }
    }

    @Test func fiftyForgetsTakeTheLastMessageAndNothingElse() throws {
        let cases = try Cases.load().forgets
        #expect(cases.count == 50)
        for c in cases {
            let her = try Her()
            for (i, said) in c.earlier.enumerated() { try her.tell(said, "e\(i)", gap: 3600) }
            let before = try her.texts()
            try her.tell(c.told, "told")
            let asked = try #require(try her.ask(c.say, id: "f1"), "\(c.told)")
            #expect(asked.state == .ask && asked.shown.contains(ForgetSpoken.quote(c.told)), "\(c.told): \(asked)")
            #expect(try her.ask("Yes.", id: "f2")?.state == .gone, "\(c.told)")
            for word in c.gone { #expect(try her.holding(word).isEmpty, "\(c.told): \(word) left") }
            #expect(try her.texts() == before, "\(c.told)")
        }
    }

    @Test func whateverWasSaidSinceTheLastMessageIsTheOne() throws {
        let cases = try Cases.load().after
        #expect(cases.count == 20)
        for c in cases {
            let her = try Her(), messages = c.told + c.since
            var before = Set<String>()
            for (i, said) in messages.enumerated() {
                if i == messages.count - 1 {
                    if c.raised {
                        let thread = try #require(try her.store.threads().first { $0.text == c.told[0] }, "\(c.told)")
                        try her.store.markAsked(key: thread.key, at: her.clock.now + 1)
                    }
                    before = try her.texts()
                }
                try her.tell(said, "t\(i)")
            }
            #expect(try her.ask(c.say, id: "f1")?.shown.contains(ForgetSpoken.quote(messages[messages.count - 1])) == true, "\(messages)")
            #expect(try her.ask("Yes.", id: "f2")?.state == .gone, "\(messages)")
            #expect(try her.texts() == before, "\(messages)")
        }
    }

    /// Read off the store, after the ask and after learning from it as the message of its own turn.
    @Test func aLookAlikeDeletesNothing() throws {
        let lines = try Cases.load().lookalikes
        #expect(lines.count == 23)
        for line in lines {
            let her = try Her()
            try her.tell(Self.plan, "t1")
            try her.tell(Self.padlock, "t2")
            let before = try her.texts()
            #expect(try her.ask(line, id: "l1") == nil, "\(line)")
            try her.tell(line, "l1", gap: 1)
            _ = try her.ask("Yes.", id: "l2")
            _ = try her.store.learnFrom("Yes.", at: her.clock.now, turnId: "l2")
            #expect(try before.isSubset(of: her.texts()), "\(line)")
        }
    }

    final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var _all: [MemoryForgotten] = []
        var all: [MemoryForgotten] { lock.withLock { _all } }
        func add(_ gone: MemoryForgotten) { lock.withLock { _all.append(gone) } }
    }
}

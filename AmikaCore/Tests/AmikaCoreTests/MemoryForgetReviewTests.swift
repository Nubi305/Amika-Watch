import Foundation
import Testing
@testable import AmikaCore

/// The blind review of the delete path (memory-see, D-429): each finding confirmed by a probe, held here by a test.
/// Every name, place and date is made up.
@Suite("Forget: the review's findings")
struct MemoryForgetReviewTests {
    typealias T = MemoryStoreForgetTests
    static let noon = T.noon
    static let exam = "I have a pottery exam at the old granary on Friday."

    // D-473 (the lead): her question is tied to the thread by nothing the store keeps (it was not asked through the
    // store's asked marker, which records its turn): it stays, in the offered group, and her line counts it.
    @Test("Finding 1: after \"Forget that\", her later question about it in other words stays, offered and counted")
    func forgetThatTakesHerQuestion() throws {
        let clock = T.Clock(Self.noon - 9000)
        let store = try T.store(clock)
        try T.filler(store, count: 5, from: Self.noon - 9000)
        try T.say(store, "a", Self.exam, at: Self.noon - 900)
        try store.addTurn(turnId: "q", userText: "Hi again.", replyText: "How did the pottery exam at the granary go?",
                          replyRaw: "How did the pottery exam at the granary go?", at: Self.noon - 600)
        try store.addTurn(turnId: "other", userText: "The granary roof leaks.", replyText: "Oh no.", replyRaw: "Oh no.",
                          at: Self.noon - 500)
        clock.set(Self.noon - 300)
        let key = try #require(try store.threads().first?.key)
        let plan = try #require(try store.forgetPlan(key: key))
        #expect(plan.saysGroup.map(\.id).contains("turn:q"), "her question is not in the offered group")
        let count = try #require(try store.spokenForgetCount("Forget that."))
        #expect(count.stayed >= 1 && ForgetSpoken.line(count).contains("stayed"))
        try T.say(store, "b", "Forget that.", at: Self.noon - 300)
        #expect(try store.read("SELECT 1 FROM turns WHERE turn_id = 'a'").isEmpty, "the thread's own turn stays")
        #expect(!(try store.read("SELECT 1 FROM turns WHERE turn_id = 'q'")).isEmpty, "her question went by words")
        #expect(!(try store.read("SELECT 1 FROM turns WHERE turn_id = 'other'")).isEmpty, "one shared word is not the thing")
    }

    @Test("Finding 2: Forget on one fact takes another fact that copies the person's words from the same turn")
    func siblingFactGoes() throws {
        let clock = T.Clock(Self.noon - 600)
        let store = try T.store(clock)
        try T.say(store, "c1", T.cello, at: Self.noon - 600)
        let facts = try store.facts()
        let person = try #require(facts.first { $0.kind == "person" })
        #expect(facts.contains { $0.text.contains(T.needle) })
        _ = try #require(try store.forget(key: person.key))
        #expect(try store.facts().allSatisfy { !$0.text.lowercased().contains("lighthouse") })
        #expect(try T.onDisk(store, "lighthouse").isEmpty)
        #expect(try store.recall("Where is the cello kept? The lighthouse attic?").block().contains("lighthouse") == false)
    }

    @Test("Finding 3: a fact kept before sources were recorded still takes its turn")
    func factWithoutSource() throws {
        let clock = T.Clock(Self.noon - 600)
        let store = try T.store(clock)
        try T.filler(store, count: 3, from: Self.noon - 4000)
        try T.say(store, "w1", "I am allergic to walnuts from the lighthouse orchard.", at: Self.noon - 600)
        try store.write("DELETE FROM fact_source")
        try store.write("DELETE FROM takeback")
        let fact = try #require(try store.facts().first { $0.text.contains("walnuts") })
        _ = try #require(try store.forget(key: fact.key))
        #expect(try store.read("SELECT 1 FROM turns WHERE turn_id = 'w1'").isEmpty)
        #expect(try T.onDisk(store, "walnuts").isEmpty)
        #expect(try store.read("SELECT COUNT(*) FROM turns")[0][0].int == 3)
    }

    @Test("Finding 4: Fix moves the day with the words and keeps her open question, in the new words")
    func fixMovesTheDay() throws {
        let clock = T.Clock(Self.noon)
        let store = try T.store(clock)
        try T.say(store, "d1", Self.exam, at: Self.noon)
        let fact = try #require(try store.facts().first { $0.text.contains("granary") })
        let friday = try #require(fact.eventOn)
        #expect(try store.threads().contains { $0.key == fact.key })
        clock.set(Self.noon + 60)
        #expect(try store.fix(key: fact.key, text: "I have a pottery exam at the old granary on Sunday."))
        let fixed = try #require(try store.facts().first { $0.text.contains("granary") })
        #expect(fixed.text.contains("Sunday"))
        let sunday = try #require(fixed.eventOn)
        #expect(sunday != friday)
        let said = MemoryDay.from(timestamp: Self.noon, zone: BrainMemoryStoreTests.zone)
        #expect(sunday == MemoryRules.eventDay("on Sunday", said: said)?.iso)
        let thread = try #require(try store.threads().first { $0.key == fixed.key })
        #expect(thread.text.contains("Sunday") && thread.eventOn == sunday)
        #expect(try store.threads().allSatisfy { !$0.text.contains("Friday") })
    }

    @Test("Finding 5: Undo puts back the crisis take-back record and the owed mark")
    func undoKeepsTakeBack() throws {
        let clock = T.Clock(Self.noon - 60)
        let store = try T.store(clock)
        try T.say(store, "c1", T.cello, at: Self.noon - 60)
        try store.write("INSERT OR IGNORE INTO owed (turn_id, at) VALUES ('c1', ?)", [.real(Self.noon - 60)])
        #expect(store.canTakeBack(turnId: "c1"))
        let fact = try #require(try store.facts().first { $0.text.contains(T.needle) })
        let gone = try #require(try store.forget(key: fact.key))
        #expect(!store.canTakeBack(turnId: "c1"))
        try store.restore(gone)
        #expect(store.canTakeBack(turnId: "c1"))
        #expect(!(try store.read("SELECT 1 FROM owed WHERE turn_id = 'c1'")).isEmpty)
        #expect(try store.takeBack(turnId: "c1") > 0)
    }

    @Test("Finding 4, the key: a fixed fact said again in its new words is the same fact, not a second one")
    func fixedFactSaidAgain() throws {
        let clock = T.Clock(Self.noon)
        let store = try T.store(clock)
        // a fact a rule keys from the person's words, fixed with the wrapper kept and with it left out
        for (n, fix) in ["He said: \"I am allergic to cashews.\"", "I am allergic to cashews."].enumerated() {
            try T.say(store, "w\(n)", "I am allergic to walnuts.", at: Self.noon + Double(n) * 600)
            let fact = try #require(try store.facts().first { $0.text.contains("walnuts") })
            clock.set(Self.noon + Double(n) * 600 + 60)
            #expect(try store.fix(key: fact.key, text: fix))
            clock.set(Self.noon + Double(n) * 600 + 120)
            try T.say(store, "x\(n)", "I am allergic to cashews.", at: Self.noon + Double(n) * 600 + 120)
            let cashews = try store.facts().filter { $0.text.contains("cashews") }
            #expect(cashews.count == 1, "fix \(n): \(cashews.map(\.text))")
            #expect(try store.facts().allSatisfy { !$0.text.contains("walnuts") })
            #expect(try store.read("SELECT 1 FROM fact_source WHERE key = ?", [.text(cashews.first?.key ?? "")]).count > 0)
            for f in cashews { _ = try store.forget(key: f.key) }
        }
        // a fact keyed from its whole sentence, with her open question
        try T.say(store, "d1", Self.exam, at: Self.noon + 3000)
        let exam = try #require(try store.facts().first { $0.text.contains("granary") })
        clock.set(Self.noon + 3060)
        let sunday = "I have a pottery exam at the old granary on Sunday."
        #expect(try store.fix(key: exam.key, text: sunday))
        clock.set(Self.noon + 3120)
        try T.say(store, "d2", sunday, at: Self.noon + 3120)
        #expect(try store.facts().filter { $0.text.contains("granary") }.count == 1)
        #expect(try store.threads().filter { $0.text.contains("granary") }.count == 1)
        // a fixed key stays: a birthday is one fact under "birthday" whatever its words
        try T.say(store, "b1", "My birthday is on March 3.", at: Self.noon + 4000)
        #expect(try store.fix(key: "birthday", text: "His birthday is March 4."))
        #expect(try store.facts().contains { $0.key == "birthday" && $0.text.contains("March 4") })
    }
}

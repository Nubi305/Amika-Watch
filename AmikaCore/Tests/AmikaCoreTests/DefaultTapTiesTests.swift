import Foundation
import Testing
@testable import AmikaCore

/// The lead's ruling after blind round 69: the sheet's default tap (Forget and Fix) removes only rows the store itself
/// ties to the fact: its key's rows, the turns it was filed from, rows copying a sentence of those, and rows whose
/// whole text is one of its texts after the store's fold. A row that only says it by its words is the second
/// heading's first group: unticked, one control ticks them all. So "wrong under heading 1" is 0 by construction; this
/// property says so over the seeded made-up stores of `HeadingOnePropertyTests`. Every word here is invented.
@Suite("The default tap removes only rows the store ties to the fact")
struct DefaultTapTiesTests {
    typealias T = MemoryStoreForgetTests
    typealias P = HeadingOnePropertyTests

    /// A restatement in the person's own words: their "his dog" is somebody else's, now that what is theirs is kept as
    /// "Their dog" and never as a guessed "His dog".
    static func asTheySayIt(_ row: String) -> String {
        row.replacingOccurrences(of: #"\b(His|Her)\b"#, with: "My", options: .regularExpression)
            .replacingOccurrences(of: #"\b(his|her)\b"#, with: "my", options: .regularExpression)
    }

    /// One seeded store: the fact, its own words said again whole, and every generated row as a turn and as a fact.
    static func store(_ c: P.Case) throws -> (MemoryStore, String) {
        let store = try T.store(T.Clock(T.noon))
        _ = try store.learnInferred([.string(c.fact)], at: T.noon - 9000)
        var at = T.noon - 8000
        for (i, row) in (c.never + c.always.map(Self.asTheySayIt)).enumerated() {
            try store.addTurn(turnId: "r\(i)", userText: row, replyText: "Okay.", replyRaw: "Okay.", at: at)
            at += 10
        }
        let kept = MemoryTold.theyLine(c.fact)  // as she keeps it: they, no guessed pronoun
        try store.addTurn(turnId: "whole", userText: kept.uppercased() + "  ", replyText: "Okay.", replyRaw: "Okay.", at: at)
        let key = try #require(try store.facts().first { $0.text == kept }?.key)
        return (store, key)
    }

    @Test("Over seeded stores: every row the default tap removes is tied; the whole same text goes; restatements lead the second heading")
    func everyDefaultRowIsTied() throws {
        var checked = 0, firstScreen = 0, restated = 0
        for seed in UInt64(1)...240 {
            let c = P.make(seed)
            let (store, key) = try Self.store(c)
            let plan = try #require(try store.forgetPlan(key: key))
            let sources = Set(try store.sourceTurns(ofKey: key))
            let fold = MemoryStore.fold(MemoryTold.theyLine(c.fact))
            let before = Dictionary(uniqueKeysWithValues: try store.read("SELECT turn_id, user_text FROM turns")
                .compactMap { r in r[0].text.map { ($0, r[1].text ?? "") } })
            for line in plan.lines {
                #expect(sources.contains(line.id) || MemoryStore.fold(before[line.id] ?? "") == fold,
                        "seed \(seed): \(line.id) is under heading 1 untied")
            }
            #expect(plan.facts.allSatisfy { MemoryStore.fold($0) == fold }, "seed \(seed): \(plan.facts)")
            let restating = Set((c.never.count..<(c.never.count + c.always.count)).map { "turn:r\($0)" })
            restated += restating.count
            // on the first screen: heading 1 (the whole same text) or the first group
            let shown = Set(plan.saysGroup.map(\.id) + plan.lines.map { "turn:" + $0.id })
            firstScreen += restating.intersection(shown).count
            #expect(restating.isSubset(of: shown), "seed \(seed): a whole restatement is not on the first screen")
            guard case .forgotten = try store.forget(key: key, shown: plan) else { Issue.record("seed \(seed): changed"); continue }
            let after = Set(try store.read("SELECT turn_id FROM turns").compactMap { $0[0].text })
            for (id, text) in before where !after.contains(id) {
                #expect(sources.contains(id) || MemoryStore.fold(text) == fold, "seed \(seed): the tap removed \(id) untied: \(text)")
            }
            #expect(!after.contains("whole"), "seed \(seed): its own words said again whole stayed")
            for id in plan.saysGroup.map(\.id) where id.hasPrefix("turn:") {
                #expect(after.contains(String(id.dropFirst(5))), "seed \(seed): the default tap removed a first-group row")
            }
            checked += 1
        }
        print("default-tap ties: \(checked) stores; whole restatements on the first screen \(firstScreen) of \(restated)")
        #expect(checked == 240)
    }

    @Test("Ticking the first group takes all of it; the default leaves all of it")
    func theGroupControlTicksAll() throws {
        let fact = "His locker number is 4417."
        func make() throws -> (MemoryStore, String) {
            let store = try T.store(T.Clock(T.noon))
            _ = try store.learnInferred([.string(fact)], at: T.noon - 900)
            try store.addTurn(turnId: "a", userText: "My locker number is 4417, remember.", replyText: "Okay.", replyRaw: "Okay.", at: T.noon - 800)
            try store.addTurn(turnId: "b", userText: "Yeah, locker number 4417 is mine.", replyText: "Okay.", replyRaw: "Okay.", at: T.noon - 700)
            try store.addTurn(turnId: "c", userText: "Brisk walk today.", replyText: "Nice.", replyRaw: "Nice.", at: T.noon - 600)
            return (store, try #require(try store.facts().first?.key))
        }
        let (kept, keyA) = try make()
        let planA = try #require(try kept.forgetPlan(key: keyA))
        #expect(Set(planA.saysGroup.map(\.id)) == ["turn:a", "turn:b"])
        // the count the screen says after the default tap is the group's unticked rows, and they are still there
        #expect(planA.groupLeft([]).count == 2 && planA.groupLeft(["turn:a"]).map(\.id) == ["turn:b"])
        #expect(planA.groupLeft(Set(planA.saysGroup.map(\.id))).isEmpty)
        #expect(MemoryScreenText.groupLeft(0) == nil && MemoryScreenText.groupLeft(2)?.hasPrefix("2 lines") == true)
        #expect(try kept.forget(key: keyA, shown: planA) != .changed(planA))
        #expect(try kept.read("SELECT turn_id FROM turns ORDER BY turn_id").compactMap { $0[0].text } == ["a", "b", "c"])
        let (gone, keyB) = try make()
        let planB = try #require(try gone.forgetPlan(key: keyB))
        #expect(try gone.forget(key: keyB, shown: planB, also: Set(planB.saysGroup.map(\.id))) != .changed(planB))
        #expect(try gone.read("SELECT turn_id FROM turns").compactMap { $0[0].text } == ["c"])
    }

    @Test("Fix: the rows stating the old value lead the second heading; the default changes only the fact")
    func fixLeavesTheGroupUnticked() throws {
        let store = try MemoryStoreForgetTests.store(MemoryStoreForgetTests.Clock(MemoryStoreForgetTests.noon))
        try MemoryScreenSeed.seed(store, now: MemoryStoreForgetTests.noon)
        let plan = try #require(try store.fixPlan(key: "seed:said:3", text: "He keeps a fern called Doris in the kitchen."))
        #expect(plan.saysGroup.map(\.id).contains("turn:seed-t9"))
        #expect(plan.maybe.prefix(plan.saysGroup.count).map(\.id) == plan.saysGroup.map(\.id))
        #expect(plan.groupLeft([]).map(\.id) == plan.saysGroup.map(\.id))
        #expect(try store.fix(key: "seed:said:3", text: plan.text, shown: plan) == .fixed)
        #expect(!(try store.read("SELECT 1 FROM turns WHERE turn_id = 'seed-t9'")).isEmpty, "a first-group row went untick")
    }
}

/// The lead's second bar: a row stating the fact in its own words, said by the person, is on the first screen (the
/// first group), even when the fact has no distinctive word for the rules to read ("Her bike is called Moth.").
extension DefaultTapTiesTests {
    @Test func theFactInThePersonsOwnWordsLeadsTheSecondHeading() throws {
        for (fact, line) in [("Her bike is called Moth.", "My bike is called Moth."),
                             ("He walks 7 kilometres every Sunday.", "i walk 7 kilometres every sunday"),
                             ("They keep three hens.", "We keep three hens!")] {
            let store = try T.store(T.Clock(T.noon))
            _ = try store.learnInferred([.string(fact)], at: T.noon - 900)
            try store.addTurn(turnId: "a", userText: line, replyText: "Okay.", replyRaw: "Okay.", at: T.noon - 600)
            try store.addTurn(turnId: "b", userText: "My cousin's bike is called Moth.", replyText: "Okay.", replyRaw: "Okay.", at: T.noon - 500)
            let key = try #require(try store.facts().first?.key)
            let plan = try #require(try store.forgetPlan(key: key))
            #expect(plan.saysGroup.map(\.id).contains("turn:a"), "\(fact) | \(line)")
            #expect(!plan.lines.contains { $0.id == "a" }, "the default does not take it")
        }
        #expect(MemoryStore.sameWords("My bike is called Moth.", "Her bike is called Moth."))
        #expect(!MemoryStore.sameWords("My cousin's bike is called Moth.", "Her bike is called Moth."))
        #expect(!MemoryStore.sameWords("Her bike is called Moss.", "Her bike is called Moth."))
    }
}

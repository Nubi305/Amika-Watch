import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core: memory-see's delete path at fe54d8ba, counted over the 30 made-up stores (forget_sets.json,
/// AMIKA_FORGET_SETS) and three attacks. Copy into AmikaCore/Tests/AmikaCoreTests beside FableForgetHarness.swift and
/// FableForgetAttackTests.swift. Each test prints the line the review quotes.
@Suite("Fable: Forget and Fix bars at the freeze", .serialized)
struct FableForgetMeasureTests {
    static func srcTurns(_ s: MemoryStore, _ key: String) throws -> [String] {
        try s.read("SELECT turn_id FROM fact_source WHERE key = ?", [.text(key)]).compactMap { $0[0].text }
    }
    /// Forget and Fix over the 30 stores, counted against the brief's bars. Fix types the fact's own words with only
    /// the value changed (the harness's older Fix lines sometimes held the old value themselves).
    @Test func forgetAndFixBars() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("fable-measure-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        var valueStores = 0, valueUnlisted = 0, saysLines = 0, saysUnlisted = 0, recallTried = 0, recallOld = 0
        var overStores = 0, overFacts = 0, overPeople = 0
        var fixTried = 0, fixNew = 0, fixOld = 0, fixOldFacts = 0
        for c in FableForgetHarness.cases {
            let cls = Dictionary(uniqueKeysWithValues: c.turns.map { ($0.id, $0.cls) })
            let srcTurn = c.turns.first { $0.cls == "source" }!.id
            do {
                let s = try FableForgetHarness.build(c, home.appendingPathComponent("f")); defer { s.close() }
                let before = try s.facts()
                var from: [String: [String]] = [:]
                for f in before { from[f.key] = try Self.srcTurns(s, f.key) }
                let own = before.first { f in (from[f.key] ?? []).contains(srcTurn) && c.needles.contains { f.text.contains($0) } }?.key
                guard let k = try own ?? FableForgetHarness.target(s, c), let p = try s.forgetPlan(key: k) else { continue }
                _ = try s.forget(key: k)
                let ids = try FableForgetHarness.turnIds(s)
                let after = try s.facts()
                let left = c.turns.filter { $0.cls == "says" && ids.contains($0.id) }
                saysLines += left.count
                saysUnlisted += left.filter { t in !p.staying.contains(t.user) }.count
                let value = after.filter { f in c.needles.contains { f.text.contains($0) } }
                if !value.isEmpty { valueStores += 1 }
                if value.contains(where: { !p.staying.contains($0.text) }) { valueUnlisted += 1 }
                if let fix = c.fix { recallTried += 1; if "\(try s.recall(fix.ask))".contains(fix.old) { recallOld += 1 } }
                // another fact gone whose every source is a line that does not say the fact
                let gone = before.filter { b in b.key != k && !after.contains { $0.key == b.key }
                    && !(from[b.key] ?? []).isEmpty && (from[b.key] ?? []).allSatisfy { ["other", "names", "talk"].contains(cls[$0] ?? "") } }
                if !gone.isEmpty { overStores += 1; overFacts += gone.count }
                overPeople += before.filter { b in b.key.hasPrefix("person:") && b.key != k && !after.contains { $0.key == b.key } }.count
            }
            if let fix = c.fix {
                let s = try FableForgetHarness.build(c, home.appendingPathComponent("x")); defer { s.close() }
                guard let f = try s.facts().first(where: { $0.text.contains(fix.old) }) else { continue }
                fixTried += 1
                _ = try s.fix(key: f.key, text: f.text.replacingOccurrences(of: fix.old, with: fix.new))
                let r = "\(try s.recall(fix.ask))"
                if r.contains(fix.new) { fixNew += 1 }
                if r.contains(fix.old) { fixOld += 1 }
                if try s.entries().contains(where: { $0.text.contains(fix.old) }) { fixOldFacts += 1 }
            }
        }
        print("BARS forget: stores where a held fact still states the value \(valueStores) of 30 (not on the sheet's stays list in \(valueUnlisted)); "
              + "lines that say it left \(saysLines) (not on the stays list \(saysUnlisted)); recall gives the forgotten value \(recallOld) of \(recallTried); "
              + "stores losing a fact of a line that does not say it \(overStores) (facts \(overFacts)); person entries lost \(overPeople)")
        print("BARS fix: tried \(fixTried); recall gives the new value \(fixNew); recall gives the old value \(fixOld); another listed fact still states the old value in \(fixOldFacts)")
        #expect(valueUnlisted == 0, "a fact that states the forgotten value stays and the sheet does not say so")
        #expect(recallOld == 0, "recall gives a value the person forgot")
        #expect(overFacts == 0, "a fact of a line that only shares a role word and a name goes")
        #expect(fixOld == 0, "after Fix recall gives the old value")
    }

    static func words(_ s: MemoryStore, _ table: String) throws -> [String] {
        try s.read("SELECT text FROM \(table)").compactMap { $0[0].text }.filter { !$0.isEmpty }
    }
    @Test func listedIsHeld() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("mine-debug-\(UUID().uuidString)")
        var notListed = 0, orphanHistStores = 0, orphanHist = 0, orphanThreads = 0, leftStores = 0, leftRows = 0, recallStores = 0
        for c in FableForgetHarness.cases {
            let s = try FableForgetHarness.build(c, home); defer { s.close() }
            let listed = try s.entries()
            let keys = Set(listed.map(\.key))
            if try s.facts().count != listed.count { notListed += 1 }
            let hist = try s.read("SELECT key, text FROM fact_history").filter { !keys.contains($0[0].text ?? "") }
            let thr = try s.read("SELECT key, text FROM threads").filter { !keys.contains($0[0].text ?? "") }
            if !hist.isEmpty { orphanHistStores += 1; orphanHist += hist.count }
            orphanThreads += thr.count
            // is a retired sentence under no listed key still given by recall?
            var recalled = false
            for h in hist { if let t = h[1].text, "\(try s.recall(t))".contains(t) { recalled = true } }
            if recalled { recallStores += 1 }
            // forget everything on the list
            for e in listed { _ = try s.forget(key: e.key) }
            let left = try Self.words(s, "facts") + Self.words(s, "fact_history") + Self.words(s, "threads")
            if !left.isEmpty { leftStores += 1; leftRows += left.count }
            print("L s\(c.n): listed \(listed.count); retired under no listed key \(hist.count) \(hist.first?[1].text ?? ""); threads under none \(thr.count); recalled \(recalled); after forgetting all listed: fact/history/thread rows \(left.count) \(left.first ?? ""); turns left \(try s.read("SELECT COUNT(*) FROM turns").first?[0].int ?? -1) of \(c.turns.count)")
        }
        #expect(orphanHist == 0, "a retired sentence is held under a key the list does not show")
        print("L-TOTAL stores 30; list count differs from facts in \(notListed); stores with a retired sentence under no listed key \(orphanHistStores) (rows \(orphanHist)); threads under no listed key \(orphanThreads); recall gives such a sentence in \(recallStores); after forgetting every listed entry, words left in facts/history/threads in \(leftStores) stores (rows \(leftRows))")
    }
    @Test func twoSheetsOneTurn() throws {
        let s = try FableForgetAttackTests.store(); defer { s.close() }
        try FableForgetAttackTests.filler(s, 4)
        let said = "We spent Saturday sanding the canoe at Marrowgate. My knees ache from all that kneeling."
        let at = FableForgetAttackTests.now - 5000
        try s.addTurn(turnId: "t1", userText: said, replyText: "Sounds tiring.", replyRaw: "Sounds tiring.", at: at)
        _ = try s.learnInferred([.string("He is restoring an old canoe at Marrowgate."), .string("His knees ache from kneeling.")], at: at, said: said, turnId: "t1")
        let a = try #require(try FableForgetAttackTests.key(s, holding: "canoe"))
        let b = try #require(try FableForgetAttackTests.key(s, holding: "knees"))
        let pa = try #require(try s.forgetPlan(key: a))
        let pb = try #require(try s.forgetPlan(key: b))
        let first = try s.forget(key: a, shown: pa)
        let afterA = try s.facts().map(\.text).filter { $0.contains("canoe") || $0.contains("knees") }
        let second = try s.forget(key: b, shown: pb)
        var f = "changed"; if case .forgotten = first { f = "forgotten" }
        var g = "forgotten"; if case .changed(let p) = second { g = "changed(\(p == nil ? "nil" : "plan lines \(p!.lines.count) facts \(p!.facts.count)"))" }
        print("T two sheets: a != b \(a != b); sheet A lines \(pa.lines.count) facts \(pa.facts) beyond \(pa.reachesBeyond); sheet B lines \(pb.lines.count) facts \(pb.facts); A \(f); after A the two facts left \(afterA.count); B's tap \(g); knees rows left \(try FableForgetAttackTests.rowsHolding(s, "knees").count); canoe rows \(try FableForgetAttackTests.rowsHolding(s, "canoe").count)")
    }
    @Test func owedAfterForget() throws {
        let s = try FableForgetAttackTests.store(); defer { s.close() }
        try FableForgetAttackTests.say(s, "t1", "My cousin Thaddeus keeps bees behind the old ropeworks.", FableForgetAttackTests.now - 500)
        let owedBefore = try s.owedTurns().map(\.turnId)
        let k = try #require(try FableForgetAttackTests.key(s, holding: "ropeworks"))
        _ = try s.forget(key: k)
        print("T owed: before \(owedBefore); after \(try s.owedTurns().map(\.turnId)); wasForgotten \(s.wasForgotten(turnId: "t1"))")
    }
}

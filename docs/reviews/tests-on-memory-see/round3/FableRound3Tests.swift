import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, memory-see round 3: the two-heading Forget and Fix sheets over a set of stores
/// (AMIKA_FORGET_SETS, the form of forget_sets3.json). One "R3 {json}" line per store and mode; score_round3.py adds
/// them up. Needs FableForgetHarness.swift and one of FableShim3.swift (round 3's API) or FableShim2.swift (9767df02).
@Suite("Fable: memory-see round 3, the sheets", .serialized)
struct FableRound3Tests {
    static func emit(_ d: [String: Any]) {
        let data = try! JSONSerialization.data(withJSONObject: d, options: [.sortedKeys])
        print("R3 " + String(data: data, encoding: .utf8)!)
    }
    static func ms(_ from: Date) -> Int { Int(Date().timeIntervalSince(from) * 1000) }
    static func holds(_ c: FableForgetHarness.Case, _ text: String) -> Bool { c.needles.contains { text.contains($0) } }

    /// The fact the store is about: learned from the source turn and holding the value; else any fact holding it.
    static func target(_ s: MemoryStore, _ c: FableForgetHarness.Case) throws -> String? {
        let src = c.turns.first { $0.cls == "source" }!.id
        let facts = try s.facts()
        for f in facts where holds(c, f.text) { if try s.sourceTurns(ofKey: f.key).contains(src) { return f.key } }
        return facts.first { holds(c, $0.text) }?.key
    }

    @Test func forgetSheets() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("fable-r3-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        for c in FableForgetHarness.cases {
            let cls = Dictionary(uniqueKeysWithValues: c.turns.map { ($0.id, $0.cls) })
            for mode in ["default", "all"] {
                let t0 = Date()
                let s = try FableForgetHarness.build(c, home.appendingPathComponent(mode)); defer { s.close() }
                let buildMs = Self.ms(t0)
                var d: [String: Any] = ["what": "forget", "n": c.n, "shape": c.shape, "mode": mode, "rows": c.turns.count, "build_ms": buildMs]
                guard let key = try Self.target(s, c) else { d["no_target"] = true; Self.emit(d); continue }
                let before = try s.facts(), dump = try FableForgetHarness.rows(s), turnsBefore = try FableForgetHarness.turnIds(s)
                let t1 = Date()
                guard let plan = try s.forgetPlan(key: key) else { d["no_plan"] = true; Self.emit(d); continue }
                d["plan_ms"] = Self.ms(t1)
                let maybe = FableShim.maybe(plan)
                let unrelated = maybe.filter { m in
                    m.kind == "line" ? !["source", "says"].contains(cls[String(m.id.dropFirst(5))] ?? "") : !Self.holds(c, m.text ?? "")
                }
                d["maybe"] = maybe.count; d["maybe_unrelated"] = unrelated.count
                d["maybe_saying"] = maybe.count - unrelated.count
                let also: Set<String> = mode == "all" ? Set(maybe.map(\.id)) : []
                if let g = FableShim.going(plan, ticked: also.count) { d["going_stated"] = g }
                let t2 = Date()
                let outcome = try FableShim.forget(s, key, plan, also)
                d["forget_ms"] = Self.ms(t2)
                guard case .forgotten(let gone) = outcome else { d["refused"] = true; Self.emit(d); continue }
                if let r = FableShim.removed(gone) { d["removed_stated"] = r }
                let after = try s.facts(), turnsAfter = try FableForgetHarness.turnIds(s)
                let goneTurns = turnsBefore.subtracting(turnsAfter)
                let goneFacts = before.filter { b in !after.contains { $0.key == b.key } }
                d["actual"] = goneTurns.count + goneFacts.count
                d["actual_facts"] = goneFacts.count; d["actual_turns"] = goneTurns.count
                let shownTurns = Set(plan.lines.map(\.id)).union(also.filter { $0.hasPrefix("turn:") }.map { String($0.dropFirst(5)) })
                let shownKeys = Set(also.filter { $0.hasPrefix("fact:") }.map { String($0.dropFirst(5)) }).union([key])
                d["unshown"] = goneTurns.subtracting(shownTurns).count
                    + goneFacts.filter { !shownKeys.contains($0.key) && !plan.facts.contains($0.text) }.count
                let stating = after.filter { Self.holds(c, $0.text) }
                d["stating_left"] = stating.count
                d["stating_left_on_stays"] = stating.filter { plan.staying.contains($0.text) }.count
                d["says_lines_left"] = c.turns.filter { $0.cls == "says" && turnsAfter.contains($0.id) }.count
                d["bytes_left"] = c.needles.filter { !FableForgetHarness.onDisk(s, $0).isEmpty }.count
                d["unrelated_gone"] = goneTurns.filter { !["source", "says"].contains(cls[$0] ?? "") }.count
                    + goneFacts.filter { $0.key != key && !Self.holds(c, $0.text) }.count
                // history rows under no listed key (MS-5), after the Forget
                let keys = Set(after.map(\.key))
                d["orphan_history"] = try s.read("SELECT key, text FROM fact_history").filter { !keys.contains($0[0].text ?? "") }.count
                try s.restore(gone)
                d["undo_exact"] = try FableForgetHarness.rows(s) == dump
                Self.emit(d)
            }
        }
    }

    @Test func fixSheets() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("fable-r3x-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        for c in FableForgetHarness.cases {
            guard let fix = c.fix else { continue }
            let cls = Dictionary(uniqueKeysWithValues: c.turns.map { ($0.id, $0.cls) })
            for mode in ["default", "all"] {
                let s = try FableForgetHarness.build(c, home.appendingPathComponent(mode)); defer { s.close() }
                var d: [String: Any] = ["what": "fix", "n": c.n, "shape": c.shape, "mode": mode, "rows": c.turns.count]
                let all = try s.facts()
                guard let key = try Self.target(s, c), let f = all.first(where: { $0.key == key }), f.text.contains(fix.old) else {
                    d["no_target"] = true; Self.emit(d); continue
                }
                let new = f.text.replacingOccurrences(of: fix.old, with: fix.new)
                let turnsBefore = try FableForgetHarness.turnIds(s)
                let t1 = Date()
                guard let plan = try s.fixPlan(key: key, text: new) else { d["no_plan"] = true; Self.emit(d); continue }
                d["plan_ms"] = Self.ms(t1)
                let maybe = FableShim.maybe(plan)
                let unrelated = maybe.filter { m in
                    m.kind == "line" ? !["source", "says"].contains(cls[String(m.id.dropFirst(5))] ?? "") : !Self.holds(c, m.text ?? "")
                }
                d["maybe"] = maybe.count; d["maybe_unrelated"] = unrelated.count
                let also: Set<String> = mode == "all" ? Set(maybe.map(\.id)) : []
                d["facts_stated"] = plan.facts.count; d["lines_stated"] = plan.lines.filter { !$0.own }.count
                let own = Set(plan.lines.filter(\.own).map(\.id))
                guard case .fixed = try FableShim.fix(s, key, new, plan, also) else { d["refused"] = true; Self.emit(d); continue }
                let after = try s.facts(), turnsAfter = try FableForgetHarness.turnIds(s)
                let goneTurns = turnsBefore.subtracting(turnsAfter)
                let tickedTurns = Set(also.filter { $0.hasPrefix("turn:") }.map { String($0.dropFirst(5)) })
                let tickedKeys = Set(also.filter { $0.hasPrefix("fact:") }.map { String($0.dropFirst(5)) })
                let goneFacts = all.filter { b in b.key != key && !after.contains { $0.key == b.key } }
                d["facts_actual"] = goneFacts.filter { !tickedKeys.contains($0.key) }.count
                d["lines_actual"] = goneTurns.subtracting(own).subtracting(tickedTurns).count
                d["unshown"] = goneTurns.subtracting(Set(plan.lines.map(\.id))).subtracting(tickedTurns).count
                    + goneFacts.filter { !tickedKeys.contains($0.key) && !plan.facts.contains($0.text) }.count
                d["old_entries"] = try s.entries().filter { Self.holds(c, $0.text) }.count
                let r = try s.recall(fix.ask)
                let said = (r.facts + r.moments + [r.followUp]).joined(separator: "\n")
                d["recall_old"] = Self.holds(c, said); d["recall_new"] = said.contains(fix.new)
                d["new_held"] = after.contains { $0.text.contains(fix.new) }
                d["unrelated_gone"] = goneTurns.filter { !["source", "says"].contains(cls[$0] ?? "") }.count
                    + goneFacts.filter { !Self.holds(c, $0.text) }.count
                Self.emit(d)
            }
        }
    }
}

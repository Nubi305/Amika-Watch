import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core: per store, what is left after Forget and after Fix (the lines behind the counts of
/// FableForgetMeasureTests). AMIKA_FORGET_SETS as there. Prints "D ..." lines.
@Suite("Fable: Forget and Fix, per store", .serialized)
struct FableForgetDetailTests {
    @Test func perStore() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("fable-detail-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        for c in FableForgetHarness.cases {
            let cls = Dictionary(uniqueKeysWithValues: c.turns.map { ($0.id, $0.cls) })
            do {
                let s = try FableForgetHarness.build(c, home.appendingPathComponent("f")); defer { s.close() }
                let before = try s.facts()
                guard let k = try FableForgetHarness.target(s, c), let p = try s.forgetPlan(key: k) else { print("D s\(c.n) \(c.shape) forget: no target"); continue }
                let target = before.first { $0.key == k }!.text
                _ = try s.forget(key: k)
                let after = try s.facts()
                let ids = try FableForgetHarness.turnIds(s)
                let value = after.filter { f in c.needles.contains { f.text.contains($0) } }
                let listed = value.filter { p.staying.contains($0.text) }.count
                let gone = before.filter { b in b.key != k && !after.contains { $0.key == b.key } && !c.needles.contains { b.text.contains($0) } }
                let turnsGone = c.turns.filter { !ids.contains($0.id) && !["source", "says"].contains($0.cls) }
                print("D s\(c.n) \(c.shape) forget: target '\(target)'; facts before \(before.count); facts stating the value left \(value.count) (listed \(listed)) \(value.map(\.text)); says lines left \(c.turns.filter { $0.cls == "says" && ids.contains($0.id) }.count); staying \(p.staying.count); facts gone not stating it \(gone.map(\.text)); other turns gone \(turnsGone.map { "\(cls[$0.id]!): \($0.user)" })")
            }
            if let fix = c.fix {
                let s = try FableForgetHarness.build(c, home.appendingPathComponent("x")); defer { s.close() }
                let all = try s.facts()
                guard let f = all.first(where: { f in f.text.contains(fix.old) && c.needles.contains { f.text.contains($0) } }) ?? all.first(where: { $0.text.contains(fix.old) }) else { print("D s\(c.n) \(c.shape) fix: no fact holds '\(fix.old)'"); continue }
                let new = f.text.replacingOccurrences(of: fix.old, with: fix.new)
                let before = try s.facts()
                let plan = try s.fixPlan(key: f.key, text: new)
                _ = try s.fix(key: f.key, text: new)
                let after = try s.facts()
                let r = "\(try s.recall(fix.ask))"
                let old = try s.entries().filter { e in c.needles.contains { e.text.contains($0) } }
                let gone = before.filter { b in b.key != f.key && !after.contains { $0.text == b.text } && !c.needles.contains { b.text.contains($0) } }
                let ids = try FableForgetHarness.turnIds(s)
                let turnsGone = c.turns.filter { !ids.contains($0.id) && !["source", "says"].contains($0.cls) }
                print("D s\(c.n) \(c.shape) fix: '\(f.text)' -> '\(new)'; sheet facts \(plan?.facts.count ?? -1) lines \(plan?.lines.count ?? -1); recall new \(r.contains(fix.new)) old \(c.needles.contains { r.contains($0) }); entries stating the old value \(old.map(\.text)); says lines left \(c.turns.filter { $0.cls == "says" && ids.contains($0.id) }.count); facts gone not stating it \(gone.map(\.text)); other turns gone \(turnsGone.map { "\(cls[$0.id]!): \($0.user)" }); recall: \(r.prefix(160))")
            }
        }
    }
}

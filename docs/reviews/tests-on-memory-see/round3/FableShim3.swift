import Foundation
import Testing
@testable import AmikaCore

/// Round 3's API (d4803660): the second heading, the stated counts, the ticks.
enum FableShim {
    struct Row { let id: String, kind: String, text: String? }
    static func maybe(_ p: ForgetPlan) -> [Row] { p.maybe.map { Row(id: $0.id, kind: $0.kind.rawValue, text: $0.text) } }
    static func maybe(_ p: FixPlan) -> [Row] { p.maybe.map { Row(id: $0.id, kind: $0.kind.rawValue, text: $0.text) } }
    static func going(_ p: ForgetPlan, ticked: Int) -> Int? { p.going(ticked: ticked) }
    static func forget(_ s: MemoryStore, _ key: String, _ shown: ForgetPlan, _ also: Set<String>) throws -> ForgetOutcome {
        try s.forget(key: key, shown: shown, also: also)
    }
    static func removed(_ g: MemoryForgotten) -> Int? { g.removed }
    static func fix(_ s: MemoryStore, _ key: String, _ text: String, _ shown: FixPlan, _ also: Set<String>) throws -> FixOutcome {
        try s.fix(key: key, text: text, shown: shown, also: also)
    }
}

/// Swift's forms on my values, for the Python side to be compared with (AMIKA_FORMS_IN: json [text], AMIKA_FORMS_OUT).
@Suite("Fable: memory-see round 3, forms", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_FORMS_IN"] != nil))
struct FableRound3FormsTests {
    @Test func everyText() throws {
        let env = ProcessInfo.processInfo.environment
        let texts = try JSONDecoder().decode([String].self, from: Data(contentsOf: URL(fileURLWithPath: env["AMIKA_FORMS_IN"]!)))
        var out: [String: [String: Any]] = [:]
        for t in texts { out[t] = ["normalize": MemoryForms.normalize(t), "forms": MemoryForms.forms(t)] }
        try JSONSerialization.data(withJSONObject: out, options: [.sortedKeys]).write(to: URL(fileURLWithPath: env["AMIKA_FORMS_OUT"]!))
    }
}

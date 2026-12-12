import Foundation
@testable import AmikaCore

/// 9767df02's API: one heading, no ticks, no stated count.
enum FableShim {
    struct Row { let id: String, kind: String, text: String? }
    static func maybe(_ p: ForgetPlan) -> [Row] { [] }
    static func maybe(_ p: FixPlan) -> [Row] { [] }
    static func going(_ p: ForgetPlan, ticked: Int) -> Int? { nil }
    static func forget(_ s: MemoryStore, _ key: String, _ shown: ForgetPlan, _ also: Set<String>) throws -> ForgetOutcome {
        try s.forget(key: key, shown: shown)
    }
    static func removed(_ g: MemoryForgotten) -> Int? { nil }
    static func fix(_ s: MemoryStore, _ key: String, _ text: String, _ shown: FixPlan, _ also: Set<String>) throws -> FixOutcome {
        try s.fix(key: key, text: text, shown: shown)
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, blind round on parity-guard's memory rounds A, B, F (42140b19): the same cases
/// run_mem_py.py drives. A new real store per case, every time given, zone UTC. AMIKA_54_CASES, AMIKA_54_OUT.
@Suite("Fable: memory rounds A B F", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_54_CASES"] != nil))
struct FableMem54Tests {
    struct Step: Decodable { let op: String; let text: String?; let items: [String]?; let said: String?; let at: Double }
    struct Case: Decodable { let id: String; let steps: [Step] }
    struct StepOut: Encodable { var n: Int; var facts: [[String?]]; var threads: [[String?]] }
    struct Out: Encodable { var id: String; var steps: [StepOut] }

    @Test func everyCase() throws {
        let env = ProcessInfo.processInfo.environment
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: URL(fileURLWithPath: env["AMIKA_54_CASES"]!)))
        var outs: [Out] = []
        for c in cases {
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("fable54-" + UUID().uuidString)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: dir) }
            let s = try MemoryStore(path: dir.appendingPathComponent("memory.sqlite3"), clock: { 0 }, zone: TimeZone(identifier: "UTC")!)
            var steps: [StepOut] = []
            for st in c.steps {
                let n = st.op == "from" ? try s.learnFrom(st.text ?? "", at: st.at)
                    : try s.learnInferred((st.items ?? []).map { .string($0) }, at: st.at, said: st.said)
                steps.append(StepOut(n: n, facts: try s.facts().map { [$0.key, $0.kind, $0.text, $0.eventOn] },
                                     threads: try s.threads().map { [$0.key, $0.text, $0.eventOn, $0.state] }))
            }
            outs.append(Out(id: c.id, steps: steps))
        }
        let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
        try enc.encode(outs).write(to: URL(fileURLWithPath: env["AMIKA_54_OUT"]!))
        #expect(outs.count == cases.count)
    }
}

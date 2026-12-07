import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, true-word's one sha: the gate and story care's reader over lines, the Swift port. AMIKA_2H_DIR
/// holds lines-<name>.json ([{id, text}]); swift-<AMIKA_2H_SHA>-<name>.json is written there ({id: [gate, asksHisLife]}).
/// Copy into AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: true-word gate and story reader over lines", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_2H_DIR"] != nil))
struct FableRound2hLinesTests {
    struct Line: Decodable { let id: String, text: String }
    @Test func everyLine() throws {
        let env = ProcessInfo.processInfo.environment
        let dir = URL(fileURLWithPath: env["AMIKA_2H_DIR"]!)
        for file in try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted() where file.hasPrefix("lines-") {
            let lines = try JSONDecoder().decode([Line].self, from: Data(contentsOf: dir.appendingPathComponent(file)))
            var out: [String: [String]] = [:]
            for l in lines { out[l.id] = [DeedCare.gate(l.text) ?? "", BrainStoryCare.asksHisLife(l.text) ? "life" : ""] }
            let name = file.replacingOccurrences(of: "lines-", with: "swift-\(env["AMIKA_2H_SHA"] ?? "x")-")
            try JSONSerialization.data(withJSONObject: out, options: [.sortedKeys]).write(to: dir.appendingPathComponent(name))
        }
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, set 3 on parity-guard's liking rule: the cases run_likes_py.py wrote (AMIKA_LIKES_DIR/cases.json)
/// through a fresh store's learnInferred(said:), the Swift port. Writes swift-<AMIKA_LIKES_SHA>.json beside them.
/// Copy into AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: likes set 3, the Swift port", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_LIKES_DIR"] != nil))
struct FableLikes3Tests {
    @Test func everyCase() throws {
        let env = ProcessInfo.processInfo.environment
        let dir = URL(fileURLWithPath: env["AMIKA_LIKES_DIR"]!)
        let cases = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: dir.appendingPathComponent("cases.json"))) as? [[String: Any]])
        var out: [String: Any] = [:]
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("fable-likes-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        for (n, c) in cases.enumerated() {
            let store = try MemoryStore(path: tmp.appendingPathComponent("m\(n).sqlite3"), clock: { 1_800_000_000 }, zone: TimeZone(identifier: "UTC")!)
            defer { store.close() }
            let said = c["said"] as? String ?? ""
            // the learn call's path: a sentence passes MemoryLearnCall.his first (another's fact is re-filed or dropped)
            var raw: [Any] = []
            for item in c["items"] as! [Any] {
                if let sentence = item as? String { raw += MemoryLearnCall.his([sentence], said: said) as [Any] } else { raw.append(item) }
            }
            let items = try raw.map { try JSONDecoder().decode(MemoryJSON.self, from: JSONSerialization.data(withJSONObject: $0, options: [.fragmentsAllowed])) }
            let count = items.isEmpty ? 0 : try store.learnInferred(items, at: 1_800_000_000, said: c["said"] as? String)
            let facts = try store.facts().map { [String($0.key.split(separator: ":").first ?? ""), $0.text] }.sorted { $0[0] + $0[1] < $1[0] + $1[1] }
            out[c["id"] as! String] = ["n": count, "facts": facts]
        }
        try JSONSerialization.data(withJSONObject: out, options: [.sortedKeys])
            .write(to: dir.appendingPathComponent("swift-\(env["AMIKA_LIKES_SHA"] ?? "x").json"))
    }
}

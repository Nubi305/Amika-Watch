import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, blind round on parity-guard's round F: the cases run_py_f.py files into memory.py's store, filed
/// into MemoryStore the same way (addTurn, then learnFrom; clock pinned, UTC). AMIKA_F_DIR holds cases.json;
/// AMIKA_F_OUT names the output. Copy into AmikaCore/Tests/AmikaCoreTests/ as MineF.swift. Made-up text only.
@Suite("Fable: round F threads", .serialized, .enabled(if: ProcessInfo.processInfo.environment["AMIKA_F_DIR"] != nil))
struct FableRoundFTests {
    final class Clock: @unchecked Sendable {
        private let lock = NSLock(); private var value: Double = 0
        var now: Double { lock.lock(); defer { lock.unlock() }; return value }
        func set(_ v: Double) { lock.lock(); value = v; lock.unlock() }
    }
    struct Step: Decodable { let his: String, hers: String, at: Double, mark_asked: Bool? }
    struct Case: Decodable { let id: String, steps: [Step] }
    struct Out: Encodable { let id: String, threads: [[[String]]] }

    @Test func threads() throws {
        let env = ProcessInfo.processInfo.environment
        let dir = URL(fileURLWithPath: env["AMIKA_F_DIR"]!)
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: dir.appendingPathComponent("cases.json")))
        var outs: [Out] = []
        for c in cases {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("fable-f-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            let clock = Clock(); clock.set(c.steps[0].at)
            let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now }, zone: TimeZone(identifier: "UTC")!)
            var snaps: [[[String]]] = []
            for (i, s) in c.steps.enumerated() {
                clock.set(s.at)
                if s.mark_asked == true { for t in try store.threads() where t.state == "open" { try store.markAsked(key: t.key, at: s.at - 60) } }
                try store.addTurn(turnId: String(i), userText: s.his, replyText: s.hers, replyRaw: s.hers)
                _ = try store.learnFrom(s.his)
                snaps.append(try store.threads().map { [$0.text, $0.eventOn ?? "", $0.state] }.sorted { $0.joined(separator: "\u{1}") < $1.joined(separator: "\u{1}") })
            }
            outs.append(Out(id: c.id, threads: snaps))
        }
        try JSONEncoder().encode(outs).write(to: dir.appendingPathComponent(env["AMIKA_F_OUT"] ?? "swift.json"))
        #expect(!outs.isEmpty)
    }
}

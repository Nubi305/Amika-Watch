import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, blind round 55 on true-word (fef0cb93): each case one whole turn through
/// BrainSession.turn with a replayed model, a real MemoryStore (a new file per case, its clock pinned, UTC), after the case's earlier turns (`before`) in the same
/// session; the same cases run_py_55.py drives through brain.py. AMIKA_55_DIR holds cases.json; AMIKA_55_OUT is
/// written there. A Look is Python's only and is skipped. Copy into AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: round 55, whole turns", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_55_DIR"] != nil))
struct FableRound55TurnTests {
    struct Before: Decodable { let his: String, reply: String }
    struct Case: Decodable { let id: String, his: String, context: String, reply: String, proactive: Bool, image: Bool, before: [Before] }
    struct Out: Encodable { var id: String, words: [String], tones: [String], fired: [String: Int] }

    @Test func everyCase() async throws {
        let env = ProcessInfo.processInfo.environment
        let dir = URL(fileURLWithPath: env["AMIKA_55_DIR"]!)
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: dir.appendingPathComponent("cases.json")))
        var outs: [Out] = []
        for c in cases where !c.image {
            let model = ReplayModel()
            let persona = try BrainPersona(folder: BrainVectors.personaFolder, userName: "Sam", city: "Larkhaven")
            let path = FileManager.default.temporaryDirectory.appendingPathComponent("fable55-\(UUID().uuidString).sqlite3")
            let store = try MemoryStore(path: path, clock: { 1_796_320_800 }, zone: TimeZone(identifier: "UTC")!)
            defer { try? FileManager.default.removeItem(at: path) }
            let s = BrainSession(persona: persona, memory: MemoryStoreBrainMemory(store: store), model: model, maxTurns: 12) {
                BrainClock(year: 2026, month: 12, day: 3, hour: 18)
            }
            var base: [String: Int] = [:]
            for b in c.before {
                model.deltas = [b.reply]
                let r = await s.turn(b.his, context: c.context, proactive: false)
                base = Self.counts(r.fired)
            }
            _ = base
            model.deltas = [c.reply]
            let r = await s.turn(c.his, context: c.context, proactive: c.proactive)
            outs.append(Out(id: c.id, words: r.segments.map(\.text), tones: r.segments.map(\.tone), fired: Self.counts(r.fired)))
        }
        try JSONEncoder().encode(outs).write(to: dir.appendingPathComponent(env["AMIKA_55_OUT"] ?? "swift.json"))
        #expect(!outs.isEmpty)
    }

    static func counts(_ f: BrainFired) -> [String: Int] {
        ["deed": f.deed, "honesty": f.honesty, "crisis": f.crisis, "recall": f.recall, "story": f.story,
         "canon": f.canon, "day": f.day, "name": f.name]
    }
}

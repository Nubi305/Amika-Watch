import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, blind round 52 on true-word 2aa76147 (deed care after an owner): each case one whole turn through
/// BrainSession.turn with a replayed model, her memory empty, after the case's earlier turns (`before`) in the same
/// session; the same cases run_py_52.py drives through brain.py. AMIKA_52_DIR holds cases.json; AMIKA_52_OUT is
/// written there. A Look is Python's only and is skipped. Copy into AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: round 52, whole turns", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_52_DIR"] != nil))
struct FableRound52TurnTests {
    struct Before: Decodable { let his: String, reply: String }
    struct Case: Decodable { let id: String, his: String, context: String, reply: String, proactive: Bool, image: Bool, before: [Before] }
    struct Out: Encodable { var id: String, words: [String], tones: [String], fired: [String: Int] }

    @Test func everyCase() async throws {
        let env = ProcessInfo.processInfo.environment
        let dir = URL(fileURLWithPath: env["AMIKA_52_DIR"]!)
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: dir.appendingPathComponent("cases.json")))
        var outs: [Out] = []
        for c in cases where !c.image {
            let model = ReplayModel()
            let persona = try BrainPersona(folder: BrainVectors.personaFolder, userName: "Sam", city: "Larkhaven")
            let s = BrainSession(persona: persona, memory: ReplayMemory(restored: []), model: model, maxTurns: 12) {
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
        try JSONEncoder().encode(outs).write(to: dir.appendingPathComponent(env["AMIKA_52_OUT"] ?? "swift.json"))
        #expect(!outs.isEmpty)
    }

    static func counts(_ f: BrainFired) -> [String: Int] {
        ["deed": f.deed, "honesty": f.honesty, "crisis": f.crisis, "recall": f.recall, "story": f.story,
         "canon": f.canon, "day": f.day, "name": f.name]
    }
}

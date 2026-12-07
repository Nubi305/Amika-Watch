import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, true-word round 2g-A: each case one whole turn through BrainSession.turn with a replayed model,
/// her memory empty; the same cases run_py_turns.py drives through brain.py. AMIKA_2G_DIR holds cases.json; one JSON
/// (AMIKA_2G_OUT) is written there. A Look is Python's only and is skipped. Copy into AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: true-word 2g-A, whole turns per reason", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_2G_DIR"] != nil))
struct FableRound2gTurnTests {
    struct Case: Decodable { let id: String, his: String, context: String, reply: String, proactive: Bool, image: Bool }
    struct Out: Encodable { var id: String, words: [String], tones: [String], fired: [String: Int], error: String }

    @Test func everyCase() async throws {
        let env = ProcessInfo.processInfo.environment
        let dir = URL(fileURLWithPath: env["AMIKA_2G_DIR"]!)
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: dir.appendingPathComponent("cases.json")))
        var outs: [Out] = []
        for c in cases where !c.image {
            let model = ReplayModel()
            model.deltas = [c.reply]
            let persona = try BrainPersona(folder: BrainVectors.personaFolder, userName: "Sam", city: "Larkhaven")
            let s = BrainSession(persona: persona, memory: ReplayMemory(restored: []), model: model, maxTurns: 12) {
                BrainClock(year: 2026, month: 12, day: 3, hour: 18)
            }
            let r = await s.turn(c.his, context: c.context, proactive: c.proactive)
            let f = r.fired
            outs.append(Out(id: c.id, words: r.segments.map(\.text), tones: r.segments.map(\.tone),
                            fired: ["deed": f.deed, "honesty": f.honesty, "crisis": f.crisis, "recall": f.recall, "story": f.story,
                                    "canon": f.canon, "day": f.day, "name": f.name], error: ""))
        }
        try JSONEncoder().encode(outs).write(to: dir.appendingPathComponent(env["AMIKA_2G_OUT"] ?? "swift.json"))
        #expect(!outs.isEmpty)
    }
}

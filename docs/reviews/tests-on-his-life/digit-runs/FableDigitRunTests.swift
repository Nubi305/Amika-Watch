import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core: long digit runs through whole turns (cases from gen_digits.py; made-up text only). As
/// FableRound56TurnTests, but a line is appended per finished case and the case about to run is written to
/// <out>.at first, so a trap (the process dies) names its case; run_swift_digits.sh restarts past it.
/// AMIKA_D_DIR holds cases.json; AMIKA_D_OUT is the jsonl written there. Copy into AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: digit runs, whole turns", .enabled(if: ProcessInfo.processInfo.environment["AMIKA_D_DIR"] != nil))
struct FableDigitRunTests {
    struct Before: Decodable { let his: String, reply: String }
    struct Case: Decodable { let id: String, his: String, context: String, reply: String, proactive: Bool, before: [Before], held: [String] }
    struct Out: Codable { var id: String, words: [String], tones: [String], fired: [String: Int], facts: Int, error: String }

    @Test func everyCase() async throws {
        let env = ProcessInfo.processInfo.environment
        let dir = URL(fileURLWithPath: env["AMIKA_D_DIR"]!), out = dir.appendingPathComponent(env["AMIKA_D_OUT"] ?? "swift.jsonl")
        let at = out.appendingPathExtension("at"), trapped = out.appendingPathExtension("trapped")
        let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: dir.appendingPathComponent("cases.json")))
        var done = Set<String>()
        for file in [out, trapped] {
            for line in ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n") {
                if file == trapped { done.insert(String(line.split(separator: "\t")[0])) }
                else if let o = try? JSONDecoder().decode(Out.self, from: Data(line.utf8)) { done.insert(o.id) }
            }
        }
        if !FileManager.default.fileExists(atPath: out.path) { FileManager.default.createFile(atPath: out.path, contents: nil) }
        let handle = try FileHandle(forWritingTo: out); handle.seekToEndOfFile()
        for c in cases where !done.contains(c.id) {
            var stage = "store"
            func mark() { try? "\(c.id)\t\(stage)".write(to: at, atomically: true, encoding: .utf8) }
            mark()
            let model = ReplayModel()
            let persona = try BrainPersona(folder: BrainVectors.personaFolder, userName: "Sam", city: "Larkhaven")
            let path = FileManager.default.temporaryDirectory.appendingPathComponent("fabled-\(UUID().uuidString).sqlite3")
            let store = try MemoryStore(path: path, clock: { 1_796_320_800 }, zone: TimeZone(identifier: "UTC")!)
            defer { try? FileManager.default.removeItem(at: path) }
            let s = BrainSession(persona: persona, memory: MemoryStoreBrainMemory(store: store), model: model, maxTurns: 12) {
                BrainClock(year: 2026, month: 12, day: 3, hour: 18)
            }
            stage = "learn the stored row"; mark()
            for h in c.held { _ = try store.learnFrom(h, at: 1_796_320_800 - 172_800) }
            let facts = try store.facts().count
            stage = "earlier turn"; mark()
            for b in c.before { model.deltas = [b.reply]; _ = await s.turn(b.his, context: c.context, proactive: false) }
            stage = "the turn"; mark()
            model.deltas = [c.reply]
            let r = await s.turn(c.his, context: c.context, proactive: c.proactive)
            let f = r.fired
            let o = Out(id: c.id, words: r.segments.map(\.text), tones: r.segments.map(\.tone),
                        fired: ["deed": f.deed, "honesty": f.honesty, "crisis": f.crisis, "recall": f.recall, "story": f.story, "canon": f.canon, "day": f.day, "name": f.name],
                        facts: facts, error: "")
            handle.write(try JSONEncoder().encode(o)); handle.write(Data("\n".utf8))
        }
        try? FileManager.default.removeItem(at: at)
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// The lead's ask with F: one recorded pair, a crisis-flagged turn that states a name and a fact, then a recall ask, and
/// the same pair unflagged. Fixtures/crisis_recall_pair.json holds what brain.py and memory.py gave (recorded by
/// amika-brain/tests/test_brain_protocol.py `test_a_crisis_flagged_pair_gives_what_the_fixture_holds`); BrainSession on a
/// MemoryStore must give the same store facts, the same name for him and the same recall block for the ask (D-401:
/// a flagged turn is kept and teaches her nothing). Made-up text only.
///
/// F-crisis-35: this is the phrase-flagged case (the goodbye-letters phrase sets the mark before `_archive`, on the Mac and
/// here). A turn flagged only by crisis-reach's model screen does not set the mark before `_archive` today; that case
/// waits on crisis-reach's deferred learning and is not tested here.
@Suite(.serialized)
struct CrisisRecallPairTests {
    final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Double
        init(_ value: Double) { self.value = value }
        var now: Double { lock.lock(); defer { lock.unlock() }; return value }
        func set(_ v: Double) { lock.lock(); value = v; lock.unlock() }
    }

    static func pairs() throws -> [String: [String: Any]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/crisis_recall_pair", withExtension: "json"))
        return try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: [String: Any]])
    }

    @Test(arguments: ["flagged", "plain"])
    func theSwiftTurnGivesWhatPythonGave(_ name: String) async throws {
        let pair = try #require(try Self.pairs()[name])
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("amika-crisis-pair-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let at = try #require(pair["at"] as? Double)
        let clock = Clock(at)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"), clock: { clock.now },
                                    zone: TimeZone(identifier: "UTC")!)
        defer { store.close() }
        let persona = try BrainPersona(folder: BrainVectors.personaFolder, userName: "Sam", city: "Larkhaven")
        let model = ReplayModel()
        model.deltas = [#"[casual_neutral]"I'm here.""#]
        let session = BrainSession(persona: persona, memory: MemoryStoreBrainMemory(store: store), model: model, maxTurns: 12) {
            BrainClock(year: 2026, month: 12, day: 6, hour: 21)
        }
        _ = await session.turn(try #require(pair["said"] as? String), context: try #require(pair["context"] as? String), turnId: "t1")
        clock.set(at + 60)
        let ask = try #require(pair["ask"] as? String)
        _ = await session.turn(ask, context: try #require(pair["plain"] as? String), turnId: "t2")
        let facts = try store.facts().map { [$0.kind, $0.text] }.sorted { ($0[0], $0[1]) < ($1[0], $1[1]) }
        #expect(facts == (pair["facts"] as? [[String]] ?? []), "\(name): facts")
        #expect(persona.userName == pair["user_name"] as? String, "\(name): her name for him")
        let block = try store.recall(ask, skipRecent: 12, note: false, mark: false).block()
        #expect(block == pair["recall"] as? String, "\(name): recall block\nswift: \(block)\npython: \(pair["recall"] ?? "")")
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// The lead's review of 050f522, MUST 2: shared data never reaches her memory. On a turn that carried it in her
/// context, her learn call never reads the exchange (her reply may hold it), at the turn's end, after a cut, or after
/// a relaunch before its end (the owed path); the person's own words are still learned. Made-up words only.
@Suite("Share to Amika: only their own words are learned")
struct ShareLearnTests {
    static let said = "My name is Tavi. My sister Wren is moving to Galway on Friday."
    static let reply = "That made-up article says SHARED-CONTENT about otters."

    static func setUp() throws -> (URL, MemoryStore, MemoryStoreBrainMemory, BrainLearnTests.FakeLearnMind) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("share-learn-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"))
        let mind = BrainLearnTests.FakeLearnMind { _ in #"{"facts": ["Otters hold SHARED-CONTENT"]}"# }
        return (folder, store, MemoryStoreBrainMemory(store: store, learnsAtKeep: false), mind)
    }

    static func learner(_ mind: BrainLearnTests.FakeLearnMind, _ store: MemoryStore, _ folder: URL) -> BrainLearner {
        BrainLearner(mind: mind, store: store, idle: .zero, now: { BrainLearnTests.now }, zone: BrainLearnTests.zone,
                     file: LearnQueueFile(folder: folder), learnsHisWords: true)
    }

    static func check(_ store: MemoryStore, _ mind: BrainLearnTests.FakeLearnMind) throws {
        #expect(!mind.prompts.contains { $0.contains("SHARED-CONTENT") }, "her learn call read the shared turn")
        let facts = try store.facts().map(\.text)
        #expect(!facts.contains { $0.contains("SHARED-CONTENT") })
        #expect(facts.contains { $0.contains("Tavi") } && facts.contains { $0.contains("Wren") }, "their own words: \(facts)")
    }

    @Test func atTheTurnsEnd() async throws {
        let (folder, store, memory, mind) = try Self.setUp()
        defer { try? FileManager.default.removeItem(at: folder) }
        let learner = Self.learner(mind, store, folder)
        let kept = BrainKeptTurn(turnId: "s1", text: Self.said, reply: Self.reply, raw: Self.reply)
        _ = memory.keep(kept)
        await learner.withholdExchange("s1")  // at her keep, as PhoneModel does
        await learner.turnEnded(kept, verdict: nil)
        await learner.resume()
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        try Self.check(store, mind)
    }

    @Test func afterARelaunchBeforeItsEnd() async throws {
        let (folder, store, memory, mind) = try Self.setUp()
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = memory.keep(BrainKeptTurn(turnId: "s1", text: Self.said, reply: Self.reply, raw: Self.reply))
        await Self.learner(mind, store, folder).withholdExchange("s1")
        // the app ends here: turnEnded never comes. The next launch:
        let next = Self.learner(mind, store, folder)
        await next.resume()
        try await Task.sleep(for: .milliseconds(200))
        await next.settled()
        try Self.check(store, mind)
    }

    @Test func afterACut() async throws {
        let (folder, store, memory, mind) = try Self.setUp()
        defer { try? FileManager.default.removeItem(at: folder) }
        let learner = Self.learner(mind, store, folder)
        let kept = BrainKeptTurn(turnId: "s1", text: Self.said, reply: Self.reply, raw: Self.reply)
        _ = memory.keep(kept)
        await learner.withholdExchange("s1")
        await learner.turnEnded(kept, verdict: nil)
        await learner.heardCut("s1", kept: kept)
        await learner.resume()
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        try Self.check(store, mind)
    }

    /// The control: the same turn without shared data is learned from, her reply included.
    @Test func aTurnWithoutSharedDataIsLearnedAsBefore() async throws {
        let (folder, store, memory, mind) = try Self.setUp()
        defer { try? FileManager.default.removeItem(at: folder) }
        let learner = Self.learner(mind, store, folder)
        let kept = BrainKeptTurn(turnId: "p1", text: Self.said, reply: Self.reply, raw: Self.reply)
        _ = memory.keep(kept)
        await learner.turnEnded(kept, verdict: nil)
        await learner.resume()
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        #expect(mind.prompts.contains { $0.contains("SHARED-CONTENT") })
    }

    @Test func theMacIsFiledNoSharedContent() {
        #expect(!ShareInbox.filedReply.contains("SHARED"))
        let source = (try? String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)) ?? ""
        #expect(source.contains("let filed = sharedNotes.isEmpty ? line.text : ShareInbox.filedReply"))
        #expect(source.contains("{ ending.kept = $0.turn.kept; withhold(id) }"))
    }
}

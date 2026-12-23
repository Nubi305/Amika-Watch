import Foundation
import Testing
@testable import AmikaCore

/// The lead's review of 050f522, MUST 2, and its re-review of c61a7a5: shared data never reaches her memory. On a turn
/// that carried it in her context, her learn call reads only the person's own words (never her reply, which may hold
/// it), at the turn's end, after a cut, and after an app kill right after the keep (the owed path); "Remember that X"
/// on such a turn is learned. Waits are on the learn calls themselves, never a fixed sleep (R-97200). Made-up words only.
@Suite("Share to Amika: only their own words are learned")
struct ShareLearnTests {
    static let said = "My name is Tavi. Remember that my made-up locker code is 4417."
    static let reply = "That made-up article says SHARED-CONTENT about otters."
    /// A turn after it with no shared data: once its learn call has started and ended, any call the shared turn
    /// queued would have run first (the queue is in order).
    static let control = BrainKeptTurn(turnId: "c1", text: "I had soup for lunch.", reply: "Soup sounds good.", raw: "Soup sounds good.")

    static func setUp() throws -> (URL, MemoryStore, MemoryStoreBrainMemory, BrainLearnTests.FakeLearnMind) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("share-learn-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"))
        // The made-up mind states what it read: shared content if it saw any, the locker code from their words.
        let mind = BrainLearnTests.FakeLearnMind { prompt in
            if prompt.contains("SHARED-CONTENT") { return #"{"facts": ["Otters hold SHARED-CONTENT"]}"# }
            if prompt.contains("4417") { return #"{"facts": ["Their locker code is 4417"]}"# }
            return #"{"facts": []}"#
        }
        return (folder, store, MemoryStoreBrainMemory(store: store, learnsAtKeep: false), mind)
    }

    static func learner(_ mind: BrainLearnTests.FakeLearnMind, _ store: MemoryStore, _ folder: URL) -> BrainLearner {
        BrainLearner(mind: mind, store: store, idle: .zero, now: { BrainLearnTests.now }, zone: BrainLearnTests.zone,
                     file: LearnQueueFile(folder: folder), learnsHisWords: true)
    }

    /// The app's order (PhoneModel, PhoneHerMind.withhold): marked before the turn runs, then the keep and the keep's
    /// own step in its callback.
    static func sharedTurn(_ learner: BrainLearner, _ memory: MemoryStoreBrainMemory, _ store: MemoryStore) async -> BrainKeptTurn {
        await learner.withhold("s1")
        let kept = BrainKeptTurn(turnId: "s1", text: said, reply: reply, raw: reply)
        _ = memory.keep(kept)
        BrainLearner.withheldAtKeep("s1", store: store, learnsHisWords: true)
        return kept
    }

    /// The control turn's learn call is waited for, then everything settles.
    static func afterControl(_ learner: BrainLearner, _ memory: MemoryStoreBrainMemory, _ mind: BrainLearnTests.FakeLearnMind,
                             calls: Int) async {
        _ = memory.keep(control)
        await learner.turnEnded(control, verdict: nil)
        await learner.resume()
        #expect(await mind.waitStarted(calls))
        await learner.settled()
    }

    static func check(_ store: MemoryStore, _ mind: BrainLearnTests.FakeLearnMind, learnCalls: Int) throws {
        #expect(!mind.prompts.contains { $0.contains("SHARED-CONTENT") }, "her learn call read her reply on the shared turn")
        #expect(mind.prompts.count == learnCalls, "\(mind.prompts.count) learn calls")
        let facts = try store.facts().map(\.text)
        #expect(!facts.contains { $0.contains("SHARED-CONTENT") })
        #expect(facts.contains { $0.contains("Tavi") }, "their own words, by her rules: \(facts)")
    }

    @Test func atTheTurnsEnd() async throws {
        let (folder, store, memory, mind) = try Self.setUp()
        defer { try? FileManager.default.removeItem(at: folder) }
        let learner = Self.learner(mind, store, folder)
        let kept = await Self.sharedTurn(learner, memory, store)
        await learner.turnEnded(kept, verdict: nil)
        await Self.afterControl(learner, memory, mind, calls: 2)
        try Self.check(store, mind, learnCalls: 2)
        #expect(mind.prompts.first?.contains("4417") == true)
    }

    /// "Remember that X" on a share turn: X is learned (their own words reach her learn call).
    @Test func rememberThatOnAShareTurnIsLearned() async throws {
        let (folder, store, memory, mind) = try Self.setUp()
        defer { try? FileManager.default.removeItem(at: folder) }
        let learner = Self.learner(mind, store, folder)
        let kept = await Self.sharedTurn(learner, memory, store)
        await learner.turnEnded(kept, verdict: nil)
        await Self.afterControl(learner, memory, mind, calls: 2)
        #expect(try store.facts().map(\.text).contains { $0.contains("4417") })
    }

    /// The app is killed right after the keep: turnEnded never comes. The keep's own step already ran (in the keep's
    /// callback, no task hop), so the next launch finds nothing owed and queues nothing of the shared turn.
    @Test func afterAnAppKillRightAfterTheKeep() async throws {
        let (folder, store, memory, mind) = try Self.setUp()
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = await Self.sharedTurn(Self.learner(mind, store, folder), memory, store)
        let next = Self.learner(mind, store, folder)
        await Self.afterControl(next, memory, mind, calls: 1)
        try Self.check(store, mind, learnCalls: 1)
    }

    @Test func afterACut() async throws {
        let (folder, store, memory, mind) = try Self.setUp()
        defer { try? FileManager.default.removeItem(at: folder) }
        let learner = Self.learner(mind, store, folder)
        let kept = await Self.sharedTurn(learner, memory, store)
        await learner.turnEnded(kept, verdict: nil)
        await learner.heardCut("s1", kept: kept)
        await Self.afterControl(learner, memory, mind, calls: 2)
        try Self.check(store, mind, learnCalls: 2)
    }

    /// Marked late (after its end was queued): her reply leaves the queue, their words stay.
    @Test func markedLateAfterItsEnd() async throws {
        let (folder, store, memory, mind) = try Self.setUp()
        defer { try? FileManager.default.removeItem(at: folder) }
        let learner = Self.learner(mind, store, folder)
        let kept = BrainKeptTurn(turnId: "s1", text: Self.said, reply: Self.reply, raw: Self.reply)
        _ = memory.keep(kept)
        await learner.turnEnded(kept, verdict: nil)
        await learner.withholdExchange("s1")
        await Self.afterControl(learner, memory, mind, calls: 2)
        try Self.check(store, mind, learnCalls: 2)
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
        #expect(await mind.waitStarted(1))
        await learner.settled()
        #expect(mind.prompts.contains { $0.contains("SHARED-CONTENT") })
    }

    @Test func theAppMarksBeforeTheTurnAndStepsAtTheKeep() {
        #expect(!ShareInbox.filedReply.contains("SHARED"))
        let root = DeleteAllTests.repo
        let source = (try? String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)) ?? ""
        // phone-look: a turn with shared data still files ShareInbox.filedReply first
        #expect(source.contains("let filed = !sharedNotes.isEmpty ? ShareInbox.filedReply"))
        // her kept turn and the cut (crash-hunt stall step 2) are read in the callback, then withhold, with no hop
        #expect(source.contains("{ ending.kept = $0.turn.kept; ending.cut = MindCut.wasCut($0.turn.events); withhold(id) }"))
        // awaited, with a limit (review-62): not marked in time, the shared words never reach the turn
        #expect(source.contains("let marked = await Deadline.value(within: AwaitBound.learnerNote)"))
        #expect(source.contains("await PhoneHerMind.shared.withhold(id)\n"))
        #expect(source.contains("if marked == nil { sharedNotes = [] }\n            withhold = marked ?? { _ in }"))
        let mind = (try? String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/PhoneHerMind.swift"), encoding: .utf8)) ?? ""
        #expect(mind.contains("await learner.withhold(turnId)"))
        #expect(mind.contains("BrainLearner.withheldAtKeep(turn, store: store, learnsHisWords: Self.learnsHisWords)"))
        #expect(!mind.contains("Task { await learner.withhold"))
    }
}

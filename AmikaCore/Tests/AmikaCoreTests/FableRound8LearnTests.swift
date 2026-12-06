import Foundation
import Testing
@testable import AmikaCore

// Round 8 of the independent review (docs/reviews/fable-core.md): phone-turn's round 10 (552afec), his words learned
// from at BrainLearner.turnEnded and no longer at her keep (the app: learnsAtKeep false, learnsHisWords true). Each test
// states what should hold. Nothing here fixes anything. Every line of text is made up.

@Suite("Review round 8: his words learned at the turn's end")
struct FableRound8LearnTests {
    static let said = "My name is Tavi. My sister Wren is moving to Galway on Friday."

    static func appLearner(_ store: MemoryStore, file: LearnQueueFile) -> BrainLearner {
        BrainLearner(mind: BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, store: store, idle: .zero,
                     now: { BrainLearnTests.now }, zone: BrainLearnTests.zone, file: file, learnsHisWords: true)
    }

    /// Data loss. Her keep writes the turn; what his words state is written only at turnEnded, which the app calls
    /// once her reply has been spoken, and nothing records that it is still owed (the queue file gets the exchange at
    /// turnEnded too). The app ended in between (killed, or suspended in the background and ended): on the next
    /// launch the turn is in her memory and his name, his sister and her move are not. Before round 10 the keep
    /// wrote them.
    @Test("A turn kept just before the app ended is learned from on the next launch")
    func keptThenTheAppEnded() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("fable-r8-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try MemoryStore(path: folder.appendingPathComponent("memory.sqlite3"))
        let turn = BrainKeptTurn(turnId: "k1", text: Self.said, reply: "Friday, then.", raw: "Friday, then.")
        _ = MemoryStoreBrainMemory(store: store, learnsAtKeep: false).keep(turn)  // her keep, as the app's
        // The app ends here: turnEnded is never called for k1. The next launch:
        let learner = Self.appLearner(store, file: LearnQueueFile(folder: folder))
        await learner.resume()
        try await Task.sleep(for: .milliseconds(200))
        await learner.settled()
        #expect(try store.recentTurns(8).contains { $0.turnId == "k1" })
        let facts = try store.facts().map(\.text)
        #expect(facts.contains { $0.contains("Tavi") } && facts.contains { $0.contains("Wren") },
                "her memory has the turn and nothing of what he said in it: \(facts)")
    }

    /// Data loss, and no longer as brain.py: `_archive` learns from his words at the keep and `drop_turn` removes the
    /// turn only, so what he stated stays when he stops her before she speaks. In the app now, a turn he heard none
    /// of is dropped before turnEnded and turnEnded gets nil: his name and his sister are never learned.
    @Test("What he stated in a turn he stopped before she spoke is still learned, as brain.py")
    func statedThenStoppedBeforeSheSpoke() async throws {
        let store = try BrainMemoryStoreTests.store()
        let memory = MemoryStoreBrainMemory(store: store, learnsAtKeep: false)
        let learner = BrainLearner(mind: BrainLearnTests.FakeLearnMind { _ in #"{"facts": []}"# }, store: store, idle: .zero,
                                   now: { BrainLearnTests.now }, zone: BrainLearnTests.zone, learnsHisWords: true)
        _ = memory.keep(BrainKeptTurn(turnId: "s1", text: Self.said, reply: "Friday, then.", raw: "Friday, then."))
        memory.drop("s1")                                 // BrainSession.heard(_, words: 0): he heard none of it
        await learner.turnEnded(nil, verdict: nil)        // what PhoneModel hands her learner for a dropped turn
        let byPython = try BrainMemoryStoreTests.store()  // brain.py: learned at the keep, the turn dropped
        let python = MemoryStoreBrainMemory(store: byPython)
        _ = python.keep(BrainKeptTurn(turnId: "s1", text: Self.said, reply: "Friday, then.", raw: "Friday, then."))
        python.drop("s1")
        let (ours, theirs) = (try store.facts().map(\.text).sorted(), try byPython.facts().map(\.text).sorted())
        #expect(ours == theirs, "the app: \(ours); brain.py's order: \(theirs)")
    }
}

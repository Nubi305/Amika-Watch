import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/crash-proof.md, group 2: this case trapped before its fix and ends safely after. Made-up words; the
/// learn mind is a fake that holds its call until released (bounded at 600 s, R-97200); the clocks are fixed (R-024).
@Suite("Crash-proof: the learn queue", .serialized)
struct CrashProofLearnTests {
    @Test("a crisis verdict that drops the exchange in flight: nothing traps and nothing of the pair is learned")
    func crisisPairLeavesTheQueueDuringTheCall() async throws {
        let store = try BrainMemoryStoreTests.store()
        let mind = DeleteAllDuringLearnTests.LateMind()
        let learner = BrainLearner(mind: mind, store: store, idle: .zero, now: { BrainLearnTests.now },
                                   zone: BrainLearnTests.zone)
        await learner.resume()
        await BrainLearnTests.talk(BrainLearnTests.sister, store, learner)  // queued; its call starts and is held
        #expect(await mind.waitStarted())
        // The next turn is flagged: the screen paired it with the sister turn, which leaves the queue mid-call. The
        // app's turnStarted() normally stops the call first; this is the order without it.
        await BrainLearnTests.talk(BrainLearnTests.work, store, learner,
                                   verdict: CareNotice(categories: [.selfHarm], sources: ["user"]))
        #expect(await learner.queued == 0)
        mind.release.set()
        await learner.settled()  // was: queue.removeFirst() on an empty queue
        let facts = try store.facts().map(\.text).joined(separator: " | ")
        #expect(!facts.contains("Galway"), "the flagged pair's turn before taught her nothing: \(facts)")
    }
}

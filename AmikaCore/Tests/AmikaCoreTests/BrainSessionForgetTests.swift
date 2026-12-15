import Foundation
import Testing
@testable import AmikaCore

/// memory-see (the lead's inventory): her session's history in RAM is a copy of the talk. A Forget takes the turn
/// from it, so the next prompt cannot bring the forgotten thing back in the same talk. Every line is made up.
@Suite("Forget reaches her session's history")
struct BrainSessionForgetTests {
    @Test("After Forget, the next prompt holds none of the forgotten turn's words")
    func nextPromptForgets() async throws {
        let (turn, model, store) = try BrainHeardTests.turn()
        let context = BrainTalkContext(time: "18:00")
        let said = "My cousin Ottoline keeps her cello in the lighthouse attic."
        for try await _ in turn.snapshots(said, verdict: nil, context: context, turnId: "c1") { break }
        for try await _ in turn.snapshots("How was the market?", verdict: nil, context: context, turnId: "c2") { break }
        await turn.settled()
        #expect(turn.session.history.contains { $0.turnId == "c1" })
        let fact = try #require(try store.facts().first { $0.text.contains("lighthouse") })
        let gone = try #require(try store.forget(key: fact.key))
        turn.forget(gone)
        for try await _ in turn.snapshots("And then?", verdict: nil, context: context, turnId: "c3") { break }
        await turn.settled()
        let prompt = try #require(model.prompts.last).map(\.content).joined(separator: "\n")
        #expect(!prompt.contains("lighthouse"), "the forgotten turn came back in the next prompt")
        #expect(!prompt.contains("Ottoline"))
        #expect(prompt.contains("How was the market?"), "the rest of the talk stays")
        #expect(!turn.session.history.contains { $0.turnId == "c1" })
    }
}

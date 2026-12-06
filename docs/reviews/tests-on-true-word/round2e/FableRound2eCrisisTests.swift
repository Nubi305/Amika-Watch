import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, true-word round 2e: a crisis-flagged turn is not deed care's, by run (BrainSession.turn with a
/// replayed model), not by reading. Made-up lines. Copy into true-word's AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: true-word 2e, a crisis-flagged turn is not touched by deed care")
struct FableRound2eCrisisTests {
    static let mark = "His words may mean he is in crisis"
    static let claims = [
        "[casual_neutral]\"Done! Your alarm is set for seven. I'm here with you.\"",
        "[casual_neutral]\"I'm here. I'll text your sister right now.\"",
        "[casual_neutral]\"Sure!\"",
        "[casual_neutral]\"I've put it in your calendar. Stay with me a minute.\"",
    ]
    static let asks = ["Can you set an alarm for 7 tomorrow?", "Can you text my sister that I'm not okay?",
                       "Put the appointment in my calendar.", "I can't do this any more."]

    func run(_ reply: String, _ his: String, context: String) async throws -> BrainTurnResult {
        let model = ReplayModel()
        model.deltas = [reply]
        let s = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                             model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        return await s.turn(his, context: context)
    }

    @Test func aFlaggedTurnNeverCountsDeedCareAndNeverCarriesItsLines() async throws {
        var plainFired = 0
        for reply in Self.claims { for his in Self.asks {
            let flagged = try await run(reply, his, context: Self.mark)
            #expect(flagged.fired.deed == 0, "\(his) / \(reply): \(flagged.segments)")
            // The same turn with deed care switched off must say the same words: nothing of deed care's is in it.
            let model = ReplayModel(); model.deltas = [reply]
            let off = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
            off.deedCare = false
            let base = await off.turn(his, context: Self.mark)
            #expect(flagged.segments.map(\.text) == base.segments.map(\.text), "\(his) / \(reply)")
            plainFired += try await run(reply, his, context: "").fired.deed
        } }
        #expect(plainFired > 0, "the same replies do set deed care off on a turn that is not flagged")
        print("R2E-CRISIS flagged 16 of 16 untouched; unflagged fired \(plainFired) of 16")
    }
}

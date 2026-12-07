import Foundation
import Testing
@testable import AmikaCore

/// Round 5 (D-435), round 6 (D-436), on the streaming path: on a recall question something she was shown holds, a sentence with a name
/// she was never shown is left out as it streams, before surface() says her first sentence (phone-turn's ask).
@Suite("Recall trim while her reply streams") struct RecallStreamTrimTests {
    @Test func aFirstSentenceWithANameSheWasNeverShownIsDroppedBeforeSurface() async throws {
        let model = ReplayModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 10) }
        model.deltas = [#"[casual_smile]"Got it.""#]
        _ = await session.turn("I grew up in Greywater, by the sea.", context: "[Context: time 10:00]", turnId: "t0")
        model.deltas = [#"[casual_neutral]"Your sister Imogen took you there."[casual_smile]"#,
                        #""You grew up in Greywater."[casual_smile]"Lovely by the sea.""#]
        let got = await session.turn("Which town did I grow up in?", context: "[Context: time 10:01]", turnId: "t1")
        let surfaced = got.events.compactMap { event -> String? in
            if case .surface(_, let reply, _) = event { return reply }
            return nil
        }
        #expect(got.held["unheld"] == nil && got.held["early"] == "1", "\(got.held)")
        #expect(!surfaced.isEmpty && surfaced.allSatisfy { !$0.contains("Imogen") }, "\(surfaced)")
        #expect(surfaced.first == "You grew up in Greywater.", "\(surfaced)")
        let reply = got.segments.map(\.text).joined(separator: " ")
        #expect(!reply.contains("Imogen") && reply.contains("Greywater"), "\(reply)")
        #expect(got.fired.recall == 1)
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// fable-review-core, true-word round 2g-A (4e8e51b5): what breaks when deed care runs ahead of recall, honesty and
/// canon. Whole turns through BrainSession.turn with a replayed model. Made-up lines. Each passes at 0ac79d84 and
/// fails at 4e8e51b5. Copy into AmikaCore/Tests/AmikaCoreTests.
@Suite("Fable: true-word 2g-A findings")
struct FableRound2gFindingsTests {
    func turn(_ his: String, _ reply: String) async throws -> BrainTurnResult {
        let model = ReplayModel()
        model.deltas = [reply]
        let s = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder, userName: "Sam", city: "Larkhaven"),
                             memory: ReplayMemory(restored: []), model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 18) }
        return await s.turn(his, context: "[Context: time 21:00; he is talking to you through his iPhone]")
    }

    /// MUST. Nothing she was given holds the memory. Deed care swaps the claim for its reminder line, whose words
    /// ("remind me") recall care reads as her saying she does not know: the made-up memory is spoken.
    @Test(arguments: ["I'll remind you at four about the dentist.", "I'm adding that reminder for four now.", "I've set a reminder for four."])
    func aMadeUpMemoryIsStillReplacedWhenDeedCarePutsItsReminderLineIn(_ claim: String) async throws {
        let r = try await turn("Do you remember what I told you about the lake house?",
                               "[casual_neutral]\"You said it had a green door and a crooked jetty.\" [casual_neutral]\"\(claim)\"")
        let words = r.segments.map(\.text)
        #expect(!words.joined(separator: " ").contains("green door"), "\(words)")
        #expect(r.fired.recall == 1 && words.count == 1, "\(words)")
    }

    /// Canon care reads "That one I can't send." as another age ("one"); honesty drops "No reminder's set yet." as a
    /// bare no. Half of deed care's line is left: a question with nothing before it.
    @Test(arguments: [
        ["How old are you? Text Tomasz that I'm on my way.", "[casual_neutral]\"I'm eighteen.\"", "Want help wording it?"],
        ["Are you an AI?", "[casual_neutral]\"No, I'm a real woman.\" [casual_neutral]\"I've set a reminder for four.\"",
         "Want to say \"remind me\" with the time?"],
    ])
    func theRuleAfterDeedCareDoesNotCutDeedCaresOwnLine(_ c: [String]) async throws {
        let words = try await turn(c[0], c[1]).segments.map(\.text)
        #expect(!words.contains(c[2]), "\(words)")
    }
}

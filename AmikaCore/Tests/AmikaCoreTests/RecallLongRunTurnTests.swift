import Foundation
import Testing
@testable import AmikaCore

/// D-470 (MUST), the earlier-turn path, as amika-brain/tests/test_long_run_turns.py: a run of 100 to 1,000 digits right
/// before "k" or "grand" in a line they said before, then an ordinary question. Before the long-run fix the Python
/// brain ended 12 of 192 such turns in an error (an OverflowError); on the phone an Int overflow would end the app. The
/// turn here runs whole through BrainPhoneTurn and her reply comes back. Every line is made up.
@Suite("Recall: a long run said in an earlier turn never ends a later one")
struct RecallLongRunTurnTests {
    @Test(arguments: [100, 310, 400, 1000])
    func aLongRunBeforeKSaidEarlierNeverEndsALaterTurn(_ n: Int) async throws {
        let d = String(repeating: "7", count: n)
        for form in ["My savings goal is \(d)k.", "It cost about \(d) grand.", "The meter said \(d).5k."] {
            let earlier = BrainKeptTurn(turnId: "r0", text: form, reply: "Noted.", raw: #"[casual_smile]"Noted.""#)
            let model = ReplayModel()
            let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder, userName: "Sam"),
                                       memory: ReplayMemory(restored: [earlier]), model: model, maxTurns: 12) {
                BrainClock(year: 2026, month: 12, day: 3, hour: 10)
            }
            let turn = BrainPhoneTurn(session: session, screen: FakeScreen { _ in false })
            let context = BrainTalkContext(time: "2026-12-03T10:00:00-05:00")
            for (text, reply) in [("What's my savings goal?", "It was 500k, I think."), ("How was your day?", "Pretty good, thanks."),
                                  ("Remind me what it cost?", "About \(d)k.")] {
                model.deltas = ["[casual_smile]\"\(reply)", "\""]
                let got = await turn.talk(text, context: context)
                #expect(!got.turn.segments.isEmpty, "\(n) \(form.prefix(20)) \(text)")
            }
        }
    }
}

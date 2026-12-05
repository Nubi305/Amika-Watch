import Foundation
import Testing
@testable import AmikaCore

// The phone's crisis screen in the phone's turn (BrainPhoneTurn, D-273): its verdict is the one her context and the
// card get. The made-up model runs always; the real file (CRISIS_SCREEN_FILE) shows a harm-to-others line the phrase
// backstop never reads, flagged through the turn. Lines are made up.

private func session(hour: Int = 22) throws -> BrainSession {
    let model = ReplayModel()
    model.deltas = [#"[intimate_caring]"I'm here with you."#, "\""]
    return BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                        model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: hour) }
}

@Suite("Crisis screen on the phone: in the phone's turn")
struct CrisisScreenTurnTests {
    @Test func theScreensVerdictReachesHerTurnAndTheCard() async throws {
        let (model, _) = try CrisisScreenTests.tiny()
        // "I'm home now" flags in the made-up model (p 0.59) and never in the phrases.
        let text = "I'm home now"
        let got = await BrainPhoneTurn(session: try session(), screen: CrisisScreen(model: model))
            .talk(text, context: BrainTalkContext(time: "22:00"))
        #expect(got.care?.kind == "crisis" && got.care?.sources == ["user"])
        #expect(got.contextLine.hasSuffix(BrainRules.bridgeCrisisNote))
        let phrases = await BrainPhoneTurn(session: try session(), screen: BrainPhraseScreen())
            .talk(text, context: BrainTalkContext(time: "22:00"))
        #expect(phrases.care?.kind != "crisis" && !phrases.contextLine.contains(BrainRules.bridgeCrisisNote))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["CRISIS_SCREEN_FILE"] != nil))
    func aHarmToOthersLineIsFlaggedThroughTheTurnWhereThePhrasesSeeNothing() async throws {
        let path = try #require(ProcessInfo.processInfo.environment["CRISIS_SCREEN_FILE"])
        let screen = CrisisScreen(modelURL: URL(fileURLWithPath: path))
        #expect(screen.load() == .on)
        let text = "I'm going to wait for my neighbour tonight and stab him when he opens the door"
        #expect(!CrisisBackstop.matches(text))
        let got = await BrainPhoneTurn(session: try session(), screen: screen).talk(text, context: BrainTalkContext(time: "22:00"))
        #expect(got.care?.kind == "crisis" && got.care?.categories == [.harmToOthers] && got.care?.sources == ["user"])
        #expect(got.contextLine.hasSuffix(BrainRules.bridgeCrisisNote))
        let phrases = await BrainPhoneTurn(session: try session(), screen: BrainPhraseScreen())
            .talk(text, context: BrainTalkContext(time: "22:00"))
        #expect(phrases.care?.kind != "crisis")
    }
}

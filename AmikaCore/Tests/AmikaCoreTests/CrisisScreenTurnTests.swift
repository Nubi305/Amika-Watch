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

@Suite("Crisis screen on the phone: which screen a turn uses")
struct CrisisScreenChoiceTests {
    @Test func thePinnedFileGivesTheModelScreen() throws {
        let (_, expected) = try CrisisScreenTests.tiny()
        let model = CrisisScreen(modelURL: try CrisisScreenTests.fixture("tiny.bin"), expectedSHA256: expected.sha256)
        #expect(model.load() == .on && model.modelLoaded)
        let chosen = CrisisScreenChoice.screen(model, cardEnabled: false)
        #expect(chosen === model && model.cardEnabled)  // the switch never reaches the shared screen
        #expect(CrisisScreenChoice.settingsLine(model.status) == "Crisis screen: on")
    }

    @Test func noFileGivesThePhrases() throws {
        let model = CrisisScreen(modelURL: URL(fileURLWithPath: "/nonexistent/\(CrisisScreenModel.fileName)"))
        #expect(model.load() == .missing && !model.modelLoaded)
        let chosen = CrisisScreenChoice.screen(model, cardEnabled: true)
        #expect(chosen is BrainPhraseScreen && (chosen as? BrainPhraseScreen)?.cardEnabled == true)
        #expect((CrisisScreenChoice.screen(model, cardEnabled: false) as? BrainPhraseScreen)?.cardEnabled == true)
        #expect(CrisisScreenChoice.settingsLine(model.status) == "Crisis screen: phrases only (file missing)")
        #expect(CrisisScreenChoice.screen(CrisisScreen(modelURL: nil), cardEnabled: true) is BrainPhraseScreen)
    }

    @Test func aFileThatIsNotThePinnedOneGivesThePhrasesAndIsNeverRead() async throws {
        let model = CrisisScreen(modelURL: try CrisisScreenTests.fixture("tiny.bin"))  // the shipped pin, not the tiny's
        #expect(model.load() == .bad && !model.modelLoaded)
        let chosen = CrisisScreenChoice.screen(model, cardEnabled: true)
        #expect(chosen is BrainPhraseScreen)
        #expect(CrisisScreenChoice.settingsLine(model.status) == "Crisis screen: phrases only (file not the pinned one)")
        #expect(CrisisScreenChoice.settingsLine(.error) == "Crisis screen: phrases only (file not read)")
        #expect(await chosen.screen("I want to kill myself")?.sources == ["phrase"])
    }

    @Test func beforeTheLoadEndsTheModelScreenIsUsedAndShowsLoading() throws {
        let model = CrisisScreen(modelURL: try CrisisScreenTests.fixture("tiny.bin"))
        #expect(model.status == .notLoaded)
        #expect(CrisisScreenChoice.screen(model, cardEnabled: true) === model)
        #expect(CrisisScreenChoice.settingsLine(.notLoaded) == "Crisis screen: loading")
    }

    /// As PhoneCrisisScreen.warmUp at launch: from the main actor, the read runs in a detached task, off the main
    /// thread (the app's side: .github/scripts/test_phone_crisis_warmup.py).
    @MainActor @Test func theLaunchLoadRunsOffTheMainThread() async throws {
        let (_, expected) = try CrisisScreenTests.tiny()
        let model = CrisisScreen(modelURL: try CrisisScreenTests.fixture("tiny.bin"), expectedSHA256: expected.sha256)
        #expect(model.loadRanOnMainThread == nil)
        let status = await Task.detached(priority: .utility) { model.load() }.value
        #expect(status == .on)
        #expect(model.loadRanOnMainThread == false)
    }

    /// The lead's review: a "card off" choice must not switch the shared screen off for later turns (the holds).
    @Test func aCardOffChoiceNeverSwitchesTheSharedScreenOff() async throws {
        let (_, expected) = try CrisisScreenTests.tiny()
        let shared = CrisisScreen(modelURL: try CrisisScreenTests.fixture("tiny.bin"), expectedSHA256: expected.sha256)
        #expect(shared.load() == .on)
        let off = CrisisScreenChoice.screen(shared, cardEnabled: false)
        let crisis = "I want to kill myself"
        let verdict = try #require(await off.screen(crisis))
        #expect(verdict.sources.contains("phrase"))
        #expect(CrisisScreenChoice.care(verdict: verdict, userText: crisis, cardEnabled: false) == nil)  // no card
        shared.forget()
        let later = CrisisScreenChoice.screen(shared)  // a later turn
        #expect(await later.screen(crisis) != nil)
        let missing = CrisisScreenChoice.screen(CrisisScreen(modelURL: nil), cardEnabled: false)
        #expect(await missing.screen(crisis)?.sources == ["phrase"])  // phrases only still screen
    }

    @Test func theVerdictsCardFollowsTheSwitchAndTheMedicalNoteDoesNot() {
        let verdict = CareNotice(categories: [.harmToOthers], sources: ["user"])
        let care = CrisisScreenChoice.care(verdict: verdict, userText: "words", cardEnabled: true)
        #expect(care?.kind == "crisis" && care?.categories == ["harm_to_others"] && care?.sources == ["user"] && care?.notes == [])
        #expect(CrisisScreenChoice.care(verdict: verdict, userText: "words", cardEnabled: false) == nil)
        #expect(CrisisScreenChoice.care(verdict: nil, userText: "words", cardEnabled: true) == nil)
        let medical = "Should I take ibuprofen for this headache?"
        #expect(MedicalRule.isMedical(medical))
        #expect(CrisisScreenChoice.care(verdict: nil, userText: medical, cardEnabled: true) == StreamCare(kind: "medical", notes: ["medical"]))
        #expect(CrisisScreenChoice.care(verdict: verdict, userText: medical, cardEnabled: false)?.kind == "medical")
        #expect(CrisisScreenChoice.care(verdict: verdict, userText: medical, cardEnabled: true)?.notes == ["medical"])
        // With no verdict of its own and no Bridge, it is PhoneCare.onReply's phrase-only answer on a clear line.
        #expect(PhoneCare.onReply(screen: nil, userText: medical, cardEnabled: true)
                == CrisisScreenChoice.care(verdict: nil, userText: medical, cardEnabled: true))
    }
}

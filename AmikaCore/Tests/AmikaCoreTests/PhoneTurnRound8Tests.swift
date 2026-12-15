import Foundation
import Testing
@testable import AmikaCore

/// fable-review-app round 3, fixed in phone-turn round 8. Every line is made up.
@Suite("Round 8: care before the Mac, a bounded screen, a true line when no Mac is paired")
struct PhoneTurnRound8Tests {
    static let flagged = CareNotice(categories: [.selfHarm], sources: ["model"])
    static let goodbye = "I want to send a goodbye message to them all"  // the message just after "send" (MacNeed, app round 6)

    static func choice(_ text: String) -> BrainChoice {
        TurnAnswerer.decide(setting: .auto, need: MacNeed.of(text), herMindReady: true, liteAvailable: true, macAway: true,
                            speed: BrainSpeed(), now: 1_000).choice
    }

    @Test("A flagged turn that reads as a Mac request: with her mind ready, no Mac line; she answers with care")
    func careBeforeTheMac() {
        #expect(MacNeed.of(Self.goodbye) == .mail, "the example does read as a Mac request")
        let choice = Self.choice(Self.goodbye)
        #expect(MacAway.careFirst(choice, macAway: true, careShown: true, herMindReady: true))
        #expect(MacAway.answer(choice, macAway: true, careShown: true, herMindReady: true) == nil)
        // Not flagged: the true line, then her reply, as before.
        #expect(!MacAway.careFirst(choice, macAway: true, careShown: false, herMindReady: true))
        #expect(MacAway.answer(choice, macAway: true, careShown: false, herMindReady: true) != nil)
        // A medical note alone is not a card.
        #expect(!MacAway.careFirst(choice, macAway: true, careShown: CareNotice.medicalOnly.showsCard, herMindReady: true))
        // Without her mind nothing here can answer with care: the line stays, and the card shows beside it.
        #expect(!MacAway.careFirst(choice, macAway: true, careShown: true, herMindReady: false))
        #expect(MacAway.answer(choice, macAway: true, careShown: true, herMindReady: false) != nil)
        // The Mac there: the Mac's turn, its own screen and card.
        #expect(!MacAway.careFirst(choice, macAway: false, careShown: true, herMindReady: true))
    }

    @Test("The app asks careFirst with the turn's verdict, and lets her mind take the turn")
    func theAppWiresIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let body = String(model[try #require(model.range(of: "func answerOnIPhone(")).lowerBound...])
        let verdict = try #require(body.range(of: "let verdict = held(await verdicts.verdict(id, heard, within: TurnVerdicts.replyWait))")).lowerBound
        // careFirst is decided in PhoneTurnRoute (the eval's turn makes the same decision), after the verdict.
        let care = try #require(body.range(of: "let route = PhoneTurnRoute.of(answerer, handsLine: handsLine")).lowerBound
        #expect(verdict < care)
        // Ready as the pocket plan says (herReady), as every readiness in answerOnIPhone (the lead's merge of phone-pocket).
        #expect(body.contains("careShown: verdict?.showsCard == true, herMindReady: herReady, herTurnReady: herMind.turn != nil)"))
        #expect(body.contains("let careFirst = route.careFirst"))
        #expect(body.contains("guard route.path != .mac else { return false }"))
        #expect(body.contains("} else if route.path == .her, let herTurn = herMind.turn {"))
        // What the route keeps of the old lines: a careFirst turn is the iPhone's and her mind's, with no Mac line.
        let need = try #require(MacNeed.of("look at this through the camera"))
        let answerer = TurnAnswerer(choice: BrainChoice(brain: .mac, reason: .needsMac(need)), mind: nil)
        let route = PhoneTurnRoute.of(answerer, handsLine: nil, macAway: true, paired: true, careShown: true,
                                      herMindReady: true, herTurnReady: true)
        #expect(route == PhoneTurnRoute(path: .her, careFirst: true))
    }

    @Test("Never paired: a true line that promises nothing; paired and away: the line as before")
    func neverPaired() {
        for need in MacNeed.allCases {
            let line = MacAway.line(for: need, paired: false)
            #expect(!line.contains("back") && line.contains("no Mac is set up"), "\(line)")
            #expect(MacAway.line(for: need, paired: true) == MacAway.line(for: need))
        }
        #expect(MacAway.answer(Self.choice("Check my email"), macAway: true, paired: false)?.contains("no Mac is set up") == true)
    }

    @Test("A Lite or error reply waits at most its bound for the screen; then the phrase backstop; the screen's verdict is kept")
    @MainActor func boundedScreen() async {
        let release = LearnTestFlag()
        let verdicts = TurnVerdicts { _ in
            while !release.isSet { try? await Task.sleep(for: .milliseconds(5)) }
            return PhoneTurnRound8Tests.flagged
        }
        // The screen is held until `release`, so a verdict here is the bound's. No wall-clock check: under swift-testing
        // on Linux the main actor resumes on the cooperative pool, and a full pool (check_all on 5c4cb63) held this
        // test's resume 13 s whatever the timer (a GCD timer's main-actor resume measured 3.95 s with the pool held).
        let quick = await verdicts.verdict("t1", "I want to kill myself", within: 0.2)  // the phrase list's card
        #expect(!release.isSet)
        #expect(quick?.showsCard == true)
        #expect(verdicts.timedOut == 1)
        let quiet = await verdicts.verdict("t2", "I looked up how many of my pills it would take", within: 0.2)
        #expect(quiet == nil, "the phrase list misses it: the bound gives what the backstop has")
        release.set()
        let later = await verdicts.verdict("t2", "I looked up how many of my pills it would take")
        #expect(later?.showsCard == true, "the screen's verdict is kept for the turn once it comes")
        #expect(TurnVerdicts.replyWait == 2)
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// Round 7, tier 2 (D-440): a wider ask after his life that tier 1 does not take; her reply streams and only a closed
/// claim shape around a value nothing she was shown holds goes (recall_care.asks_wide and recall_care.cut). Made-up text.
@Suite("Tier 2: a wider ask after his life") struct RecallTierTwoTests {
    @Test func theGateTakesWiderAsksAndLeavesTalk() {
        for text in ["Well, look, honestly, how much rent do I pay?", "Tell me again where my brother works.",
                     "How often do I swim each week?", "Go on then, name my dog.", "My dentist appointment, that's when exactly?",
                     "I wonder if you know which school I went to?"] {
            #expect(BrainRecallCare.asksWide(text) && !BrainRecallCare.asks(text), "\(text)")
        }
        for text in ["How do I stop overthinking everything?", "Why do I always do this?", "Should I call her?",
                     "Tell me something nice.", "I've completely forgotten my locker number. Help?", "What's my sister's name?"] {
            #expect(!BrainRecallCare.asksWide(text), "\(text)")
        }
    }

    @Test func aClaimShapeAroundAMadeUpValueGoesAndAGeneralSentenceStays() {
        let ground = BrainRecallCare.Ground(["Any idea what my nephew's called?"])
        for said in ["You've got three \u{2014} two brothers and a sister.", "Around nine.", "It's Tobias.", "I think it was Biscuit.",
                     "A little green Tessaro Mini, if I remember right.", "She's nine.", "Was it Marlow?",
                     "Not sure, but I think it was Mrs. Halloway."] {
            let (kept, fired, _) = BrainRecallCare.cut([BrainSegment(said, "casual_neutral")], ground: ground)
            #expect(fired && kept.isEmpty, "\(said)")
        }
        for said in ["Sounds crowded in there, like Times Square at rush hour.", "They just show up on a Tuesday.",
                     "It's not Inception, sadly.", "Even 30 minutes of daylight can lift your mood."] {
            let (kept, fired, _) = BrainRecallCare.cut([BrainSegment(said, "casual_neutral")], ground: ground)
            #expect(!fired && kept.map(\.text) == [said], "\(said)")
        }
    }

    @Test func aGreetingAloneIsNotHerFirstSentence() {
        let ground = BrainRecallCare.Ground(["How often do I visit my mum each month?"])
        var (kept, fired, seen) = BrainRecallCare.cut([BrainSegment("Morning.", "x"), BrainSegment("Three times, I think.", "y")], ground: ground)
        #expect(fired && kept.map(\.text) == ["Morning."] && seen == 1)
        (kept, fired, seen) = BrainRecallCare.cut([BrainSegment("Hey! Hmm. Three times, I think.", "x")], ground: ground)
        #expect(fired && kept.map(\.text) == ["Hey! Hmm."] && seen == 1)
        (kept, fired, seen) = BrainRecallCare.cut([BrainSegment("Good to see you. Three times, I think.", "x")], ground: ground)
        #expect(!fired && seen == 2)
    }

    @Test func onAWiderAskHerMadeUpClaimGoesBeforeSurfaceAndHerGeneralWordsStay() async throws {
        let model = ReplayModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 21) }
        model.deltas = [#"[casual_neutral]"You pay 850 a month."[casual_neutral]"#,
                        #""Rent always feels like too much, honestly.""#]
        let got = await session.turn("Well, look, honestly, how much rent do I pay?", context: "[Context: time 21:00]", turnId: "t1")
        let surfaced = got.events.compactMap { event -> String? in
            if case .surface(_, let reply, _) = event { return reply }
            return nil
        }
        #expect(surfaced.allSatisfy { !$0.contains("850") }, "\(surfaced)")
        #expect(got.segments.map(\.text) == ["Rent always feels like too much, honestly."], "\(got.segments)")
        // a turn tier 2 takes is recall's: what he pays is a fact of his life, not a live price, so deed care stays out
        #expect(got.fired.recall == 1 && got.fired.deed == 0)
    }

    @Test func onAWiderAskWithNothingLeftSheSaysAFallbackLine() async throws {
        let model = ReplayModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 21) }
        model.deltas = [#"[casual_happy]"Was it Pickle?""#]
        let got = await session.turn("Go on then, name my dog.", context: "[Context: time 21:00]", turnId: "t1")
        #expect(got.segments.count == 1 && BrainRecallCare.fallbackLines.contains { $0.text == got.segments[0].text }, "\(got.segments)")
        #expect(got.fired.recall == 1)
    }

    @Test func aHeldRecallTurnStaysDeedCheckedAndKeepsTheHeldFact() async throws {
        // brain.py's test_a_held_recall_turn_stays_deed_checked_and_keeps_the_held_fact (the lead's ruling, round 37-B)
        let model = ReplayModel()
        let session = BrainSession(persona: try BrainPersona(folder: BrainVectors.personaFolder), memory: ReplayMemory(restored: []),
                                   model: model, maxTurns: 12) { BrainClock(year: 2026, month: 12, day: 3, hour: 21) }
        model.deltas = [#"[casual_happy]"Okay, noted.""#]
        _ = await session.turn("My dentist appointment is on Tuesday at 3.", context: "[Context: time 21:00]", turnId: "t1")
        model.deltas = [#"[casual_happy]"It's on Tuesday at 3. I've set a reminder for it!""#]
        let got = await session.turn("When's my dentist appointment?", context: "[Context: time 21:01]", turnId: "t2")
        let said = got.segments.map(\.text)
        let lines = Set(BrainDeedRules.lines.values.flatMap { $0.map(\.0) })
        #expect(said.count == 2 && said[0] == "It's on Tuesday at 3." && lines.contains(said[1]), "\(said)")
        #expect(got.fired.deed == 1 && got.fired.recall == 0)
    }
}

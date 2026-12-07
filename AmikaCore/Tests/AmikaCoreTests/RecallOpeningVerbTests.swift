import Foundation
import Testing
@testable import AmikaCore

/// A capitalised verb opening her sentence is not a name (round 35, tests/test_recall_opening_verb.py, where tier 2's
/// cut is tested too). Made-up text.
@Suite("An opening verb is not a name") struct RecallOpeningVerbTests {
    let ground = BrainRecallCare.Ground(["Tell me again what my dog loves most?", "He said: \"Biscuit goes mad for the beach.\""])

    @Test func onAHeldRecallQuestionTheOpeningVerbDoesNotCostHerSentence() {
        let reply = "Give Biscuit a cuddle from me. He loves the beach."
        let (out, fired) = BrainRecallCare.check([BrainSegment(reply, "x")], ground: ground,
                                                 line: BrainSegment("I'd rather not guess. Tell me?", "casual_neutral"))
        #expect(out.map(\.text) == [reply] && !fired)
    }

    @Test func aFirstNameThatIsAlsoAVerbIsStillAName() {
        #expect(BrainRecallCare.names("Rob Hale.") == ["rob", "hale"])
        #expect(BrainRecallCare.names("Give Biscuit a cuddle.") == ["biscuit"])
        #expect(BrainRecallCare.names("Send Pepper my love!") == ["pepper"])
    }
}

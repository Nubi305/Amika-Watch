import Foundation
import Testing
@testable import AmikaCore

/// A number word that stands for people is not a count (round 35, tests/test_recall_people.py). Made-up text.
@Suite("A number word for people is not a count") struct RecallPeopleTests {
    @Test func aNumberWordForPeopleIsNotACount() {
        for text in ["You two met in 2009.", "You two moved there in two thousand and nine.", "The three of us went to Tarn.",
                     "Those two, honestly!", "These two are trouble.", "You two.", "We two always fought.",
                     "Us two \u{2014} what a pair.", "The two of them were inseparable.", "You two got married that spring."] {
            #expect(!BrainRecallCare.numbers(text).contains { !$0.isDisjoint(with: [2, 3]) }, "\(text)")
        }
        for text in ["I owe you two pounds.", "Those two dogs of yours.", "She has two kids.", "We have three cats."] {
            #expect(BrainRecallCare.numbers(text).contains { !$0.isDisjoint(with: [2, 3]) }, "\(text)")
        }
    }

    @Test func aReplyWithYouTwoAndAHeldYearIsKeptWhole() {
        let ground = BrainRecallCare.Ground(["when did we meet", "Earlier he said: met Ana at the harbour in 2009", "It is Sunday evening."])
        let line = BrainSegment("I'd rather not guess. Tell me?", "casual_neutral")
        for reply in ["You two met in 2009, at the harbour.", "You two met in two thousand and nine.", "You two moved in together in 2009."] {
            let (out, fired) = BrainRecallCare.check([BrainSegment(reply, "x")], ground: ground, line: line)
            #expect(out.map(\.text) == [reply] && !fired, "\(reply)")
        }
    }
}

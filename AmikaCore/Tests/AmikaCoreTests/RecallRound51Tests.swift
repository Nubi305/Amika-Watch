import Foundation
import Testing
@testable import AmikaCore

// Rounds 51-52 (made-up text only): tier 2's gate from closed parts in any order, and the lowercase guess in question
// form among tier 2's shapes. The Python twin is amika-brain/tests/test_recall_r51.py; every line of its fixtures is in
// recall_sets' parity too.
struct RecallRound51Tests {
    @Test func aModalAHowToAWhyOrAdviceNeverOpensTier2() {
        for text in ["Should I call my sister?", "How do I fix my bike?", "Why is my cat so weird?", "Any tips for my garden?",
                     "What do you think of my haircut?", "Oh my god, what a day.", "What should I do about my boss?",
                     "What do you picture my hometown like?", "Any mail from my grandma?", "I've forgotten my locker number. Help?"] {
            #expect(!BrainRecallCare.asksWide(text), "\(text)")
        }
    }

    @Test func partsInAnyOrderOpenTier2() {
        for text in ["my wifi password, go.", "the dog's favourite toy, go on", "My son's teacher. Name?",
                     "you know which bus my kid takes", "my rent is how much again"] {
            #expect(BrainRecallCare.asks(text) || BrainRecallCare.asksWide(text), "\(text)")
        }
    }

    @Test func aLowercaseGuessInQuestionFormGoesUnlessGrounded() {
        let his = "What do I usually order at the noodle bar?"
        #expect(BrainRecallCare.cut([BrainSegment("The laksa, no?", "casual_neutral")], ground: .init([his])).1)
        #expect(!BrainRecallCare.cut([BrainSegment("The laksa, no?", "casual_neutral")],
                                     ground: .init([his, "I always get the laksa there."])).1)
        #expect(!BrainRecallCare.cut([BrainSegment("Oh, right?", "casual_neutral")], ground: .init([his])).1)
    }

    @Test func aQuestionThatHelpsHimFindItIsNotHisFact() {
        let ground = BrainRecallCare.Ground(["Our wifi password, please."])
        for text in ["Is it on the router?", "Can you text him?", "Did it go okay?", "Is it written down somewhere?"] {
            #expect(!BrainRecallCare.tells(text, ground, first: false), "\(text)")
        }
        #expect(BrainRecallCare.tells("Was it a spaniel?", BrainRecallCare.Ground(["What breed is my dog?"]), first: false))
    }
}

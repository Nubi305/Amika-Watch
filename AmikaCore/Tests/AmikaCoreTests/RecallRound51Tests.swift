import Foundation
import Testing
@testable import AmikaCore

// Round 51 (made-up text only): closed ask frames for round 50's missed classes, traps first. The Python twin is
// amika-brain/tests/test_recall_r51.py; every line of its fixture is in recall_sets' parity too.
struct RecallRound51Tests {
    @Test func anOrdinaryTurnNearAFrameOpensNoCheck() {
        for text in ["My coffee, please.", "Can you tell me my options here?", "Which flights are leaving from Leeds today?",
                     "Bet you don't know the capital of Peru.", "My bad, what day is it today?", "My boss, what's his problem honestly?",
                     "What's the name of the guy who invented the telephone?", "What do I order if I'm vegan?",
                     "That thing where your foot goes numb, what's it called?", "Pop quiz: what's the capital of Canada?",
                     "Where should I fly to in March for sun?", "My jeans from last year don't fit anymore."] {
            #expect(!BrainRecallCare.asks(text) && !BrainRecallCare.asksWide(text), "\(text)")
        }
    }

    @Test func eachMissedClassOpensTier1() {
        for text in ["My niece's birthday, go.", "Can you tell me my sister's address?",
                     "I'm driving her later. Which terminal is my sister leaving from?", "Bet you don't know my cat's name.",
                     "My cousin's wedding, what day was that?", "How old is my nephew turning?",
                     "My brother's girlfriend, what was her name?", "Any idea what my sister's favourite flower is?",
                     "What's the name of the guy who fixed my boiler?", "What do I usually order at Mario's?",
                     "My manager, what's he called again?", "That cafe I like by the river, what's it called?",
                     "Pop quiz, my dad's favourite band?", "Where am I flying to in March?",
                     "My birthday present from last year, what was it?"] {
            #expect(BrainRecallCare.asks(text), "\(text)")
        }
    }

    @Test func aQuestionThatHelpsHimFindItIsNotHisFact() {
        let ground = BrainRecallCare.Ground(["Our wifi password, please."])
        for text in ["Is it on the router?", "Can you text him?", "Did it go okay?", "Is it written down somewhere?"] {
            #expect(!BrainRecallCare.tells(text, ground, first: false), "\(text)")
        }
        #expect(BrainRecallCare.tells("Was it a spaniel?", BrainRecallCare.Ground(["What breed is my dog?"]), first: false))
    }
}

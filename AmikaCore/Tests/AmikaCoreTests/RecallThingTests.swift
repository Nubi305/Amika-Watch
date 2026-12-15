import Testing
@testable import AmikaCore

/// Round 54c2 (D-470 2, recall_care.asks_thing): an ask with no "my" after a thing a row they gave holds whole opens
/// recall care's tier 1. The same made-up lines as amika-brain/tests/test_recall_thing.py; the recorded recall sets
/// check the rest (RecallSetsParityTests, "thing").
@Suite("Recall: an ask with no my after a thing a row holds")
struct RecallThingTests {
    static let opens: [(String, [String])] = [
        ("When's the dentist?", ["The dentist is on Thursday at 3."]),
        ("what time is the pottery class", ["Pottery class starts at 6:30 pm."]),
        ("How much was the roof quote?", ["The roof quote came to 4,200."]),
        ("gym locker combo?", ["The gym locker combo is 3-19-27."]),
        ("which platform does the early train leave from", ["The early train leaves from platform 9."]),
        ("The dentist thing, what day was that?", ["The dentist appointment was on Tuesday."]),
        ("what's the wifi password at the cabin", ["The cabin wifi password is pine42lake."]),
        ("how far is the trail loop", ["The trail loop is 7 km."]),
    ]
    static let shuts: [(String, [String])] = [
        ("When's my dentist?", ["The dentist is on Thursday at 3."]),
        ("When is the dentist?", ["Bought 3 bags of oranges."]),
        ("How much was the roof quote?", ["The roof guy came at 9 am."]),
        ("how long is the film", ["The film starts at 7:15 pm."]),
        ("the step goal", ["Daily step goal is 9,500."]),
        ("How much does a blue whale weigh?", ["The cat weighs 4 kg."]),
        ("Where did all the time go?", ["The meeting time is 4 pm."]),
        ("what is it", ["The code is 4817."]),
    ]

    @Test func anAskWithNoMyAfterAThingARowHoldsOpens() {
        for (text, said) in Self.opens {
            #expect(!BrainRecallCare.asks(text), "\(text)")
            #expect(BrainRecallCare.asksThing(text, said: said), "\(text)")
        }
    }

    @Test func itStaysShutWithoutTheWholeThingAndAValueOfItsType() {
        for (text, said) in Self.shuts { #expect(!BrainRecallCare.asksThing(text, said: said), "\(text)") }
    }
}

import Testing
@testable import AmikaCore

/// D-468 (1) (recall_care._SENTENCE): a dot between two digits is inside a number, never the end of her sentence.
/// The same made-up replies as amika-brain/tests/test_recall_split.py.
@Suite("Recall split: a dot inside a number is not an end")
struct RecallSplitTests {
    static let replies = [
        "The bridge is about 2.7 km long.",
        "It came to 4.50 in the end.",
        "Your rate is 3.9 percent.",
        "Version 3.2.1 fixed it.",
        "Meet at 7.30 tonight.",
        "The train leaves at 18.45, platform 2.",
        "It weighs 21.5 kg.",
        "Pi is roughly 3.14159.",
        "The ride was 12.4 km.",
        "Petrol is 1.48 a litre now.",
        "That's 0.75 of a cup.",
        "The update is 17.0.2 now.",
        "Doors open at 9.15 sharp.",
        "It's 98.6 degrees.",
        "The fee is 2.99 a month.",
        "Your score was 7.5 out of 10.",
        "The shelf is 1.8 m high.",
        "Bus 58 leaves at 6.05.",
        "She ran it in 4.05 hours.",
        "The file is 2.4 GB.",
        "Try build 1.12.3 first.",
        "It went up by 0.25 last year.",
        "The lamp was 39.95 in the sale.",
        "Your pace was 5.20 per km.",
        "It's 6.5 inches across.",
        "The tank holds 50.5 litres.",
        "Water boils at 100.0 degrees here.",
        "The parcel is 3.25 kg.",
        "Check-in closes at 11.40.",
        "The baby weighed 3.6 kg.",
    ]

    @Test(arguments: replies)
    func aDotInsideANumberIsNotAnEnd(_ reply: String) { #expect(BrainRecallCare.parts(reply) == [reply]) }

    @Test func aDotBetweenSentencesStillEndsOne() {
        #expect(BrainRecallCare.parts("I have 2. Then 3 more.") == ["I have 2.", "Then 3 more."])
    }
}

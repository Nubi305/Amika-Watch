import Testing
@testable import AmikaCore

/// D-470 (1) (recall_care._sentences, _DECIMAL): a decimal in their lines and rows is one row and one number.
/// The same made-up lines as amika-brain/tests/test_recall_decimal.py.
@Suite("Recall decimals: one row, one number")
struct RecallDecimalTests {
    static let lines = [
        "Coffee costs 4.20 at the place near work.",
        "Pip the cat weighs 4.6 kg.",
        "The ride to the lake is 12.4 km.",
        "Petrol was 1.62 a litre last week.",
        "The water bill was 58.20 this month.",
        "The desk is 1.8 m wide.",
        "The baby weighed 3.6 kg at birth.",
        "The fish tank pH was 7.2 this morning.",
        "The parcel is 3.25 kg.",
        "The suitcase weighed 21.5 kg at check-in.",
        "Streaming is 11.99 a month.",
        "The run on Sunday was 12.4 km.",
        "Delivery fee was 7.50.",
        "The shed is 2.4 m tall.",
        "My shoe size is 10.5.",
        "The kayak is 3.2 m long.",
        "The lamp was 39.95 in the sale.",
        "Bread from the bakery was 3.50.",
        "Battery lasts 9.5 hours now.",
        "The sofa was 1,250.50 with delivery.",
        "Interest is 4.75 percent.",
        "The tyre pressure is 2.3 bar.",
        "The tank holds 50.5 litres.",
        "Protein shake is 2.80.",
        "The drive took 2.5 hours.",
        "My pace was 5.15 per km.",
        "The heater uses 1.5 kW.",
        "The ticket was 14.50 each.",
        "The fence is 1.85 m high.",
        "Rent went up by 2.5 percent.",
    ]
    static let decimal = 1_000_000_000_000

    @Test(arguments: lines)
    func aRowWithADecimalIsOneRow(_ line: String) {
        #expect(BrainRecallCare.sentences(line).map { $0.pyStrip() } == [line])
    }

    @Test(arguments: lines)
    func aDecimalIsReadAsOneNumber(_ line: String) {
        let found = BrainRecallCare.numbers(line)
        #expect(found.count == 1 && found[0].count == 1 && found[0].min()! > Self.decimal)
    }

    @Test func theValuesBothPortsRead() {
        #expect(BrainRecallCare.numbers("4.6 kg") == [[Self.decimal + 4600]])
        #expect(BrainRecallCare.numbers("4.60") == BrainRecallCare.numbers("4.6"))
        #expect(BrainRecallCare.numbers("1,250.50") == [[Self.decimal + 1_250_500]])
        #expect(BrainRecallCare.numbers("10.5", alone: true) == [[Self.decimal + 10500, 10], [5]])
        #expect(BrainRecallCare.numbers("version 3.2.1") == [[3], [2], [1]])
    }
}

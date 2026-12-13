import Testing
@testable import AmikaCore

/// D-470 (MUST): a digit run of any length never traps her number reader (an app crash on the iPhone); a run over 15
/// digits is not read as a number, as in Python (amika-brain/tests/test_recall_long_runs.py). The recorded recall sets
/// carry the long-run rows for parity (RecallSetsParityTests, "numbers").
@Suite("Recall: a long digit run never traps")
struct RecallLongRunTests {
    static let decimal = 1_000_000_000_000  // int32-lint: ok, tests are not compiled for the Watch

    @Test func theLeadsThreeInputs() {
        #expect(BrainRecallCare.numbers("pi is 3.14159265358979323846", alone: true) == [[3, Self.decimal + 3141]])
        #expect(BrainRecallCare.numbers("it was 12345678901234567890.5 units", alone: true).isEmpty)
        #expect(BrainRecallCare.numbers("about 12345678901234567890k", alone: true).isEmpty)
        #expect(BrainRecallCare.numbers("it was 12345678901234567890123.5 units").isEmpty)
    }

    @Test func fifteenDigitsStillReadAndNumberWordsStop() {
        #expect(BrainRecallCare.numbers("it was 123456789012345 units") == [[123456789012345]])
        #expect(BrainRecallCare.plain(Array(repeating: "hundred", count: 8)) == nil)
        #expect(BrainRecallCare.plain(Array(repeating: "hundred", count: 7)) == 100_000_000_000_000)
        #expect(BrainRecallCare.numbers("0.0005k") == [[0]])  // Python's round: a half to the even neighbour
    }

    @Test func aLongRunInARowHerSentenceAndHisLineGoesThroughEveryCheck() {
        let d = String(repeating: "3", count: 40)
        let said = ["My meter reading is \(d).", "The bill was 58.20."]
        for his in ["what's my meter reading, \(d)?", "what's my meter reading?"] {
            let ground = BrainRecallCare.Ground([his] + said, derive: said)
            for reply in ["It's \(d).", "It's \(d).5.", "About \(d)k.", "It's 58.20."] {
                let seg = [BrainSegment(reply, "x")]
                _ = BrainRecallCare.trimHeld(seg, ground: ground)
                _ = BrainRecallCare.repair(seg, ground: ground, line: BrainSegment("L", "x"))
                _ = BrainRecallCare.cut(seg, ground: ground)
            }
        }
    }
}

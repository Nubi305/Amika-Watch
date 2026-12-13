import Foundation
import Testing
@testable import AmikaCore

/// A digit from another script ("１", "٣") is a `\d` to both sides' regexes, and Python's int() reads it by value; Swift's
/// Int("１") is nil, and recall's number reading force-unwrapped it and crashed (parity fuzz, rules kind recall_repair,
/// 2026-12-12). The readings below are Python's `recall_care._numbers` on the same text. Made-up text.
@Suite("Recall reads a wide digit by value, as Python does") struct RecallWideDigitsTests {
    func readings(_ text: String) -> [[Int]] {
        BrainRecallCare.numbers(text).map { $0.sorted() }.sorted { $0.lexicographicallyPrecedes($1) }
    }

    @Test func fullwidthAndArabicIndicDigitsReadAsPythonReadsThem() {
        #expect(readings("Me １me but You Never Told Me!?") == [[1]])
        #expect(readings("we left at １0:３0 pm, paid ２3k in '９9 for ١٢ chairs, home by ４ am")
                == [[4, 100240], [12], [23, 23000], [99, 1999, 2099], [101350]])
    }

    @Test func aGroundWithAWideDigitBuilds() {
        let ground = BrainRecallCare.Ground(["Mr. Davies!  Me １me but You Never Toldǰ Me!?"])
        #expect(ground.number([1]))
    }
}

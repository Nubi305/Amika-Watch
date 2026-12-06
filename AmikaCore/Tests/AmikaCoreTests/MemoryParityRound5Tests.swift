import Foundation
import Testing
@testable import AmikaCore

// F-parity-1404: the memory differences the lead chose to close. Python is the reference (amika-brain memory.py),
// with its OverflowError past year 9999 now "no day" on both sides. Made-up text only.
@Suite("Memory parity: final sigma, far days, canonically equivalent texts")
struct MemoryParityRound5Tests {
    let said = MemoryDay(year: 2026, month: 12, day: 6)!

    @Test(arguments: ["in 5000000 days the comet returns", "in 99999999999999999999 days", "in 9000000000000000000 days"])
    func aDayPastTheYear9999IsNoDay(_ text: String) {
        #expect(MemoryRules.eventDate(text, said: said) == nil)
        #expect(MemoryRules.eventDay(text, said: said) == nil)
        #expect(MemoryRules.threadOf(text, saidOn: said) == nil)
    }

    @Test func theLastDayHasNoTomorrowAndANearDayStillCounts() {
        #expect(MemoryRules.eventDate("tomorrow", said: MemoryDay(year: 9999, month: 12, day: 31)!) == nil)
        #expect(MemoryRules.eventDate("in 3 days the comet returns", said: said) == MemoryDay(year: 2026, month: 12, day: 9))
        #expect(MemoryRules.eventDate("next Friday", said: MemoryDay(year: 1, month: 1, day: 2)!) != nil)
    }

    @Test func aSigmaEndingAWordLowersToFinalSigmaAsPythonLowers() {
        #expect(MemoryRules.bare("ΣΟΦΟΣ my favourite ΟΔΟΣ is nice") == "σοφος my favourite οδος is nice")
        #expect(MemoryRules.bare("drop🫩ΟΔΟΣ ΟΔΟΣ_") == "drop🫩οδος οδος_")
        #expect(MemoryRules.bare("cookΣ1stΣ") == "cookς1stς")
        #expect(MemoryRules.factsFrom("ΣΟΦΟΣ my favourite ΟΔΟΣ is nice").map(\.key) == ["favorite:οδος"])
    }

    @Test func aDecomposedAccentIsNotGivenTheComposedOnesStems() {
        let composed = "Caf\u{E9} lunch on the pier?", decomposed = "Cafe\u{301} lunch on the pier?"
        #expect(composed == decomposed)  // Swift's String ==: why the caches are keyed by code point
        #expect(MemoryRules.stems(composed).contains("caf"))
        #expect(MemoryRules.stems(decomposed).contains("cafe"))  // after the composed one was cached
        #expect(MemoryRules.stems(composed).contains("caf"))
        #expect(MemoryRules.keyFor(composed, "life") != MemoryRules.keyFor(decomposed, "life"))
    }

    @Test func aScalarKeyIsEqualOnlyByCodePoint() {
        let a = MemoryRules.ScalarKey("Caf\u{E9}"), b = MemoryRules.ScalarKey("Cafe\u{301}")
        #expect(a != b && a == MemoryRules.ScalarKey("Caf\u{E9}"))
        #expect(Set([a, b, MemoryRules.ScalarKey("Caf\u{E9}")]).count == 2)
    }

    /// The fast key (one memcmp over contiguous UTF-8) is the byte-for-byte key it was: equal and hashed alike exactly
    /// when the UTF-8 is, for the empty text, a different length, one byte apart, and a bridged text whose UTF-8 is not
    /// contiguous (the fallback).
    @Test func theFastScalarKeyIsEqualExactlyWhenTheBytesAre() {
        let texts = ["", "a", "ab", "ba", "Caf\u{E9}", "Cafe\u{301}", "\u{1F600}x", "interview at the cannery on Friday",
                     "interview at the cannery on Fridax", String(repeating: "\u{3A3}", count: 300)]
        for x in texts {
            for y in texts {
                let same = Array(x.utf8) == Array(y.utf8)
                #expect((MemoryRules.ScalarKey(x) == MemoryRules.ScalarKey(y)) == same, "\(x) / \(y)")
                if same { #expect(MemoryRules.ScalarKey(x).hashValue == MemoryRules.ScalarKey(y).hashValue) }
            }
            let bridged = NSString(string: x).appending("") as String  // a Foundation text, maybe not native UTF-8
            #expect(MemoryRules.ScalarKey(bridged) == MemoryRules.ScalarKey(x))
            #expect(MemoryRules.ScalarKey(bridged).hashValue == MemoryRules.ScalarKey(x).hashValue)
        }
    }
}

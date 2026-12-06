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
}

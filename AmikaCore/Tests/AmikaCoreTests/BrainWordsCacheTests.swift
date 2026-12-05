import Foundation
import Testing
@testable import AmikaCore

// fable-review-core round 2, P-1 still open: BrainWords.stem keeps its own cache of single words, filled by her turn's
// gates from his message with no store open. Delete All (MemoryRules.forgetCachedText) empties it too.
// Made-up words only. Only the state after forgetting is checked: other tests empty the shared cache at any time.
@Suite struct BrainWordsCacheTests {
    @Test func deleteAllEmptiesTheGatesStemCache() {
        let words = ["Thessivar", "glombering", "Quirrelton"]
        for word in words { _ = BrainWords.stem(word) }
        MemoryRules.forgetCachedText()
        for word in words { #expect(!BrainWords.cacheHolds(word), "\(word) is still in BrainWords' cache") }
    }

    @Test func aWordStemsTheSameAfterTheCacheIsEmptied() {
        let before = BrainWords.stem("glombering")
        BrainWords.forgetCachedText()
        #expect(BrainWords.stem("glombering") == before)
    }
}

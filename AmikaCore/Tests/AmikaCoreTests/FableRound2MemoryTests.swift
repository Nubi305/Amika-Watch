import Foundation
import Testing
@testable import AmikaCore

// Round 2 of the independent review (docs/reviews/fable-core.md): the fix for P-1 and D-3 (a6bf93f on
// claude/v15-phone-memory) read against the findings' failure cases. What is still open has a failing test here.

@Suite("Review round 2: her memory after Delete All")
struct FableRound2MemoryTests {
    /// P-1, still open. BrainCare.swift has a second stem cache (`BrainWords.stem`, up to 50,000 words, keyed by the
    /// word): her turn's gates stem his message with it (BrainRecallCare.keys, BrainDayCare), so his names and words
    /// stay in it after Delete All. It is private with no accessor, so this reads the source: something other than
    /// the 50,000-word cap has to empty it.
    @Test("Her turn's own stem cache (BrainWords) is emptied when her memory of him goes")
    func theGatesStemCacheIsEmptiedToo() throws {
        let source = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Sources/AmikaCore/BrainCare.swift").standardizedFileURL, encoding: .utf8)
        let words = try #require(source.range(of: "public enum BrainWords"))
        let end = try #require(source.range(of: "private static func computeStem", range: words.upperBound..<source.endIndex))
        let cacheCode = String(source[words.upperBound..<end.lowerBound])
        let empties = cacheCode.components(separatedBy: "cache.stems.removeAll").count - 1
            + cacheCode.components(separatedBy: "cache.stems = [:]").count - 1
        #expect(empties >= 2, "BrainWords' stem cache is emptied only by its 50,000-word cap: his words stay after Delete All")
    }
}

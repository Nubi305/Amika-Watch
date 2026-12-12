import Foundation
import Testing
@testable import AmikaCore

@Suite("MeaningRank: the nearest rows, ties by key")
struct MeaningRankTests {
    static func row(_ key: String, _ v: [Float]) -> MeaningRank.Row { MeaningRank.Row(key: key, vector: v) }

    @Test func closestFirstAndTiesByKey() {
        let rows = [Self.row("c", [0, 1]), Self.row("b", [1, 0]), Self.row("a", [1, 0]), Self.row("d", [0.6, 0.8])]
        let hits = MeaningRank.nearest(to: [1, 0], in: rows, count: 10)
        #expect(hits.map(\.key) == ["a", "b", "d", "c"])
        #expect(hits.map(\.closeness) == [1, 1, Float(0.6), 0])
    }

    @Test func countFloorAndSkip() {
        let rows = [Self.row("self", [1, 0]), Self.row("near", [0.9, 0.43589]), Self.row("far", [0.2, 0.9798])]
        #expect(MeaningRank.nearest(to: [1, 0], in: rows, count: 1).map(\.key) == ["self"])
        #expect(MeaningRank.nearest(to: [1, 0], in: rows, count: 5, skipping: "self").map(\.key) == ["near", "far"])
        #expect(MeaningRank.nearest(to: [1, 0], in: rows, count: 5, floor: 0.65, skipping: "self").map(\.key) == ["near"])
        #expect(MeaningRank.nearest(to: [1, 0], in: rows, count: 5, floor: 0.9).map(\.key) == ["self", "near"])
        #expect(MeaningRank.nearest(to: [1, 0], in: rows, count: 0).isEmpty)
        #expect(MeaningRank.nearest(to: [1, 0], in: [], count: 3).isEmpty)
        #expect(MeaningRank.nearest(to: [], in: rows, count: 3).isEmpty)
    }

    @Test func aVectorOfAnotherLengthOrNotANumberNeverRanks() {
        let rows = [Self.row("short", [1]), Self.row("long", [1, 0, 0]), Self.row("nan", [.nan, 0]), Self.row("ok", [0, 1])]
        #expect(MeaningRank.nearest(to: [1, 0], in: rows, count: 5).map(\.key) == ["ok"])
    }

    @Test func theOrderDoesNotDependOnTheRowsOrder() {
        var rows = (0..<50).map { i in Self.row(String(format: "k%02d", i), [Float(i % 7), Float(i % 3)]) }
        let first = MeaningRank.nearest(to: [0.3, 0.7], in: rows, count: 12)
        rows.reverse()
        #expect(MeaningRank.nearest(to: [0.3, 0.7], in: rows, count: 12) == first)
    }

    @Test func onMeaningVectorsTheSameFactIsNearest() throws {
        // The made-up model means nothing, but a row and itself in other casing read the same pieces (uncased).
        let (encoder, _) = try tinyMeaning()
        let texts = ["the cafe at home", "I said go home now", "remind me tonight", "THE CAFE AT HOME"]
        let rows = zip(texts.indices, texts).map { MeaningRank.Row(key: "r\($0)", vector: encoder.vector($1)) }
        let hits = MeaningRank.nearest(to: rows[0].vector, in: rows, count: 1, skipping: "r0")
        #expect(hits.first?.key == "r3")
        #expect(abs((hits.first?.closeness ?? 0) - 1) < 1e-5)
    }
}

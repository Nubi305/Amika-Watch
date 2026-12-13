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

    /// memory-see's seam: the caller's own rows read in place; a row's closeness is its nearest text's.
    struct SheetRow { let id: String; let texts: [String] }

    @Test func nearReadsTheCallersRowsInPlace() {
        let vectors: [String: [Float]] = ["up at 5:30": [1, 0], "alarm half five": [0.8, 0.6], "likes tea": [0, 1],
                                          "tea, no sugar": [0.3, 0.95]]
        let rows = [SheetRow(id: "fact:b", texts: ["likes tea", "alarm half five"]), SheetRow(id: "fact:a", texts: ["up at 5:30"]),
                    SheetRow(id: "turn:1", texts: ["tea, no sugar"]), SheetRow(id: "turn:2", texts: ["not read yet"])]
        let hits = MeaningRank.near(to: [1, 0], among: rows, id: \.id, texts: \.texts, vector: { vectors[$0] },
                                    limit: 8, floor: 0.25)
        #expect(hits.map(\.id) == ["fact:a", "fact:b", "turn:1"])
        #expect(hits.map(\.closeness).map { ($0 * 1000).rounded() / 1000 } == [1, 0.8, 0.3])
        #expect(MeaningRank.near(to: [1, 0], among: rows, id: \.id, texts: \.texts, vector: { vectors[$0] },
                                 limit: 1, floor: 0.25).map(\.id) == ["fact:a"])
        #expect(MeaningRank.near(to: [-1, 0], among: rows, id: \.id, texts: \.texts, vector: { vectors[$0] },
                                 limit: 8, floor: -1).map(\.closeness).allSatisfy { $0 >= 0 && $0 <= 1 })
    }

    @Test func meaningNearFillsInTheBackgroundAndRanks() async throws {
        let (encoder, fixture) = try tinyMeaning()
        let near = MeaningNear(encoder: encoder, floor: -1)
        let texts = Array(fixture.texts.prefix(12).map(\.text))
        let rows = texts.enumerated().map { SheetRow(id: "fact:\($0.offset)", texts: [$0.element]) }
        #expect(try await near.near(texts[3], among: rows, id: \.id, texts: \.texts, limit: 8).isEmpty)  // nothing read yet
        try await near.fill(texts)
        #expect(texts.allSatisfy { near.vector($0) == encoder.vector($0) })
        let hits = try await near.near(texts[3], among: rows, id: \.id, texts: \.texts, limit: 5)
        #expect(hits.count == 5 && hits[0].id == "fact:3")
        near.forgetAll()
        #expect(near.vector(texts[3]) == nil)
    }

    final class Saved: @unchecked Sendable {
        let lock = NSLock()
        var batches: [[String]] = []
        func add(_ texts: [String]) { lock.lock(); batches.append(texts); lock.unlock() }
        var all: [[String]] { lock.lock(); defer { lock.unlock() }; return batches }
    }

    @Test func aFillGoesInBatchesSavesEachAndReadsARowOnce() async throws {
        let (encoder, fixture) = try tinyMeaning()
        let texts = Array(fixture.texts.prefix(10).map(\.text))
        let near = MeaningNear(encoder: encoder)
        let saved = Saved()
        // Kept from before (a launch earlier): never read again.
        near.seed([texts[0]: encoder.vector(texts[0]), "a vector of another length": [1, 2]])
        #expect(near.vector("a vector of another length") == nil)
        let read = try await near.fill(texts, batch: 4, paused: { false }, save: { saved.add($0.map(\.text)) })
        #expect(read == 9)
        #expect(saved.all.map(\.count) == [4, 4, 1])
        #expect(!saved.all.joined().contains(texts[0]))
        #expect(try await near.fill(texts, paused: { false }) == 0)  // all read: nothing again
        #expect(texts.allSatisfy { near.vector($0) == encoder.vector($0) })
    }

    @Test func aFillStopsInLowPowerMode() async throws {
        let (encoder, fixture) = try tinyMeaning()
        let near = MeaningNear(encoder: encoder)
        let texts = Array(fixture.texts.prefix(6).map(\.text))
        #expect(try await near.fill(texts, batch: 2, paused: { true }) == 0)
        #expect(texts.allSatisfy { near.vector($0) == nil })
        let calls = Saved()
        let read = try await near.fill(texts, batch: 2, paused: { calls.add(["x"]); return calls.all.count > 2 })
        #expect(read == 4)  // two batches, then power went low
        #if !canImport(Darwin)
        #expect(MeaningNear.lowPower() == false)
        #endif
    }

    @Test func forgetAllThenAFillThatStartedBeforeItKeepsNothing() async throws {
        let (encoder, fixture) = try tinyMeaning()
        let gate = encoder.gate
        let near = MeaningNear(encoder: encoder)
        let texts = Array(fixture.texts.prefix(4).map(\.text))
        let hold = gate.beginTurn()  // the fill waits inside its first batch
        let fill = Task { try await near.fill(texts, batch: 4, paused: { false }) }
        try await Task.sleep(for: .milliseconds(100))
        near.forgetAll()
        hold.end()
        #expect(try await fill.value == 0)
        #expect(texts.allSatisfy { near.vector($0) == nil })
        let saved = Saved()
        #expect(try await near.fill(texts, batch: 4, paused: { false }, save: { saved.add($0.map(\.text)) }) == 4)
        #expect(saved.all.joined().count == 4)  // the next fill starts from nothing
    }

    @Test func theRankerIsRebuiltWhenTheScreensModelOrGateIsReplaced() throws {
        let (first, fixture) = try tinyMeaning()
        let screenURL = try meaningFixtureURL("crisis_screen/tiny", "bin")
        let factors = try meaningFixtureURL("meaning/tiny_factors", "bin")
        let builds = Saved()
        let follows = MeaningFollowsScreen { model, gate in
            builds.add(["build"])
            return try MeaningEncoder(model: model, screenFile: screenURL, factors: factors, expectedSHA256: fixture.factors_sha256,
                                      gate: gate)
        }
        let gate = first.gate
        let one = try #require(follows.near(model: first.model, gate: gate))
        #expect(one.encoder.model === first.model && one.encoder.gate === gate)
        #expect(follows.near(model: first.model, gate: gate) === one)  // nothing replaced: the same one
        #expect(builds.all.count == 1)
        let reloaded = try CrisisScreenModel.load(contentsOf: screenURL, expectedSHA256: fixture.screen_sha256)
        let two = try #require(follows.near(model: reloaded, gate: gate))
        #expect(two !== one && two.encoder.model === reloaded && two.encoder.gate === gate)
        let newGate = ScreenFirstGate()
        let three = try #require(follows.near(model: reloaded, gate: newGate))
        #expect(three !== two && three.encoder.gate === newGate)
        #expect(follows.near(model: nil, gate: newGate) == nil)  // no model loaded: word ranking
        #expect(builds.all.count == 3)
    }

    @Test func aRankerThatCannotBeBuiltIsNilAndNotRetriedForTheSameModel() throws {
        let (first, _) = try tinyMeaning()
        let builds = Saved()
        let follows = MeaningFollowsScreen { _, _ in
            builds.add(["build"])
            throw MeaningEncoder.LoadError.missing
        }
        #expect(follows.near(model: first.model, gate: first.gate) == nil)
        #expect(follows.near(model: first.model, gate: first.gate) == nil)
        #expect(builds.all.count == 1)
    }
}

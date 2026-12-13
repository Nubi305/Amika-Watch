import Foundation
import Testing
@testable import AmikaCore

/// MeaningRecall, the proposer for her turn's recall (docs/MEANING.md, the wiring), on a made-up store with vectors
/// made by hand: each row's closeness to the ask is set exactly. All text is made up.
@Suite("Meaning proposes rows for recall: floor, owner check, time limit")
struct MeaningRecallTests {
    static func store() throws -> MemoryStore {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("meaning-recall-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return try MemoryStore(path: dir.appendingPathComponent("memory.db"))
    }

    /// A unit vector at closeness `c` to the first axis, in its own direction `k` otherwise.
    static func at(_ c: Float, _ k: Int, _ d: Int) -> [Float] {
        var v = [Float](repeating: 0, count: d)
        v[0] = c
        v[k] = (1 - c * c).squareRoot()
        return v
    }

    @Test func theOwnerCheckUsesHerPeopleAndSynonyms() throws {
        let people = ["ana": "sister", "tom": "brother", "mia": "mother", "joe": "friend", "kai": "friend"]
            .mapValues(MeaningRecall.canonical)
        #expect(MeaningRecall.owners("Does my sister bake?", people: people) == ["p:ana"])
        #expect(MeaningRecall.owners("Ana bakes bread.", people: people) == ["p:ana"])
        #expect(MeaningRecall.owners("His mom likes tea.", people: people) == ["p:mia"])  // mom, mother: one
        #expect(MeaningRecall.owners("His friend runs.", people: people) == ["r:buddy"])  // two friends: the relation
        #expect(MeaningRecall.owners("He walks at seven.", people: people).isEmpty)
        #expect(MeaningRecall.owners("Banana bread.", people: people).isEmpty)  // a name inside a word is no name
    }

    /// The same one owner as the probe's `_canon` (tools/meaning_recall_probe.py, run on memory.py's SYNONYMS), quirks
    /// included: "mum" and "mother" fall in different groups there too (the measured setup; docs/MEANING.md).
    @Test func aRelationsOwnerIsThePythonProbes() {
        let python = ["mum": "dad", "Mum": "dad", "mother": "ma", "mom": "ma", "sister": "sis", "friend": "buddy",
                      "brother": "bro", "dad": "dad", "best friend": "best friend", "boss": "boss"]
        for (relation, owner) in python { #expect(MeaningRecall.canonical(relation) == owner, "\(relation)") }
    }

    @Test func itProposesNearRowsWhoseOwnersTheAskNamesBestFirst() async throws {
        let (encoder, _) = try tinyMeaning()
        let d = encoder.dimension
        let store = try Self.store()
        _ = try store.learn(key: "person:ana", kind: "person", text: "Ana is his sister.", person: "Ana")
        _ = try store.learn(key: "said:1", kind: "said", text: "Ana bakes bread on Sundays.")
        _ = try store.learn(key: "said:2", kind: "said", text: "His brother bakes cakes.")
        _ = try store.learn(key: "said:3", kind: "said", text: "He bakes on Sundays.")
        _ = try store.learn(key: "said:4", kind: "said", text: "He takes the bus to work.")
        _ = try store.learn(key: "said:5", kind: "said", text: "He has no vector yet.")
        let ask = "Does my sister make anything in the oven?"
        let near = MeaningNear(encoder: encoder)
        near.seed([ask: Self.at(1, 1, d), "Ana bakes bread on Sundays.": Self.at(0.70, 2, d),
                   "His brother bakes cakes.": Self.at(0.90, 3, d),  // nearest, but his brother's: not hers
                   "He bakes on Sundays.": Self.at(0.62, 4, d), "He takes the bus to work.": Self.at(0.55, 5, d),
                   "Ana is his sister.": Self.at(0.30, 6, d)])
        let got = await MeaningRecall.proposals(for: ask, near: near, store: store, within: .milliseconds(60))
        #expect(got.map(\.key) == ["said:1", "said:3"])
        #expect(abs(got[0].closeness - 0.70) < 1e-5 && abs(got[1].closeness - 0.62) < 1e-5)
    }

    /// phone-memory's note on hook A: a NaN closeness would make recall's sort unspecified, so none is ever proposed.
    @Test func aRowWhoseClosenessIsNotANumberIsNeverProposed() async throws {
        let (encoder, _) = try tinyMeaning()
        let d = encoder.dimension
        let store = try Self.store()
        _ = try store.learn(key: "said:1", kind: "said", text: "He bakes on Sundays.")
        _ = try store.learn(key: "said:2", kind: "said", text: "He bakes bread.")
        var broken = Self.at(0.9, 3, d)
        broken[1] = .nan
        let near = MeaningNear(encoder: encoder)
        near.seed(["Which day does he bake?": Self.at(1, 1, d), "He bakes on Sundays.": Self.at(0.8, 2, d), "He bakes bread.": broken])
        let got = await MeaningRecall.proposals(for: "Which day does he bake?", near: near, store: store, within: .milliseconds(60))
        #expect(got.map(\.key) == ["said:1"])
        #expect(got.allSatisfy { !$0.closeness.isNaN })
        near.seed(["Which day is it?": [Float](repeating: .nan, count: d)])  // a query that is not a number: nothing
        #expect(await MeaningRecall.proposals(for: "Which day is it?", near: near, store: store, within: .milliseconds(60)).isEmpty)
    }

    /// Her turn waits `within` at most: a query still waiting for the gate then is dropped, even though reading it would
    /// have given a proposal (the row is the ask's own vector). What decides it is the empty result: held, the query
    /// reads anyway at its own deadline (4 x within), so without the time limit it would propose the row. The time is
    /// only bounded at 600 s (the project's rule for waits, R-97200): in a parallel suite the pool's threads, not the
    /// proposer, set when a task wakes (the full gate on 12084365 saw 32 s on 4 threads).
    @Test func aQueryNotReadInTimeGivesNoProposals() async throws {
        let gate = ScreenFirstGate()
        let (encoder, _) = try tinyMeaning(gate: gate)
        let store = try Self.store()
        let ask = "Which day does he bake?"
        _ = try store.learn(key: "said:1", kind: "said", text: "He bakes on Sundays.")
        let near = MeaningNear(encoder: encoder)
        near.seed(["He bakes on Sundays.": encoder.vector(ask)])  // read, the ask would propose this row at 1.0
        let hold = gate.beginTurn()  // a screening or turn the whole time: the query cannot be read
        let start = ContinuousClock.now
        let got = await MeaningRecall.proposals(for: ask, near: near, store: store, within: .milliseconds(30))
        let waited = ContinuousClock.now - start
        hold.end()
        #expect(got.isEmpty)
        #expect(waited < .seconds(600), "her turn waited \(waited)")
        // The read lost to the timer: it was cancelled (proposals returns only once its child task ended: a task group)
        // and it kept nothing. The ranker still holds no vector for the ask, also after the read's own wait is over.
        try await Task.sleep(for: .milliseconds(200))
        #expect(near.vector(ask) == nil)
        let read = await MeaningRecall.proposals(for: ask, near: near, store: store, within: .seconds(5))
        #expect(read.map(\.key) == ["said:1"])  // with the gate free the same ask proposes it
    }

    @Test func recallTakesThreeProposalsBeyondWordsAndKeepsEveryWordRow() async throws {
        let (encoder, _) = try tinyMeaning()
        let d = encoder.dimension
        let store = try Self.store()
        let texts = ["He bakes on Sundays.", "He takes the bus to work.", "He plays chess.", "He likes tea.",
                     "He grows tomatoes.", "He swims on Fridays."]
        for (i, t) in texts.enumerated() { _ = try store.learn(key: "said:\(i)", kind: "said", text: t) }
        let ask = "Which day does he bake?"
        let near = MeaningNear(encoder: encoder)
        var seeds = [ask: Self.at(1, 1, d)]
        for (i, t) in texts.enumerated() { seeds[t] = Self.at(0.9 - Float(i) / 100, i + 2, d) }
        near.seed(seeds)
        let proposed = await MeaningRecall.proposals(for: ask, near: near, store: store, within: .milliseconds(60))
        // Every near row is offered, best first (the list is bounded by MeaningRecall.offered, not by K)
        #expect(proposed.map(\.key) == ["said:0", "said:1", "said:2", "said:3", "said:4", "said:5"])
        #expect(MeaningRecall.offered > MemoryProposal.most)
        let words = try store.recall(ask, mark: false)
        let with = try store.recall(ask, mark: false, proposed: proposed)
        #expect(words.facts.allSatisfy(with.facts.contains))  // nothing words chose is lost
        // Recall takes exactly K = 3 beyond what words chose: a row words chose ("bakes", the ask's word) costs none
        let added = with.facts.filter { !words.facts.contains($0) }
        #expect(added.count == MemoryProposal.most)
        let wordsTookBaking = words.facts.contains { $0.contains("bakes on Sundays") }
        let expected = wordsTookBaking ? ["bus to work", "chess", "likes tea"] : ["bakes on Sundays", "bus to work", "chess"]
        #expect(expected.allSatisfy { e in added.contains { $0.contains(e) } }, "added \(added), words \(words.facts)")
    }
}

private let recallEnvironment = ProcessInfo.processInfo.environment

/// The Swift proposer against the Python probe's (tools/meaning_recall_probe.py --proposals) on a blind recall set,
/// with the real screen file and factors. Skipped without them; real files never enter git (D-32), and the set is
/// made-up text. Each store's rows are its facts, its people learned from them by her own rules (peopleFrom).
@Suite("Meaning proposes the rows the Python probe does (real files)",
       .enabled(if: recallEnvironment["CRISIS_SCREEN_FILE"] != nil && recallEnvironment["MEANING_FACTORS_FILE"] != nil
                && recallEnvironment["MEANING_PROPOSALS_FILE"] != nil && recallEnvironment["MEANING_RECALL_SET"] != nil))
struct MeaningRecallRealFilesTests {
    struct RecallSet: Decodable {
        struct Row: Decodable { let id: String; let text: String }
        struct Store: Decodable { let id: String; let rows: [Row] }
        struct Ask: Decodable { let id: String; let store: String; let text: String }
        let stores: [Store]
        let asks: [Ask]
    }
    struct Proposed: Decodable { let row: String; let closeness: Float }

    @Test func everyAskGetsThePythonProposals() async throws {
        let set = try JSONDecoder().decode(RecallSet.self, from: Data(contentsOf: URL(fileURLWithPath: recallEnvironment["MEANING_RECALL_SET"]!)))
        let python = try JSONDecoder().decode([String: [Proposed]].self,
                                              from: Data(contentsOf: URL(fileURLWithPath: recallEnvironment["MEANING_PROPOSALS_FILE"]!)))
        let encoder = try MeaningRealFilesTests.encoder()
        var stores: [String: (MemoryStore, MeaningNear)] = [:]
        for s in set.stores {
            let store = try MeaningRecallTests.store()
            var known: [String: String] = [:]
            for r in s.rows {
                _ = try store.learn(key: r.id, kind: "said", text: r.text)
                for (name, relation) in MemoryRules.peopleFrom(r.text, known: known) where known[name.lowercased()] == nil {
                    _ = try store.learn(key: "person:" + name.lowercased(), kind: "person",
                                        text: MemoryRules.personLine(name, relation), person: name)
                    known[name.lowercased()] = relation
                }
            }
            let near = MeaningNear(encoder: encoder)
            try await near.fill(s.rows.map(\.text), paused: { false })
            stores[s.id] = (store, near)
        }
        var compared = 0, differ: [String] = [], worst: Float = 0
        for a in set.asks {
            let (store, near) = stores[a.store]!
            let got = await MeaningRecall.proposals(for: a.text, near: near, store: store, within: .seconds(10))
                .filter { !$0.key.hasPrefix("person:") }
            let want = python[a.id] ?? []
            // a row within 0.002 of the floor may fall either side of it (float32 here, float32 numpy there)
            let edge = { (c: Float) in abs(c - MeaningRecall.floor) < 0.002 }
            let mine = got.filter { !edge($0.closeness) }.map(\.key), theirs = want.filter { !edge($0.closeness) }.map(\.row)
            compared += 1
            if Set(mine) != Set(theirs) { differ.append("\(a.id): swift \(mine) python \(theirs)") }
            for g in got { if let w = want.first(where: { $0.row == g.key }) { worst = max(worst, abs(w.closeness - g.closeness)) } }
        }
        print("MEANING_RECALL_PARITY \(compared) asks, \(differ.count) differ, largest closeness gap \(worst)")
        #expect(compared == set.asks.count && differ.isEmpty, "\(differ.prefix(5))")
        #expect(worst < 1e-3)
    }
}

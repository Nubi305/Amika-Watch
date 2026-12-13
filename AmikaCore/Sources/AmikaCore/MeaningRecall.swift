// Recall by meaning (phone-meaning, the wiring; docs/MEANING.md): the rows meaning proposes for her turn's recall.
// MemoryStore.recall takes them only from the budget words and moments leave, at most MemoryProposal.most beyond what
// words chose (MeaningRecall.offered until recall caps it), never in a word row's place. This file only ranks and proposes: nothing is removed or filed by closeness
// (D-451). The floor, K and the owner check are the ones chosen on blind set A before held-back set B was run
// (tools/meaning_recall_probe.py, CHOSEN = "union@0.60,K3,own").
import Foundation

public enum MeaningRecall {
    /// Closeness a proposed row needs (set A's choice; docs/MEANING.md, the wiring's table).
    public static let floor: Float = 0.60
    /// At most this many proposals go to recall, best first. The measured setup takes K = 3 meaning rows beyond what
    /// words chose; recall on the lead takes every proposal that fits, so until its cap of 3 lands (asked of
    /// phone-memory: MemoryProposal.most) only the best 3 are offered. A row words chose then uses one of the 3: never
    /// more than the measured K, sometimes fewer.
    public static let offered = 3

    /// The facts nearest `text` at closeness >= `floor` whose owners the ask names, or that name none (the owner check),
    /// best first. [] when the query is not read within `within` (her turn never waits longer), when cancelled, or when
    /// nothing is near. Facts without a vector yet are not ranked (the fill reads them after a turn).
    public static func proposals(for text: String, near: MeaningNear, store: MemoryStore, within: Duration) async -> [MemoryProposal] {
        guard let query = await read(text, near: near, within: within), !Task.isCancelled,
              let facts = try? store.facts(), let people = try? store.people() else { return [] }
        let known = Dictionary(people.map { ($0.name, canonical($0.relation)) }, uniquingKeysWith: { first, _ in first })
        let asked = owners(text, people: known)
        var hits: [MemoryProposal] = []
        for f in facts {
            guard let v = near.vector(f.text), v.count == query.count else { continue }
            var c: Float = 0
            for i in 0..<v.count { c += v[i] * query[i] }
            // `c >= floor` is false for NaN: a row that is not a number is never proposed (recall's sort needs a number)
            guard c >= floor, owners(f.text, people: known).isSubset(of: asked) else { continue }
            hits.append(MemoryProposal(key: f.key, closeness: c))
        }
        hits.sort { $0.closeness != $1.closeness ? $0.closeness > $1.closeness : $0.key < $1.key }
        return Array(hits.prefix(offered))
    }

    /// The query's vector, or nil when it is not read within `within`: the read is cancelled then.
    static func read(_ text: String, near: MeaningNear, within: Duration) async -> [Float]? {
        if let known = near.vector(text) { return known }
        return await withTaskGroup(of: [Float]?.self) { group in
            // The query may wait longer for a screening than her turn waits for it: the timer below decides.
            group.addTask { try? await near.queryVector(text, wait: within * 4) }
            group.addTask {
                try? await Task.sleep(for: within)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    // MARK: - The owner check (68-3, on the closed side): her memory's own person rules and synonyms, no new word list

    /// One owner for a relation and its everyday synonyms (mum, mom, mother: one), as the probe's `_canon`.
    static func canonical(_ relation: String) -> String {
        let rel = relation.lowercased()
        let stem = MemoryRules.stems(rel).sorted().first ?? rel
        return ([rel] + (MemoryRules.synonyms[stem] ?? [])).min() ?? rel
    }

    static let relationWord = try! NSRegularExpression(pattern: #"(?i)\b("# + MemoryRules.relation + #")\b"#)

    /// Whose a text is: the people it names, and the relations it names (a relation with one known person is that
    /// person). A text in the first person, naming no one, has no owner.
    static func owners(_ text: String, people: [String: String]) -> Set<String> {
        var found = Set<String>()
        let lower = text.lowercased()
        for name in people.keys where contains(word: name, in: lower) { found.insert("p:" + name) }
        let range = NSRange(text.startIndex..., in: text)
        for m in relationWord.matches(in: text, range: range) {
            guard let r = Range(m.range(at: 1), in: text) else { continue }
            let rel = canonical(String(text[r]))
            let named = people.filter { $0.value == rel }.map(\.key).sorted()
            found.insert(named.count == 1 ? "p:" + named[0] : "r:" + rel)
        }
        return found
    }

    /// Whether `word` (lower case) stands in `text` (lower case) as a whole word.
    static func contains(word: String, in text: String) -> Bool {
        guard !word.isEmpty else { return false }
        var from = text.startIndex
        while let r = text.range(of: word, range: from..<text.endIndex) {
            let before = r.lowerBound == text.startIndex ? nil : text[text.index(before: r.lowerBound)]
            let after = r.upperBound == text.endIndex ? nil : text[r.upperBound]
            func edge(_ c: Character?) -> Bool { c.map { !($0.isLetter || $0.isNumber || $0 == "_") } ?? true }
            if edge(before) && edge(after) { return true }
            from = text.index(after: r.lowerBound)
        }
        return false
    }
}

import Foundation

/// The nearest rows to a meaning vector (phone-meaning brief item 4; docs/MEANING.md): vectors in, the nearest `count`
/// rows out with their closeness (the dot product, the cosine for MeaningEncoder's unit vectors), closest first, ties
/// broken by the row's key (ascending). Pure: no store, no model. amika-watch-bridge's meaning_model.rank is the same.
public enum MeaningRank {
    public struct Hit: Sendable, Equatable {
        public let key: String
        public let closeness: Float
        public init(key: String, closeness: Float) { (self.key, self.closeness) = (key, closeness) }
    }

    public struct Row: Sendable {
        public let key: String
        public let vector: [Float]
        public init(key: String, vector: [Float]) { (self.key, self.vector) = (key, vector) }
    }

    /// `floor`: only rows at least this close. `skipping`: a key left out (the row itself). A row whose vector is not
    /// the query's length, or whose closeness is not a number, is left out (a vector from another encoder never ranks).
    public static func nearest(to query: [Float], in rows: [Row], count: Int, floor: Float? = nil,
                               skipping: String? = nil) -> [Hit] {
        guard count > 0, !query.isEmpty else { return [] }
        var hits: [Hit] = []
        query.withUnsafeBufferPointer { q in
            for row in rows where row.key != skipping && row.vector.count == query.count {
                let s = row.vector.withUnsafeBufferPointer { CrisisScreenModel.dot(q.baseAddress!, $0.baseAddress!, query.count) }
                if s.isNaN { continue }
                if let floor, !(s >= floor) { continue }
                hits.append(Hit(key: row.key, closeness: s))
            }
        }
        hits.sort { $0.closeness != $1.closeness ? $0.closeness > $1.closeness : $0.key < $1.key }
        return Array(hits.prefix(count))
    }
}

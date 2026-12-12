import Foundation
import Synchronization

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

extension MeaningRank {
    /// memory-see's call ("the rows near this text, with how close, at most N"; MemoryNearRanking on its branch) over
    /// the caller's own rows, read in place through `id` and `texts` (no copy of the rows is made): a row's closeness
    /// is its nearest text's, rows whose texts have no vector yet (`vector` nil) are left out, as are rows below
    /// `floor`; closest first, ties by id (ascending), at most `limit`. Closeness is the cosine clamped to 0...1.
    public static func near<Rows: Sequence>(to query: [Float], among rows: Rows, id: (Rows.Element) -> String,
                                            texts: (Rows.Element) -> [String], vector: (String) -> [Float]?,
                                            limit: Int, floor: Float) -> [(id: String, closeness: Double)] {
        guard limit > 0, !query.isEmpty else { return [] }
        var hits: [(id: String, closeness: Float)] = []
        query.withUnsafeBufferPointer { q in
            for row in rows {
                var best: Float?
                for text in texts(row) {
                    guard let v = vector(text), v.count == query.count else { continue }
                    let s = v.withUnsafeBufferPointer { CrisisScreenModel.dot(q.baseAddress!, $0.baseAddress!, query.count) }
                    if !s.isNaN, s > (best ?? -.infinity) { best = s }
                }
                if let best, best >= floor { hits.append((id(row), best)) }
            }
        }
        hits.sort { $0.closeness != $1.closeness ? $0.closeness > $1.closeness : $0.id < $1.id }
        return hits.prefix(limit).map { ($0.id, Double(min(max($0.closeness, 0), 1))) }
    }
}

/// A ranker by meaning for memory-see's sheet ("may say it too"): the encoder, plus the vectors of the texts it has
/// read so far, in memory (`seed` brings back what the store kept; `fill`'s `save` hands new ones to it). `fill` reads
/// texts in the background, in small batches, giving way to every screening and turn, and stops in Low Power Mode; `near` reads only the query text now (one text, about 50 ms
/// on the Linux CI machine) and ranks the rows whose texts have vectors. Its lock is its own: the crisis screen never
/// takes it. It only ranks and offers; nothing is removed by closeness (D-451).
///
/// Once memory-see's seam is on the lead, it stands behind it with no adapter that copies rows:
///     extension MeaningNear: MemoryNearRanking {
///         public func near(_ text: String, among rows: [MemoryNearRow], limit: Int) -> [MemoryNearHit] {
///             near(text, among: rows, id: \.id, texts: \.texts, limit: limit).map { MemoryNearHit(id: $0.id, closeness: $0.closeness) }
///         }
///     }
public final class MeaningNear: Sendable {
    /// Set 2's floor table (docs/MEANING.md): at 0.65, 71 of 80 same-fact rows and about 4 other rows an anchor; the
    /// lead may pick another row of that table.
    public static let defaultFloor: Float = 0.65
    public let encoder: MeaningEncoder
    public let floor: Float
    private let held = Mutex<[String: [Float]]>([:])

    public init(encoder: MeaningEncoder, floor: Float = MeaningNear.defaultFloor) {
        (self.encoder, self.floor) = (encoder, floor)
    }

    /// The vector for `text` if it was read.
    public func vector(_ text: String) -> [Float]? {
        held.withLock { $0[text] }
    }

    /// Vectors kept from before (the store's `facts.vec`, read at launch): a text kept is never read again.
    public func seed(_ vectors: [String: [Float]]) {
        let fits = vectors.filter { $0.value.count == encoder.dimension }
        held.withLock { $0.merge(fits) { mine, _ in mine } }
    }

    /// Whether Low Power Mode is on (iOS and macOS); never on Linux.
    public static let lowPower: @Sendable () -> Bool = {
        #if canImport(Darwin)
        return ProcessInfo.processInfo.isLowPowerModeEnabled
        #else
        return false
        #endif
    }

    /// Reads the texts not yet read, `batch` at a time (MeaningEncoder.vectors: off the caller's actor, one window at a
    /// time, giving way to every screening and turn, cancellable). After each batch its vectors are kept and handed to
    /// `save` (the store writes them to `facts.vec`, so a row is read once across launches). Before each batch it
    /// stops while `paused` says so (Low Power Mode by default): the app calls `fill` again when power is back.
    /// Returns how many texts it read.
    @discardableResult
    public func fill(_ texts: [String], batch: Int = 8, paused: @Sendable () -> Bool = MeaningNear.lowPower,
                     save: @Sendable ([(text: String, vector: [Float])]) -> Void = { _ in }) async throws -> Int {
        let wanted = Array(Set(texts.filter { vector($0) == nil })).sorted()
        var done = 0
        var at = 0
        while at < wanted.count {
            try Task.checkCancellation()
            if paused() { break }
            let part = Array(wanted[at..<min(at + max(batch, 1), wanted.count)])
            let got = try await encoder.vectors(part)
            let pairs = zip(part, got).map { (text: $0, vector: $1) }
            held.withLock { for p in pairs { $0[p.text] = p.vector } }
            save(pairs)
            done += part.count
            at += part.count
        }
        return done
    }

    /// Drops every vector (Delete All).
    public func forgetAll() {
        held.withLock { $0 = [:] }
    }

    /// The rows nearest `text` (MeaningRank.near), the query read now if it was not read before.
    public func near<Rows: Sequence>(_ text: String, among rows: Rows, id: (Rows.Element) -> String,
                                     texts: (Rows.Element) -> [String], limit: Int) -> [(id: String, closeness: Double)] {
        let query = vector(text) ?? encoder.vector(text)
        return MeaningRank.near(to: query, among: rows, id: id, texts: texts, vector: { self.vector($0) },
                                limit: limit, floor: floor)
    }
}

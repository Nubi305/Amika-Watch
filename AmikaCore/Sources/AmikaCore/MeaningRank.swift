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
///         public func near(_ text: String, among rows: [MemoryNearRow], limit: Int) async throws -> [MemoryNearHit] {
///             try await near(text, among: rows, id: \.id, texts: \.texts, limit: limit).map { MemoryNearHit(id: $0.id, closeness: $0.closeness) }
///         }
///     }
public final class MeaningNear: Sendable {
    /// Set 2's floor table (docs/MEANING.md): at 0.65, 71 of 80 same-fact rows and about 4 other rows an anchor; the
    /// lead may pick another row of that table.
    public static let defaultFloor: Float = 0.65
    public let encoder: MeaningEncoder
    public let floor: Float
    /// The vectors read, and how many Delete Alls there have been (a fill started before one keeps nothing).
    private struct Held: Sendable { var vectors: [String: [Float]] = [:]; var generation = 0 }
    private let held = Mutex(Held())

    public init(encoder: MeaningEncoder, floor: Float = MeaningNear.defaultFloor) {
        (self.encoder, self.floor) = (encoder, floor)
    }

    /// The vector for `text` if it was read.
    public func vector(_ text: String) -> [Float]? {
        held.withLock { $0.vectors[text] }
    }

    /// Vectors kept from before (the store's `facts.vec`, read at launch): a text kept is never read again.
    public func seed(_ vectors: [String: [Float]]) {
        let fits = vectors.filter { $0.value.count == encoder.dimension }
        held.withLock { $0.vectors.merge(fits) { mine, _ in mine } }
    }

    /// Whether Low Power Mode is on (iOS and macOS); never on Linux.
    public static let lowPower: @Sendable () -> Bool = {
        #if canImport(Darwin)
        return ProcessInfo.processInfo.isLowPowerModeEnabled
        #else
        return false
        #endif
    }

    /// Reads the texts not yet read, `batch` at a time (MeaningEncoder.vectors: off the caller's actor at utility
    /// priority, one window at a time, giving way to every screening and turn, cancellable). After each batch its
    /// vectors are kept and handed to `save` (the store writes them to `facts.vec`, so a row is read once across
    /// launches). Before each batch it stops while `paused` says so (Low Power Mode by default): the app calls `fill`
    /// again when power is back. A Delete All (`forgetAll`) during a fill: the batch being read is dropped, nothing
    /// more is kept or saved, and the fill ends. Returns how many texts it kept.
    @discardableResult
    public func fill(_ texts: [String], batch: Int = 8, paused: @Sendable () -> Bool = MeaningNear.lowPower,
                     save: @Sendable ([(text: String, vector: [Float])]) -> Void = { _ in }) async throws -> Int {
        let generation = held.withLock { $0.generation }
        let wanted = Array(Set(texts.filter { vector($0) == nil })).sorted()
        var done = 0
        var at = 0
        while at < wanted.count {
            try Task.checkCancellation()
            if paused() { break }
            let part = Array(wanted[at..<min(at + max(batch, 1), wanted.count)])
            let encoder = self.encoder
            let got = try await withThrowingTaskGroup(of: [[Float]].self) { group in
                group.addTask(priority: .utility) { try await encoder.vectors(part) }
                return try await group.next() ?? []
            }
            let pairs = zip(part, got).map { (text: $0, vector: $1) }
            let kept = held.withLock { state -> Bool in
                guard state.generation == generation else { return false }
                for p in pairs { state.vectors[p.text] = p.vector }
                return true
            }
            guard kept else { break }
            // Outside the lock (`save` may read this object). A Delete All landing between the two finds the store's
            // rows gone: its write is `UPDATE facts SET vec = ? WHERE key = ? AND text = ?`, so nothing is written.
            save(pairs)
            done += part.count
            at += part.count
        }
        return done
    }

    /// The vector for `text`: the one read before, or the query read now (MeaningEncoder.query, off the caller's actor).
    public func queryVector(_ text: String, wait: Duration = .milliseconds(200)) async throws -> [Float] {
        if let known = vector(text) { return known }
        return try await encoder.query(text, wait: wait)
    }

    /// Drops every vector (Delete All); a fill under way keeps nothing more.
    public func forgetAll() {
        held.withLock { $0 = Held(vectors: [:], generation: $0.generation + 1) }
    }

    /// The rows nearest `text` (MeaningRank.near), the query read now if it was not read before: through the gate
    /// (`MeaningEncoder.query`: it waits while a screening or turn runs, at most `queryWait`, then reads anyway).
    /// Async (68-6): the query is read off the caller's actor. Throws CancellationError when cancelled.
    public func near<Rows: Sequence>(_ text: String, among rows: Rows, id: (Rows.Element) -> String,
                                     texts: (Rows.Element) -> [String], limit: Int) async throws -> [(id: String, closeness: Double)] {
        let query = try await queryVector(text)
        return MeaningRank.near(to: query, among: rows, id: id, texts: texts, vector: { self.vector($0) },
                                limit: limit, floor: floor)
    }
}

/// The app's one `MeaningNear`, following the crisis screen: rebuilt whenever the screen's loaded model or its gate is
/// replaced (a new screen file, a reload after a failed check), so meaning never reads with a stale model or on a gate
/// the screen no longer marks (crisis-reach's check, docs/MEANING.md). The app asks for it with the screen's
/// `loadedModel` and `gate`; nil when no model is loaded or the encoder cannot be built, and the sheet keeps word
/// ranking. A rebuilt one starts with no vectors: the app seeds it again from the store's `facts.vec`.
public final class MeaningFollowsScreen: Sendable {
    public typealias Build = @Sendable (CrisisScreenModel, ScreenFirstGate) throws -> MeaningEncoder
    private struct Built: @unchecked Sendable {
        var model: CrisisScreenModel?
        var gate: ScreenFirstGate?
        var near: MeaningNear?
    }
    private let build: Build
    private let floor: Float
    private let built = Mutex(Built())

    public init(floor: Float = MeaningNear.defaultFloor, build: @escaping Build) {
        (self.floor, self.build) = (floor, build)
    }

    /// The ranker for `screen` as it is now: its loaded model and its own gate, so meaning can only ever give way to the
    /// gate that screen marks. The app asks this way, never with a gate of its own.
    public func near(for screen: CrisisScreen) -> MeaningNear? {
        near(model: screen.loadedModel, gate: screen.gate)
    }

    /// The ranker for this model and gate: the one already built if neither was replaced, else a new one (or nil).
    public func near(model: CrisisScreenModel?, gate: ScreenFirstGate) -> MeaningNear? {
        built.withLock { b in
            guard let model else {
                b = Built()
                return nil
            }
            if b.model === model, b.gate === gate { return b.near }
            let encoder = try? build(model, gate)
            b = Built(model: model, gate: gate, near: encoder.map { MeaningNear(encoder: $0, floor: floor) })
            return b.near
        }
    }
}

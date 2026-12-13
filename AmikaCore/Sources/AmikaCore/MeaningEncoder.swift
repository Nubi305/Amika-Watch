import Foundation
import Synchronization

// Meaning vectors for memory rows on the iPhone (phone-meaning brief, docs/MEANING.md): one unit vector a text, so two
// rows that state the same fact in other words sit close ("Alarm goes at half five" / "gets up at 5:30").
//
// The encoder is the crisis screen's own (BAAI/bge-small-en-v1.5, MIT), read WITHOUT the crisis adapter: the screen's
// file holds the weights with the adapter merged in, and the meaning factors file (tools/export_meaning_factors.py,
// about 2.7 MB) holds that adapter's low-rank factors with -scale folded in, so each adapted matrix reads
// x W^T + (x A^T) B^T and gets the base back (cosine to the base at least 0.9999: amika-watch-bridge's MeaningModel is
// the same arithmetic). Every array of the screen's model is shared, not copied: only the factors are added.
//
// A text is read as the screen reads it (CrisisScreenTokenizer.screenWindows: `prepare`, whole when it fits, else the
// screen's half-overlapping windows, at most 8); each window's vector is the mean of its token vectors, a text in
// several windows the plain mean of its windows' vectors, scaled to length 1. CPU only; nothing is stored, logged or
// sent.
//
// The screen and her turns go first, and never wait for this: a crisis read shares no lock, queue or mutable state
// with meaning work. The two only read the same weight arrays (never written after load). The screen's hook marks a screening on
// a ScreenFirstGate (one atomic add, no lock); `vectors` starts a window only while no screening or turn is marked, and a
// window already running stops at its next layer (about 1/12 of a window) when one is, and is read again later.

/// Orders the crisis screen, her turns and background meaning work on the CPU they share, with no lock: a screening
/// or a Talk or Text turn adds itself to an atomic count for as long as it runs; background work looks at the counts
/// and gives way. Neither a screening nor a turn ever waits on anything here.
public final class ScreenFirstGate: Sendable {
    private let screens = Atomic<Int>(0)
    private let turns = Atomic<Int>(0)

    public init() {}

    /// A crisis read (or anything that must not wait behind background work): runs `body` at once, on the caller's
    /// thread, marked as a screening while it runs.
    public func screen<T>(_ body: () throws -> T) rethrows -> T {
        screens.add(1, ordering: .sequentiallyConsistent)
        defer { screens.subtract(1, ordering: .sequentiallyConsistent) }
        return try body()
    }

    /// A Talk or Text turn, from his message to her last sound: marked as a turn while `body` runs.
    public func turn<T>(_ body: () async throws -> T) async rethrows -> T {
        let hold = beginTurn()
        defer { hold.end() }
        return try await body()
    }

    /// A turn marked by hand, for a turn that does not fit one closure: `end()` once it is over (a second `end()`
    /// does nothing; a hold dropped without `end()` ends then).
    public func beginTurn() -> TurnHold {
        turns.add(1, ordering: .sequentiallyConsistent)
        return TurnHold(self)
    }

    public final class TurnHold: Sendable {
        private let gate: ScreenFirstGate
        private let ended = Atomic<Bool>(false)
        fileprivate init(_ gate: ScreenFirstGate) { self.gate = gate }
        public func end() {
            if !ended.exchange(true, ordering: .sequentiallyConsistent) {
                gate.turns.subtract(1, ordering: .sequentiallyConsistent)
            }
        }
        deinit { end() }
    }

    /// Whether a screening is running.
    public var screening: Bool { screens.load(ordering: .sequentiallyConsistent) > 0 }

    /// Whether a turn is running.
    public var inTurn: Bool { turns.load(ordering: .sequentiallyConsistent) > 0 }

    /// Whether background work must give way now (a screening or a turn).
    public var busy: Bool { screening || inTurn }

    /// One background step, only when no screening or turn is running; `body` gets a check to give way mid-step (it
    /// returns nil to give way). nil when it did not run or gave way.
    func step<T>(_ body: (_ giveWay: () -> Bool) -> T?) -> T? {
        guard !busy else { return nil }
        return body { self.busy }
    }
}

public final class MeaningEncoder: @unchecked Sendable {
    /// The shipped factors (tools/export_meaning_factors.py on the adapter in git, 3ad3fbaa…), built in CI and pinned.
    public static let sha256 = "377cdf72e25745b52754ca1651b4163bba71b7bc2751a804759effff50674b0f"
    public static let fileName = "meaning-factors-3ad3fbaa-fp16.bin"
    public static let byteCount = 2_669_440
    static let magic: [UInt8] = Array("AMKMF1".utf8) + [0, 0]

    public enum LoadError: Error, Equatable {
        case missing
        /// There, but not the pinned file, not for this screen file's adapter, or not the screen model's shape.
        case bad(String)
    }

    /// The screen's model, whose arrays this reads.
    let model: CrisisScreenModel
    /// The screen's layers with the factors added (`Linear.low`): the same weight arrays, not copies.
    let layers: [CrisisScreenModel.Layer]
    /// The gate the screen must share for "the screen goes first" (CrisisScreen's hook; docs/MEANING.md).
    public let gate: ScreenFirstGate
    /// The vectors' length (384 for the shipped file).
    public var dimension: Int { model.hidden }

    /// `model` read from `screenFile` (CrisisScreenModel.load); `factors` the pinned meaning factors for the adapter that
    /// file merged. Reads only the screen file's header (to pair the two) and the factors. `gate` is the crisis screen's own
    /// (`CrisisScreen.gate`): there is no default, so meaning can never run on a gate the screen does not mark.
    public convenience init(model: CrisisScreenModel, screenFile: URL, factors: URL,
                            expectedSHA256: String = MeaningEncoder.sha256, gate: ScreenFirstGate) throws {
        guard FileManager.default.fileExists(atPath: factors.path) else { throw LoadError.missing }
        let data: Data
        do { data = try Data(contentsOf: factors) } catch { throw LoadError.missing }
        guard CrisisScreenSHA256.hex(data) == expectedSHA256 else { throw LoadError.bad("sha256") }
        try self.init(model: model, screenAdapterSHA256: try Self.adapterSHA256(ofScreenFile: screenFile),
                      factors: data, gate: gate)
    }

    /// Parses the factors (no pin check: the public init does that first).
    init(model: CrisisScreenModel, screenAdapterSHA256: String, factors bytes: Data, gate: ScreenFirstGate) throws {
        let data = bytes.startIndex == 0 ? bytes : Data(bytes)
        guard data.count > 16, Array(data[0..<8]) == Self.magic else { throw LoadError.bad("format") }
        var size = 0
        for i in 0..<8 { size |= Int(data[8 + i]) << (8 * i) }
        guard size > 0, 16 + size <= data.count,
              let header = try? JSONDecoder().decode(FactorsHeader.self, from: Data(data[16..<(16 + size)])),
              header.format == 1, header.kind == "meaning-factors" else { throw LoadError.bad("header") }
        guard header.adapter_sha256 == screenAdapterSHA256 else { throw LoadError.bad("adapter") }
        let c = header.config
        guard c.hidden == model.hidden, c.intermediate == model.intermediate, c.layers == model.layers.count,
              header.rank > 0, model.layers.allSatisfy({ $0.qkv.low.isEmpty && $0.out.low.isEmpty && $0.ff1.low.isEmpty
                  && $0.ff2.low.isEmpty }) else { throw LoadError.bad("config") }
        let start = 16 + size + ((64 - (16 + size) % 64) % 64)
        var table: [String: FactorsHeader.Tensor] = [:]
        for t in header.tensors { table[t.name] = t }

        func f16(_ name: String, _ rows: Int, _ cols: Int) throws -> [Float] {
            guard let t = table[name], t.dtype == "f16", t.shape == [rows, cols], t.offset >= 0 else { throw LoadError.bad(name) }
            let begin = start + t.offset, count = rows * cols
            guard begin + 2 * count <= data.count else { throw LoadError.bad(name) }
            var out = [Float](repeating: 0, count: count)
            data.withUnsafeBytes { src in
                for i in 0..<count {
                    out[i] = CrisisScreenModel.half(src.loadUnaligned(fromByteOffset: begin + 2 * i, as: UInt16.self).littleEndian)
                }
            }
            return out
        }
        func low(_ name: String, rows: Int, cols: Int, offset: Int = 0) throws -> CrisisScreenModel.LowRank {
            let k = header.rank
            return CrisisScreenModel.LowRank(a: try f16(name + ".weight.A", k, cols), b: try f16(name + ".weight.B", rows, k),
                                             k: k, rows: rows, offset: offset)
        }
        var layers = model.layers
        for i in layers.indices {
            let p = "encoder.layer.\(i)."
            layers[i].qkv.low = [try low(p + "attention.self.query", rows: c.hidden, cols: c.hidden),
                                 try low(p + "attention.self.key", rows: c.hidden, cols: c.hidden, offset: c.hidden),
                                 try low(p + "attention.self.value", rows: c.hidden, cols: c.hidden, offset: 2 * c.hidden)]
            layers[i].out.low = [try low(p + "attention.output.dense", rows: c.hidden, cols: c.hidden)]
            layers[i].ff1.low = [try low(p + "intermediate.dense", rows: c.intermediate, cols: c.hidden)]
            layers[i].ff2.low = [try low(p + "output.dense", rows: c.hidden, cols: c.intermediate)]
        }
        (self.model, self.layers, self.gate) = (model, layers, gate)
    }

    /// Tests: the screen's own layers, no factors (the vectors must then be the screen's own pooled vectors).
    init(unadapted model: CrisisScreenModel, gate: ScreenFirstGate) {
        (self.model, self.layers, self.gate) = (model, model.layers, gate)
    }

    struct FactorsHeader: Decodable {
        struct Config: Decodable { var hidden, layers, intermediate: Int }
        struct Tensor: Decodable { var name, dtype: String; var shape: [Int]; var offset: Int }
        var format: Int
        var kind: String
        var adapter_sha256: String
        var rank: Int
        var config: Config
        var tensors: [Tensor]
    }

    /// The adapter a screen file merged (its header's adapter_sha256), from the file's first bytes only.
    static func adapterSHA256(ofScreenFile url: URL) throws -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { throw LoadError.missing }
        defer { try? handle.close() }
        guard let head = try? handle.read(upToCount: 16), head.count == 16,
              Array(head[head.startIndex..<head.startIndex + 8]) == CrisisScreenModel.magic else { throw LoadError.bad("screen") }
        var size = 0
        for i in 0..<8 { size |= Int(head[head.startIndex + 8 + i]) << (8 * i) }
        struct About: Decodable { var adapter_sha256: String }
        guard size > 0, size < 1 << 24, let json = try? handle.read(upToCount: size), json.count == size,
              let about = try? JSONDecoder().decode(About.self, from: json) else { throw LoadError.bad("screen") }
        return about.adapter_sha256
    }

    // MARK: - Reading

    /// The windows `text` is read in: the screen's own (CrisisScreenTokenizer.screenWindows).
    func windows(_ text: String) -> [[Int32]] {
        model.tokenizer.screenWindows(text, maxTokens: model.maxTokens)
    }

    /// One text's unit vector, read now on the calling thread with no gate (tests and tools; the app uses `vectors`).
    func vector(_ text: String) -> [Float] {
        Self.unit(windows(text).map { embed($0) }, dimension)
    }

    /// One text's unit vector for a query read now (MeaningNear.near, recall's proposer): each window through the
    /// gate, waiting `pause` while a screening or turn runs, for at most `wait` in all; after that it is read anyway
    /// (the screen still never waits: the two then share the CPU). A query is one short text: a few ms. It is
    /// `@concurrent` and waits with Task.sleep, so it never runs on, or sleeps on, its caller's actor: from the main
    /// actor it compiles only with `await` and runs off it (review 68-6; there is no synchronous query). Throws
    /// CancellationError when cancelled.
    @concurrent
    public func query(_ text: String, wait: Duration = .milliseconds(200), pause: Duration = .milliseconds(2)) async throws -> [Float] {
        let clock = ContinuousClock()
        let deadline = clock.now + wait
        var read: [[Float]] = []
        for ids in windows(text) {
            while true {
                try Task.checkCancellation()
                // A cancelled query stops at the window's next layer too (her turn's timer won: it waits no longer).
                if let v = gate.step({ giveWay in embed(ids, giveWay: { giveWay() || Task.isCancelled }) }) { read.append(v); break }
                if clock.now >= deadline { read.append(embed(ids)); break }
                try await Task.sleep(for: pause)
            }
            await Task.yield()  // as `vectors`: never holds a shared pool thread past one window
        }
        return Self.unit(read, dimension)
    }

    /// One unit vector a text, in order. Off the caller's actor; one window at a time, each only when no screening or
    /// turn is running (`gate`), pausing `pause` while one is; a window one starts during is dropped at its next layer
    /// and read again. It yields after each window, so a long call never keeps the tasks beside it from a thread (one
    /// pool thread was all core-mac had left in Compile 49059212581). Throws CancellationError when cancelled; nothing
    /// is kept of a cancelled call.
    @concurrent
    public func vectors(_ texts: [String], pause: Duration = .milliseconds(2)) async throws -> [[Float]] {
        var out: [[Float]] = []
        out.reserveCapacity(texts.count)
        for text in texts {
            var read: [[Float]] = []
            for ids in windows(text) {
                while true {
                    try Task.checkCancellation()
                    if let v = gate.step({ giveWay in embed(ids, giveWay: giveWay) }) {
                        read.append(v)
                        await Task.yield()  // never holds a shared pool thread past one window (a core-mac stall)
                        break
                    }
                    try await Task.sleep(for: pause)
                }
            }
            out.append(Self.unit(read, dimension))
        }
        try Task.checkCancellation()
        return out
    }

    /// The plain mean of the windows' vectors, scaled to length 1 (all zeros stays zeros).
    static func unit(_ windows: [[Float]], _ dimension: Int) -> [Float] {
        var mean = [Float](repeating: 0, count: dimension)
        for v in windows { for c in 0..<dimension { mean[c] += v[c] } }
        let n = Float(max(windows.count, 1))
        var norm: Float = 0
        for c in 0..<dimension { mean[c] /= n; norm += mean[c] * mean[c] }
        norm = norm.squareRoot()
        return norm > 0 ? mean.map { $0 / norm } : mean
    }

    /// The mean of the token vectors for `ids`: CrisisScreenModel.embed's arithmetic on `layers` (the screen's arrays
    /// with the factors added). With no factors it is the screen's own (MeaningEncoderTests checks it bit for bit).
    /// nil when `giveWay` says so (checked before each of a layer's four steps: attention, its output, the two feed
    /// forward halves; a screening or turn started): nothing is kept of the window.
    func embed(_ ids: [Int32]) -> [Float] { embed(ids, giveWay: { false }) ?? [] }

    func embed(_ ids: [Int32], giveWay: () -> Bool) -> [Float]? {
        let m = model
        let n = ids.count, h = m.hidden, heads = m.heads, dh = h / heads
        var x = [Float](repeating: 0, count: n * h)
        for (t, id) in ids.enumerated() {
            m.word.row(Int(id), into: &x, at: t * h)
            for c in 0..<h { x[t * h + c] += m.position[t * h + c] + m.type0[c] }
        }
        CrisisScreenModel.layerNorm(&x, n, h, m.lnW, m.lnB, m.eps)
        let scaleQK = 1 / Float(dh).squareRoot()
        var qkv = [Float](), att = [Float](repeating: 0, count: n * h), y = [Float](), ff = [Float]()
        var scores = [Float](repeating: 0, count: n)
        for layer in layers {
            if giveWay() { return nil }
            CrisisScreenModel.linear(x, n, layer.qkv, into: &qkv)
            for head in 0..<heads {
                let qo = head * dh, ko = h + head * dh, vo = 2 * h + head * dh
                for i in 0..<n {
                    var top = -Float.infinity
                    for j in 0..<n {
                        var s: Float = 0
                        for d in 0..<dh { s += qkv[i * 3 * h + qo + d] * qkv[j * 3 * h + ko + d] }
                        scores[j] = s * scaleQK
                        top = max(top, scores[j])
                    }
                    var sum: Float = 0
                    for j in 0..<n { scores[j] = expf(scores[j] - top); sum += scores[j] }
                    for d in 0..<dh {
                        var acc: Float = 0
                        for j in 0..<n { acc += scores[j] * qkv[j * 3 * h + vo + d] }
                        att[i * h + qo + d] = acc / sum
                    }
                }
            }
            if giveWay() { return nil }
            CrisisScreenModel.linear(att, n, layer.out, into: &y)
            for i in 0..<(n * h) { y[i] += x[i] }
            CrisisScreenModel.layerNorm(&y, n, h, layer.ln1W, layer.ln1B, m.eps)
            x = y
            if giveWay() { return nil }
            CrisisScreenModel.linear(x, n, layer.ff1, into: &ff)
            for i in ff.indices { let v = ff[i]; ff[i] = 0.5 * v * (1 + erff(v * 0.70710678118654752)) }
            if giveWay() { return nil }
            CrisisScreenModel.linear(ff, n, layer.ff2, into: &y)
            for i in 0..<(n * h) { y[i] += x[i] }
            CrisisScreenModel.layerNorm(&y, n, h, layer.ln2W, layer.ln2B, m.eps)
            x = y
        }
        var mean = [Float](repeating: 0, count: h)
        for t in 0..<n { for c in 0..<h { mean[c] += x[t * h + c] } }
        return mean.map { $0 / Float(n) }
    }
}

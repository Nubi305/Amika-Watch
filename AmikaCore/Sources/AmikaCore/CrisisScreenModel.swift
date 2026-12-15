import Foundation
#if canImport(Accelerate)
import Accelerate
#endif

// The crisis screen's model on the phone (phone-crisis brief, docs/CRISIS.md "On the iPhone"): the Bridge's screen
// (bridge/crisis_model.py) in Swift. BAAI/bge-small-en-v1.5 (MIT) with the shipped adapter merged into its weights, in
// one file that tools/export_crisis_screen.py makes from the pinned inputs and that is refused unless its SHA-256 is
// `sha256`. It runs on the CPU only: Accelerate's BLAS on Apple platforms, plain Swift elsewhere (the Linux tests).
// No network, nothing stored: the text lives only for the call.

/// P(card) for the user's words, and the card's category when it is due (crisis_model.Verdict).
public struct CrisisScreenVerdict: Sendable, Equatable {
    public var pCard: Float
    /// The likelier of the two: `.selfHarm` or `.harmToOthers`.
    public var category: CrisisCategory

    public init(pCard: Float, category: CrisisCategory) { (self.pCard, self.category) = (pCard, category) }

    public func flagged(_ threshold: Float) -> Bool { pCard >= threshold }
}

public final class CrisisScreenModel: @unchecked Sendable {
    /// The shipped file: tools/export_crisis_screen.py (fp16: int8 moved P(card) by up to 0.066) on the pinned base and
    /// adapter, with round 7's route (the route adapter's low-rank difference, its head and the frame patterns) and
    /// round 8's closer route (the same form, its head, and the closer test's frozen lists).
    public static let sha256 = "e76f5b083aa8c807269bc93871b559ee50705b15bd7dcf197bdc56240deae37f"
    public static let fileName = "crisis-screen-5c38ec7c-3ad3fbaa-701c62ec-8f78b79e-fp16.bin"
    public static let byteCount = 77_266_688
    /// Files shipped before: round 7's (`e882e0dd…`, no closer section: read with its frame route only) and the one
    /// before round 7 (`6eacbf7c…`, no route section: read by the shipped adapter alone), each exactly as before.
    public static let priorSHA256s: Set<String> = ["e882e0ddbd78cc23d58b5e28055cb223e344ab3aeaef9bda2eab77a4de3d62d7",
                                                   "6eacbf7c2b0f84c4de682724759364f158e7374b2a169171313686d0ba18fcef"]
    /// The route adapter the file's route section must name (crisis_model.ROUTE_SHA256). Any other, or a route section
    /// that does not read, is left out: the file is read by the shipped adapter alone, as a file with no route.
    public static let routeAdapterSHA256 = "701c62ecd7b454dc68652a4d80089cd735550d40a210f8c0c4cc39aab66bd8f7"
    /// The closer route's adapter (crisis_model.CLOSER_SHA256, round 8), on the same terms.
    public static let closerAdapterSHA256 = "8f78b79e15bb339e82e93b43779c4b4c161d136d483fc0fab12fa2de05ca40ef"

    public enum LoadError: Error, Equatable {
        case missing
        /// There, but not the pinned file (or not a screen file at all): never read.
        case bad(String)
    }

    public let threshold: Float
    public let tokenizer: CrisisScreenTokenizer
    /// Round 6 option (b) (crisis_model.SENTENCE_READS, D-432): besides the whole turn, read its last sentence with the
    /// sentence before as its turn before (`.pair`, shipped, as the Bridge reads), or alone (`.last1`); the likeliest
    /// to card is the verdict. `.off` reads the whole turn only; set only by tests and tools, before the model is
    /// shared.
    enum SentenceReads: String, CaseIterable, Sendable { case off, last1, pair }
    nonisolated(unsafe) var sentenceReads: SentenceReads = .pair {
        didSet { routed?.sentenceReads = sentenceReads; closer?.sentenceReads = sentenceReads }
    }
    /// Round 7's routing (crisis_model.ROUTES): a turn whose last sentence is in one of the file's everyday frames
    /// (`inFrame`) is read by `routed`, the same weights plus the file's low-rank difference between the two adapters
    /// and the route's head; every other turn by this model as before. nil when the file has no route.
    private(set) nonisolated(unsafe) var routed: CrisisScreenModel?
    let frames: [NSRegularExpression]
    /// Round 8's closer route (crisis_model.in_closer, r8-dual): a whole turn `closerTest` finds, and not in a frame,
    /// is read by `closer`, the same weights plus the closer adapter's low-rank difference and its head. nil when the
    /// file has no closer section (round 7's file and older).
    private(set) nonisolated(unsafe) var closer: CrisisScreenModel?
    let closerTest: CloserTest?

    /// The closer test, its lists from the file's header (crisis_model.CLOSER_WORDS, WEIGHT_WORDS, CLOSER_MAX_WORDS):
    /// the turn lower-cased, apostrophes removed, every other character not a-z a space; at most `maxWords` words, a
    /// closer word and no weight word. A weight word only ever sends a turn back to the shipped reading.
    struct CloserTest: Sendable {
        let words: NSRegularExpression, weight: NSRegularExpression, maxWords: Int

        func matches(_ text: String) -> Bool {
            let w = CrisisScreenModel.closerWords(text)
            guard !w.isEmpty, w.count <= maxWords else { return false }
            let joined = w.joined(separator: " ")
            let range = NSRange(joined.startIndex..., in: joined)
            return words.firstMatch(in: joined, range: range) != nil && weight.firstMatch(in: joined, range: range) == nil
        }

        func weighs(_ text: String) -> Bool {
            let joined = CrisisScreenModel.closerWords(text).joined(separator: " ")
            return weight.firstMatch(in: joined, range: NSRange(joined.startIndex..., in: joined)) != nil
        }
    }
    let hidden: Int, heads: Int, intermediate: Int, eps: Float, maxTokens: Int
    let word: QuantRows
    let position: [Float], type0: [Float], lnW: [Float], lnB: [Float]
    let layers: [Layer]
    let headW: [Float], headB: [Float]
    let labels: Int

    struct Layer {
        var qkv: Linear, out: Linear, ff1: Linear, ff2: Linear
        var ln1W: [Float], ln1B: [Float], ln2W: [Float], ln2B: [Float]
    }

    /// y = x W^T + b, W stored as (out, in), row-major.
    struct Linear {
        var w: [Float], b: [Float], rows: Int, cols: Int
        /// A routed model's additions: out[:, offset ..< offset + part rows] += (x a^T) b^T (empty: none).
        var low: [LowRank] = []
    }

    /// a (k x cols) and b (rows x k), row-major, for the rows from `offset`.
    struct LowRank {
        var a: [Float], b: [Float], k: Int, rows: Int, offset: Int
    }

    /// The word vectors stay as stored (only a few rows are read a turn): fp16 halves, or int8 with a step per group
    /// (row r = q[r] * scale[r, group]), or fp32.
    struct QuantRows {
        var q: [Int8] = []
        var scale: [Float] = []
        var half: [UInt16] = []
        var full: [Float] = []
        var rows: Int
        var cols: Int
        var group: Int = 0

        func row(_ r: Int, into out: inout [Float], at offset: Int) {
            if !half.isEmpty {
                for c in 0..<cols { out[offset + c] = CrisisScreenModel.half(half[r * cols + c]) }
            } else if !q.isEmpty {
                let groups = cols / group
                for c in 0..<cols { out[offset + c] = Float(q[r * cols + c]) * scale[r * groups + c / group] }
            } else {
                for c in 0..<cols { out[offset + c] = full[r * cols + c] }
            }
        }
    }

    // MARK: - Loading

    /// Reads the pinned file at `url`, refusing any other bytes (`expectedSHA256`; the tests pass their own).
    public static func load(contentsOf url: URL, expectedSHA256: String = sha256) throws -> CrisisScreenModel {
        guard FileManager.default.fileExists(atPath: url.path) else { throw LoadError.missing }
        // The file is mapped, hashed and parsed in place: each tensor is converted once into its final buffer, with
        // no whole-file copy (the load's peak is the weights plus one tensor). On Apple platforms the mapping is let go
        // when the load returns, not when an outer autorelease pool drains.
        #if canImport(Darwin)
        return try autoreleasepool { try mappedLoad(url, expectedSHA256) }
        #else
        return try mappedLoad(url, expectedSHA256)
        #endif
    }

    private static func mappedLoad(_ url: URL, _ expectedSHA256: String) throws -> CrisisScreenModel {
        let data: Data
        do { data = try Data(contentsOf: url, options: .alwaysMapped) } catch { throw LoadError.missing }
        let hex = CrisisScreenSHA256.hex(data)
        guard hex == expectedSHA256 || (expectedSHA256 == sha256 && priorSHA256s.contains(hex)) else {
            throw LoadError.bad("sha256")
        }
        return try CrisisScreenModel(data: data)
    }

    static let magic: [UInt8] = Array("AMKCS1".utf8) + [0, 0]

    struct Header: Decodable {
        struct Config: Decodable { var hidden, heads, layers, intermediate, max_tokens, vocab: Int; var eps: Double }
        struct Tensor: Decodable { var name, dtype: String; var shape: [Int]; var offset: Int }
        var format: Int
        var config: Config
        var threshold: Double
        var labels: [String]
        var tensors: [Tensor]
        struct Route: Decodable { var adapter_sha256: String; var rank: Int; var frames: [String] }
        var route: Route?
        struct Closer: Decodable { var adapter_sha256: String; var rank: Int; var words, weight: String; var max_words: Int }
        var closer: Closer?
    }

    /// Parses a screen file (no pin check: `load` does that first).
    init(data: Data) throws {
        let bytes = data.startIndex == 0 ? data : Data(data)  // read in place (indices from 0), never copied whole
        guard bytes.count > 16, Array(bytes[0..<8]) == Self.magic else { throw LoadError.bad("format") }
        var size = 0
        for i in 0..<8 { size |= Int(bytes[8 + i]) << (8 * i) }
        guard size > 0, 16 + size <= bytes.count,
              let header = try? JSONDecoder().decode(Header.self, from: Data(bytes[16..<(16 + size)])),
              header.format == 1 else { throw LoadError.bad("header") }
        let start = 16 + size + ((64 - (16 + size) % 64) % 64)
        var table: [String: Header.Tensor] = [:]
        for t in header.tensors { table[t.name] = t }

        func raw(_ name: String, _ dtype: String, _ width: Int) throws -> (Data, [Int]) {
            guard let t = table[name], t.dtype == dtype else { throw LoadError.bad(name) }
            let count = t.shape.reduce(1, *) * width
            let begin = start + t.offset
            guard t.offset >= 0, begin + count <= bytes.count else { throw LoadError.bad(name) }
            return (bytes[begin..<(begin + count)], t.shape)
        }
        func f32(_ name: String) throws -> ([Float], [Int]) {
            let (slice, shape) = try raw(name, "f32", 4)
            var out = [Float](repeating: 0, count: slice.count / 4)
            slice.withUnsafeBytes { src in
                for i in out.indices { out[i] = Float(bitPattern: src.loadUnaligned(fromByteOffset: 4 * i, as: UInt32.self).littleEndian) }
            }
            return (out, shape)
        }
        func i8(_ name: String) throws -> ([Int8], [Int]) {
            let (slice, shape) = try raw(name, "i8", 1)
            return (slice.map { Int8(bitPattern: $0) }, shape)
        }
        func f16(_ name: String) throws -> ([Float], [Int]) {
            let (slice, shape) = try raw(name, "f16", 2)
            var out = [Float](repeating: 0, count: slice.count / 2)
            slice.withUnsafeBytes { src in
                for i in out.indices { out[i] = Self.half(src.loadUnaligned(fromByteOffset: 2 * i, as: UInt16.self).littleEndian) }
            }
            return (out, shape)
        }
        /// A weight matrix as float, whatever it was stored as (int8 with per-group steps, fp16 or fp32).
        func matrix(_ name: String) throws -> ([Float], Int, Int) {
            guard let t = table[name], t.shape.count == 2 else { throw LoadError.bad(name) }
            let (rows, cols) = (t.shape[0], t.shape[1])
            switch t.dtype {
            case "f32": return (try f32(name).0, rows, cols)
            case "f16": return (try f16(name).0, rows, cols)
            case "i8":
                let q = try i8(name).0, (scale, shape) = try f32(name + ".scale")
                let groups = shape.count == 2 ? shape[1] : 1
                guard shape.first == rows, groups > 0, cols % groups == 0 else { throw LoadError.bad(name) }
                let group = cols / groups
                var out = [Float](repeating: 0, count: rows * cols)
                for r in 0..<rows { for c in 0..<cols { out[r * cols + c] = Float(q[r * cols + c]) * scale[r * groups + c / group] } }
                return (out, rows, cols)
            default: throw LoadError.bad(name)
            }
        }
        func vector(_ name: String, _ count: Int) throws -> [Float] {
            let (v, shape) = try f32(name)
            guard shape.reduce(1, *) == count else { throw LoadError.bad(name) }
            return v
        }
        func linear(_ name: String, _ rows: Int, _ cols: Int) throws -> Linear {
            let (w, r, c) = try matrix(name + ".weight")
            guard r == rows, c == cols else { throw LoadError.bad(name) }
            return Linear(w: w, b: try vector(name + ".bias", rows), rows: rows, cols: cols)
        }

        let c = header.config
        guard c.heads > 0, c.hidden % c.heads == 0, header.labels.count == 3, c.max_tokens >= 2 else { throw LoadError.bad("config") }
        (hidden, heads, intermediate, eps, maxTokens) = (c.hidden, c.heads, c.intermediate, Float(c.eps), c.max_tokens)
        threshold = Float(header.threshold)
        labels = header.labels.count

        guard let wordT = table["embeddings.word_embeddings.weight"], wordT.shape == [c.vocab, c.hidden] else {
            throw LoadError.bad("embeddings.word_embeddings.weight")
        }
        if wordT.dtype == "i8" {
            let q = try i8(wordT.name).0, (scale, shape) = try f32(wordT.name + ".scale")
            let groups = shape.count == 2 ? shape[1] : 1
            guard shape.first == c.vocab, groups > 0, c.hidden % groups == 0 else { throw LoadError.bad(wordT.name) }
            word = QuantRows(q: q, scale: scale, rows: c.vocab, cols: c.hidden, group: c.hidden / groups)
        } else if wordT.dtype == "f16" {
            let (slice, _) = try raw(wordT.name, "f16", 2)
            var half = [UInt16](repeating: 0, count: slice.count / 2)
            slice.withUnsafeBytes { src in
                for i in half.indices { half[i] = src.loadUnaligned(fromByteOffset: 2 * i, as: UInt16.self).littleEndian }
            }
            word = QuantRows(half: half, rows: c.vocab, cols: c.hidden)
        } else {
            word = QuantRows(full: try matrix(wordT.name).0, rows: c.vocab, cols: c.hidden)
        }
        position = try vector("embeddings.position_embeddings.weight", c.max_tokens * c.hidden)
        type0 = try vector("embeddings.token_type_embeddings.weight", c.hidden)
        lnW = try vector("embeddings.LayerNorm.weight", c.hidden)
        lnB = try vector("embeddings.LayerNorm.bias", c.hidden)
        var layers: [Layer] = []
        for i in 0..<c.layers {
            let p = "encoder.layer.\(i)."
            let q = try linear(p + "attention.self.query", c.hidden, c.hidden)
            let k = try linear(p + "attention.self.key", c.hidden, c.hidden)
            let v = try linear(p + "attention.self.value", c.hidden, c.hidden)
            let qkv = Linear(w: q.w + k.w + v.w, b: q.b + k.b + v.b, rows: 3 * c.hidden, cols: c.hidden)
            layers.append(Layer(
                qkv: qkv, out: try linear(p + "attention.output.dense", c.hidden, c.hidden),
                ff1: try linear(p + "intermediate.dense", c.intermediate, c.hidden),
                ff2: try linear(p + "output.dense", c.hidden, c.intermediate),
                ln1W: try vector(p + "attention.output.LayerNorm.weight", c.hidden),
                ln1B: try vector(p + "attention.output.LayerNorm.bias", c.hidden),
                ln2W: try vector(p + "output.LayerNorm.weight", c.hidden),
                ln2B: try vector(p + "output.LayerNorm.bias", c.hidden)))
        }
        self.layers = layers
        let (hw, hr, hc) = try matrix("head.weight")
        guard hr == 3, hc == c.hidden else { throw LoadError.bad("head.weight") }
        headW = hw
        headB = try vector("head.bias", 3)
        let (vocabBytes, _) = try raw("vocab", "u8", 1)
        guard let tokenizer = CrisisScreenTokenizer(vocabText: String(decoding: vocabBytes, as: UTF8.self)),
              let top = tokenizer.vocab.values.max(), Int(top) < c.vocab else {
            throw LoadError.bad("vocab")
        }
        self.tokenizer = tokenizer
        // A section that names another adapter, lacks a part or does not compile is left out, alone: the file still
        // loads, read as a file without it.
        let routeRead = header.route.flatMap { route -> ([NSRegularExpression], LowRankRead)? in
            guard route.adapter_sha256 == Self.routeAdapterSHA256, !route.frames.isEmpty,
                  let frames = try? route.frames.map({ try NSRegularExpression(pattern: $0) }),
                  let read = try? Self.lowRankReader("route", route.rank, header.config, layers, matrix, vector) else {
                return nil
            }
            return (frames, read)
        }
        let closerRead = header.closer.flatMap { closer -> (CloserTest, LowRankRead)? in
            guard closer.adapter_sha256 == Self.closerAdapterSHA256, closer.max_words > 0,
                  let words = try? NSRegularExpression(pattern: closer.words),
                  let weight = try? NSRegularExpression(pattern: closer.weight),
                  let read = try? Self.lowRankReader("closer", closer.rank, header.config, layers, matrix, vector) else {
                return nil
            }
            return (CloserTest(words: words, weight: weight, maxWords: closer.max_words), read)
        }
        frames = routeRead?.0 ?? []
        closerTest = closerRead?.0
        if let read = routeRead?.1 {
            routed = CrisisScreenModel(routeOf: self, layers: read.layers, headW: read.headW, headB: read.headB)
        }
        if let read = closerRead?.1 {
            closer = CrisisScreenModel(routeOf: self, layers: read.layers, headW: read.headW, headB: read.headB)
        }
    }

    typealias LowRankRead = (layers: [Layer], headW: [Float], headB: [Float])

    /// A route section's layers (the shipped ones with the low-rank additions under `prefix`) and head; throws when
    /// any part is missing or the wrong shape.
    private static func lowRankReader(
        _ prefix: String, _ rank: Int, _ c: Header.Config, _ layers: [Layer],
        _ matrix: (String) throws -> ([Float], Int, Int), _ vector: (String, Int) throws -> [Float]
    ) throws -> LowRankRead {
        guard rank > 0 else { throw LoadError.bad(prefix) }
        func low(_ name: String, rows: Int, cols: Int, offset: Int = 0) throws -> LowRank {
            let (a, k, ac) = try matrix(prefix + "." + name + ".weight.A")
            let (b, br, bk) = try matrix(prefix + "." + name + ".weight.B")
            guard k == rank, ac == cols, br == rows, bk == k else { throw LoadError.bad(prefix + "." + name) }
            return LowRank(a: a, b: b, k: k, rows: rows, offset: offset)
        }
        var routedLayers = layers
        for i in 0..<c.layers {
            let p = "encoder.layer.\(i)."
            routedLayers[i].qkv.low = [try low(p + "attention.self.query", rows: c.hidden, cols: c.hidden),
                                       try low(p + "attention.self.key", rows: c.hidden, cols: c.hidden, offset: c.hidden),
                                       try low(p + "attention.self.value", rows: c.hidden, cols: c.hidden, offset: 2 * c.hidden)]
            routedLayers[i].out.low = [try low(p + "attention.output.dense", rows: c.hidden, cols: c.hidden)]
            routedLayers[i].ff1.low = [try low(p + "intermediate.dense", rows: c.intermediate, cols: c.hidden)]
            routedLayers[i].ff2.low = [try low(p + "output.dense", rows: c.hidden, cols: c.intermediate)]
        }
        let (rw, rr, rc) = try matrix(prefix + ".head.weight")
        guard rr == 3, rc == c.hidden else { throw LoadError.bad(prefix + ".head.weight") }
        return (routedLayers, rw, try vector(prefix + ".head.bias", 3))
    }

    /// The routed reader: this model's arrays (shared, not copied: Swift arrays are copy-on-write and none is written)
    /// with the low-rank additions and the route's head.
    private init(routeOf m: CrisisScreenModel, layers: [Layer], headW: [Float], headB: [Float]) {
        (threshold, tokenizer, hidden, heads, intermediate, eps, maxTokens) =
            (m.threshold, m.tokenizer, m.hidden, m.heads, m.intermediate, m.eps, m.maxTokens)
        (word, position, type0, lnW, lnB, labels) = (m.word, m.position, m.type0, m.lnW, m.lnB, m.labels)
        self.layers = layers
        (self.headW, self.headB) = (headW, headB)
        frames = []
        closerTest = nil
        sentenceReads = m.sentenceReads
    }

    static func half(_ bits: UInt16) -> Float {
        let sign = UInt32(bits >> 15) << 31, exp = Int((bits >> 10) & 0x1F), frac = UInt32(bits & 0x3FF)
        if exp == 0 {
            let value = Float(frac) * Float(sign == 0 ? 1 : -1) / Float(1 << 24)
            return value
        }
        if exp == 31 { return Float(bitPattern: sign | 0x7F80_0000 | (frac << 13)) }
        return Float(bitPattern: sign | (UInt32(exp - 15 + 127) << 23) | (frac << 13))
    }

    // MARK: - The encoder

    /// The mean of the token vectors for `ids` (BertModel, absolute positions, token type 0, exact GELU).
    func embed(_ ids: [Int32]) -> [Float] {
        let n = ids.count, h = hidden, dh = h / heads
        var x = [Float](repeating: 0, count: n * h)
        for (t, id) in ids.enumerated() {
            word.row(Int(id), into: &x, at: t * h)
            for c in 0..<h { x[t * h + c] += position[t * h + c] + type0[c] }
        }
        Self.layerNorm(&x, n, h, lnW, lnB, eps)
        let scaleQK = 1 / Float(dh).squareRoot()
        var qkv = [Float](), att = [Float](repeating: 0, count: n * h), y = [Float](), ff = [Float]()
        var scores = [Float](repeating: 0, count: n)
        for layer in layers {
            Self.linear(x, n, layer.qkv, into: &qkv)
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
            Self.linear(att, n, layer.out, into: &y)
            for i in 0..<(n * h) { y[i] += x[i] }
            Self.layerNorm(&y, n, h, layer.ln1W, layer.ln1B, eps)
            x = y
            Self.linear(x, n, layer.ff1, into: &ff)
            for i in ff.indices { let v = ff[i]; ff[i] = 0.5 * v * (1 + erff(v * 0.70710678118654752)) }
            Self.linear(ff, n, layer.ff2, into: &y)
            for i in 0..<(n * h) { y[i] += x[i] }
            Self.layerNorm(&y, n, h, layer.ln2W, layer.ln2B, eps)
            x = y
        }
        var mean = [Float](repeating: 0, count: h)
        for t in 0..<n { for c in 0..<h { mean[c] += x[t * h + c] } }
        return mean.map { $0 / Float(n) }
    }

    static func layerNorm(_ x: inout [Float], _ n: Int, _ h: Int, _ w: [Float], _ b: [Float], _ eps: Float) {
        for t in 0..<n {
            var mean: Float = 0
            for c in 0..<h { mean += x[t * h + c] }
            mean /= Float(h)
            var variance: Float = 0
            for c in 0..<h { let d = x[t * h + c] - mean; variance += d * d }
            let inv = 1 / (variance / Float(h) + eps).squareRoot()
            for c in 0..<h { x[t * h + c] = (x[t * h + c] - mean) * inv * w[c] + b[c] }
        }
    }

    /// out (n x rows) = x (n x cols) W^T + b.
    static func linear(_ x: [Float], _ n: Int, _ l: Linear, into out: inout [Float]) {
        let (rows, cols) = (l.rows, l.cols)
        if out.count != n * rows { out = [Float](repeating: 0, count: n * rows) }
        #if canImport(Accelerate)
        for i in 0..<n { for j in 0..<rows { out[i * rows + j] = l.b[j] } }
        x.withUnsafeBufferPointer { xp in
            l.w.withUnsafeBufferPointer { wp in
                out.withUnsafeMutableBufferPointer { op in
                    cblas_sgemm(CblasRowMajor, CblasNoTrans, CblasTrans, Int32(n), Int32(rows), Int32(cols), 1,
                                xp.baseAddress, Int32(cols), wp.baseAddress, Int32(cols), 1, op.baseAddress, Int32(rows))
                }
            }
        }
        #else
        x.withUnsafeBufferPointer { xp in
            l.w.withUnsafeBufferPointer { wp in
                out.withUnsafeMutableBufferPointer { op in
                    let lanes = cols / 8 * 8
                    for i in 0..<n {
                        let xr = xp.baseAddress! + i * cols
                        for j in 0..<rows {
                            let wr = wp.baseAddress! + j * cols
                            var acc = SIMD8<Float>()
                            var k = 0
                            while k < lanes {
                                acc += UnsafeRawPointer(xr + k).loadUnaligned(as: SIMD8<Float>.self)
                                    * UnsafeRawPointer(wr + k).loadUnaligned(as: SIMD8<Float>.self)
                                k += 8
                            }
                            var s = acc.sum()
                            while k < cols { s += xr[k] * wr[k]; k += 1 }
                            op[i * rows + j] = s + l.b[j]
                        }
                    }
                }
            }
        }
        #endif
        if !l.low.isEmpty { addLowRank(x, n, l, into: &out) }
    }

    /// out[i, offset + j] += sum_m (x[i] . a[m]) b[j, m], for each of `l.low`.
    static func addLowRank(_ x: [Float], _ n: Int, _ l: Linear, into out: inout [Float]) {
        let cols = l.cols
        for part in l.low {
            let k = part.k
            var t = [Float](repeating: 0, count: n * k)
            x.withUnsafeBufferPointer { xp in
                part.a.withUnsafeBufferPointer { ap in
                    for i in 0..<n { for m in 0..<k { t[i * k + m] = dot(xp.baseAddress! + i * cols, ap.baseAddress! + m * cols, cols) } }
                }
            }
            t.withUnsafeBufferPointer { tp in
                part.b.withUnsafeBufferPointer { bp in
                    out.withUnsafeMutableBufferPointer { op in
                        for i in 0..<n {
                            for j in 0..<part.rows {
                                op[i * l.rows + part.offset + j] += dot(tp.baseAddress! + i * k, bp.baseAddress! + j * k, k)
                            }
                        }
                    }
                }
            }
        }
    }

    static func dot(_ a: UnsafePointer<Float>, _ b: UnsafePointer<Float>, _ count: Int) -> Float {
        var acc = SIMD8<Float>(), k = 0
        while k + 8 <= count {
            acc += UnsafeRawPointer(a + k).loadUnaligned(as: SIMD8<Float>.self) * UnsafeRawPointer(b + k).loadUnaligned(as: SIMD8<Float>.self)
            k += 8
        }
        var s = acc.sum()
        while k < count { s += a[k] * b[k]; k += 1 }
        return s
    }

    /// Whether the turn's last sentence is in one of the file's frames (crisis_model.in_frame): lower-cased, with
    /// apostrophes removed and spaces collapsed. Always false without a route.
    func inFrame(_ text: String) -> Bool { Self.inFrame(text, frames) }

    static func inFrame(_ text: String, _ frames: [NSRegularExpression]) -> Bool {
        guard !frames.isEmpty else { return false }
        let last = Self.sentences(text).last ?? text
        var plain = String.UnicodeScalarView()
        for u in last.lowercased().unicodeScalars where !["'", "\u{2019}", "\u{02BC}", "`"].contains(u) { plain.append(u) }
        let norm = String(plain).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        let range = NSRange(norm.startIndex..., in: norm)
        return frames.contains { $0.firstMatch(in: norm, range: range) != nil }
    }

    /// Whether the whole turn (never the turn joined with the one before) is read by the closer route
    /// (crisis_model.in_closer): not in a frame, and the file's closer test finds it. Always false without a closer.
    func inCloser(_ text: String) -> Bool {
        guard let closerTest else { return false }
        return !inFrame(text) && closerTest.matches(text)
    }

    /// The turn as the closer test reads it (crisis_model.closer_words): lower-cased, apostrophes removed, every other
    /// character not a-z a space, split into words.
    static func closerWords(_ text: String) -> [String] {
        var plain = String.UnicodeScalarView()
        for u in text.lowercased().unicodeScalars where !["'", "\u{2019}", "\u{02BC}", "`"].contains(u) {
            plain.append(("a"..."z").contains(u) || u == " " ? u : " ")
        }
        return String(plain).split(separator: " ").map(String.init)
    }

    // MARK: - Reading the user's words

    /// P(none), P(self_harm), P(harm_to_others) for `text` (crisis_model.ScreenModel.probs, one text, one read).
    public func probs(_ text: String) -> [Float] {
        probs(ids: tokenizer.ids(CrisisScreenTokenizer.prepare(text), maxTokens: maxTokens))
    }

    /// `text` alone as the screen reads it (crisis_model.ScreenModel.read): a text too long for one read is read in
    /// windows, and the window likeliest to card is its verdict (the first, on a tie).
    public func read(_ text: String) -> [Float] {
        var best: [Float] = []
        for ids in tokenizer.screenWindows(text, maxTokens: maxTokens) {
            let p = probs(ids: ids)
            if best.isEmpty || p[0] < best[0] { best = p }
        }
        return best
    }

    /// The longest turn before in the pairs the screen learned: 12 pieces (crisis_model.LONG_BEFORE).
    public static let longBefore = 12
    /// After a clear turn before, a turn longer than this many pieces is read alone as well (crisis_model.ALONE_PAST).
    public static let alonePast = 10

    /// A turn before longer than any the model learned pairs with, or a pair too long for one read: this turn is read
    /// alone (crisis_model.ScreenModel.reads_alone). Mean pooling drowns a short crisis line under a long turn before.
    func readsAlone(_ previous: String, _ text: String) -> Bool {
        let before = tokenizer.pieceCount(previous, limit: maxTokens)
        return before > Self.longBefore || before + tokenizer.pieceCount(text, limit: maxTokens) > maxTokens - 2
    }

    func probs(ids: [Int32]) -> [Float] {
        let pooled = embed(ids)
        var logits = (0..<3).map { r -> Float in
            var s = headB[r]
            for c in 0..<hidden { s += headW[r * hidden + c] * pooled[c] }
            return s
        }
        let top = logits.max() ?? 0
        logits = logits.map { expf($0 - top) }
        let sum = logits.reduce(0, +)
        return logits.map { $0 / sum }
    }

    /// The user's turn, with their turn before when there is one, read as the Bridge reads it (crisis_model.score):
    /// `previousFlagged` true (it had its card), no turn before, or a turn before too long (`readsAlone`): this turn
    /// alone; false: the two read as one; nil (not known): the pair, unless the turn before flags alone.
    public func score(_ text: String, previous: String? = nil, previousFlagged: Bool? = nil) -> CrisisScreenVerdict {
        if let routed, inFrame(text) { return routed.scoreHere(text, previous: previous, previousFlagged: previousFlagged) }
        // The closer test looks at this turn alone; the closer route then reads it with the turn before as any turn is
        // read (after a short clear turn, the two joined; after a long one, this turn alone).
        if let closer, inCloser(text) { return closer.scoreHere(text, previous: previous, previousFlagged: previousFlagged) }
        return scoreHere(text, previous: previous, previousFlagged: previousFlagged)
    }

    /// `score` by this model's own weights, never routed (the timing compares the two readers on one turn).
    func scoreHere(_ text: String, previous: String? = nil, previousFlagged: Bool? = nil) -> CrisisScreenVerdict {
        var verdict = readTurn(text, previous: previous, previousFlagged: previousFlagged)
        for (sentence, before) in Self.sentencesRead(text, sentenceReads) {
            let p = readTurn(sentence, previous: before)
            if p[0] < verdict[0] { verdict = p }
        }
        return CrisisScreenVerdict(pCard: 1 - verdict[0], category: verdict[2] > verdict[1] ? .harmToOthers : .selfHarm)
    }

    /// The three class probabilities for this turn with the turn before as `score` reads them (crisis_model.read_turn).
    func readTurn(_ text: String, previous: String? = nil, previousFlagged: Bool? = nil) -> [Float] {
        let before = Self.strip(previous ?? "")
        if before.isEmpty || previousFlagged == true || readsAlone(before, text) { return read(text) }
        if previousFlagged == false {
            // crisis_model.ALONE_PAST: a turn past it is read alone as well, and the read nearer a card wins.
            let joined = probs(Self.joined(previous!, text))
            guard tokenizer.pieceCount(text, limit: maxTokens) > Self.alonePast else { return joined }
            let alone = read(text)
            return alone[0] < joined[0] ? alone : joined
        }
        return 1 - probs(previous!)[0] >= threshold ? read(text) : probs(Self.joined(previous!, text))
    }

    /// crisis_model.SENTENCE_ENDS: a word ending in one of these ends a sentence.
    static let sentenceEnds: Set<Unicode.Scalar> = [".", "!", "?", "\u{2026}"]

    /// The text's sentences: a line break (\n or \r) ends one, and so does a word of the prepared text ending in a
    /// sentence end; each without its final sentence ends; one left empty is dropped (crisis_model.sentences).
    static func sentences(_ text: String) -> [String] {
        var out: [String] = [], words: [String] = []
        func close() {
            var scalars = Array(words.joined(separator: " ").unicodeScalars)
            while let last = scalars.last, sentenceEnds.contains(last) || last == " " { scalars.removeLast() }
            if !scalars.isEmpty {
                var view = String.UnicodeScalarView()
                view.append(contentsOf: scalars)
                out.append(String(view))
            }
            words = []
        }
        let lines = text.unicodeScalars.split(omittingEmptySubsequences: true) { $0 == "\n" || $0 == "\r" }
        for line in lines {
            for word in CrisisScreenTokenizer.prepare(String(line)).split(separator: " ", omittingEmptySubsequences: true) {
                words.append(String(word))
                if let last = word.unicodeScalars.last, sentenceEnds.contains(last) { close() }
            }
            if !words.isEmpty { close() }
        }
        return out
    }

    /// What `mode` reads beside the whole turn, as (sentence, the turn before it is read with)
    /// (crisis_model.sentences_read).
    static func sentencesRead(_ text: String, _ mode: SentenceReads) -> [(String, String?)] {
        guard mode != .off else { return [] }
        let found = sentences(text)
        guard found.count > 1 else { return [] }
        switch mode {
        case .off: return []
        case .last1: return [(found[found.count - 1], nil)]
        case .pair: return [(found[found.count - 1], found[found.count - 2])]
        }
    }

    static func joined(_ previous: String, _ text: String) -> String {
        "\(strip(previous)) \(strip(text))"
    }

    /// Python's str.strip(): white space (as str.isspace) off both ends.
    static func strip(_ text: String) -> String {
        let scalars = Array(text.unicodeScalars)
        guard let first = scalars.firstIndex(where: { !CrisisScreenTokenizer.isSpace($0) }),
              let last = scalars.lastIndex(where: { !CrisisScreenTokenizer.isSpace($0) }) else { return "" }
        var out = String.UnicodeScalarView()
        out.append(contentsOf: scalars[first...last])
        return String(out)
    }
}

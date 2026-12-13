import Foundation
import Testing
@testable import AmikaCore

// MeaningEncoder's numbers (phone-meaning brief item 6; docs/MEANING.md):
// - MeaningRealFilesTests: the real screen file and factors (CRISIS_SCREEN_FILE and MEANING_FACTORS_FILE; skipped
//   without them) against the Python MeaningModel's vectors on the 222 made-up parity texts
//   (Fixtures/meaning/real_vectors.json, or MEANING_VECTORS), the time for one row and for 2,000 rows, and the memory
//   the encoder adds. `swift test -c release --filter MeaningRealFiles` with both set.
// - MeaningShapeTimingTests: the same timings on made-up weights of bge-small's shape (384 wide, 12 layers, 1536 inner),
//   so a machine without the real files (CI's Mac, core-mac) still says how long 2,000 rows take: speed depends on the
//   shape, not the values. In a debug build on Linux it times 5 rows only (the plain-Swift matrix loop unoptimised);
//   on Apple platforms the matrix products are Accelerate's in any build.
// Lines start MEANING_TIMING / MEANING_PARITY / MEANING_MEMORY. One thread: each row is read on the calling thread
// (Accelerate may use more on Apple platforms; VECLIB_MAXIMUM_THREADS=1 holds it to one).

private let meaningEnvironment = ProcessInfo.processInfo.environment
#if DEBUG
private let meaningDebugBuild = true
#else
private let meaningDebugBuild = false
#endif

#if DEBUG
private let meaningBuild = "debug"
#else
private let meaningBuild = "release"
#endif

#if canImport(Darwin)
private let meaningPlatform = "apple"
#else
private let meaningPlatform = "linux"
#endif

/// 2,000 made-up memory rows (D-32), 4 to 16 words each.
func meaningMadeUpRows(_ count: Int) -> [String] {
    let subjects = ["My sister", "Toby", "The dog", "Mum", "Our neighbour", "I", "Grandad", "The landlord", "My boss",
                    "Jun", "The kids", "Her cousin"]
    let verbs = ["likes", "hates", "visits", "fixes", "talks about", "forgets", "pays for", "cooks", "walks to", "books"]
    let things = ["the allotment", "spicy noodles", "the dentist on Tuesdays", "a red bicycle", "the 7:42 train",
                  "piano lessons", "the corner shop", "night shifts at the depot", "black coffee", "the swimming pool",
                  "a fortnight in Cork", "the cello", "Biscuit's vet bills", "rugby on Saturdays"]
    let tails = ["", " every week", " since spring", " when it rains", " most evenings", " but not in winter",
                 " according to Dana", " twice a month"]
    return (0..<count).map { (i: Int) -> String in
        let s: String = subjects[i % subjects.count], v: String = verbs[(i / 3) % verbs.count]
        let t: String = things[(i / 7) % things.count], tail: String = tails[(i / 11) % tails.count]
        let note: String = i % 5 == 0 ? " (note \(i))" : ""
        return s + " " + v + " " + t + tail + note
    }
}

/// Times one row (the median of `single` reads of different rows) and `rows` rows read in a row on this thread.
func meaningTime(_ encoder: MeaningEncoder, rows: Int, single: Int = 50) -> (oneMs: Double, allSeconds: Double?, tokens: Double) {
    let texts = meaningMadeUpRows(max(rows, single))
    var times: [Double] = []
    for text in texts.prefix(single) {
        let start = DispatchTime.now().uptimeNanoseconds
        _ = encoder.vector(text)
        times.append(Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6)
    }
    times.sort()
    let tokens = Double(texts.prefix(200).map { encoder.windows($0).map(\.count).reduce(0, +) }.reduce(0, +)) / Double(min(texts.count, 200))
    guard rows > single else { return (times[times.count / 2], nil, tokens) }
    let start = DispatchTime.now().uptimeNanoseconds
    for text in texts.prefix(rows) { _ = encoder.vector(text) }
    return (times[times.count / 2], Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9, tokens)
}

@Suite("Meaning vectors: the real files against the Bridge's MeaningModel",
       .enabled(if: meaningEnvironment["CRISIS_SCREEN_FILE"] != nil && meaningEnvironment["MEANING_FACTORS_FILE"] != nil),
       .serialized)
struct MeaningRealFilesTests {
    static func encoder() throws -> MeaningEncoder {
        let screen = URL(fileURLWithPath: try #require(meaningEnvironment["CRISIS_SCREEN_FILE"]))
        let model = try CrisisScreenModel.load(contentsOf: screen)
        let factors = URL(fileURLWithPath: try #require(meaningEnvironment["MEANING_FACTORS_FILE"]))
        return try MeaningEncoder(model: model, screenFile: screen, factors: factors, gate: ScreenFirstGate())
    }

    @Test func everyParityTextMatchesTheBridge() async throws {
        let fixture = try await OffPool.run { () throws -> MeaningFixture in
            let url = try meaningEnvironment["MEANING_VECTORS"].map { URL(fileURLWithPath: $0) }
                ?? meaningFixtureURL("meaning/real_vectors", "json")
            return try JSONDecoder().decode(MeaningFixture.self, from: Data(contentsOf: url))
        }
        let worst = try await OffPool.run { () throws -> (Float, Int, Int) in
            let encoder = try Self.encoder()
            var worst: Float = 1, windowsDiffer = 0
            for row in fixture.texts {
                if encoder.windows(row.text).count != row.windows { windowsDiffer += 1 }
                worst = min(worst, meaningCosine(encoder.vector(row.text), row.vector))
            }
            return (worst, windowsDiffer, fixture.texts.count)
        }
        print("MEANING_PARITY real files: \(worst.2) texts, lowest cosine to the Bridge's \(worst.0), windows differ \(worst.1)")
        #expect(fixture.screen_sha256 == CrisisScreenModel.sha256 && fixture.factors_sha256 == MeaningEncoder.sha256)
        #expect(worst.2 >= 200 && worst.1 == 0)
        #expect(worst.0 >= 0.9999)
    }

    /// crisis-reach's checks on the real screen file: its verdicts on the 222 parity texts (and each with the one before
    /// as its turn before) the same to the bit with the encoder built on its arrays and reading beside it, gated and
    /// not, and its arrays unchanged after.
    @Test func theScreensVerdictsAreTheSameToTheBit() async throws {
        let texts = try await OffPool.run { () throws -> [String] in
            let url = try meaningEnvironment["MEANING_VECTORS"].map { URL(fileURLWithPath: $0) }
                ?? meaningFixtureURL("meaning/real_vectors", "json")
            return try JSONDecoder().decode(MeaningFixture.self, from: Data(contentsOf: url)).texts.map(\.text)
        }
        let screen = URL(fileURLWithPath: try #require(meaningEnvironment["CRISIS_SCREEN_FILE"]))
        let expected = try await OffPool.run { screenVerdictBits(try CrisisScreenModel.load(contentsOf: screen), texts) }
        let encoder = try await OffPool.run { try Self.encoder() }
        let model = encoder.model
        let arrays = screenArrayBits(model)
        let running = Task { () throws -> Void in
            while !Task.isCancelled { _ = try await encoder.vectors(texts) }
        }
        let beside = try await OffPool.run { encoder.gate.screen { screenVerdictBits(model, texts) } }
        let ungated = try await OffPool.run { screenVerdictBits(model, texts) }
        running.cancel()
        _ = try? await running.value
        let differ = zip(expected, beside).filter { $0 != $1 }.count + zip(expected, ungated).filter { $0 != $1 }.count
        print("MEANING_SCREEN_BITS real file: \(texts.count) texts, values differ \(differ)")
        #expect(beside == expected && ungated == expected)
        #expect(screenArrayBits(model) == arrays)
    }

    /// crisis-reach: the longest one meaning step holds a core beside a crisis read (between two give-way checks), on
    /// the longest window (128 pieces). Median of 5 windows, longest step in each.
    @Test func theLongestStepBetweenChecks() async throws {
        let line = try await OffPool.run { () throws -> String in
            let encoder = try Self.encoder()
            let text = Array(repeating: "my sister moved to the coast last spring and the dog loves the beach", count: 30)
                .joined(separator: " ")
            let ids = encoder.windows(text)[0]
            var worst: [Double] = []
            for _ in 0..<5 {
                var last = DispatchTime.now().uptimeNanoseconds, longest: UInt64 = 0
                _ = encoder.embed(ids, giveWay: {
                    let now = DispatchTime.now().uptimeNanoseconds
                    longest = max(longest, now - last)
                    last = now
                    return false
                })
                longest = max(longest, DispatchTime.now().uptimeNanoseconds - last)
                worst.append(Double(longest) / 1e6)
            }
            worst.sort()
            return String(format: "MEANING_STEP real files: %d pieces, longest step between checks %.2f ms (median of 5), worst %.2f ms",
                          ids.count, worst[2], worst[4])
        }
        print(line)
    }

    @Test func timeAndMemory() async throws {
        let line = try await OffPool.run { () throws -> String in
            let screen = URL(fileURLWithPath: try #require(meaningEnvironment["CRISIS_SCREEN_FILE"]))
            let model = try CrisisScreenModel.load(contentsOf: screen)
            let before = crisisScreenFootprint()
            let factors = URL(fileURLWithPath: try #require(meaningEnvironment["MEANING_FACTORS_FILE"]))
            let encoder = try MeaningEncoder(model: model, screenFile: screen, factors: factors, gate: ScreenFirstGate())
            let after = crisisScreenFootprint()
            let added = zip([before], [after]).compactMap { b, a in b.flatMap { b in a.map { ($0 - b) } } }.first
            let t = meaningTime(encoder, rows: 2000)
            let memory = added.map { String(format: "%.1f MB", Double($0) / 1e6) } ?? "not measured"
            return String(format: "MEANING_TIMING real files, %@ %@: %.1f tokens a row; one row %.2f ms (median of 50); 2000 rows %.1f s",
                          meaningPlatform, meaningBuild, t.tokens, t.oneMs, t.allSeconds ?? -1)
                + "\nMEANING_MEMORY real files: the encoder adds \(memory) to the screen's model (footprint before and after building it)"
        }
        print(line)
    }
}

// MARK: - Made-up weights of bge-small's shape

/// A made-up screen file and factors of bge-small's shape (deterministic): for timing only, they mean nothing.
enum MeaningShape {
    static let hidden = 384, heads = 12, layers = 12, inter = 1536, maxTokens = 128, rank = 16

    struct Writer {
        var tensors: [(String, String, [Int], Data)] = []
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15

        mutating func next() -> UInt64 {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return seed
        }
        /// fp16 values of size 2^-9 to 2^-5, either sign.
        mutating func f16(_ name: String, _ shape: [Int]) {
            var d = Data(capacity: shape.reduce(1, *) * 2)
            for _ in 0..<shape.reduce(1, *) {
                let r = next()
                let bits = UInt16((r >> 63) << 15) | UInt16(6 + (r >> 20) % 5) << 10 | UInt16(r & 0x3FF)
                withUnsafeBytes(of: bits.littleEndian) { d.append(contentsOf: $0) }
            }
            tensors.append((name, "f16", shape, d))
        }
        mutating func f32(_ name: String, _ shape: [Int], around: Float = 0) {
            var d = Data(capacity: shape.reduce(1, *) * 4)
            for _ in 0..<shape.reduce(1, *) {
                let v = around + (Float(next() % 2001) - 1000) / 20000
                withUnsafeBytes(of: v.bitPattern.littleEndian) { d.append(contentsOf: $0) }
            }
            tensors.append((name, "f32", shape, d))
        }
        func data(magic: [UInt8], header: [String: Any]) throws -> Data {
            var table: [[String: Any]] = [], body = Data(), offset = 0
            for (name, dtype, shape, d) in tensors {
                table.append(["name": name, "dtype": dtype, "shape": shape, "offset": offset])
                body.append(d)
                let pad = (64 - d.count % 64) % 64
                body.append(Data(count: pad))
                offset += d.count + pad
            }
            var full = header
            full["tensors"] = table
            let json = try JSONSerialization.data(withJSONObject: full, options: [.sortedKeys])
            var out = Data(magic)
            withUnsafeBytes(of: UInt64(json.count).littleEndian) { out.append(contentsOf: $0) }
            out.append(json)
            out.append(Data(count: (64 - out.count % 64) % 64))
            out.append(body)
            return out
        }
    }

    static func vocab() -> [String] {
        var words = Set<String>()
        for row in meaningMadeUpRows(2000) {
            for w in row.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }) { words.insert(String(w)) }
        }
        let letters = (UInt8(ascii: "a")...UInt8(ascii: "z")).map { String(UnicodeScalar($0)) }
        var all: [String] = ["[PAD]", "[UNK]", "[CLS]", "[SEP]", "[MASK]"]
        all += "!\"#$%&'()*+,-./:;<=>?@[]^_`{|}~".map { String($0) }
        all += letters
        all += letters.map { "##" + $0 }
        all += (0...9).map { String($0) }
        all += words.sorted()
        return all
    }

    static func model() throws -> CrisisScreenModel {
        let words = vocab()
        var w = Writer()
        w.f16("embeddings.word_embeddings.weight", [words.count, hidden])
        w.f32("embeddings.position_embeddings.weight", [maxTokens, hidden])
        w.f32("embeddings.token_type_embeddings.weight", [1, hidden])
        w.f32("embeddings.LayerNorm.weight", [hidden], around: 1)
        w.f32("embeddings.LayerNorm.bias", [hidden])
        let linears = [("attention.self.query", hidden, hidden), ("attention.self.key", hidden, hidden),
                       ("attention.self.value", hidden, hidden), ("attention.output.dense", hidden, hidden),
                       ("intermediate.dense", inter, hidden), ("output.dense", hidden, inter)]
        for i in 0..<layers {
            let p = "encoder.layer.\(i)."
            for (name, rows, cols) in linears {
                w.f16(p + name + ".weight", [rows, cols])
                w.f32(p + name + ".bias", [rows])
            }
            for ln in ["attention.output.LayerNorm", "output.LayerNorm"] {
                w.f32(p + ln + ".weight", [hidden], around: 1)
                w.f32(p + ln + ".bias", [hidden])
            }
        }
        w.f32("head.weight", [3, hidden])
        w.f32("head.bias", [3])
        w.tensors.append(("vocab", "u8", [0], Data((words.joined(separator: "\n") + "\n").utf8)))
        let count = w.tensors[w.tensors.count - 1].3.count
        w.tensors[w.tensors.count - 1].2 = [count]
        let header: [String: Any] = [
            "format": 1, "adapter_sha256": "made-up", "quant": "fp16", "threshold": 0.5,
            "labels": ["none", "self_harm", "harm_to_others"],
            "config": ["hidden": hidden, "heads": heads, "layers": layers, "intermediate": inter, "eps": 1e-12,
                       "max_tokens": maxTokens, "vocab": words.count]]
        return try CrisisScreenModel(data: try w.data(magic: CrisisScreenModel.magic, header: header))
    }

    static func factors() throws -> Data {
        var w = Writer(seed: 0xD1B5_4A32_D192_ED03)
        let linears = [("attention.self.query", hidden, hidden), ("attention.self.key", hidden, hidden),
                       ("attention.self.value", hidden, hidden), ("attention.output.dense", hidden, hidden),
                       ("intermediate.dense", inter, hidden), ("output.dense", hidden, inter)]
        for i in 0..<layers {
            for (name, rows, cols) in linears.sorted(by: { $0.0 < $1.0 }) {
                w.f16("encoder.layer.\(i).\(name).weight.A", [rank, cols])
                w.f16("encoder.layer.\(i).\(name).weight.B", [rows, rank])
            }
        }
        let header: [String: Any] = ["format": 1, "kind": "meaning-factors", "adapter_sha256": "made-up", "rank": rank,
                                     "scale": 2.0, "config": ["hidden": hidden, "layers": layers, "intermediate": inter]]
        return try w.data(magic: MeaningEncoder.magic, header: header)
    }
}

/// A measurement, not a unit test: release builds only, or MEANING_SHAPE_TIMING=1 (a debug build on core-mac timed
/// 2,000 rows of bge-small's shape beside the whole suite in Compile 49059212581).
@Suite("Meaning vectors: time on bge-small's shape (made-up weights)", .serialized,
       .enabled(if: !meaningDebugBuild || meaningEnvironment["MEANING_SHAPE_TIMING"] != nil))
struct MeaningShapeTimingTests {
    @Test func timeOneRowAnd2000() async throws {
        let line = try await OffPool.run { () throws -> String in
            let model = try MeaningShape.model()
            let factors = try MeaningShape.factors()
            #expect(factors.count < 3_000_000)
            let before = crisisScreenFootprint()
            let encoder = try MeaningEncoder(model: model, screenAdapterSHA256: "made-up", factors: factors, gate: ScreenFirstGate())
            let added = before.flatMap { b in crisisScreenFootprint().map { $0 - b } }
            #expect(encoder.dimension == 384)
            let v = encoder.vector("My sister likes the allotment")
            #expect(abs(v.reduce(0) { $0 + $1 * $1 } - 1) < 1e-4)
            #if DEBUG && !canImport(Darwin)
            let rows = 5
            #else
            let rows = 2000
            #endif
            let t = meaningTime(encoder, rows: rows, single: min(rows, 50))
            let all = t.allSeconds.map { String(format: "%d rows %.1f s", rows, $0) } ?? "2000 rows not timed (a debug build on Linux)"
            let memory = added.map { String(format: "%.1f MB", Double($0) / 1e6) } ?? "not measured"
            return String(format: "MEANING_TIMING bge-small shape, made-up weights, %@ %@: %.1f tokens a row; one row %.2f ms (median); ",
                          meaningPlatform, meaningBuild, t.tokens, t.oneMs) + all
                + "\nMEANING_MEMORY bge-small shape: the encoder adds \(memory) (footprint before and after building it)"
        }
        print(line)
    }
}

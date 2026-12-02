import Foundation
import Testing
@testable import AmikaCore
#if canImport(CoreML)
import CoreML
#endif

/// Synthetic audio for the gate tests: deterministic, so a run that passes once passes always.
enum SyntheticAudio {
    static let rate = 16_000

    /// A small LCG: the same "noise" on Linux and macOS.
    struct Random {
        var state: UInt64
        mutating func next() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(state >> 11) / Double(1 << 53)
        }
        mutating func gaussian() -> Double {
            let u = max(next(), 1e-12), v = next()
            return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
        }
    }

    static func pcm(_ x: [Double]) -> [Int16] {
        x.map { Int16(max(-32_768, min(32_767, ($0 * 32_768).rounded()))) }
    }

    static func white(seconds: Double = 2.5) -> [Int16] {
        var r = Random(state: 1)
        return pcm((0..<Int(seconds * Double(rate))).map { _ in 0.1 * r.gaussian() })
    }

    /// A fan: low-passed (brown) noise with mains hum under it.
    static func fan(seconds: Double = 2.5) -> [Int16] {
        var r = Random(state: 2)
        let n = Int(seconds * Double(rate))
        var walk = 0.0
        var brown: [Double] = []
        for _ in 0..<n {
            walk = 0.998 * walk + r.gaussian()
            brown.append(walk)
        }
        let peak = brown.map(abs).max() ?? 1
        var out: [Double] = []
        for i in 0..<n {
            let t = Double(i) / Double(rate)
            var hum = 0.0
            for k in 1...3 {
                let harmonic = Double(k)
                hum += 0.05 / harmonic * sin(2 * Double.pi * 60 * harmonic * t)
            }
            out.append(0.3 * brown[i] / peak + hum)
        }
        return pcm(out)
    }

    /// Music: four piano-like chords, each struck and decaying, with harmonics.
    static func music(seconds: Double = 2.5) -> [Int16] {
        let chords: [[Double]] = [[261.6, 329.6, 392.0], [220.0, 261.6, 329.6], [174.6, 220.0, 261.6], [196.0, 246.9, 293.7]]
        let n = Int(seconds * Double(rate))
        let each = n / chords.count
        var out = [Double](repeating: 0, count: n)
        for (c, chord) in chords.enumerated() {
            for i in 0..<each {
                let t = Double(i) / Double(rate)
                let env = exp(-t * 2.5)
                for f in chord {
                    for k in 1...4 {
                        let harmonic = Double(k)
                        out[c * each + i] += env * 0.08 / harmonic * sin(2 * Double.pi * f * harmonic * t)
                    }
                }
            }
        }
        return pcm(out)
    }
}

/// Says "speech" when a window is loud; counts calls and checks the state is carried from chunk to chunk.
private final class LoudnessModel: SpeechProbabilityModel {
    var calls = 0
    var statesSeen: [Float] = []

    func speechProbability(window: [Float], state: inout SileroState) throws -> Float {
        calls += 1
        statesSeen.append(state.h[0])
        state.h[0] += 1
        let chunk = window.suffix(SpeechGate.chunk)
        let rms = (chunk.reduce(0) { $0 + $1 * $1 } / Float(chunk.count)).squareRoot()
        return rms > 0.1 ? 0.9 : 0.1
    }
}

private struct BrokenModel: SpeechProbabilityModel {
    func speechProbability(window: [Float], state: inout SileroState) throws -> Float { throw CocoaError(.fileReadUnknown) }
}

@Suite("Always Listening: speech gate (Silero VAD)")
struct SpeechGateTests {
    @Test func windowsCarryTheLast64SamplesAndPadTheEnd() {
        let samples = (0..<1_100).map { Int16($0) }
        let w = SpeechGate.windows(samples)
        #expect(w.count == 3)  // 512 + 512 + 76 (padded)
        #expect(w.allSatisfy { $0.count == 576 })
        #expect(w[0].prefix(64).allSatisfy { $0 == 0 })  // nothing before the first chunk
        #expect(w[0][64] == 0 && w[0][575] == Float(511) / 32_768)
        #expect(Array(w[1].prefix(64)) == (448..<512).map { Float($0) / 32_768 })  // the end of chunk 0
        #expect(w[1][64] == Float(512) / 32_768)
        #expect(w[2][64 + 75] == Float(1_099) / 32_768 && w[2][64 + 76] == 0)
        #expect(Array(w[2].prefix(64)) == (960..<1_024).map { Float($0) / 32_768 })
        #expect(SpeechGate.windows([]).isEmpty)
        #expect(SpeechGate.windows([Int16.min])[0][64] == -1)
    }

    @Test func passesOnlyWithEnoughSpeechChunks() throws {
        let gate = SpeechGate()
        let loud = [Int16](repeating: 0, count: 8_192) + (0..<(8 * 512)).map { $0 % 2 == 0 ? Int16(10_000) : -10_000 }
        let model = LoudnessModel()
        let verdict = try gate.evaluate(loud, model: model)
        #expect(verdict.chunks == 24 && verdict.speechChunks == 8 && verdict.passed)
        #expect(model.statesSeen == (0..<24).map(Float.init))  // the state goes from one chunk to the next
        let shorter = Array(loud.dropLast(512))
        let second = LoudnessModel()
        let missed = try gate.evaluate(shorter, model: second)
        #expect(missed.speechChunks == 7 && !missed.passed)
        #expect(second.statesSeen.first == 0)  // every snippet starts from a zero state
        #expect(try !gate.evaluate([Int16](repeating: 0, count: 16_000), model: LoudnessModel()).passed)  // silence
    }

    @Test func perChunkHookSeesEveryChunkInOrder() throws {
        var seen: [Int] = []
        _ = try SpeechGate().evaluate([Int16](repeating: 0, count: 2_000), model: LoudnessModel()) { index, run in
            seen.append(index)
            return try run()
        }
        #expect(seen == [0, 1, 2, 3])
    }

    @Test func aModelErrorIsThrownNotTreatedAsSilence() {
        #expect(throws: CocoaError.self) { try SpeechGate().evaluate([1, 2, 3], model: BrokenModel()) }
    }

    @Test func statsCountWithAndWithoutTheGateAndFailOpen() {
        var s = SpeechGateStats()
        #expect(s.perHour(0) == nil)
        #expect(s.labResults(at: 5).allSatisfy { $0.status == .notMeasured })  // nothing run: not measured
        s.addListening(seconds: 1_800)
        s.addListening(seconds: -3)
        s.addListening(seconds: .nan)
        for passed in [true, false, false, false] { s.record(passed: passed) }
        s.record(passed: false, error: true)  // could not check: sent, as without the gate
        #expect(s.snippetsHeard == 5 && s.snippetsPassed == 2 && s.snippetsDropped == 3 && s.gateErrors == 1)
        #expect(s.perHour(s.snippetsHeard) == 10 && s.perHour(s.snippetsPassed) == 4)
        s.recordChunk(wallMs: 0.8, cpuMs: 0.5)
        s.recordChunk(wallMs: 1.2, cpuMs: nil)
        let r = s.labResults(at: 9)
        #expect(r.map(\.check) == [.snippetsPerHourUngated, .snippetsPerHourGated, .speechGateChunkMs, .speechGateCpuMs])
        #expect(r[0].value == 10 && r[0].samples == 5 && r[0].unit == .perHour && r[0].status == .info)
        #expect(r[0].summary == "10.0 per hour · n=5 · 30 min listening")
        #expect(r[1].value == 4 && r[1].label == "30 min listening")
        #expect(r[2].samples == 2 && r[2].meanMs == 1.0 && r[3].samples == 1 && r[3].meanMs == 0.5)
        let roundTrip = try? JSONDecoder().decode(SpeechGateStats.self, from: JSONEncoder().encode(s))
        #expect(roundTrip == s)
    }

    @Test func aMinuteOfListeningBeforeARate() {
        var s = SpeechGateStats()
        s.addListening(seconds: 59)
        s.record(passed: true)
        #expect(s.perHour(1) == nil)
        s.addListening(seconds: 1)
        #expect(s.perHour(1) == 60)
    }

    @Test func chunkTimingsKeepOnlyTheLatest() {
        var s = SpeechGateStats()
        for i in 0..<(SpeechGateStats.keep + 10) { s.recordChunk(wallMs: Double(i), cpuMs: Double(i)) }
        #expect(s.chunkWallMs.count == SpeechGateStats.keep && s.chunkWallMs.first == 10)
        #expect(s.chunkCpuMs.count == SpeechGateStats.keep)
    }

    @Test func labChecksRunOnTheWatch() {
        for check in [LabCheck.snippetsPerHourUngated, .snippetsPerHourGated, .speechGateChunkMs, .speechGateCpuMs] {
            #expect(check.device == .watch && check.budget == nil && !check.title.isEmpty && !check.instruction.isEmpty)
        }
        #expect(LabCheck.speechGateChunkMs.unit == .ms && LabCheck.snippetsPerHourGated.unit == .perHour)
        #expect(LabUnit.perHour.rawValue == "per_hour")
    }
}

#if canImport(CoreML)
/// The real converted model (AmikaWatch/Models/SileroVAD.mlpackage), compiled here on the macOS runner. Linux has
/// no Core ML: these run in CI's apple job. Not a Watch: speed here says nothing about the Watch.
@Suite("Always Listening: speech gate on Core ML (macOS host)")
struct SpeechGateCoreMLTests {
    static let package = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("AmikaWatch/Models/SileroVAD.mlpackage")

    static func model() async throws -> CoreMLSileroVAD {
        let compiled = try await MLModel.compileModel(at: package)
        return try CoreMLSileroVAD(compiledModelURL: compiled)
    }

    static func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/silero/\(name)", withExtension: nil))
        return try Data(contentsOf: url)
    }

    /// The same chunks as the PyTorch model (tools/silero_vad/make_fixture.py), to within float rounding.
    @Test func matchesThePyTorchModelChunkByChunk() async throws {
        let model = try await Self.model()
        let samples = PCM16.samples(try Self.fixture("hey_amika_16k.pcm"))
        struct Expected: Decodable { let probabilities: [Float] }
        let expected = try JSONDecoder().decode(Expected.self, from: try Self.fixture("expected.json")).probabilities
        var state = SileroState()
        let got = try SpeechGate.windows(samples).map { try model.speechProbability(window: $0, state: &state) }
        #expect(got.count == expected.count)
        let worst = zip(got, expected).map { abs($0 - $1) }.max() ?? 1
        print("SileroVAD Core ML vs PyTorch: max |dp| = \(worst) over \(got.count) chunks")
        #expect(worst < 1e-3)
        #expect(try SpeechGate().evaluate(samples, model: model).passed)
    }

    @Test func dropsNoiseFanAndMusic() async throws {
        let model = try await Self.model()
        for (name, audio) in [("white noise", SyntheticAudio.white()), ("fan", SyntheticAudio.fan()), ("music", SyntheticAudio.music())] {
            let verdict = try SpeechGate().evaluate(audio, model: model)
            print("speech gate, \(name): \(verdict.speechChunks) of \(verdict.chunks) chunks, max p \(verdict.maxProbability)")
            #expect(!verdict.passed, "\(name) passed the speech gate")
        }
    }

    #if os(macOS)
    /// Speech from macOS `say` (another voice than the fixture's), with a 0.5 s pre-roll as the collector cuts it.
    @Test func passesSpeechFromSay() async throws {
        let model = try await Self.model()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        for phrase in ["Hey Amika", "Hey Amika, what time is it?"] {
            let wav = dir.appendingPathComponent("say.wav")
            let say = Process()
            say.executableURL = URL(fileURLWithPath: "/usr/bin/say")
            say.arguments = ["-o", wav.path, "--file-format=WAVE", "--data-format=LEI16@16000", phrase]
            try say.run()
            say.waitUntilExit()
            try #require(say.terminationStatus == 0, "say failed")
            let samples = [Int16](repeating: 0, count: 8_000) + Self.wavSamples(try Data(contentsOf: wav))
            let verdict = try SpeechGate().evaluate(samples, model: model)
            print("speech gate, say \"\(phrase)\": \(verdict.speechChunks) of \(verdict.chunks) chunks, max p \(verdict.maxProbability)")
            #expect(verdict.passed, "\"\(phrase)\" was dropped as not speech")
        }
    }

    /// The samples of a 16-bit PCM WAV: whatever follows the "data" chunk header.
    static func wavSamples(_ data: Data) -> [Int16] {
        let bytes = [UInt8](data)
        var i = 12
        while i + 8 <= bytes.count {
            let id = String(decoding: bytes[i..<i + 4], as: UTF8.self)
            let size = Int(bytes[i + 4]) | Int(bytes[i + 5]) << 8 | Int(bytes[i + 6]) << 16 | Int(bytes[i + 7]) << 24
            if id == "data" { return PCM16.samples(Data(bytes[(i + 8)..<min(bytes.count, i + 8 + size)])) }
            i += 8 + size + (size & 1)
        }
        return []
    }
    #endif
}
#endif

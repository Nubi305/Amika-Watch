import Foundation
#if canImport(CoreML)
import CoreML
#endif

// Speech gate for Always Listening (docs/ALWAYS_LISTENING.md "Speech gate", docs/REUSE.md section 1 item 3).
// The energy VAD (EnergyVAD, WakeSnippetCollector) is the cheap first stage: it cuts a snippet whenever the room gets
// loud. Before the snippet leaves the Watch, Silero VAD (MIT, converted to Core ML by tools/silero_vad) checks that it
// holds speech, so a fan, music or the TV stop producing snippets for the iPhone. The decision logic here is plain
// Swift, tested on Linux with a fake model; the Core ML wrapper below is tested on macOS with the real model.
// Not measured on a Watch yet: speed, battery and how many real-world snippets it drops.

/// Silero's LSTM state, kept outside the model (no MLState, so it runs before watchOS 11's stateful models).
public struct SileroState: Sendable, Equatable {
    public static let size = 128
    public var h: [Float]
    public var c: [Float]

    public init() {
        h = Array(repeating: 0, count: Self.size)
        c = Array(repeating: 0, count: Self.size)
    }
}

/// One call = one 32 ms chunk: `window` is 64 samples of context (the end of the previous chunk) + 512 new samples
/// at 16 kHz, floats in -1...1. Returns the speech probability and updates `state`.
public protocol SpeechProbabilityModel {
    func speechProbability(window: [Float], state: inout SileroState) throws -> Float
}

public struct SpeechGateVerdict: Sendable, Equatable {
    public var passed: Bool
    public var chunks: Int
    /// Chunks at or above the threshold.
    public var speechChunks: Int
    public var maxProbability: Float
}

/// Speech or not, for one snippet. A snippet is judged on its own: the state starts at zero, and the snippet's
/// 0.5 s pre-roll lets the LSTM settle before the speech starts.
public struct SpeechGate: Sendable, Equatable {
    public static let sampleRate = 16_000
    public static let chunk = 512
    public static let context = 64
    public static var window: Int { chunk + context }

    public struct Config: Sendable, Equatable {
        /// Silero's own default threshold.
        public var threshold: Float = 0.5
        /// Chunks at or above the threshold a snippet needs: 8 x 32 ms = 256 ms, Silero's default minimum speech
        /// length (250 ms). "Hey Amika" is longer than that.
        public var minSpeechChunks = 8

        public init() {}
    }

    public var config: Config

    public init(config: Config = Config()) {
        self.config = config
    }

    /// The snippet as model windows: each holds the 64 samples before the chunk (zeros for the first) and the chunk;
    /// the last chunk is padded with zeros, as Silero pads it.
    public static func windows(_ samples: [Int16]) -> [[Float]] {
        guard !samples.isEmpty else { return [] }
        var out: [[Float]] = []
        out.reserveCapacity((samples.count + chunk - 1) / chunk)
        var previous = [Float](repeating: 0, count: context)
        var start = 0
        while start < samples.count {
            let end = min(start + chunk, samples.count)
            var chunkSamples = samples[start..<end].map { Float($0) / 32_768 }
            if chunkSamples.count < chunk { chunkSamples += [Float](repeating: 0, count: chunk - chunkSamples.count) }
            out.append(previous + chunkSamples)
            previous = Array(chunkSamples.suffix(context))
            start = end
        }
        return out
    }

    /// Runs the model over the snippet. `perChunk` is told each chunk's index (the Lab times chunks with it).
    public func evaluate(_ samples: [Int16], model: some SpeechProbabilityModel,
                         perChunk: ((Int, () throws -> Float) throws -> Float)? = nil) throws -> SpeechGateVerdict {
        var state = SileroState()
        var speech = 0
        var maxP: Float = 0
        let windows = Self.windows(samples)
        for (index, window) in windows.enumerated() {
            let run = { try model.speechProbability(window: window, state: &state) }
            let p = try perChunk.map { try $0(index, run) } ?? run()
            if p >= config.threshold { speech += 1 }
            maxP = max(maxP, p)
        }
        return SpeechGateVerdict(passed: speech >= config.minSpeechChunks, chunks: windows.count, speechChunks: speech,
                                 maxProbability: maxP)
    }
}

/// What the gate did, for the Debug row and the Lab (snippets per hour with and without the gate, time per chunk).
/// Counts and timings only: never audio.
public struct SpeechGateStats: Codable, Sendable, Equatable {
    /// Seconds of mic audio the snippet collector heard while listening.
    public var listeningSeconds: Double = 0
    /// Snippets the energy VAD cut: what would go to the iPhone without the gate.
    public var snippetsHeard = 0
    /// Snippets the gate let through (or could not check: it fails open).
    public var snippetsPassed = 0
    /// Snippets it could not check (no model, a Core ML error). They are sent, as before the gate.
    public var gateErrors = 0
    /// Wall-clock ms per 32 ms chunk, and process CPU ms per chunk; the last `keep` of each.
    public var chunkWallMs: [Double] = []
    public var chunkCpuMs: [Double] = []
    public static let keep = 2_000

    public init() {}

    public var snippetsDropped: Int { snippetsHeard - snippetsPassed }

    public mutating func addListening(seconds: Double) {
        if seconds.isFinite, seconds > 0 { listeningSeconds += seconds }
    }

    public mutating func record(passed: Bool, error: Bool = false) {
        snippetsHeard += 1
        if passed || error { snippetsPassed += 1 }
        if error { gateErrors += 1 }
    }

    public mutating func recordChunk(wallMs: Double, cpuMs: Double?) {
        chunkWallMs.append(wallMs)
        if chunkWallMs.count > Self.keep { chunkWallMs.removeFirst(chunkWallMs.count - Self.keep) }
        if let cpuMs {
            chunkCpuMs.append(cpuMs)
            if chunkCpuMs.count > Self.keep { chunkCpuMs.removeFirst(chunkCpuMs.count - Self.keep) }
        }
    }

    /// Snippets per hour of listening; nil until there has been a minute of it (a rate from seconds is noise).
    public func perHour(_ count: Int) -> Double? {
        listeningSeconds >= 60 ? Double(count) * 3_600 / listeningSeconds : nil
    }

    /// The four Lab results. Every one is "not measured" until the gate has run on this device.
    public func labResults(at now: TimeInterval) -> [LabResult] {
        let minutes = "\(Int((listeningSeconds / 60).rounded())) min listening"
        return [
            .number(.snippetsPerHourUngated, perHour(snippetsHeard), samples: snippetsHeard, label: minutes, at: now),
            .number(.snippetsPerHourGated, perHour(snippetsPassed), samples: snippetsPassed, label: minutes, at: now),
            .timings(.speechGateChunkMs, chunkWallMs, at: now),
            .timings(.speechGateCpuMs, chunkCpuMs, at: now),
        ]
    }
}

#if canImport(CoreML)
/// The converted Silero model (tools/silero_vad/convert_silero_vad.py): inputs audio [1,576], h [1,128], c [1,128];
/// outputs probability [1,1], h_out, c_out.
public final class CoreMLSileroVAD: SpeechProbabilityModel, @unchecked Sendable {
    private let model: MLModel
    private let audio: MLMultiArray
    private let h: MLMultiArray
    private let c: MLMultiArray

    /// `url`: a compiled model (.mlmodelc). The CPU only: the model is tiny, and a hop to the Neural Engine costs
    /// more than it saves (not measured on a Watch).
    public init(compiledModelURL url: URL) throws {
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuOnly
        model = try MLModel(contentsOf: url, configuration: configuration)
        audio = try MLMultiArray(shape: [1, NSNumber(value: SpeechGate.window)], dataType: .float32)
        h = try MLMultiArray(shape: [1, NSNumber(value: SileroState.size)], dataType: .float32)
        c = try MLMultiArray(shape: [1, NSNumber(value: SileroState.size)], dataType: .float32)
    }

    /// The model compiled into the app bundle (Xcode compiles AmikaWatch/Models/SileroVAD.mlpackage to this).
    public convenience init(bundle: Bundle = .main) throws {
        guard let url = bundle.url(forResource: "SileroVAD", withExtension: "mlmodelc") else {
            throw CocoaError(.fileNoSuchFile)
        }
        try self.init(compiledModelURL: url)
    }

    public func speechProbability(window: [Float], state: inout SileroState) throws -> Float {
        precondition(window.count == SpeechGate.window && state.h.count == SileroState.size && state.c.count == SileroState.size)
        Self.copy(window, into: audio)
        Self.copy(state.h, into: h)
        Self.copy(state.c, into: c)
        let input = try MLDictionaryFeatureProvider(dictionary: ["audio": audio, "h": h, "c": c])
        let out = try model.prediction(from: input)
        guard let p = out.featureValue(for: "probability")?.multiArrayValue,
              let hOut = out.featureValue(for: "h_out")?.multiArrayValue,
              let cOut = out.featureValue(for: "c_out")?.multiArrayValue else {
            throw CocoaError(.coderValueNotFound)
        }
        state.h = Self.floats(hOut, count: SileroState.size)
        state.c = Self.floats(cOut, count: SileroState.size)
        return p[0].floatValue
    }

    private static func copy(_ values: [Float], into array: MLMultiArray) {
        array.withUnsafeMutableBytes { raw, _ in
            values.withUnsafeBytes { raw.copyMemory(from: $0) }
        }
    }

    private static func floats(_ array: MLMultiArray, count: Int) -> [Float] {
        if array.dataType == .float32 {
            return array.withUnsafeBytes { raw in Array(raw.bindMemory(to: Float.self).prefix(count)) }
        }
        return (0..<count).map { array[$0].floatValue }
    }
}
#endif

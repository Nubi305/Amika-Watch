// Kokoro voice and Silero VAD for Lite Amika, through FluidAudio 0.18.5 (TTS trait only).
// Models: the iPhone puts the Bridge's pinned, SHA-256 checked files (bridge/model_files.py) in `modelsDirectory`
// before anything here runs, in the folders FluidAudio looks in. FluidAudio checks only that files exist, so it
// downloads nothing; its registry is also pointed at a host that never resolves, so a missing file fails here
// instead of reaching Hugging Face. Written on Linux against FluidAudio's source at 0.18.5; judged by the macOS CI.
// On a device: not measured.
import CoreML
import FluidAudio
import Foundation

public enum AmikaVoiceKit {
    /// Never resolves (RFC 6761): FluidAudio's own downloads can't happen.
    public static let noDownloads = "https://models.invalid"

    static func blockDownloads() { ModelRegistry.baseURL = noDownloads }
}

/// One spoken reply: 24 kHz mono PCM16 (the Watch's format), each input token's phoneme symbol and Kokoro's
/// predicted duration for it (25 ms frames), for lip-sync.
public struct KokoroSpeech: Sendable {
    public let pcm16: Data
    public let seconds: Double
    public let tokens: [String]
    public let durations: [Int]
}

public actor KokoroVoice {
    private let manager: KokoroAneManager
    private let symbols: [Int32: String]
    private var ready = false

    /// `modelsDirectory` holds `kokoro-82m-coreml/ANE/...` and `kokoro/...` (G2P, lexicon).
    public init(modelsDirectory: URL) {
        AmikaVoiceKit.blockDownloads()
        // .legacy: FluidAudio calls v3 unvalidated on a physical iPhone. Default voice af_heart (in the manifest).
        manager = KokoroAneManager(variant: .english, directory: modelsDirectory, version: .legacy)
        symbols = Self.symbols(vocab: modelsDirectory.appendingPathComponent("kokoro-82m-coreml/ANE/vocab.json"))
    }

    public func prepare() async throws {
        guard !ready else { return }
        try await manager.initialize()
        ready = true
    }

    public func speak(_ text: String, speed: Float = 1.0) async throws -> KokoroSpeech {
        try await prepare()
        let result = try await manager.synthesizeDetailed(text: text, speed: speed)
        var pcm = Data(capacity: result.samples.count * 2)
        for sample in result.samples {
            let clipped = Int16(max(-1, min(1, sample)) * 32_767)
            withUnsafeBytes(of: clipped.littleEndian) { pcm.append(contentsOf: $0) }
        }
        return KokoroSpeech(pcm16: pcm, seconds: result.durationSeconds,
                            tokens: result.inputIds.map { symbols[$0] ?? "" },
                            durations: result.predictedDurations.map { Int($0) })
    }

    /// vocab.json maps one-character phoneme symbols to ids; the reverse names each input token.
    static func symbols(vocab: URL) -> [Int32: String] {
        guard let data = try? Data(contentsOf: vocab),
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [:] }
        var out: [Int32: String] = [:]
        for (key, value) in json { if let id = value as? Int, key.count == 1 { out[Int32(id)] = key } }
        return out
    }
}

/// Silero VAD on 16 kHz mono float chunks of 4096 samples (256 ms). Says when speech starts.
public actor SpeechStartDetector {
    public static let sampleRate = VadManager.sampleRate
    public static let chunkSize = VadManager.chunkSize

    private let vad: VadManager
    private var state: VadStreamState?

    /// `model`: the compiled `silero-vad-unified-256ms-v6.2.1.mlmodelc` from the Bridge.
    public init(model: URL) throws {
        AmikaVoiceKit.blockDownloads()
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuAndNeuralEngine
        vad = VadManager(config: .default, vadModel: try MLModel(contentsOf: model, configuration: configuration))
    }

    public func reset() { state = nil }

    /// True when speech starts in this chunk.
    public func process(_ chunk: [Float]) async throws -> Bool {
        let current: VadStreamState
        if let state { current = state } else { current = await vad.makeStreamState() }
        let result = try await vad.processStreamingChunk(chunk, state: current)
        state = result.state
        return result.event?.kind == .speechStart
    }

    /// voice-turns barge-in: true when speech starts in this chunk, false when it ends, nil when neither (Silero's
    /// smoothed speech flag, so a short dip between words is not an end).
    public func speechEvent(_ chunk: [Float]) async throws -> Bool? {
        let current: VadStreamState
        if let state { current = state } else { current = await vad.makeStreamState() }
        let result = try await vad.processStreamingChunk(chunk, state: current)
        state = result.state
        switch result.event?.kind {
        case .speechStart: return true
        case .speechEnd: return false
        case nil: return nil
        }
    }
}

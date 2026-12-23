// On-device speech to text with Apple's SpeechAnalyzer (iOS 26 SDK; the system installs and shares its models,
// nothing is bundled) for Lite Amika and the wake check (docs/REUSE.md section 1 item 2, docs/LITE.md).
// One recorded snippet in, its final transcripts out: the audio is handed over whole, then the analyzer is finalized
// through its last sample (the end of the turn). "Amika" and "Hey Amika" are contextual strings, so "Hey Amika" is
// not heard as "America". When SpeechTranscriber is not available on this iPhone, its English assets are not
// installed yet, or the analyzer fails, the caller falls back to SFSpeechRecognizer (on-device only), as before.
// Written on Linux against Apple's documentation (iOS 26.0 symbols only; AnalyzerInputConverter is iOS 27, so the
// audio is converted with AVAudioConverter). Compiled and judged by the macOS CI; on a device: not measured.
import AVFoundation
import CoreMedia
import Foundation
import Speech
import AmikaCore

enum AnalyzerSpeechError: Error, Equatable {
    /// SpeechTranscriber is not on this device, or not for this language: use SFSpeechRecognizer.
    case unavailable
    /// The language is supported, but its model is not installed yet. An install was requested; use the fallback now.
    case assetsNotReady
    case badAudio
    case timeout
}

enum AnalyzerSpeech {
    /// Always passed to the analyzer, next to the caller's own (the wake phrase).
    static let amikaStrings = ["Amika", "Hey Amika"]

    /// Whether SpeechAnalyzer can run at all on this device (hardware and OS).
    static var isAvailable: Bool { SpeechTranscriber.isAvailable }

    /// What was said in `pcm` (mono PCM16 little-endian at `sampleRate`): whole-clip readings, the best first
    /// (every final phrase joined in the order of the audio), then the alternatives, each a whole clip too
    /// (AmikaCore HeardPhrases). `pieces` (the wake check): each phrase on its own after those, as it read before.
    /// An empty array means nothing was said. `install: false` (her checkup) never asks iOS to download the assets.
    static func transcripts(pcm: Data, sampleRate: Int, contextualStrings: [String] = [],
                            locale: Locale = Locale(identifier: "en-US"), timeout: TimeInterval = 8,
                            install: Bool = true, pieces: Bool = false) async throws -> [String] {
        guard isAvailable, let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) else {
            throw AnalyzerSpeechError.unavailable
        }
        let transcriber = SpeechTranscriber(locale: supported, transcriptionOptions: [],
                                            reportingOptions: [.alternativeTranscriptions], attributeOptions: [])
        switch await AssetInventory.status(forModules: [transcriber]) {
        case .installed:
            break
        case .unsupported:
            throw AnalyzerSpeechError.unavailable
        default:
            if install { requestInstall(locale: supported) }
            throw AnalyzerSpeechError.assetsNotReady
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]),
              let buffer = convert(pcm, sampleRate: sampleRate, to: format) else { throw AnalyzerSpeechError.badAudio }

        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let context = AnalysisContext()
        context.contextualStrings = [.general: unique(amikaStrings + contextualStrings)]
        try await analyzer.setContext(context)

        nonisolated(unsafe) let results = transcriber  // read on the collecting task only
        nonisolated(unsafe) let input = AnalyzerInput(buffer: buffer)
        return try await withThrowingTaskGroup(of: [String]?.self) { group in
            group.addTask {
                // ship-fix 6: each final result is one phrase of the clip, sent in order; what was said is all of
                // them, joined by where their audio starts (AmikaCore HeardPhrases), never the first one alone.
                var phrases: [HeardPhrase] = []
                for try await result in results.results where result.isFinal {
                    phrases.append(HeardPhrase(start: result.range.start.seconds, text: String(result.text.characters),
                                               alternatives: result.alternatives.map { String($0.characters) }))
                }
                return pieces ? HeardPhrases.withPieces(phrases) : HeardPhrases.transcripts(phrases)
            }
            group.addTask {
                let (stream, feed) = AsyncStream.makeStream(of: AnalyzerInput.self)
                feed.yield(input)
                feed.finish()
                // The turn is over when the audio is: finalize through its last sample, which ends the results.
                if let last = try await analyzer.analyzeSequence(stream) {
                    try await analyzer.finalizeAndFinish(through: last)
                } else {
                    await analyzer.cancelAndFinishNow()
                }
                return nil
            }
            group.addTask {
                try await Task.sleep(for: .seconds(timeout))
                throw AnalyzerSpeechError.timeout
            }
            defer { group.cancelAll() }
            while let next = try await group.next() {
                if let texts = next { return texts }
            }
            return []
        }
    }

    /// Asks the system for the English model in the background (it may already be there from another app).
    static func requestInstall(locale: Locale = Locale(identifier: "en-US")) {
        Task.detached(priority: .utility) {
            guard isAvailable, let supported = await SpeechTranscriber.supportedLocale(equivalentTo: locale) else { return }
            let module = SpeechTranscriber(locale: supported, preset: .transcription)
            try? await AssetInventory.assetInstallationRequest(supporting: [module])?.downloadAndInstall()
        }
    }

    /// PCM16 mono -> one buffer in the analyzer's format.
    static func convert(_ pcm: Data, sampleRate: Int, to format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frames = pcm.count / 2
        guard frames > 0,
              let source = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(sampleRate), channels: 1, interleaved: true),
              let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: AVAudioFrameCount(frames)),
              let samples = input.int16ChannelData?[0] else { return nil }
        pcm.withUnsafeBytes { raw in
            for i in 0..<frames { samples[i] = Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self)) }
        }
        input.frameLength = AVAudioFrameCount(frames)
        if source == format { return input }
        guard let converter = AVAudioConverter(from: source, to: format) else { return nil }
        guard let capacity = AudioFrames.capacity(frames: frames, from: Double(sampleRate), to: format.sampleRate, pad: 1024),
              let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        let once = OneShotInput(input)
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, outStatus in once.take(outStatus) }
        guard status != .error, error == nil, output.frameLength > 0 else { return nil }
        return output
    }

    private static func unique(_ items: [String]) -> [String] {
        var seen = Set<String>()
        return items.filter { seen.insert($0.lowercased()).inserted }
    }
}

/// Feeds AVAudioConverter one buffer, then says the stream ended.
private final class OneShotInput: @unchecked Sendable {
    private var buffer: AVAudioPCMBuffer?

    init(_ buffer: AVAudioPCMBuffer) { self.buffer = buffer }

    func take(_ status: UnsafeMutablePointer<AVAudioConverterInputStatus>) -> AVAudioBuffer? {
        guard let next = buffer else {
            status.pointee = .endOfStream
            return nil
        }
        buffer = nil
        status.pointee = .haveData
        return next
    }
}

/// The wake check's transcriber (WakeVerifier): SpeechAnalyzer first, SFSpeechRecognizer when it can't run.
/// While the Lab comparison runs (`comparing` says yes; Amika Lab, wake_false_*), the SFSpeechRecognizer path also
/// runs on the same snippet and both engines' texts go to `compare`, so false wakes are counted per engine.
/// Texts are never stored or logged.
struct AnalyzerWakeTranscriber: WakeTranscriber {
    var fallback = OnDeviceTranscriber()
    var comparing: (@Sendable () async -> Bool)?
    var compare: (@Sendable (_ analyzer: [String]?, _ sfSpeech: [String]?) async -> Void)?

    func transcripts(pcm: Data, sampleRate: Int, contextualStrings: [String]) async throws -> [String] {
        var analyzerTexts: [String]?
        do {
            analyzerTexts = try await AnalyzerSpeech.transcripts(pcm: pcm, sampleRate: sampleRate,
                                                                 contextualStrings: contextualStrings, timeout: fallback.timeout,
                                                                 pieces: true)
        } catch {
            analyzerTexts = nil  // unavailable, model not installed, or failed: SFSpeechRecognizer decides
        }
        if let compare, await comparing?() == true {
            let legacy = try? await fallback.transcripts(pcm: pcm, sampleRate: sampleRate, contextualStrings: contextualStrings)
            await compare(analyzerTexts, legacy)
            if let analyzerTexts { return analyzerTexts }
            if let legacy { return legacy }
        }
        if let analyzerTexts { return analyzerTexts }
        return try await fallback.transcripts(pcm: pcm, sampleRate: sampleRate, contextualStrings: contextualStrings)
    }
}

/// The Lab's false-wake comparison (wake_false_analyzer / wake_false_sfspeech): counts, per engine, the snippets
/// that would have woken her. Started and stopped from the iPhone Lab; the tally survives a relaunch.
@MainActor
@Observable
final class WakeComparison {
    static let shared = WakeComparison()
    private static let key = "amika.lab.wakeTally"

    private(set) var tally: WakeEngineTally
    /// Gets the two Lab rows after each snippet and on stop (PhoneLab).
    @ObservationIgnored var publish: (@MainActor ([LabResult]) -> Void)?

    private init() {
        tally = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(WakeEngineTally.self, from: $0) } ?? WakeEngineTally()
    }

    var running: Bool { tally.running }

    func start() { tally.start(); save() }

    func stop() {
        tally.stop()
        save()
        publish?(tally.results(at: Date().timeIntervalSince1970))
    }

    /// One snippet's texts from each engine, judged with the same phrase matcher the wake uses.
    func record(analyzer: [String]?, sfSpeech: [String]?, phrase: String) {
        let matcher = WakePhraseMatcher(phrase: phrase)
        tally.record(analyzer: analyzer.map(matcher.matchesAny), sfSpeech: sfSpeech.map(matcher.matchesAny))
        save()
        publish?(tally.results(at: Date().timeIntervalSince1970))
    }

    /// The transcriber the wake check uses on a device.
    func transcriber(phrase: @escaping @MainActor @Sendable () -> String) -> AnalyzerWakeTranscriber {
        AnalyzerWakeTranscriber(
            comparing: { await MainActor.run { WakeComparison.shared.running } },
            compare: { analyzer, sfSpeech in
                await MainActor.run { WakeComparison.shared.record(analyzer: analyzer, sfSpeech: sfSpeech, phrase: phrase()) }
            })
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tally) { UserDefaults.standard.set(data, forKey: Self.key) }
    }
}

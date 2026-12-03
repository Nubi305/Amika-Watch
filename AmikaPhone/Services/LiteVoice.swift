// Lite Amika's own voice on the iPhone (docs/LITE.md, docs/REUSE.md section 1 item 2): Kokoro through FluidAudio on
// the Neural Engine, instead of the Watch's system voice; Silero VAD on the iPhone mic stops her the moment you speak.
// Models: downloaded from the Bridge (GET /models/files/{sha256}, with the API key), SHA-256 checked again here,
// written where FluidAudio looks (AmikaCore LiteModelPlan decides what is missing). Nothing goes to Hugging Face from
// the iPhone. If anything is missing or fails, or Kokoro crashed the app before (LiteVoiceGuard), the reply goes out
// without audio and the Watch speaks it with the system voice, as before.
// Written on Linux; compiled and judged by the macOS CI. On a device: not measured (latency, memory, crash rate,
// whether the iPhone mic hears the Watch's speaker as speech).
import AVFoundation
import CryptoKit
import Foundation
import AmikaCore
import AmikaVoiceKit

@MainActor
@Observable
final class LiteVoice {
    static let shared = LiteVoice()

    private enum Keys {
        static let verified = "amika.lite.models.verified"
        static let guardState = "amika.lite.voice.guard"
        static let bargeIn = "amika.lite.bargeIn"
    }

    /// What Settings shows.
    private(set) var status = "Not downloaded"
    private(set) var downloading = false
    private(set) var guardState: LiteVoiceGuard
    /// Barge-in on (Settings > Lite Amika). On by default; off if her own voice from the Watch stops her.
    var bargeIn = UserDefaults.standard.object(forKey: Keys.bargeIn) as? Bool ?? true {
        didSet { UserDefaults.standard.set(bargeIn, forKey: Keys.bargeIn) }
    }

    /// local path -> SHA-256 of the file written there (checked when written).
    @ObservationIgnored private var verified: [String: String]
    @ObservationIgnored private var kokoro: KokoroVoice?
    /// Amika Lab (kokoro_synthesis_ms): the latest syntheses' times, handed to the Lab as they come.
    @ObservationIgnored private var synthesisMs: [Double] = []
    @ObservationIgnored var publishLab: (@MainActor (LabResult) -> Void)?
    @ObservationIgnored private let listener: BargeInListener

    let modelsDirectory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("LiteModels", isDirectory: true)
    }()

    private init() {
        listener = BargeInListener()
        verified = UserDefaults.standard.dictionary(forKey: Keys.verified) as? [String: String] ?? [:]
        guardState = UserDefaults.standard.data(forKey: Keys.guardState)
            .flatMap { try? JSONDecoder().decode(LiteVoiceGuard.self, from: $0) } ?? LiteVoiceGuard()
        guardState.launched()  // a mark left from last time: Kokoro crashed the app; use the system voice
        saveGuard()
        refreshStatus()
    }

    var voiceReady: Bool { !guardState.disabled && hasAll(LiteModelGroup.voice) }
    var vadReady: Bool { hasAll(LiteModelGroup.vad) }

    @ObservationIgnored private var manifestLocals: [String: Set<String>] = [:]

    private func hasAll(_ groups: Set<String>) -> Bool {
        let wanted = groups.flatMap { manifestLocals[$0] ?? [] }
        return !wanted.isEmpty && wanted.allSatisfy { verified[$0] != nil && FileManager.default.fileExists(atPath: url($0).path) }
    }

    private func url(_ local: String) -> URL { modelsDirectory.appendingPathComponent(local) }

    // MARK: - download

    /// Fetches what is missing (her voice and the VAD, ~96 MB the first time). Wi-Fi is the user's call: started from
    /// Settings, or after the Bridge answers again.
    func download(from client: BridgeClient) async {
        guard !downloading else { return }
        downloading = true
        defer { downloading = false; refreshStatus() }
        do {
            let manifest = try await client.modelManifest()
            remember(manifest)
            let plan = LiteModelPlan(manifest: manifest, groups: LiteModelGroup.voice.union(LiteModelGroup.vad), verified: verified)
            var done = 0
            for file in plan.missing {
                guard LiteModelPlan.isSafe(file.local) else { throw LiteVoiceError.badManifest }
                status = "Downloading \(Int(Double(done) / Double(max(plan.bytes, 1)) * 100))%"
                let data = try await client.modelFile(file)
                guard SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == file.sha256 else {
                    throw LiteVoiceError.checksum
                }
                let target = url(file.local)
                try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: target, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                verified[file.local] = file.sha256
                UserDefaults.standard.set(verified, forKey: Keys.verified)
                done += file.size
            }
            kokoro = nil  // new files: load again
        } catch {
            status = "Download stopped - try again when your Mac is on"
        }
    }

    private func remember(_ manifest: LiteModelManifest) {
        manifestLocals = Dictionary(grouping: manifest.files, by: \.group).mapValues { Set($0.map(\.local)) }
        UserDefaults.standard.set(manifestLocals.mapValues { Array($0) }, forKey: "amika.lite.models.locals")
    }

    private func refreshStatus() {
        if manifestLocals.isEmpty, let saved = UserDefaults.standard.dictionary(forKey: "amika.lite.models.locals") as? [String: [String]] {
            manifestLocals = saved.mapValues(Set.init)
        }
        if guardState.disabled {
            status = LiteText.voiceStoppedOnce
        } else if voiceReady {
            status = vadReady ? "Ready" : "Voice ready"
        } else if !downloading {
            status = "Not downloaded"
        }
    }

    /// Which voice the last reply made on this iPhone was heard in: `.stock` (Kokoro) or `.system` (the device's
    /// voice, when Kokoro is not here or not in time). Never `.amika`: her own voice needs the Mac (own-voice brief).
    private(set) var lastHeard: HourlyVoiceLabel?

    func heard(_ label: HourlyVoiceLabel) { lastHeard = label }

    /// Settings > Lite Amika > "Use the Kokoro voice again" after a crash.
    func reenable() {
        guardState.reenable()
        saveGuard()
        refreshStatus()
    }

    /// Deletes the model files (Delete Lite Data).
    func wipe() {
        try? FileManager.default.removeItem(at: modelsDirectory)
        verified = [:]
        UserDefaults.standard.removeObject(forKey: Keys.verified)
        kokoro = nil
        refreshStatus()
    }

    private func saveGuard() {
        if let data = try? JSONEncoder().encode(guardState) { UserDefaults.standard.set(data, forKey: Keys.guardState) }
    }

    // MARK: - speaking

    /// Her lite reply as Watch audio (PCM16 24 kHz mono) plus its lip-sync, or nil: the Watch uses the system voice.
    func speak(_ text: String) async -> (audio: Data, mouth: LipSync)? {
        guard voiceReady, !text.isEmpty, guardState.begin() else { return nil }
        saveGuard()  // the mark is on disk before Kokoro runs: a crash in it is seen at the next launch
        defer {
            guardState.end()
            saveGuard()
        }
        do {
            let voice = kokoro ?? KokoroVoice(modelsDirectory: modelsDirectory)
            kokoro = voice
            let started = Date()
            let speech = try await voice.speak(text)
            guard !speech.pcm16.isEmpty else { return nil }
            synthesisMs = Array((synthesisMs + [Date().timeIntervalSince(started) * 1000]).suffix(20))
            publishLab?(.timings(.kokoroSynthesisMs, synthesisMs, at: Date().timeIntervalSince1970))
            return (speech.pcm16, LipSync(tokens: speech.tokens, durations: speech.durations, audioSeconds: speech.seconds))
        } catch {
            return nil
        }
    }

    // MARK: - barge-in

    /// A lite reply with audio went to the Watch: listen on the iPhone mic until it should be over, and call `stop`
    /// with its id the moment speech starts.
    func listenForBargeIn(id: String, seconds: TimeInterval, stop: @escaping @MainActor (String) -> Void) {
        guard bargeIn, vadReady, seconds > 0 else { return }
        let model = url("silero-vad-coreml/silero-vad-unified-256ms-v6.2.1.mlmodelc")
        listener.start(id: id, seconds: seconds, model: model, stop: stop)
    }

    func stopListening() { listener.stop() }
}

enum LiteVoiceError: Error {
    case badManifest
    case checksum
}

/// The iPhone mic at 16 kHz, 4096-sample chunks into Silero VAD, gated by AmikaCore BargeInGate. Voice processing is
/// on (Apple's echo cancellation for the iPhone's own output; the Watch's speaker is not cancelled: not measured).
@MainActor
final class BargeInListener {
    private var gate = BargeInGate()
    private let mic = VadMic()
    private var detector: SpeechStartDetector?
    private var detectorModel: URL?
    private var stopReply: (@MainActor (String) -> Void)?
    private var timer: Timer?
    private var consumer: Task<Void, Never>?

    func start(id: String, seconds: TimeInterval, model: URL, stop: @escaping @MainActor (String) -> Void) {
        self.stop()
        // The mic only when allowed already: barge-in never asks for it.
        guard AVAudioApplication.shared.recordPermission == .granted else { return }
        do {
            if detector == nil || detectorModel != model {
                detector = try SpeechStartDetector(model: model)
                detectorModel = model
            }
            guard let detector else { return }
            stopReply = stop
            gate.replySent(id: id, seconds: seconds, now: Date().timeIntervalSince1970)
            // One consumer, in order: Silero's state runs chunk to chunk, and the reset lands before the first one.
            let (chunks, feed) = AsyncStream.makeStream(of: [Float].self, bufferingPolicy: .bufferingNewest(8))
            consumer = Task { [weak self] in
                await detector.reset()
                for await chunk in chunks {
                    guard (try? await detector.process(chunk)) == true else { continue }
                    self?.speechStarted()
                    return
                }
            }
            try mic.start { chunk in feed.yield(chunk) }
            timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    if !self.gate.stillNeeded(now: Date().timeIntervalSince1970) { self.stop() }
                }
            }
        } catch {
            self.stop()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        mic.stop()
        consumer?.cancel()
        consumer = nil
        gate.reset()
        stopReply = nil
    }

    private func speechStarted() {
        guard let id = gate.speechStarted(now: Date().timeIntervalSince1970) else { return }
        let stopReply = self.stopReply
        stop()
        stopReply?(id)
    }
}

/// The mic engine, off the main actor (the tap runs on the audio thread).
final class VadMic: @unchecked Sendable {
    private let lock = NSLock()
    private var engine: AVAudioEngine?
    private var pending: [Float] = []

    func start(onChunk: @escaping @Sendable ([Float]) -> Void) throws {
        stop()
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.mixWithOthers, .defaultToSpeaker])
        try session.setActive(true)
        let engine = AVAudioEngine()
        let input = engine.inputNode
        try? input.setVoiceProcessingEnabled(true)
        let source = input.outputFormat(forBus: 0)
        guard let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(SpeechStartDetector.sampleRate),
                                         channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: source, to: target) else { throw LiteVoiceError.badManifest }
        let size = SpeechStartDetector.chunkSize
        input.installTap(onBus: 0, bufferSize: 4096, format: source) { [weak self] buffer, _ in
            guard let self else { return }
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * target.sampleRate / source.sampleRate) + 32
            guard let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
            var fed = false
            var error: NSError?
            converter.convert(to: out, error: &error) { _, status in
                if fed { status.pointee = .noDataNow; return nil }
                fed = true
                status.pointee = .haveData
                return buffer
            }
            guard error == nil, let samples = out.floatChannelData?[0] else { return }
            let chunks: [[Float]] = self.lock.withLock {
                self.pending.append(contentsOf: UnsafeBufferPointer(start: samples, count: Int(out.frameLength)))
                var ready: [[Float]] = []
                while self.pending.count >= size {
                    ready.append(Array(self.pending.prefix(size)))
                    self.pending.removeFirst(size)
                }
                return ready
            }
            chunks.forEach(onChunk)
        }
        engine.prepare()
        try engine.start()
        lock.withLock { self.engine = engine }
    }

    func stop() {
        let engine = lock.withLock {
            let e = self.engine
            self.engine = nil
            pending = []
            return e
        }
        guard let engine else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        try? engine.inputNode.setVoiceProcessingEnabled(false)
        // Hand the session back (her Watch reply is over or stopped); others are told so they can resume.
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

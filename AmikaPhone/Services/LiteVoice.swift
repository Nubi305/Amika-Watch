// Lite Amika's own voice on the iPhone (docs/LITE.md, docs/REUSE.md section 1 item 2): Kokoro through FluidAudio on
// the Neural Engine, instead of the Watch's system voice; Silero VAD on the iPhone mic stops her the moment you speak.
// Models (phone-ship): bundled in the app (PhoneModels/voice, fetched and SHA-256 checked at build time, then signed
// with the app), so no Bridge and no download is needed (AmikaCore LiteVoiceSource). A build without them downloads
// the same pinned files from the manifest's URL (Hugging Face, the one public host allowed for model weights), or from
// the Bridge when that fails and one is paired; each SHA-256 is checked here before it is written. If anything is
// missing or fails, or Kokoro crashed the app before (LiteVoiceGuard), the reply goes out without audio and the Watch
// speaks it with the system voice, as before.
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
        /// Older builds only (now LiteVoiceRecord's file): read once and removed.
        static let verified = "amika.lite.models.verified"
        static let locals = "amika.lite.models.locals"
        static let guardState = "amika.lite.voice.guard"
        static let bargeIn = "amika.lite.bargeIn"
    }

    /// What Settings shows.
    private(set) var status = "Not downloaded"
    private(set) var downloading = false
    private(set) var guardState: LiteVoiceGuard
    /// Barge-in on (Settings > Lite Amika). On by default; off if her own voice from the Watch stops her.
    /// "Stop her when I talk". Off unless turned on (review-53's trial: quiet-room false stops rose from 7 to 10 of
    /// 54, docs/KNOWN_ISSUES.md). A choice already saved is kept.
    var bargeIn = UserDefaults.standard.object(forKey: Keys.bargeIn) as? Bool ?? false {
        didSet { UserDefaults.standard.set(bargeIn, forKey: Keys.bargeIn) }
    }

    /// local path -> SHA-256 of the file written there (checked when written).
    @ObservationIgnored private var verified: [String: String]
    @ObservationIgnored private var kokoro: KokoroVoice?
    /// Amika Lab (kokoro_synthesis_ms): the latest syntheses' times, handed to the Lab as they come.
    @ObservationIgnored private var synthesisMs: [Double] = []
    @ObservationIgnored var publishLab: (@MainActor (LabResult) -> Void)?
    @ObservationIgnored private let listener: BargeInListener

    /// Downloaded voice files (a build without the bundled ones), with their record (LiteVoiceRecord).
    static let downloadFolder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("LiteModels", isDirectory: true)
    }()
    var downloadDirectory: URL { Self.downloadFolder }

    /// Every voice and VAD file is in the app (checked once per launch: the bundle does not change).
    @ObservationIgnored private let bundled: Bool

    private static func voiceIsBundled() -> Bool {
        guard let manifest = PhoneModels.manifest else { return false }
        return LiteVoiceSource.choose(manifest: manifest, bundledSizes: PhoneModels.bundledSizes(), verified: [:]) == .bundle
    }

    /// Where FluidAudio looks: the bundled voice, else the downloaded one.
    var modelsDirectory: URL { bundled ? (PhoneModels.bundledVoice ?? downloadDirectory) : downloadDirectory }

    /// Her voice came with the app (Settings says "In the app").
    var isBundled: Bool { bundled }

    private init() {
        listener = BargeInListener()
        bundled = Self.voiceIsBundled()
        let record = LiteVoiceRecord.load(
            from: Self.downloadFolder,
            legacyVerified: UserDefaults.standard.dictionary(forKey: Keys.verified) as? [String: String],
            legacyLocals: UserDefaults.standard.dictionary(forKey: Keys.locals) as? [String: [String]])
        verified = record.verified
        manifestLocals = record.locals.mapValues(Set.init)
        UserDefaults.standard.removeObject(forKey: Keys.verified)  // older builds kept it here: moved to the file
        UserDefaults.standard.removeObject(forKey: Keys.locals)
        guardState = UserDefaults.standard.data(forKey: Keys.guardState)
            .flatMap { try? JSONDecoder().decode(LiteVoiceGuard.self, from: $0) } ?? LiteVoiceGuard()
        guardState.launched()  // a mark left from last time: Kokoro crashed the app; use the system voice
        saveGuard()
        refreshStatus()
    }

    var voiceReady: Bool { !guardState.disabled && (bundled || hasAll(LiteModelGroup.voice)) }
    var vadReady: Bool { bundled || hasAll(LiteModelGroup.vad) }

    @ObservationIgnored private var manifestLocals: [String: Set<String>] = [:]

    private func hasAll(_ groups: Set<String>) -> Bool {
        let wanted = groups.flatMap { manifestLocals[$0] ?? [] }
        return !wanted.isEmpty && wanted.allSatisfy { verified[$0] != nil && FileManager.default.fileExists(atPath: url($0).path) }
    }

    private func url(_ local: String) -> URL { modelsDirectory.appendingPathComponent(local) }

    // MARK: - download

    /// The voice and VAD files of the app's manifest, as LiteModelFiles (group = the manifest's model id, which is the
    /// Bridge's group), each with its pinned public URL.
    private static func pinnedFiles() -> (LiteModelManifest, [String: URL])? {
        guard let manifest = PhoneModels.manifest else { return nil }
        var urls: [String: URL] = [:]
        let files = manifest.models.filter { ["voice", "vad"].contains($0.role) && $0.isReady }.flatMap { model in
            model.files.compactMap { file -> LiteModelFile? in
                guard manifest.isFetchable(file), let url = URL(string: file.url) else { return nil }
                urls[file.local] = url
                return LiteModelFile(group: model.id, local: file.local, size: file.size, sha256: file.sha256,
                                     repo: model.version, revision: "", path: file.url, ready: true)
            }
        }
        let total = files.reduce(0) { $0 + $1.size }
        return (LiteModelManifest(files: files, totalBytes: total, readyBytes: total), urls)
    }

    /// Fetches what is missing (her voice and the VAD, ~96 MB the first time) when the app was built without them:
    /// from the pinned public URL, else from the Bridge when one is paired. Started from Settings (his call).
    func download(bridge client: BridgeClient?) async {
        guard !downloading, !bundled else { return }
        if let (manifest, urls) = Self.pinnedFiles(), await download(manifest, fetch: { file in
            guard let url = urls[file.local] else { throw LiteVoiceError.badManifest }
            let (data, response) = try await URLSession(configuration: .ephemeral).data(from: url)
            // HF's 302 to its CDN is followed; bytes from any other host are refused (and SHA-256 checked below).
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let final = response.url, PhoneModelManifest.allowsRedirect(to: final) else { throw LiteVoiceError.badManifest }
            return data
        }) { return }
        guard let client else { return }
        do {
            let manifest = try await client.modelManifest()
            _ = await download(manifest, fetch: { try await client.modelFile($0) })
        } catch {
            status = "Download stopped - try again later"
        }
    }

    /// True when every file is there and checked.
    private func download(_ manifest: LiteModelManifest, fetch: (LiteModelFile) async throws -> Data) async -> Bool {
        downloading = true
        defer { downloading = false; refreshStatus() }
        do {
            remember(manifest)
            let plan = LiteModelPlan(manifest: manifest, groups: LiteModelGroup.voice.union(LiteModelGroup.vad), verified: verified)
            var done = 0
            for file in plan.missing {
                guard LiteModelPlan.isSafe(file.local) else { throw LiteVoiceError.badManifest }
                status = "Downloading \(Int(Double(done) / Double(max(plan.bytes, 1)) * 100))%"
                let data = try await fetch(file)
                guard SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == file.sha256 else {
                    throw LiteVoiceError.checksum
                }
                let target = downloadDirectory.appendingPathComponent(file.local)
                try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: target, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                try? ModelSealer().seal(target)  // out of backups, like her mind's file
                verified[file.local] = file.sha256
                saveRecord()
                done += file.size
            }
            kokoro = nil  // new files: load again
            return true
        } catch {
            status = "Download stopped - try again later"
            return false
        }
    }

    private func remember(_ manifest: LiteModelManifest) {
        manifestLocals = Dictionary(grouping: manifest.files, by: \.group).mapValues { Set($0.map(\.local)) }
        saveRecord()
    }

    private func refreshStatus() {
        if guardState.disabled {
            status = LiteText.voiceStoppedOnce
        } else if bundled {
            status = "In the app"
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

    /// Delete Lite Data and Delete All: the downloaded voice files go only when Settings > "Keep downloaded model
    /// files" is off (ModelKeep). Bundled ones are part of the app and stay.
    func wipe() {
        guard ModelKeep.removesFiles(setting: UserDefaults.standard.object(forKey: ModelKeep.key) as? Bool) else { return }
        try? FileManager.default.removeItem(at: downloadDirectory)
        verified = [:]  // its record went with the folder
        manifestLocals = [:]
        kokoro = nil
        refreshStatus()
    }

    /// Next to the files, so kept files stay verified through Delete All (LiteVoiceRecord).
    private func saveRecord() {
        try? LiteVoiceRecord(verified: verified, locals: manifestLocals.mapValues { Array($0).sorted() }).save(to: downloadDirectory)
    }

    private func saveGuard() {
        if let data = try? JSONEncoder().encode(guardState) { UserDefaults.standard.set(data, forKey: Keys.guardState) }
    }

    // MARK: - speaking

    /// Her lite reply as Watch audio (PCM16 24 kHz mono) plus its lip-sync, or nil: the Watch uses the system voice.
    func speak(_ text: String) async -> (audio: Data, mouth: LipSync)? {
        // crash-shield: not in Safe Mode, nor after a crash inside her voice on this build (the system voice speaks).
        guard voiceReady, !text.isEmpty, AppCrashShield.allows(.voice), guardState.begin() else { return nil }
        saveGuard()  // the mark is on disk before Kokoro runs: a crash in it is seen at the next launch
        AppCrashShield.shared.begin(.voice)  // the shield's marker and breadcrumb, written before Kokoro runs
        defer {
            guardState.end()
            saveGuard()
            AppCrashShield.shared.end(.voice)
        }
        do {
            let voice = kokoro ?? KokoroVoice(modelsDirectory: modelsDirectory)
            kokoro = voice
            let started = Date()
            let speech = try await voice.speak(text)
            guard !speech.pcm16.isEmpty else { return nil }
            synthesisMs = Array((synthesisMs + [Date().timeIntervalSince(started) * 1000]).suffix(20))
            publishLab?(.timings(.kokoroSynthesisMs, synthesisMs, at: Date().timeIntervalSince1970))
            // The 3D look plans its mouth from the same tokens when this audio plays on the iPhone (Live3DSpeech).
            Live3DSpeech.shared.prepared(text: text, tokens: speech.tokens, durations: speech.durations, seconds: speech.seconds)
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

/// The iPhone mic at 16 kHz, 4096-sample chunks into Silero VAD, gated by AmikaCore BargeInGate (which reply, until
/// when) and decided by AmikaCore BargeIn (voice-turns: 1.0 s of continuous speech confirms, they stop within 0.4 s
/// and nothing is stopped). Her voice plays on the Watch, which has no pause and resume over WatchConnectivity yet, so
/// BargeIn's pauseHer and resumeHer do nothing here: a confirmed barge-in waits the 0.4 s and then stops her for good;
/// a recovery stops nothing (review-53). BargeIn's 0.3 s guard after her voice is unused in the app: this listener
/// runs only while her reply plays and stops when it ends, so herVoiceStopped is never called, and no caller passes
/// herVoicePlaying to TurnEnd or PhoneSpeechEnd. Voice processing is on (Apple's echo cancellation for the iPhone's own output; the Watch's
/// speaker is not cancelled: not measured). Time: `now`, an injected clock (the wall clock in the app).
@MainActor
final class BargeInListener {
    private var gate = BargeInGate()
    private var machine = BargeIn()
    var now: () -> TimeInterval = { Date().timeIntervalSince1970 }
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
            gate.replySent(id: id, seconds: seconds, now: now())
            machine.reset()
            machine.herVoiceStarted(at: now())
            // One consumer, in order: Silero's state runs chunk to chunk, and the reset lands before the first one.
            let (chunks, feed) = AsyncStream.makeStream(of: [Float].self, bufferingPolicy: .bufferingNewest(8))
            consumer = Task { [weak self] in
                await detector.reset()
                var voiced = false
                for await chunk in chunks {
                    if let event = try? await detector.speechEvent(chunk) { voiced = event }
                    guard let self else { return }
                    if await self.reading(voiced: voiced) { return }
                }
            }
            try mic.start { chunk in feed.yield(chunk) }
            timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    if !self.gate.stillNeeded(now: self.now()) { self.stop() }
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
        machine.reset()
        stopReply = nil
    }

    /// One Silero reading (each 4096-sample chunk, 0.256 s). Returns true when the listening is over.
    private func reading(voiced: Bool) -> Bool {
        let at = now()
        for action in machine.mic(voiced: voiced, at: at) {
            guard case .interrupt = action else { continue }  // pause and resume: nothing to do on the Watch's voice
            guard let id = gate.speechStarted(now: at) else { stop(); return true }  // outside her reply's window
            let stopReply = self.stopReply
            stop()
            stopReply?(id)
            return true
        }
        return false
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

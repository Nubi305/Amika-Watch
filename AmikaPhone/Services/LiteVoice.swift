// Lite Amika's own voice on the iPhone (docs/LITE.md, docs/REUSE.md section 1 item 2): Kokoro through FluidAudio on
// the Neural Engine, instead of the Watch's system voice; Silero VAD on the iPhone mic stops her the moment you speak.
// Models: the VAD is bundled in the app (PhoneModels/voice, fetched and SHA-256 checked at build time, then signed with
// the app). Her Kokoro voice is not (ipa-room: it took the .ipa over the 200 MB bar): it downloads from the manifest's
// pinned URLs (Hugging Face, the one public host allowed for model weights) with her mind (MindDownload), or on its own
// from Settings when the Mac is her brain, or from the Bridge when that fails and one is paired; each SHA-256 is checked
// here before it is written (AmikaCore VoiceDownloadPlan, LiteVoiceSource). Until it is here, or if anything fails, or
// Kokoro crashed the app before (LiteVoiceGuard), the reply goes out as text without audio (AmikaCore ReplyAudio) and the
// Watch reads it in the system voice, labelled so, as before. The crisis card never waits on it: the screen is bundled.
// Written on Linux; compiled and judged by the macOS CI. On a device: not measured (latency, memory, crash rate,
// whether the iPhone mic hears the Watch's speaker as speech, the voice download's time).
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

    /// What Settings shows (VoiceDownloadText; the crash guard's own line when it stopped Kokoro).
    var status: String { guardState.disabled ? LiteText.voiceStoppedOnce : VoiceDownloadText.status(state) }
    /// Where her voice's download stands (ipa-room: her Kokoro voice is not in the .ipa).
    private(set) var state: VoiceDownloadState = .notDownloaded(bytes: 0)
    var downloading: Bool { if case .downloading = state { return true } else { return false } }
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
    /// The running download's session, so Pause can stop the file in flight, and whether Pause was asked.
    @ObservationIgnored private var session: URLSession?
    @ObservationIgnored private var pauseAsked = false
    @ObservationIgnored private var running = false

    /// Downloaded voice files (her Kokoro voice, and the VAD in a build without it), with their record (LiteVoiceRecord).
    static let downloadFolder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("LiteModels", isDirectory: true)
    }()
    var downloadDirectory: URL { Self.downloadFolder }

    /// Which parts came with the app, checked once per launch (the bundle does not change). Since ipa-room the VAD is
    /// bundled and her voice is not; a build that still carries a part uses it from the bundle.
    @ObservationIgnored private let bundledSizes: [String: Int]
    @ObservationIgnored private let voiceBundled: Bool
    @ObservationIgnored private let vadBundled: Bool

    private static func isBundled(_ role: String, sizes: [String: Int]) -> Bool {
        guard let manifest = PhoneModels.manifest else { return false }
        return LiteVoiceSource.choose(manifest: manifest, roles: [role], bundledSizes: sizes, verified: [:]) == .bundle
    }

    /// Where FluidAudio looks for Kokoro, and where the barge-in VAD is: each from the bundle, else downloaded.
    private var voiceDirectory: URL { voiceBundled ? (PhoneModels.bundledVoice ?? downloadDirectory) : downloadDirectory }
    private var vadDirectory: URL { vadBundled ? (PhoneModels.bundledVoice ?? downloadDirectory) : downloadDirectory }

    /// Her voice came with the app (Settings says "In the app").
    var isBundled: Bool { voiceBundled }

    private init() {
        listener = BargeInListener()
        bundledSizes = PhoneModels.bundledSizes()
        voiceBundled = Self.isBundled("voice", sizes: bundledSizes)
        vadBundled = Self.isBundled("vad", sizes: bundledSizes)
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
        refreshPlan()
        refreshStatus()
    }

    /// Her voice's files still to fetch (AmikaCore VoiceDownloadPlan): asked for with her mind, or on their own. Kept,
    /// not computed: the mind's gate reads it on every redraw. Updated as each file lands and when files go.
    private(set) var plan = VoiceDownloadPlan(missing: [])

    private func refreshPlan() {
        guard let manifest = PhoneModels.manifest, !voiceBundled else { plan = VoiceDownloadPlan(missing: []); return }
        let present = verified.filter { FileManager.default.fileExists(atPath: downloadDirectory.appendingPathComponent($0.key).path) }
        plan = VoiceDownloadPlan.voice(manifest: manifest, bundledSizes: bundledSizes, verified: present)
    }

    /// Bytes her voice still needs (0 once it is here).
    var missingBytes: Int { plan.bytes }

    /// Kokoro speaks only when every voice file is here and checked, and the crash guard has not stopped it
    /// (AmikaCore ReplyAudio): otherwise the reply goes as text and nothing claims to speak.
    var voiceReady: Bool {
        guard PhoneModels.manifest != nil else { return false }
        return ReplyAudio.decide(voice: plan, guardDisabled: guardState.disabled) == .kokoro
    }
    var vadReady: Bool { vadBundled || hasAll(LiteModelGroup.vad) }

    @ObservationIgnored private var manifestLocals: [String: Set<String>] = [:]

    private func hasAll(_ groups: Set<String>) -> Bool {
        let wanted = groups.flatMap { manifestLocals[$0] ?? [] }
        return !wanted.isEmpty && wanted.allSatisfy { verified[$0] != nil && FileManager.default.fileExists(atPath: downloadDirectory.appendingPathComponent($0).path) }
    }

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

    /// The groups this build still has to download: her voice (not in the .ipa since ipa-room), and the VAD only in a
    /// build without it.
    private var neededGroups: Set<String> {
        (voiceBundled ? [] : LiteModelGroup.voice).union(vadBundled ? [] : LiteModelGroup.vad)
    }

    /// Fetches her voice (about 95 MB): with her mind (MindDownload, over Wi-Fi unless the person allowed cellular), or
    /// on its own from Settings when the Mac is her brain (under the App Store's 200 MB cellular ask, so any network).
    /// From the pinned public URL, else from the Bridge when one is paired. `progress`: bytes of her voice done so far.
    /// True once every file is here and checked. Pause ends it with the files fetched so far kept.
    @discardableResult
    func download(bridge client: BridgeClient?, allowCellular: Bool = true,
                  progress: (@MainActor @Sendable (Int) -> Void)? = nil) async -> Bool {
        guard !running else { return false }  // one run at a time: `downloading` says one is on its way
        guard !neededGroups.isEmpty, !voiceReadyIgnoringGuard else { refreshStatus(); return true }
        running = true
        pauseAsked = false
        defer { running = false }
        return await run(bridge: client, allowCellular: allowCellular, progress: progress)
    }

    /// Pause: the file in flight is dropped (each is fetched whole and checked); the ones already here are kept.
    func pause() {
        guard running else { return }
        pauseAsked = true
        session?.invalidateAndCancel()
    }

    private var voiceReadyIgnoringGuard: Bool { plan.isComplete && (vadBundled || hasAll(LiteModelGroup.vad)) }

    private func run(bridge client: BridgeClient?, allowCellular: Bool, progress: (@MainActor @Sendable (Int) -> Void)?) async -> Bool {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.allowsCellularAccess = allowCellular
        configuration.allowsExpensiveNetworkAccess = allowCellular
        configuration.allowsConstrainedNetworkAccess = allowCellular
        let session = URLSession(configuration: configuration)
        self.session = session
        defer {
            session.finishTasksAndInvalidate()
            self.session = nil
        }
        if let (manifest, urls) = Self.pinnedFiles() {
            let outcome = await download(manifest, progress: progress, fetch: { file in
                guard let url = urls[file.local] else { throw LiteVoiceError.badManifest }
                let (data, response) = try await session.data(from: url)
                // HF's 302 to its CDN is followed; bytes from any other host are refused (and SHA-256 checked below).
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      let final = response.url, PhoneModelManifest.allowsRedirect(to: final) else { throw LiteVoiceError.network }
                return data
            })
            if pauseAsked || outcome != .network || client == nil { return outcome == nil }
        }
        guard let client, !pauseAsked else { return false }
        do {
            let manifest = try await client.modelManifest()
            return await download(manifest, progress: progress, fetch: { try await client.modelFile($0) }) == nil
        } catch {
            state = .failed(.network, done: 0, total: missingBytes)
            return false
        }
    }

    /// Nil when every file is there and checked; else why it stopped (the state says so too).
    private func download(_ manifest: LiteModelManifest, progress: (@MainActor @Sendable (Int) -> Void)?,
                          fetch: (LiteModelFile) async throws -> Data) async -> VoiceDownloadFailure? {
        remember(manifest)
        let plan = LiteModelPlan(manifest: manifest, groups: neededGroups, verified: verified)
        let total = plan.bytes
        var done = 0
        state = .downloading(done: 0, total: total)
        progress?(0)
        defer { kokoro = nil }  // new files: load again
        for file in plan.missing {
            if pauseAsked {
                state = .paused(done: done, total: total)
                return .network
            }
            do {
                guard LiteModelPlan.isSafe(file.local) else { throw LiteVoiceError.badManifest }
                let data = try await fetch(file)
                guard SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == file.sha256 else {
                    throw LiteVoiceError.checksum
                }
                let target = downloadDirectory.appendingPathComponent(file.local)
                do {
                    try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try data.write(to: target, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                } catch {
                    throw LiteVoiceError.disk
                }
                try? ModelSealer().seal(target)  // out of backups, like her mind's file
                verified[file.local] = file.sha256
                saveRecord()
                refreshPlan()
                done += file.size
                state = .downloading(done: done, total: total)
                progress?(done)
            } catch {
                if pauseAsked {
                    state = .paused(done: done, total: total)
                    return .network
                }
                let reason = Self.failure(error)
                state = .failed(reason, done: done, total: total)
                return reason
            }
        }
        refreshStatus()
        return nil
    }

    private static func failure(_ error: Error) -> VoiceDownloadFailure {
        switch error {
        case LiteVoiceError.checksum: return .checksum
        case LiteVoiceError.disk: return .disk
        default: return .network
        }
    }

    private func remember(_ manifest: LiteModelManifest) {
        manifestLocals = Dictionary(grouping: manifest.files, by: \.group).mapValues { Set($0.map(\.local)) }
        saveRecord()
    }

    private func refreshStatus() {
        if voiceBundled {
            state = .inTheApp
        } else if plan.isComplete {
            state = .ready
        } else if case .failed = state {
            return  // says why until the next try
        } else if case .paused = state {
            return
        } else {
            state = .notDownloaded(bytes: missingBytes)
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
        state = .notDownloaded(bytes: 0)  // a stopped download's line goes with its files
        verified = [:]  // its record went with the folder
        manifestLocals = [:]
        refreshPlan()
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
            let voice = kokoro ?? KokoroVoice(modelsDirectory: voiceDirectory)
            kokoro = voice
            let started = Date()
            let speech = try await voice.speak(text)
            guard !speech.pcm16.isEmpty else { return nil }
            // Her checkup's made-up lines (CheckupSeal) leave no Lab timing and plan no mouth (review-63 item 2).
            if !CheckupSeal.active {
                synthesisMs = Array((synthesisMs + [Date().timeIntervalSince(started) * 1000]).suffix(20))
                publishLab?(.timings(.kokoroSynthesisMs, synthesisMs, at: Date().timeIntervalSince1970))
                // The 3D look plans its mouth from the same tokens when this audio plays on the iPhone (Live3DSpeech).
                Live3DSpeech.shared.prepared(text: text, tokens: speech.tokens, durations: speech.durations, seconds: speech.seconds)
                AliveVoice.shared.made(text, tokens: speech.tokens, durations: speech.durations, pcm: speech.pcm16)
            }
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
        let model = vadDirectory.appendingPathComponent("silero-vad-coreml/silero-vad-unified-256ms-v6.2.1.mlmodelc")
        listener.start(id: id, seconds: seconds, model: model, stop: stop)
    }

    func stopListening() { listener.stop() }
}

enum LiteVoiceError: Error {
    case badManifest
    case checksum
    /// The host did not answer 200, or the bytes came from off Hugging Face.
    case network
    /// The file could not be written (a full disk).
    case disk
    /// No microphone format (0 Hz, as during a route change): no tap is installed on it.
    case noMicrophone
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
        // No microphone format yet (0 Hz, as during a route change): installTap raises on it (crash-audit item 9).
        guard AudioFrames.usable(rate: source.sampleRate, channels: source.channelCount) else { throw LiteVoiceError.noMicrophone }
        guard let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(SpeechStartDetector.sampleRate),
                                         channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: source, to: target) else { throw LiteVoiceError.badManifest }
        let size = SpeechStartDetector.chunkSize
        input.installTap(onBus: 0, bufferSize: 4096, format: source) { [weak self] buffer, _ in
            guard let self else { return }
            guard let capacity = AudioFrames.capacity(frames: Int(buffer.frameLength), from: source.sampleRate, to: target.sampleRate),
                  let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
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

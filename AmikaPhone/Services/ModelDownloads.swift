// Her model files on the iPhone without a Mac (docs/briefs/phone-ship.md). The manifest (PhoneModels/phone_models.json)
// ships in the app; her voice and VAD are bundled (PhoneModels/voice, fetched and SHA-256 checked by phone_models.py
// in ipa.yml); her mind downloads once from the manifest's pinned URL (Hugging Face: the one public host allowed for
// model weights), through a background URLSession, after he has seen its size and licence, over Wi-Fi unless he allows
// cellular. AmikaCore ModelFetcher decides everything (resume, SHA-256, retry); this file is only URLSession and the
// file attributes. Written on Linux; compiled and judged by the macOS CI. On his iPhone: not measured (download time,
// whether iOS resumes after a force-quit, battery).
import CryptoKit
import Foundation
import Network
import AmikaCore
import os

enum PhoneModels {
    /// The manifest the app was built with.
    static let manifest: PhoneModelManifest? = {
        guard let url = Bundle.main.url(forResource: "phone_models", withExtension: "json", subdirectory: "PhoneModels"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(PhoneModelManifest.self, from: data)
    }()

    /// The bundled voice folder (PhoneModels/voice), when the build fetched it.
    static let bundledVoice: URL? = Bundle.main.resourceURL?.appendingPathComponent("PhoneModels/voice", isDirectory: true)

    /// local path -> size of each bundled file present.
    static func bundledSizes() -> [String: Int] {
        guard let manifest, let root = bundledVoice else { return [:] }
        var sizes: [String: Int] = [:]
        for file in manifest.bundledFiles {
            let path = root.appendingPathComponent(file.local).path
            if let size = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.intValue {
                sizes[file.local] = size
            }
        }
        return sizes
    }

    /// Application Support/PhoneModels: her mind (and a voice downloaded by a build without the bundle).
    static let directory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("PhoneModels", isDirectory: true)
    }()

    static let log = Logger(subsystem: "amika.phone", category: "models")

    /// Ids and byte counts only (ModelFetchEvent): never a path, a URL or anything of his.
    static func record(_ event: ModelFetchEvent) {
        log.info("\(String(describing: event), privacy: .public)")
    }
}

/// Out of iCloud and Finder backups, and readable once the phone has been unlocked after boot (a Watch turn with the
/// phone locked in his pocket can still load her).
struct ModelSealer: ModelFileSealer {
    func seal(_ url: URL) throws {
        var target = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try target.setResourceValues(values)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                              ofItemAtPath: url.path)
    }
}

/// CryptoKit's SHA-256 (hardware-accelerated) for the 2.5 GB file.
struct CryptoHasher: ModelHasher {
    private var hasher = SHA256()
    mutating func update(_ data: Data) { hasher.update(data: data) }
    mutating func finish() -> String { hasher.finalize().map { String(format: "%02x", $0) }.joined() }
}

/// A background URLSession: the download goes on while the app is suspended, and a cut one leaves resume data.
/// One transfer at a time. Every finished file is moved into PhoneModels/landed with a record on disk inside the
/// delegate callback (AmikaCore LandedTransferStore, fable-review-app item 9), so one that ends while no one waits (the
/// app was relaunched, or ended before start()) is handed to the next `transfer` call, even after the app ended.
final class BackgroundModelTransport: NSObject, ModelTransport, URLSessionDownloadDelegate, @unchecked Sendable {
    /// Two background sessions: a session's network rules are fixed when it is made, and resume data can't carry
    /// new ones. Wi-Fi only (the default), and one that may use cellular once he allowed it.
    static let wifiSessionID = "amika.models.download"
    static let cellularSessionID = "amika.models.download.cellular"
    static let shared = BackgroundModelTransport()

    private let lock = NSLock()
    private var waiting: [Int: (continuation: CheckedContinuation<ModelTransfer, Error>, startsAt: Int, progress: @Sendable (Int) -> Void)] = [:]
    private var resumedTasks: Set<Int> = []  // started from resume data (ModelTransportError.ended reads a refusal)
    private var finishEvents: [String: () -> Void] = [:]
    /// Sessions whose events ended before handleEvents was waiting for them (swiftui-pro round 2). Under `lock`.
    private var eventsEndedEarly: Set<String> = []
    private var _allowsCellular = false
    var allowsCellular: Bool {
        get { lock.withLock { _allowsCellular } }
        set { lock.withLock { _allowsCellular = newValue } }
    }
    // Made once, in init (a lazy var would race between the delegate queue and the caller).
    private var wifiSession: URLSession!
    private var cellularSession: URLSession!
    private var session: URLSession { allowsCellular ? cellularSession : wifiSession }

    override private init() {
        super.init()
        wifiSession = makeSession(Self.wifiSessionID, cellular: false)
        cellularSession = makeSession(Self.cellularSessionID, cellular: true)
    }

    private func makeSession(_ id: String, cellular: Bool) -> URLSession {
        let configuration = URLSessionConfiguration.background(withIdentifier: id)
        configuration.isDiscretionary = false
        configuration.sessionSendsLaunchEvents = true
        configuration.allowsCellularAccess = cellular
        configuration.allowsExpensiveNetworkAccess = cellular
        configuration.allowsConstrainedNetworkAccess = cellular
        configuration.urlCache = nil
        return URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    }

    /// Durable, not tmp: iOS may purge tmp while the app is gone. Removed with the model files (MindDownload.wipe).
    let landed = LandedTransferStore(directory: PhoneModels.directory.appendingPathComponent("landed", isDirectory: true),
                                     seal: { try ModelSealer().seal($0) })

    /// AmikaPhoneApp's `.backgroundTask(.urlSession(...))`: iOS relaunched the app for one session's events.
    func handleEvents(_ identifier: String) async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            // Both sessions exist since `shared` was made, so their events arrive and end with urlSessionDidFinishEvents.
            // Those may already have ended (swiftui-pro round 2): then this returns at once, not never. A second call for
            // the same session lets the first one go rather than leak it.
            let (endedEarly, earlier) = lock.withLock { () -> (Bool, (() -> Void)?) in
                if eventsEndedEarly.remove(identifier) != nil { return (true, nil) }
                let earlier = finishEvents.removeValue(forKey: identifier)
                finishEvents[identifier] = { done.resume() }
                return (false, earlier)
            }
            earlier?()
            if endedEarly { done.resume() }
        }
    }

    func transfer(_ request: ModelRequest, progress: @escaping @Sendable (Int) -> Void) async throws -> ModelTransfer {
        if let earlier = lock.withLock({ landed.take() }) {
            switch earlier {
            case .success(let transfer): return transfer
            case .failure(.interrupted(let data?)) where !isResume(request): return try await transfer(.resume(data, url(of: request)), progress: progress)
            case .failure: break
            }
        }
        // iOS kept the transfer going while the app was gone (it does unless he force-quit it): wait for that one.
        for session in [wifiSession!, cellularSession!] {
            if let running = await session.allTasks.compactMap({ $0 as? URLSessionDownloadTask }).first(where: { $0.state == .running }) {
                return try await withCheckedThrowingContinuation { continuation in
                    // It may have ended between the look above and now, with no one waiting (swiftui-pro round 2: this then
                    // waited forever). Its file is recorded under the same lock, so either it is here or its callback finds us.
                    let early = lock.withLock { () -> Result<ModelTransfer, ModelTransportError>? in
                        if let landedMeanwhile = landed.take() { return landedMeanwhile }
                        guard running.state == .running || running.state == .suspended else { return .failure(.network) }
                        waiting[running.taskIdentifier] = (continuation, 0, progress)
                        return nil
                    }
                    if let early { continuation.resume(with: early.mapError { $0 as Error }) }
                }
            }
        }
        let task: URLSessionDownloadTask
        var startsAt = 0
        switch request {
        case .fresh(let url):
            task = session.downloadTask(with: url)
        case .resume(let data, _):
            task = session.downloadTask(withResumeData: data)
        case .range(let url, let from):
            var ranged = URLRequest(url: url)
            ranged.setValue("bytes=\(from)-", forHTTPHeaderField: "Range")
            task = session.downloadTask(with: ranged)
            startsAt = from
        }
        return try await withCheckedThrowingContinuation { continuation in
            lock.withLock {
                waiting[task.taskIdentifier] = (continuation, startsAt, progress)
                if isResume(request) { resumedTasks.insert(task.taskIdentifier) }
            }
            task.resume()
        }
    }

    /// Pause: the running transfer ends with resume data (ModelFetcher keeps it on disk).
    func pause() {
        for session in [wifiSession!, cellularSession!] {
            session.getAllTasks { tasks in
                for case let task as URLSessionDownloadTask in tasks { task.cancel(byProducingResumeData: { _ in }) }
            }
        }
    }

    private func isResume(_ request: ModelRequest) -> Bool {
        if case .resume = request { return true }
        return false
    }

    private func url(of request: ModelRequest) -> URL {
        switch request {
        case .fresh(let url), .resume(_, let url), .range(let url, _): return url
        }
    }

    // MARK: URLSessionDownloadDelegate

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let report = lock.withLock { waiting[downloadTask.taskIdentifier]?.progress }
        report?(Int(totalBytesWritten))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // The file at `location` is deleted when this returns: move it now.
        let status = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        let entry = lock.withLock { () -> (continuation: CheckedContinuation<ModelTransfer, Error>, startsAt: Int, progress: @Sendable (Int) -> Void)? in
            resumedTasks.remove(downloadTask.taskIdentifier)
            return waiting.removeValue(forKey: downloadTask.taskIdentifier)
        }
        guard (200..<300).contains(status) else {
            finish(entry, .failure(.http(status)))
            return
        }
        do {
            // 206: the bytes from the asked offset; 200: the whole file (a resume from resume data, or a server
            // that ignored the range).
            let startsAt = status == 206 ? Self.rangeStart(downloadTask.response) ?? entry?.startsAt ?? 0 : 0
            // Where the bytes came from after HF's 302 to its CDN: AmikaCore refuses any host but hf.co and
            // huggingface.co (PhoneModelManifest.allowsRedirect). A background session follows redirects itself.
            let final = downloadTask.response?.url ?? downloadTask.currentRequest?.url
            // Moved and recorded on disk before this callback returns, whether or not anyone waits.
            let kept = try lock.withLock { try landed.keep(file: location, startsAt: startsAt, finalURL: final) }
            finish(entry, .success(kept))
        } catch {
            finish(entry, .failure(.network))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }  // success was handled in didFinishDownloadingTo
        let (entry, resumed) = lock.withLock { () -> ((continuation: CheckedContinuation<ModelTransfer, Error>, startsAt: Int, progress: @Sendable (Int) -> Void)?, Bool) in
            (waiting.removeValue(forKey: task.taskIdentifier), resumedTasks.remove(task.taskIdentifier) != nil)
        }
        let nsError = error as NSError
        let resumeData = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data
        let cancelled = nsError.domain == NSURLErrorDomain && nsError.code == URLError.Code.cancelled.rawValue
        finish(entry, .failure(.ended(resumed: resumed, resumeData: resumeData, cancelled: cancelled)))
    }

    /// iOS asks this only outside background sessions (it follows their redirects itself); where it asks, a redirect
    /// off Hugging Face is refused here too.
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        guard let url = request.url, PhoneModelManifest.allowsRedirect(to: url) else { return nil }
        return request
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        let done = lock.withLock { () -> (() -> Void)? in
            guard let id = session.configuration.identifier else { return nil }
            guard let waiter = finishEvents.removeValue(forKey: id) else {
                eventsEndedEarly.insert(id)  // handleEvents comes after: it returns at once
                return nil
            }
            return waiter
        }
        DispatchQueue.main.async { done?() }
    }

    private func finish(_ entry: (continuation: CheckedContinuation<ModelTransfer, Error>, startsAt: Int, progress: @Sendable (Int) -> Void)?,
                        _ result: Result<ModelTransfer, ModelTransportError>) {
        guard let entry else {
            // No one waits (the app was relaunched): a finished file is already recorded on disk; resume data is kept
            // there too. The next run picks either up, even after the app ended.
            if case .failure(.interrupted(let data?)) = result { lock.withLock { try? landed.keepInterrupted(resumeData: data) } }
            return
        }
        entry.continuation.resume(with: result.mapError { $0 as Error })
    }

    /// "Content-Range: bytes 1000-2499/2500" -> 1000.
    static func rangeStart(_ response: URLResponse?) -> Int? {
        guard let header = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Range"),
              let range = header.split(separator: " ").last?.split(separator: "-").first else { return nil }
        return Int(range)
    }
}

/// Settings and Home: her mind's download. Asks first (size, licence, Wi-Fi), then fetches with AmikaCore ModelFetcher.
@MainActor
@Observable
final class MindDownload {
    static let shared = MindDownload()

    private enum Keys {
        static let consent = MindDownload.consentKey
        /// Her eyes' own yes (phone-look): given with her mind's at the ask, or on their own when her mind was asked
        /// for before her eyes were part of the download (no 851 MB comes down unasked).
        static let eyesConsent = "amika.eyes.consent"
    }
    /// Nonisolated: a constant, read by the debug UITestStart as the app starts.
    nonisolated static let consentKey = "amika.mind.consent"

    private(set) var network: NetworkKind = .offline
    private(set) var done: Int?

    /// A write callback's byte count, kept only when the shown progress moves a tenth of a percent (swiftui-pro round 1):
    /// every tab reads `done` through PhoneSetup.showsLiteBanner, and URLSession calls back many times a second.
    func noteProgress(_ bytes: Int) {
        if let done, !MindProgressStep.moved(from: done, to: bytes, total: total) { return }
        done = bytes
    }
    private(set) var running = false
    private(set) var failure: ModelFetchFailure?
    private(set) var ready = false
    /// The launch's check of her file (refreshReady): `readyChecked` waits for it.
    @ObservationIgnored private var firstCheck: Task<Void, Never>?
    /// Settings > "Keep downloaded model files" (ModelKeep; survives Delete All).
    var keepFiles = UserDefaults.standard.object(forKey: ModelKeep.key) as? Bool ?? ModelKeep.defaultKeep {
        didSet { UserDefaults.standard.set(keepFiles, forKey: ModelKeep.key) }
    }

    private var consent: MindDownloadConsent?  // observed: the gate (and the card) follow it
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var fetcher: ModelFetcher?
    /// Bumped by wipe(): a run begun before Delete All ends without setting `ready` or `failure` (review S1).
    @ObservationIgnored private var wipes = 0

    var mind: PhoneModelEntry? { Self.seed != nil ? Self.seededMind : PhoneModels.manifest?.mind }

    // MARK: Her eyes (docs/briefs/phone-look.md): Gemma 3's projector, downloaded after her mind, never bundled.

    /// Her eyes in the manifest; nil in UI-test seeds and in a manifest without them.
    var eyes: PhoneModelEntry? { Self.seed != nil ? nil : PhoneModels.manifest?.eyes }
    private(set) var eyesReady = false
    private(set) var eyesDone: Int?
    private(set) var eyesRunning = false
    private(set) var eyesFailed = false
    private(set) var eyesConsent = UserDefaults.standard.bool(forKey: Keys.eyesConsent)
    @ObservationIgnored private var eyesFetcher: ModelFetcher?
    /// Her eyes' file, once there and checked: her engine's projector.
    var eyesFile: URL? { eyesReady ? eyes?.files.first.map { PhoneModels.directory.appendingPathComponent($0.local) } : nil }
    /// The line for her eyes under her mind's status (nil once they are here, or with none in the manifest).
    var eyesLine: String? {
        ready ? MindDownloadText.eyesLine(ready: eyesReady, done: eyesDone, bytes: eyes?.bytes, failed: eyesFailed) : nil
    }
    /// Her mind is here and her eyes wait for their own yes.
    var eyesAsk: Bool { ready && eyes != nil && !eyesReady && !eyesConsent && Self.seed == nil }

    /// Her eyes' own yes (her mind came before they were part of the download).
    func acceptEyes() {
        eyesConsent = true
        UserDefaults.standard.set(true, forKey: Keys.eyesConsent)
        startEyes()
    }

    /// After her mind: her eyes, with the same network rules, once they have a yes.
    func startEyes() {
        guard Self.seed == nil, ready, !eyesReady, !eyesRunning, eyesConsent, case .go(let cellular) = gate,
              let manifest = PhoneModels.manifest, let eyes, let file = eyes.files.first else { return }
        eyesRunning = true
        eyesFailed = false
        BackgroundModelTransport.shared.allowsCellular = cellular
        let fetcher = eyesFetcher ?? ModelFetcher(model: eyes.id, file: file, manifest: manifest, directory: PhoneModels.directory,
                                                  transport: BackgroundModelTransport.shared, sealer: ModelSealer(),
                                                  hasher: { CryptoHasher() }, log: { PhoneModels.record($0) },
                                                  progress: { bytes in Task { @MainActor in MindDownload.shared.noteEyesProgress(bytes) } })
        eyesFetcher = fetcher
        let wipesBefore = wipes
        Task {
            let outcome = await fetcher.run()
            eyesRunning = false
            guard wipes == wipesBefore else { return }
            switch outcome {
            case .ready: eyesReady = true; eyesDone = nil
            case .interrupted: break
            case .failed: eyesFailed = true; eyesDone = nil
            }
        }
    }

    func retryEyes() {
        Task {
            await eyesFetcher?.reset()
            eyesFailed = false
            startEyes()
        }
    }

    func noteEyesProgress(_ bytes: Int) {
        if let eyesDone, !MindProgressStep.moved(from: eyesDone, to: bytes, total: eyes?.bytes ?? 0) { return }
        eyesDone = bytes
    }

    #if DEBUG
    /// -AmikaUITest -AmikaSeedMindDownload ask|progress: a made-up 2.5 GB mind and no network at all, so
    /// MindDownloadUITests can audit the card in each state (debug builds only). `-AmikaStartState mindReady`
    /// (UITestStart): the same made-up mind, ready (no file on disk; she is not loaded from it).
    static let seed: String? = {
        let args = ProcessInfo.processInfo.arguments
        if UITestStartState.named(in: args)?.mindPresent == true { return "ready" }
        guard args.contains("-AmikaUITest"), let i = args.firstIndex(of: "-AmikaSeedMindDownload"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }()
    #else
    static let seed: String? = nil
    #endif

    private static let seededMind = PhoneModelEntry(
        id: PhoneModelEntry.mindID, name: "Test mind", role: "mind", version: "test", licence: "Apache-2.0",
        licenceURL: "https://huggingface.co/example/test-mind", delivery: .downloaded,
        files: [PhoneModelFile(local: "mind/model.gguf", url: "https://huggingface.co/example/test-mind/model.gguf",
                               sha256: String(repeating: "0", count: 64), size: 2_500_000_000)])
    var total: Int { mind?.bytes ?? 0 }
    var gate: MindDownloadGate { MindDownloadGate.decide(mind: mind, consent: consent, network: network) }
    /// The file to load, once it is there and checked.
    var file: URL? { ready ? mind?.files.first.map { PhoneModels.directory.appendingPathComponent($0.local) } : nil }

    private init() {
        if let seed = Self.seed {  // UI tests: a fixed state, nothing started, no network watched
            network = .wifi
            if seed == "progress" {
                consent = MindDownloadConsent(sha256: Self.seededMind.files[0].sha256)
                done = 1_050_000_000
            }
            #if DEBUG
            if seed == "ready" {
                consent = MindDownloadConsent(sha256: Self.seededMind.files[0].sha256)
                ready = true
            }
            #endif
            return
        }
        consent = UserDefaults.standard.data(forKey: Keys.consent).flatMap { try? JSONDecoder().decode(MindDownloadConsent.self, from: $0) }
        monitor.pathUpdateHandler = { @Sendable [weak self] path in
            let kind: NetworkKind = path.status != .satisfied ? .offline
                : (path.isExpensive || path.isConstrained) ? .cellular : .wifi
            Task { @MainActor [weak self] in self?.networkChanged(kind) }
        }
        monitor.start(queue: DispatchQueue(label: "amika.models.network"))
        firstCheck = Task { await refreshReady() }
    }

    /// Waits until the launch's check of her file has ended (at once after it). A background relaunch's first Watch
    /// Talk must not read `file` as nil while the check is still running (fable-app review item 4).
    func readyChecked() async { await firstCheck?.value }

    /// He saw the size and licence and said yes.
    func accept(allowCellular: Bool) {
        guard let sha = mind?.files.first?.sha256 else { return }
        consent = MindDownloadConsent(sha256: sha, allowCellular: allowCellular)
        eyesConsent = eyes != nil  // the ask showed her eyes' own size beside her mind's (MindDownloadText.eyesParagraph)
        guard Self.seed == nil else {
            #if DEBUG
            if Self.seed == "fakehost" { fakeHostDownload() }  // easy-setup's UI test (FakeModelHost)
            #endif
            return
        }
        if let data = try? JSONEncoder().encode(consent) { UserDefaults.standard.set(data, forKey: Keys.consent) }
        UserDefaults.standard.set(eyesConsent, forKey: Keys.eyesConsent)
        start()
    }

    func start() {
        guard Self.seed == nil, !running, !ready, case .go(let cellular) = gate, let manifest = PhoneModels.manifest, let mind,
              let file = mind.files.first else { return }
        running = true
        failure = nil
        BackgroundModelTransport.shared.allowsCellular = cellular
        let fetcher = fetcher ?? ModelFetcher(model: mind.id, file: file, manifest: manifest, directory: PhoneModels.directory,
                                              transport: BackgroundModelTransport.shared, sealer: ModelSealer(),
                                              hasher: { CryptoHasher() }, log: { PhoneModels.record($0) },
                                              progress: { bytes in Task { @MainActor in MindDownload.shared.noteProgress(bytes) } })
        self.fetcher = fetcher
        let wipesBefore = wipes
        Task {
            let outcome = await fetcher.run()
            running = false
            guard wipes == wipesBefore else { return }  // Delete All came meanwhile: no consent on record
            switch outcome {
            case .ready: ready = true; done = nil; startEyes()  // her eyes next, when they have a yes
            case .interrupted: break  // resumes when the network allows (networkChanged) or he taps Resume
            case .failed(let reason): failure = reason; done = nil
            }
        }
    }

    func pause() { BackgroundModelTransport.shared.pause() }

    #if DEBUG
    /// -AmikaSeedMindDownload fakehost (easy-setup's UI test): the made-up mind "downloads" from FakeModelHost in
    /// about three seconds, nothing on the network. The host's log shows each request it was sent.
    private func fakeHostDownload() {
        guard !running, !ready, let file = mind?.files.first else { return }
        FakeModelHost.shared.requested(file.url)
        running = true
        let wipesBefore = wipes
        Task {
            for step in 1...10 where wipes == wipesBefore {
                try? await Task.sleep(for: .milliseconds(300))
                done = total / 10 * step
            }
            running = false
            done = nil
            if wipes == wipesBefore { ready = true }  // as the real run: not after Delete All (review S1)
        }
    }
    #endif

    /// After two checksum failures: he asks to try again.
    func retry() {
        Task {
            await fetcher?.reset()
            failure = nil
            start()
        }
    }

    /// Delete All and Delete Lite Data: the files go only when Settings says so; his consent always goes.
    /// A download in flight stops first, whatever is kept: with the files kept it went on with no consent on record,
    /// the card offered Download for a file already coming, and `ready` came true later (review S1, D-290). A stopped
    /// download's failure goes too (S3): the next first run starts clean.
    func wipe() {
        wipes += 1
        pause()
        failure = nil
        consent = nil
        UserDefaults.standard.removeObject(forKey: Keys.consent)
        eyesConsent = false
        eyesFailed = false
        UserDefaults.standard.removeObject(forKey: Keys.eyesConsent)
        guard ModelKeep.removesFiles(setting: UserDefaults.standard.object(forKey: ModelKeep.key) as? Bool) else { return }
        try? FileManager.default.removeItem(at: PhoneModels.directory)
        fetcher = nil
        ready = false
        done = nil
        eyesFetcher = nil
        eyesReady = false
        eyesDone = nil
    }

    private func networkChanged(_ kind: NetworkKind) {
        network = kind
        if case .go = gate, !running, !ready, failure == nil, consent != nil { start() }
        if case .go = gate, ready, !eyesRunning, !eyesReady, !eyesFailed, consent != nil { startEyes() }
    }

    private func refreshReady() async {
        guard let manifest = PhoneModels.manifest, let mind, let file = mind.files.first else { return }
        let probe = ModelFetcher(model: mind.id, file: file, manifest: manifest, directory: PhoneModels.directory,
                                 transport: BackgroundModelTransport.shared, sealer: ModelSealer())
        ready = await probe.isReady()
        if let eyes, let eyesFile = eyes.files.first {
            let eyesProbe = ModelFetcher(model: eyes.id, file: eyesFile, manifest: manifest, directory: PhoneModels.directory,
                                         transport: BackgroundModelTransport.shared, sealer: ModelSealer())
            eyesReady = await eyesProbe.isReady()
        }
        if ready, !eyesReady, consent != nil { startEyes() }  // a relaunch: her eyes go on where they were
    }
}

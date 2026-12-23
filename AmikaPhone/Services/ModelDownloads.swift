// Her model files on the iPhone without a Mac (docs/briefs/phone-ship.md). The manifest (PhoneModels/phone_models.json)
// ships in the app; the VAD and the crisis screen are bundled (PhoneModels/voice, fetched or built and SHA-256 checked
// in ipa.yml); her mind downloads once from the manifest's pinned URL (Hugging Face: the one public host allowed for
// model weights), through a background URLSession, after they have seen its size and licence, over Wi-Fi unless they
// allow cellular. Her Kokoro voice comes with it (ipa-room): one ask with both sizes, one progress line, the voice
// first (LiteVoice), then her mind. AmikaCore ModelFetcher decides everything (resume, SHA-256, retry); this file is
// only URLSession and the file attributes. Written on Linux; compiled and judged by the macOS CI. On their iPhone: not
// measured (download time, whether iOS resumes after a force-quit, battery).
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
final class BackgroundModelTransport: NSObject, ModelTransport, MindSessions, URLSessionDownloadDelegate, @unchecked Sendable {
    /// Two background sessions: a session's network rules are fixed when it is made, and resume data can't carry
    /// new ones. Wi-Fi only (the default), and one that may use cellular once he allowed it.
    static let wifiSessionID = "amika.models.download"
    static let cellularSessionID = "amika.models.download.cellular"
    static let shared = BackgroundModelTransport()

    private let lock = NSLock()
    private var waiting: [Int: (continuation: CheckedContinuation<ModelTransfer, Error>, startsAt: Int, progress: @Sendable (Int) -> Void)] = [:]
    private var resumedTasks: Set<Int> = []  // started from resume data (ModelTransportError.ended reads a refusal)
    /// Wi-Fi-only transfers cancelled for cellular (SurvivingTransfer): their resume data went on in the cellular
    /// session, so their ending is not kept as one to resume. Under `lock`.
    private var discarded: Set<Int> = []
    private var finishEvents: [String: () -> Void] = [:]
    /// Sessions whose events ended before handleEvents was waiting for them (swiftui-pro round 2). Under `lock`.
    private var eventsEndedEarly: Set<String> = []
    private var _allowsCellular = false
    /// The NSURLErrorDomain code of the last transfer that ended in error (nil: not a URL error), so the line can say
    /// why it stopped (first-run step 8, MindPause.ended). A code only: no URL, no message. Under `lock`.
    private var _lastEndCode: Int?
    var lastEndCode: Int? { lock.withLock { _lastEndCode } }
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
            // Newer than any resume data the fetcher has: it was written after that transfer began.
            case .failure(.interrupted(let data?)): return try await transfer(.resume(data, url(of: request)), progress: progress)
            case .failure: break
            }
        }
        // iOS kept the transfer going while the app was gone (it does unless he force-quit it): wait for that one. Once
        // cellular is allowed, a Wi-Fi-only one left alive (a relaunch, or an older build's) is cancelled and the bytes
        // go on in the cellular session (AmikaCore SurvivingTransfer, review-56 M1).
        let plan = await SurvivingTransfer.plan(request, allowsCellular: allowsCellular, sessions: self)
        if let adopt = plan.adopt, let running = await liveTask(adopt) {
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
        let request = plan.request
        // One that was ending while this looked (iOS hands back a force-quit app's transfer as the sessions are made).
        if lock.withLock({ landed.held() }) != nil { return try await transfer(request, progress: progress) }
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

    /// What the next `transfer` takes over: a transfer kept on disk, or one iOS kept going (ModelTransport.held).
    func held() async -> Int? {
        if let bytes = lock.withLock({ landed.held() }) { return bytes }
        for kind in [MindSession.wifi, .cellular] {
            if let running = await liveTask(kind) { return Int(running.countOfBytesReceived) }
        }
        return nil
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

    // MARK: MindSessions (AmikaCore SurvivingTransfer)

    private func urlSession(_ kind: MindSession) -> URLSession { kind == .wifi ? wifiSession : cellularSession }

    private func liveTask(_ kind: MindSession) async -> URLSessionDownloadTask? {
        await urlSession(kind).allTasks.compactMap { $0 as? URLSessionDownloadTask }
            .first { $0.state == .running || $0.state == .suspended }
    }

    func hasLiveTask(_ session: MindSession) async -> Bool { await liveTask(session) != nil }

    /// Cancels the session's live transfers; the first one's resume data. No one waits on them (this run never
    /// started them), so their completion hands nothing on.
    func cancelLive(_ session: MindSession) async -> Data? {
        let tasks = await urlSession(session).allTasks.compactMap { $0 as? URLSessionDownloadTask }
            .filter { $0.state == .running || $0.state == .suspended }
        guard let first = tasks.first else { return nil }
        lock.withLock { for task in tasks { discarded.insert(task.taskIdentifier) } }
        for other in tasks.dropFirst() { other.cancel() }
        return await withCheckedContinuation { (done: CheckedContinuation<Data?, Never>) in
            first.cancel(byProducingResumeData: { @Sendable data in done.resume(returning: data) })
        }
    }

    // MARK: URLSessionDownloadDelegate

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let report = lock.withLock { waiting[downloadTask.taskIdentifier]?.progress }
        report?(Int(totalBytesWritten))
    }

    /// A resume: the byte it really carries on from, before the first new one comes.
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didResumeAtOffset fileOffset: Int64,
                    expectedTotalBytes: Int64) {
        let report = lock.withLock { waiting[downloadTask.taskIdentifier]?.progress }
        report?(Int(fileOffset))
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
            // A resumed transfer's last answer is a 206 for the rest, but its file holds every byte (ModelTransfer.start).
            let size = (try? FileManager.default.attributesOfItem(atPath: location.path)[.size] as? NSNumber)?.intValue
            let startsAt = ModelTransfer.start(
                status: status, contentRange: (downloadTask.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Range"),
                fileBytes: size, asked: entry?.startsAt ?? 0)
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
        let (entry, resumed, dropped) = lock.withLock { () -> ((continuation: CheckedContinuation<ModelTransfer, Error>, startsAt: Int, progress: @Sendable (Int) -> Void)?, Bool, Bool) in
            (waiting.removeValue(forKey: task.taskIdentifier), resumedTasks.remove(task.taskIdentifier) != nil,
             discarded.remove(task.taskIdentifier) != nil)
        }
        // Cancelled for cellular with no one waiting: its bytes went on in the cellular session, so nothing is kept.
        if dropped && entry == nil { return }
        let nsError = error as NSError
        let resumeData = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data
        let cancelled = nsError.domain == NSURLErrorDomain && nsError.code == URLError.Code.cancelled.rawValue
        lock.withLock { _lastEndCode = nsError.domain == NSURLErrorDomain ? nsError.code : nil }
        finish(entry, .failure(.ended(resumed: resumed, resumeData: resumeData, cancelled: cancelled,
                                     code: nsError.domain == NSURLErrorDomain ? nsError.code : 0)),
               bytes: Int(task.countOfBytesReceived))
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
                        _ result: Result<ModelTransfer, ModelTransportError>, bytes: Int? = nil) {
        guard let entry else {
            // No one waits (the app was relaunched): a finished file is already recorded on disk; resume data is kept
            // there too. The next run picks either up, even after the app ended.
            switch result {
            case .failure(.interrupted(let data?)), .failure(.noSpace(let data?)):
                lock.withLock { try? landed.keepInterrupted(resumeData: data, bytes: bytes) }
            default: break
            }
            return
        }
        entry.continuation.resume(with: result.mapError { $0 as Error })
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
        /// The person paused her eyes' download (kept across launches until they resume).
        static let eyesPaused = "amika.eyes.paused"
    }
    /// Nonisolated: a constant, read by the debug UITestStart as the app starts.
    nonisolated static let consentKey = "amika.mind.consent"

    /// The network as the download sees it, from NWPathMonitor's path (AmikaCore MindNetwork: 5G that iOS does not
    /// call expensive is still cellular; the first install's "0% of 2.5 GB" waited on it unseen, first-run brief).
    private(set) var path: MindNetwork = .offline
    var network: NetworkKind { path.kind }
    /// Bytes so far, as the row shows them: never down without `restart` saying why (AmikaCore MindRow).
    private var row = MindRow()
    var done: Int? { row.done }
    var restart: ModelRestart? { row.restart }
    /// Low Power Mode (ProcessInfo), read on PhoneSetup's one-second tick.
    private(set) var lowPower = false
    /// No bytes for MindSpeed.stallAfter seconds while it runs; set on the tick so the screen follows.
    private(set) var stalled = false
    /// The download's speed from the progress callbacks (AmikaCore MindSpeed), on the monotonic clock `now`.
    @ObservationIgnored private var speed = MindSpeed()
    @ObservationIgnored private var lastSampleAt: TimeInterval = -1
    @ObservationIgnored private var now: () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    /// Cellular was allowed while a Wi-Fi-only transfer ran: it stops with resume data and starts again on the session
    /// that may use cellular.
    @ObservationIgnored private var restartAfterStop = false
    /// Her voice's part of the run (bytes come per whole file): never called stalled (MindVoicePhase.stalled), on the
    /// tick or in the shown state (state(spaceShortBy:)); observed so the screens follow when her mind's part begins.
    private(set) var inVoicePart = false

    /// A write callback's byte count of her mind's file, kept only when the shown progress moves a tenth of a percent
    /// (swiftui-pro round 1): every tab reads `done` through PhoneSetup.showsLiteBanner, and URLSession calls back many
    /// times a second. `done` counts her voice first (all of `voicePart` once it is here), then her mind. The speed takes
    /// a sample at most twice a second.
    func noteProgress(_ bytes: Int) {
        let both = VoiceDownloadPlan.done(voiceDone: voicePart, voiceBytes: voicePart, mindDone: bytes, mindBytes: mind?.bytes ?? 0)
        sampleSpeed(both)
        if row.shown(both, total: total) != nil { row.note(both, total: total) }  // set only when it moves: it is observed
    }

    /// The download went back to `bytes` of her mind's file (ModelFetchEvent.startedOver).
    private func noteRestart(_ why: ModelRestart, at bytes: Int) {
        row.startOver(why, at: VoiceDownloadPlan.done(voiceDone: voicePart, voiceBytes: voicePart, mindDone: bytes, mindBytes: mind?.bytes ?? 0))
    }

    /// Her voice's share of this download (ipa-room), fixed when it starts so the line's total does not move as voice
    /// files land; 0 when her voice is already here or the run is a UI test's made-up mind.
    private(set) var voicePart = 0

    /// Her voice's bytes in the ask and the total: the share fixed at start, else what LiteVoice still misses.
    var voiceBytes: Int {
        if voicePart > 0 { return voicePart }
        return Self.seed == nil && !ready ? LiteVoice.shared.missingBytes : 0
    }

    /// Where it stands, in words the screens share (AmikaCore MindDownloadState). `spaceShortBy`: PhoneSetup's.
    func state(spaceShortBy: Int64?) -> MindDownloadState {
        MindDownloadState.of(gate: gate, network: path, lowPower: lowPower, ready: ready, running: running,
                             done: done.map(Int64.init), total: Int64(total), failed: failure,
                             spaceShortBy: spaceShortBy, speed: speed, now: now(), cut: cut,
                             inVoicePart: inVoicePart)
    }

    /// PhoneSetup's tick: Low Power Mode and whether the running download has stalled, written only on a change.
    func tick() {
        guard Self.seed == nil else { return }
        let power = ProcessInfo.processInfo.isLowPowerModeEnabled
        if power != lowPower { lowPower = power }
        let stuck = running && MindVoicePhase.stalled(inVoicePart: inVoicePart, speedStalled: speed.stalled(at: now()))
        if stuck != stalled { stalled = stuck }
    }
    private(set) var running = false
    private(set) var failure: ModelFetchFailure?
    /// Why the last transfer stopped before it finished (their Pause, the connection, or another cut with its code):
    /// "Paused" only when they paused it (first-run step 8). nil while running or before any stop.
    private(set) var cut: MindPause?
    @ObservationIgnored private var pausedByPerson = false
    private(set) var ready = false
    /// The launch's check of her file (refreshReady): `readyChecked` waits for it.
    @ObservationIgnored private var firstCheck: Task<Void, Never>?
    /// Settings > "Keep downloaded model files" (ModelKeep; survives Delete All).
    var keepFiles = UserDefaults.standard.object(forKey: ModelKeep.key) as? Bool ?? ModelKeep.defaultKeep {
        didSet { UserDefaults.standard.set(keepFiles, forKey: ModelKeep.key) }
    }

    private var consent: MindDownloadConsent?  // observed: the gate (and the card) follow it
    /// crash-hunt's Release probe (simulator only, ReleaseProbe): a real small GGUF, ready as a finished download.
    @ObservationIgnored private var probeMind: PhoneModelEntry?
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var fetcher: ModelFetcher?
    /// Bumped by wipe(): a run begun before Delete All ends without setting `ready` or `failure` (review S1).
    @ObservationIgnored private var wipes = 0

    var mind: PhoneModelEntry? { probeMind ?? (Self.seed != nil ? Self.seededMind : PhoneModels.manifest?.mind(for: choice)) }

    /// Settings > Her mind (mind-up, docs/MIND_UP.md): her current mind or the new one. The default is the current one.
    private(set) var choice: HerMindChoice = MindDownload.seed != nil ? .current : HerMindChoice.stored(.standard)
    /// The choices Settings shows: none (no picker) unless this build's manifest has both minds.
    var choices: [HerMindChoice] { Self.seed != nil ? [] : HerMindChoice.offered(by: PhoneModels.manifest) }
    /// The file each choice would load, for the picker's names and sizes.
    func entry(for choice: HerMindChoice) -> PhoneModelEntry? { PhoneModels.manifest?.mind(for: choice) }

    /// They chose a mind in Settings. Not while a download runs (Settings disables the picker then). Each mind keeps its
    /// own file; one not here yet asks first, with its own size and licence (the consent is per file). Her turn in
    /// flight ends on the model it began on; then that model goes and the chosen one is made from its own file
    /// (PhoneHerMind.mindChanged): one model in memory at a time.
    func choose(_ new: HerMindChoice) {
        guard Self.seed == nil, new != choice, !running, choices.contains(new) else { return }
        memoryNote = nil
        MindLoadGuard.storeNote(nil, .standard)
        switchTo(new)
    }

    /// Why the memory guard (MindLoadGuard) sent her back to her current mind, for Settings; kept in UserDefaults so
    /// it is still said after a relaunch, and cleared by the person's next choice or Delete All.
    private(set) var memoryNote: String? = MindDownload.seed != nil ? nil : MindLoadGuard.storedNote(.standard)

    /// The governor refused to load the new mind's file: the app had less memory than its measured peak, or no
    /// reading (PhoneMind's loadCheck, on every load). She goes back to her current mind, and Settings says why.
    func stayOnCurrent(note: String) {
        memoryNote = note
        MindLoadGuard.storeNote(note, .standard)
        guard choice == .new else { return }
        switchTo(.current)
    }

    private func switchTo(_ new: HerMindChoice) {
        new.store(.standard)
        choice = new
        wipes += 1  // a run begun for the other mind ends without setting `ready` or `failure`
        fetcher = nil
        failure = nil
        row.clear()
        voicePart = 0
        ready = false
        firstCheck = Task {
            await refreshReady()
            await PhoneHerMind.shared.mindChanged()
        }
    }

    // MARK: Her eyes (docs/briefs/phone-look.md): Gemma 3's projector, downloaded after her mind, never bundled.

    /// Her eyes in the manifest; nil in UI-test seeds and in a manifest without them.
    var eyes: PhoneModelEntry? { Self.seed != nil ? nil : PhoneModels.manifest?.eyes }
    private(set) var eyesReady = false
    private(set) var eyesDone: Int?
    private(set) var eyesRunning = false
    private(set) var eyesFailed = false
    private(set) var eyesConsent = UserDefaults.standard.bool(forKey: Keys.eyesConsent)
    private(set) var eyesPaused = UserDefaults.standard.bool(forKey: Keys.eyesPaused)
    @ObservationIgnored private var eyesFetcher: ModelFetcher?
    /// Her eyes are Gemma 3's projector: they fit her current mind, not mind-up's bigger one.
    var eyesFit: Bool { choice == .current }
    /// Her eyes' file, once there and checked and fitting the mind chosen now: her engine's projector.
    var eyesFile: URL? {
        eyesReady && eyesFit ? eyes?.files.first.map { PhoneModels.directory.appendingPathComponent($0.local) } : nil
    }
    /// Her eyes' download as AmikaCore reads it (line and action, tested on Linux).
    var eyesState: EyesDownload {
        EyesDownload(bytes: eyes?.bytes, ready: eyesReady, consent: eyesConsent, running: eyesRunning, pausedByPerson: eyesPaused,
                     done: eyesDone, failed: eyesFailed, fitsMind: eyesFit)
    }
    /// The line for her eyes under her mind's status (nil before her mind is here, once they are, or with none).
    var eyesLine: String? { ready ? eyesState.line : nil }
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
        guard Self.seed == nil, case .go(let cellular) = gate, eyesState.starts(mindReady: ready, networkGo: true),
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
            let eyesOutcome = await fetcher.run()
            eyesRunning = false
            guard wipes == wipesBefore else { return }
            switch eyesOutcome {
            case .ready: eyesReady = true; eyesDone = nil
            case .interrupted: break
            case .failed: eyesFailed = true; eyesDone = nil
            }
        }
    }

    /// Settings' Pause for her eyes: their run stops and keeps what came (resumed from there), and stays paused, also
    /// across launches, until Resume. Her mind is never touched: it is here before her eyes start.
    func pauseEyes() {
        eyesPaused = true
        UserDefaults.standard.set(true, forKey: Keys.eyesPaused)
        if eyesRunning, !running { BackgroundModelTransport.shared.pause() }
    }

    /// Settings' Resume for her eyes: on from what came, with the same network rules as her mind.
    func resumeEyes() {
        eyesPaused = false
        UserDefaults.standard.removeObject(forKey: Keys.eyesPaused)
        startEyes()
    }

    /// Delete All: her eyes' yes and the person's pause go, as her mind's consent does (the files follow ModelKeep).
    private func forgetEyesConsent() {
        eyesConsent = false
        eyesFailed = false
        eyesPaused = false
        UserDefaults.standard.removeObject(forKey: Keys.eyesConsent)
        UserDefaults.standard.removeObject(forKey: Keys.eyesPaused)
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
    /// -AmikaUITest -AmikaSeedMindDownload ask|progress|kept|refused: a made-up 2.5 GB mind and no network at all, so
    /// MindDownloadUITests can audit the card in each state (debug builds only). The first-run brief's states, each
    /// from a fake (MindDownloadStatesUITests): cellular (on cellular, not allowed: the offer), lowdata, lowpower,
    /// downloading (5 MB/s on a frozen clock), failed (the network), nospace (with -AmikaUITestLowSpace), offline.
    /// `-AmikaStartState mindReady`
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
    /// Her mind and the part of her voice still to come: what the one progress line counts to.
    var total: Int { (mind?.bytes ?? 0) + (mind == nil ? 0 : voiceBytes) }
    var gate: MindDownloadGate { MindDownloadGate.decide(mind: mind, consent: consent, network: network, voiceBytes: voiceBytes, ready: ready) }
    /// The file to load, once it is there and checked.
    var file: URL? { ready ? mind?.files.first.map { PhoneModels.directory.appendingPathComponent($0.local) } : nil }

    private init() {
        if ReleaseProbe.mind != nil {  // the Release probe (simulator only): her mind from the runner's file, no network
            path = .wifi
            probeMind = ReleaseProbe.placeMind(in: PhoneModels.directory)
            ready = probeMind != nil
            return
        }
        if let seed = Self.seed {  // UI tests: a fixed state, nothing started, no network watched
            path = .wifi
            now = { 1_000 }  // a frozen clock: the made-up speed never goes stale while a test reads it
            let chosen = MindDownloadConsent(sha256: Self.seededMind.files[0].sha256)
            switch seed {
            case "progress":  // on its way, the speed not known yet
                consent = chosen
                running = true
                row.note(1_050_000_000, total: total)
            case "cellular":
                consent = chosen
                path = .cellular
                row.note(300_000_000, total: total)
            case "lowdata":
                consent = chosen
                path = .lowData
            case "lowpower":
                consent = chosen
                running = true
                lowPower = true
                row.note(1_000_000_000, total: total)
                speed.started(at: 900)  // nothing for 100 s
                stalled = true
            case "downloading":
                consent = chosen
                running = true
                speed.add(bytes: 1_000_000_000, at: 990)
                speed.add(bytes: 1_050_000_000, at: 1_000)  // 5 MB/s
                row.note(1_050_000_000, total: total)
            case "failed":
                consent = chosen
                failure = .network
            case "nospace":
                consent = chosen
                failure = .disk
            case "offline":
                consent = chosen
                path = .offline
                row.note(500_000_000, total: total)
            default:
                break
            }
            #if DEBUG
            if seed == "ready" {
                consent = MindDownloadConsent(sha256: Self.seededMind.files[0].sha256)
                ready = true
            }
            if seed == "kept" { ready = true }  // her files kept through Delete All: here, and no consent on record
            #endif
            return
        }
        consent = UserDefaults.standard.data(forKey: Keys.consent).flatMap { try? JSONDecoder().decode(MindDownloadConsent.self, from: $0) }
        monitor.pathUpdateHandler = { @Sendable [weak self] path in
            let kind = MindNetwork.of(satisfied: path.status == .satisfied, wifi: path.usesInterfaceType(.wifi),
                                      wired: path.usesInterfaceType(.wiredEthernet),
                                      cellular: path.usesInterfaceType(.cellular), expensive: path.isExpensive,
                                      constrained: path.isConstrained)
            Task { @MainActor [weak self] in self?.networkChanged(kind) }
        }
        lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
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
            if Self.seed == "refused" { refusedDownload() }
            #endif
            return
        }
        if let data = try? JSONEncoder().encode(consent) { UserDefaults.standard.set(data, forKey: Keys.consent) }
        UserDefaults.standard.set(eyesConsent, forKey: Keys.eyesConsent)
        start()
    }

    /// "Download on cellular (2.5 GB)" (or "Download anyway" in Low Data Mode), after its question said the size: the
    /// existing cellular switch, turned on for this download (this file's consent; a new file asks again). Never
    /// automatic. A Wi-Fi-only transfer that runs stops with resume data and starts again on the cellular session.
    func allowCellularForThisDownload() {
        guard let sha = mind?.files.first?.sha256, consent?.sha256 == sha, consent?.allowCellular == false else { return }
        consent = MindDownloadConsent(sha256: sha, allowCellular: true)
        guard Self.seed == nil else {
            running = true  // UI tests: the state follows the switch; nothing on the network
            return
        }
        if let data = try? JSONEncoder().encode(consent) { UserDefaults.standard.set(data, forKey: Keys.consent) }
        if running {
            restartAfterStop = true
            pause()
        } else {
            start()
        }
    }

    func start() {
        guard Self.seed == nil, !running, !ready, case .go(let cellular) = gate, let manifest = PhoneModels.manifest, let mind,
              let file = mind.files.first else { return }
        running = true
        failure = nil
        cut = nil
        pausedByPerson = false
        stalled = false
        speed.started(at: now())
        if row.restart != nil { row.runAgain() }
        let voice = LiteVoice.shared
        if voicePart == 0 { voicePart = voice.missingBytes }
        BackgroundModelTransport.shared.allowsCellular = cellular
        let fetcher = fetcher ?? ModelFetcher(model: mind.id, file: file, manifest: manifest, directory: PhoneModels.directory,
                                              transport: BackgroundModelTransport.shared, sealer: ModelSealer(),
                                              hasher: { CryptoHasher() },
                                              log: { event in
                                                  PhoneModels.record(event)
                                                  guard case .startedOver(_, let why, let from) = event else { return }
                                                  Task { @MainActor in MindDownload.shared.noteRestart(why, at: from) }
                                              },
                                              progress: { bytes in Task { @MainActor in MindDownload.shared.noteProgress(bytes) } })
        self.fetcher = fetcher
        let wipesBefore = wipes
        AppCrashShield.shared.begin(.download)  // crash-shield: a breadcrumb (a download never steps down)
        Task {
            // Her voice first (about 95 MB, quickly here); then her mind. A paused voice stops the run (Resume goes
            // on from the files already checked); a failed one says so on its own line and her mind goes on, the
            // line then counting her mind alone.
            if !voice.plan.isComplete {
                inVoicePart = true
                let already = max(voicePart - voice.missingBytes, 0)
                let fetched = await voice.download(bridge: nil, allowCellular: cellular) { bytes in
                    MindDownload.shared.noteVoice(already + bytes)
                }
                inVoicePart = false
                guard wipes == wipesBefore else { running = false; return }
                if !fetched {
                    if case .paused = voice.state {
                        running = false
                        // "Download on cellular" paused it to go on on the cellular session: on again, else stopped.
                        if MindVoicePhase.afterPause(restartForCellular: restartAfterStop) == .startAgain {
                            restartAfterStop = false
                            start()
                        }
                        return
                    }
                    if !voice.downloading {  // stopped (it says why on its own line); else Settings' own run has it
                        voicePart = 0
                        row.clear()
                    }
                }
            }
            let outcome = await fetcher.run()
            AppCrashShield.shared.end(.download)
            running = false
            stalled = false
            guard wipes == wipesBefore else { return }  // Delete All came meanwhile: no consent on record
            if restartAfterStop, outcome == .interrupted {  // cellular allowed mid-transfer: on again, on cellular
                restartAfterStop = false
                start()
                return
            }
            restartAfterStop = false
            ended(outcome)
        }
    }

    private func ended(_ outcome: ModelFetchOutcome) {
        switch outcome {
        case .ready:
            ready = true; row.clear(); voicePart = 0
            Task { await PhonePocket.shared.readyAhead() }  // D-27832: loaded before first run's "Say hi"
            startEyes()  // phone-look: her eyes next, apart from her mind, when they have a yes
        case .interrupted:  // resumes when the network allows (networkChanged) or they tap Resume
            cut = MindPause.ended(urlErrorCode: BackgroundModelTransport.shared.lastEndCode, pausedByPerson: pausedByPerson)
        case .failed(let reason): failure = reason; row.clear()  // Try again shows what was kept at once
        }
    }

    func pause() {
        pausedByPerson = true
        LiteVoice.shared.pause()
        BackgroundModelTransport.shared.pause()
    }

    /// Her voice's bytes so far, while it comes first in this download.
    func noteVoice(_ bytes: Int) {
        let both = VoiceDownloadPlan.done(voiceDone: bytes, voiceBytes: voicePart, mindDone: nil, mindBytes: mind?.bytes ?? 0)
        sampleSpeed(both)
        if row.shown(both, total: total) != nil { row.note(both, total: total) }
    }

    /// The speed counts her voice and her mind together, as `done` does: bytes of her voice are progress too, so its
    /// part of the download never reads as a stall (MindSpeed.stallAfter).
    private func sampleSpeed(_ both: Int) {
        let at = now()
        guard at - lastSampleAt >= 0.5 else { return }
        lastSampleAt = at
        speed.add(bytes: Int64(both), at: at)
    }

    /// Her mind is here and her voice is not (an iPhone that had the voice in an older build, or a voice download that
    /// stopped): it comes on its own under the consent already given, on the same networks. A stopped or paused one
    /// waits for Try again or Resume.
    private func fetchVoiceIfDue() {
        guard Self.seed == nil, ready, consent != nil, case .go(let cellular) = gate else { return }
        let voice = LiteVoice.shared
        guard !voice.downloading, !voice.plan.isComplete else { return }
        switch voice.state {
        case .failed, .paused: return
        default: Task { await voice.download(bridge: nil, allowCellular: cellular) }
        }
    }

    /// The voice line's Try again (and Resume): on the consent's networks, or any network when there is none (the Mac
    /// is her brain: about 95 MB, under the App Store's cellular ask).
    func retryVoice() {
        let cellular = consent?.allowCellular ?? true
        Task { await LiteVoice.shared.download(bridge: nil, allowCellular: cellular) }
    }

    #if DEBUG
    /// -AmikaSeedMindDownload refused (MindDownloadUITests): the real fetcher over a transport that ends as iOS ended
    /// the background session on the simulator (bar-fix, run 50947146163): NSURLErrorDomain -1, no bytes.
    private struct RefusingTransport: ModelTransport {
        func transfer(_ request: ModelRequest, progress: @escaping @Sendable (Int) -> Void) async throws -> ModelTransfer {
            throw ModelTransportError.ended(resumed: false, resumeData: nil, cancelled: false, code: NSURLErrorUnknown)
        }
    }

    private func refusedDownload() {
        guard !running, let mind, let file = mind.files.first else { return }
        running = true
        row.note(total / 33, total: total)
        let folder = PhoneModels.directory.appendingPathComponent("refused-test", isDirectory: true)
        let fetcher = ModelFetcher(model: mind.id, file: file,
                                   manifest: PhoneModelManifest(allowedHosts: ["huggingface.co"], models: [mind]),
                                   directory: folder, transport: RefusingTransport(), sealer: ModelSealer())
        Task {
            let outcome = await fetcher.run()
            running = false
            ended(outcome)
        }
    }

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
                row.note(total / 10 * step, total: total)
            }
            running = false
            row.clear()
            if wipes == wipesBefore { ready = true }  // as the real run: not after Delete All (review S1)
        }
    }
    #endif

    /// They ask to try again: after a wrong checksum from the first byte, after any other stop from what was kept.
    func retry() {
        let dropsWhatCame = failure?.dropsWhatCame ?? false
        Task {
            if dropsWhatCame { await fetcher?.reset() }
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
        restartAfterStop = false
        speed.reset()
        pause()
        failure = nil
        cut = nil
        consent = nil
        voicePart = 0
        UserDefaults.standard.removeObject(forKey: Keys.consent)
        forgetEyesConsent()
        // Pinned (review-63): a fresh start is on her current mind, the default, and Settings' memory note goes too.
        HerMindChoice.forget(.standard)
        memoryNote = nil
        let wasNew = choice != .current
        if Self.seed == nil { choice = .current }
        guard ModelKeep.removesFiles(setting: UserDefaults.standard.object(forKey: ModelKeep.key) as? Bool) else {
            // Files kept: `ready` was the 12B's file; it is read again for her current mind's.
            if wasNew, Self.seed == nil { ready = false; firstCheck = Task { await refreshReady() } }
            return
        }
        try? FileManager.default.removeItem(at: PhoneModels.directory)
        fetcher = nil
        ready = false
        row.clear()
        eyesFetcher = nil
        eyesReady = false
        eyesDone = nil
    }

    private func networkChanged(_ kind: MindNetwork) {
        path = kind
        if case .go = gate, !running, !ready, failure == nil, consent != nil { start() }
        fetchVoiceIfDue()
        if consent != nil { startEyes() }  // her eyes go on when the network allows (unless the person paused them)
    }

    private func refreshReady() async {
        guard let manifest = PhoneModels.manifest, let mind, let file = mind.files.first else { return }
        let probe = ModelFetcher(model: mind.id, file: file, manifest: manifest, directory: PhoneModels.directory,
                                 transport: BackgroundModelTransport.shared, sealer: ModelSealer())
        ready = await probe.isReady()
        fetchVoiceIfDue()
        if let eyes, let eyesFile = eyes.files.first {
            let eyesProbe = ModelFetcher(model: eyes.id, file: eyesFile, manifest: manifest, directory: PhoneModels.directory,
                                         transport: BackgroundModelTransport.shared, sealer: ModelSealer())
            eyesReady = await eyesProbe.isReady()
        }
        if ready, !eyesReady, consent != nil { startEyes() }  // a relaunch: her eyes go on where they were
    }
}

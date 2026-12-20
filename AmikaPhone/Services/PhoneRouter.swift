// "Smarter requests (experimental)" (docs/briefs/tool-mind.md, D-66002): a free 1B model (IBM Granite 4.0 1B,
// Apache-2.0) reads a turn her hands' word rules found nothing in and names the errand; AmikaCore HandsRouter turns
// its call into an order the hands already read, so their own logic books, asks and confirms. Off by default, and shown
// in Settings only while HandsRouter.settingShown, which is false now (review-55: must-card lines acted on). Its GGUF is downloaded only when the setting is on,
// in front, over Wi-Fi, from its pinned Hugging Face URL (PhoneModels/phone_models.json, id "router"), checked by
// AmikaCore ModelFetcher (SHA-256, resume). Turned off, its file goes. The model runs on the CPU, so her own mind
// keeps the GPU. Written on Linux; compiled by the macOS CI. On an iPhone: not measured (read time, memory, battery).
import Foundation
import Network
import AmikaCore

/// A plain URLSession, Wi-Fi only, while the app is open: the router's file is fetched only while the setting is on,
/// and the background session is her mind's (BackgroundModelTransport takes one transfer at a time).
final class ForegroundModelTransport: NSObject, ModelTransport, URLSessionTaskDelegate, @unchecked Sendable {
    private let session: URLSession
    private let folder: URL

    init(folder: URL) {
        let configuration = URLSessionConfiguration.default
        configuration.allowsCellularAccess = false
        configuration.allowsExpensiveNetworkAccess = false
        configuration.allowsConstrainedNetworkAccess = false
        configuration.urlCache = nil
        session = URLSession(configuration: configuration)
        self.folder = folder
        super.init()
    }

    func transfer(_ request: ModelRequest, progress: @escaping @Sendable (Int) -> Void) async throws -> ModelTransfer {
        var asked = 0
        var resumed = false
        let got: (URL, URLResponse)
        do {
            switch request {
            case .fresh(let url):
                got = try await session.download(for: URLRequest(url: url), delegate: self)
            case .range(let url, let from):
                var ranged = URLRequest(url: url)
                ranged.setValue("bytes=\(from)-", forHTTPHeaderField: "Range")
                asked = from
                got = try await session.download(for: ranged, delegate: self)
            case .resume(let data, _):
                resumed = true
                got = try await session.download(resumeFrom: data, delegate: self)
            }
        } catch let error as URLError {
            throw ModelTransportError.ended(resumed: resumed, resumeData: error.downloadTaskResumeData,
                                            cancelled: error.code == .cancelled)
        } catch {
            throw ModelTransportError.network
        }
        let (file, response) = got
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw ModelTransportError.http(status) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let kept = folder.appendingPathComponent(UUID().uuidString)
        try FileManager.default.moveItem(at: file, to: kept)
        let startsAt = status == 206 ? BackgroundModelTransport.rangeStart(response) ?? asked : 0
        return ModelTransfer(file: kept, startsAt: startsAt, finalURL: response.url)
    }

    /// Off Hugging Face, a redirect is refused (PhoneModelManifest.allowsRedirect), as the background transport does.
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        guard let url = request.url, PhoneModelManifest.allowsRedirect(to: url) else { return nil }
        return request
    }

    func cancel() {
        session.getAllTasks { tasks in
            for task in tasks {
                if let download = task as? URLSessionDownloadTask { download.cancel(byProducingResumeData: { _ in }) } else { task.cancel() }
            }
        }
    }
}

/// The router's file: fetched while the setting is on and Wi-Fi is there, removed when it is turned off.
@MainActor
@Observable
final class RouterDownload {
    static let shared = RouterDownload()

    private(set) var running = false
    private(set) var ready = false
    private(set) var failure: ModelFetchFailure?
    private(set) var wifi = false

    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var transport: ForegroundModelTransport?
    /// Bumped when the setting goes off or Delete All runs: a run begun before ends without setting `ready`.
    @ObservationIgnored private var turns = 0

    var entry: PhoneModelEntry? { PhoneModels.manifest?.router }
    /// On only while the setting is shown: one turned on before it was hidden reads off (nothing downloads, nothing is
    /// read or kept), since they could not turn it off themselves.
    var on: Bool { HandsRouter.settingShown && UserDefaults.standard.bool(forKey: HandsRouter.defaultsKey) }
    /// The checked file, nil while the setting is off or the file is not here yet.
    var file: URL? { on && ready ? entry?.files.first.map { PhoneModels.directory.appendingPathComponent($0.local) } : nil }
    var sha256: String? { entry?.files.first?.sha256 }

    private init() {
        monitor.pathUpdateHandler = { @Sendable [weak self] path in
            let wifi = path.status == .satisfied && !path.isExpensive && !path.isConstrained
            Task { @MainActor [weak self] in
                self?.wifi = wifi
                self?.start()
            }
        }
        monitor.start(queue: DispatchQueue(label: "amika.router.network"))
        Task { await refreshReady() }
    }

    /// Settings' switch changed.
    func settingChanged() {
        if on { start() } else { remove() }
    }

    func start() {
        guard on, wifi, !running, !ready, failure == nil, let manifest = PhoneModels.manifest, let entry,
              let file = entry.files.first else { return }
        running = true
        let transport = ForegroundModelTransport(folder: PhoneModels.directory.appendingPathComponent("router-landed", isDirectory: true))
        self.transport = transport
        let fetcher = ModelFetcher(model: entry.id, file: file, manifest: manifest, directory: PhoneModels.directory,
                                   transport: transport, sealer: ModelSealer(), hasher: { CryptoHasher() },
                                   log: { PhoneModels.record($0) })
        let before = turns
        Task {
            let outcome = await fetcher.run()
            guard turns == before else { return }
            running = false
            switch outcome {
            case .ready: ready = true
            case .interrupted: break  // tried again when Wi-Fi comes back (the path handler)
            case .failed(let reason): failure = reason
            }
        }
    }

    /// Off, or Delete All with Settings removing model files: the transfer stops and the file goes. Her mind's file stays.
    func remove() {
        turns += 1
        transport?.cancel()
        transport = nil
        running = false
        ready = false
        failure = nil
        PhoneRouter.shared.unload()
        for folder in ["router", "router-landed"] {
            try? FileManager.default.removeItem(at: PhoneModels.directory.appendingPathComponent(folder, isDirectory: true))
        }
    }

    /// Delete All (wipeLite): the setting goes back to off; its file goes too unless Settings keeps model files
    /// (ModelKeep, as her mind's file).
    func wipe() {
        UserDefaults.standard.removeObject(forKey: HandsRouter.defaultsKey)
        if ModelKeep.removesFiles(setting: UserDefaults.standard.object(forKey: ModelKeep.key) as? Bool) {
            remove()
        } else {
            turns += 1
            transport?.cancel()
            transport = nil
            running = false
            PhoneRouter.shared.unload()
        }
    }

    private func refreshReady() async {
        guard let manifest = PhoneModels.manifest, let entry, let file = entry.files.first else { return }
        let probe = ModelFetcher(model: entry.id, file: file, manifest: manifest, directory: PhoneModels.directory,
                                 transport: ForegroundModelTransport(folder: PhoneModels.directory), sealer: ModelSealer())
        ready = await probe.isReady()
        start()
    }
}

#if canImport(MindLlama)
import MindLlama

/// The router's engine: loaded at its first read, on the CPU, and unloaded when the setting goes off or memory is low.
final class PhoneRouter: @unchecked Sendable {
    static let shared = PhoneRouter()
    /// How long a turn waits for the router (two greedy asks). On an iPhone: not measured; past it, the turn is talk.
    static let wait: TimeInterval = 8
    private let lock = NSLock()
    private var mind: HandsRouterMind?
    private var path: String?

    /// The router's outcome for this turn, nil when it could not read it in time (then it is talk, as before).
    func read(_ ask: HandsRouter.Ask, file: URL, sha256: String) async -> HandsRouter.Outcome? {
        await Deadline.value(within: Self.wait) {
            await withCheckedContinuation { (continuation: CheckedContinuation<HandsRouter.Outcome?, Never>) in
                Thread.detachNewThread { continuation.resume(returning: self.readNow(ask, file: file, sha256: sha256)) }
            }
        }
    }

    private func readNow(_ ask: HandsRouter.Ask, file: URL, sha256: String) -> HandsRouter.Outcome? {
        lock.lock(); defer { lock.unlock() }
        if mind == nil || path != file.path {
            let engine = MindLlamaEngine(config: HandsRouterMind.config(modelPath: file.path, sha256: sha256))
            do { try engine.load(compute: .cpu, threads: 4) } catch { return nil }
            mind = HandsRouterMind(engine: engine)
            path = file.path
        }
        return try? mind?.read(ask).outcome
    }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        mind?.engine.unload()
        mind = nil
        path = nil
    }
}
#else
final class PhoneRouter: @unchecked Sendable {
    static let shared = PhoneRouter()
    func read(_ ask: HandsRouter.Ask, file: URL, sha256: String) async -> HandsRouter.Outcome? { nil }
    func unload() {}
}
#endif

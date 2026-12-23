import Foundation
import Testing
@testable import AmikaCore

/// A fake model host. Like URLSession, a cut transfer hands back resume data, and resuming from it returns the whole
/// file (the bytes it had plus the rest); a Range request returns only the bytes asked for. It counts what it sends.
final class FakeModelServer: ModelTransport, @unchecked Sendable {
    let body: Data
    private let lock = NSLock()
    private let scratch: URL
    private var _sent = 0
    private var _requests: [ModelRequest] = []
    /// Per call, in order: what to do instead of a plain answer.
    var script: [Step] = []

    enum Step {
        case cutAfter(Int, resumeData: Bool)
        case corrupt
        case rejectResume
        case shortFromZero(Int)
        case ignoreRange
        /// A 302 the client followed: the bytes come from this URL.
        case redirect(String)
        /// As iOS hands a resumed download over: the whole file, its last answer a 206 for the rest only.
        case resumedAs206
        /// iOS never ran the transfer (URLSession's code, no bytes, no resume data).
        case refuse(code: Int)
        /// Cut after n more bytes with URLSession's code; resume data as a lost connection leaves it.
        case fail(Int, code: Int, resumeData: Bool)
        /// Asked to carry on, the server sends the file again from its first byte.
        case sentFromZero
        case status(Int)
    }

    init(body: Data) {
        self.body = body
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("fake-server-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    var sent: Int { lock.withLock { _sent } }
    var requests: [ModelRequest] { lock.withLock { _requests } }

    func transfer(_ request: ModelRequest, progress: @escaping @Sendable (Int) -> Void) async throws -> ModelTransfer {
        let step: Step? = lock.withLock {
            _requests.append(request)
            return script.isEmpty ? nil : script.removeFirst()
        }
        var start = 0
        var had = 0
        switch request {
        case .fresh: break
        case .resume(let data, _):
            if case .rejectResume = step { throw ModelTransportError.resumeRejected }
            had = Int(String(decoding: data, as: UTF8.self).dropFirst("resume:".count)) ?? 0
        case .range(_, let from):
            if case .ignoreRange = step {} else { start = from }
        }
        let from = max(start, had)
        if case .cutAfter(let n, let withData) = step {
            count(n)
            progress(from - start + n)
            throw ModelTransportError.interrupted(resumeData: withData ? Data("resume:\(from + n)".utf8) : nil)
        }
        if case .refuse(let code) = step {
            throw ModelTransportError.ended(resumed: had > 0, resumeData: nil, cancelled: false, code: code)
        }
        if case .fail(let n, let code, let withData) = step {
            count(n)
            progress(from - start + n)
            throw ModelTransportError.ended(resumed: had > 0, resumeData: withData ? Data("resume:\(from + n)".utf8) : nil,
                                            cancelled: false, code: code)
        }
        if case .status(let code) = step { throw ModelTransportError.http(code) }
        var end = body.count
        if case .shortFromZero(let n) = step { end = n }
        count(end - from)
        if had > 0, case .sentFromZero = step { progress(end / 4) }
        progress(end - start)  // as URLSession counts: what the file holds, a resume's earlier bytes too
        var bytes = body.subdata(in: start..<end)
        if case .corrupt = step { bytes[bytes.count / 2] ^= 0xff }
        let file = scratch.appendingPathComponent(UUID().uuidString)
        try bytes.write(to: file)
        var final: URL?
        if case .redirect(let target) = step { final = URL(string: target) }
        if case .resumedAs206 = step {
            start = ModelTransfer.start(status: 206, contentRange: "bytes \(from)-\(end - 1)/\(body.count)",
                                        fileBytes: bytes.count, asked: 0)
        }
        return ModelTransfer(file: file, startsAt: start, finalURL: final)
    }

    private func count(_ n: Int) { lock.withLock { _sent += n } }
}

final class RecordingSealer: ModelFileSealer, @unchecked Sendable {
    private let lock = NSLock()
    private var _sealed: [String] = []
    var sealed: [String] { lock.withLock { _sealed } }
    func seal(_ url: URL) throws { lock.withLock { _sealed.append(url.standardizedFileURL.path) } }
}

final class EventLog: @unchecked Sendable {
    private let lock = NSLock()
    private var _events: [ModelFetchEvent] = []
    var events: [ModelFetchEvent] { lock.withLock { _events } }
    func add(_ event: ModelFetchEvent) { lock.withLock { _events.append(event) } }
}

@Suite("Model files without the Mac: manifest, asking first, resumable SHA-256-checked download (phone-ship)")
struct ModelFetchTests {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    static func body(_ size: Int = 300_001) -> Data {
        Data((0..<size).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ $0 >> 8) })
    }

    static func setup(_ body: Data, url: String = "https://huggingface.co/org/mind/resolve/abc/model.gguf")
        -> (PhoneModelManifest, PhoneModelFile, URL) {
        let file = PhoneModelFile(local: "mind/model.gguf", url: url, sha256: SHA256Stream.hex(body), size: body.count)
        let entry = PhoneModelEntry(id: "mind", name: "Mind", role: "mind", version: "v1", licence: "Apache-2.0",
                                    licenceURL: url, delivery: .downloaded, files: [file])
        let manifest = PhoneModelManifest(allowedHosts: ["huggingface.co"], models: [entry])
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("models-\(UUID().uuidString)")
        return (manifest, file, dir)
    }

    static func fetcher(_ manifest: PhoneModelManifest, _ file: PhoneModelFile, _ dir: URL, _ server: FakeModelServer,
                        sealer: RecordingSealer = RecordingSealer(), log: EventLog = EventLog()) -> ModelFetcher {
        ModelFetcher(model: "mind", file: file, manifest: manifest, directory: dir, transport: server, sealer: sealer,
                     log: { log.add($0) })
    }

    // MARK: SHA-256

    @Test func sha256MatchesTheStandardVectorsInAnyChunking() {
        #expect(SHA256Stream.hex(Data()) == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
        #expect(SHA256Stream.hex(Data("abc".utf8)) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        let long = Data("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8)
        #expect(SHA256Stream.hex(long) == "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1")
        let data = Self.body(10_007)
        for cut in [1, 63, 64, 65, 4_096, 9_999] {
            var hasher = SHA256Stream()
            var offset = 0
            while offset < data.count {
                hasher.update(data.subdata(in: offset..<min(data.count, offset + cut)))
                offset += cut
            }
            #expect(hasher.finish() == SHA256Stream.hex(data))
        }
    }

    // MARK: the download

    /// Review note 1 (453d68d): a download that ends in the instant of Delete All leaves a whole file with `ready`
    /// false (the run's outcome is dropped). The next Download tap starts a run that finds it and is ready at once,
    /// with no request: a new fetcher over the same folder, as after a relaunch, and nothing sent.
    @Test func aWholeFileLeftByAWipeIsReadyOnTheNextTapWithNoRequest() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let first = FakeModelServer(body: body)
        #expect(await Self.fetcher(manifest, file, dir, first).run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        let next = FakeModelServer(body: body)
        let again = Self.fetcher(manifest, file, dir, next)
        #expect(await again.run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        #expect(next.requests.isEmpty && next.sent == 0, "no byte downloaded again")
    }

    @Test func aFreshDownloadIsCheckedSealedAndRecorded() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        let sealer = RecordingSealer()
        let log = EventLog()
        let fetcher = Self.fetcher(manifest, file, dir, server, sealer: sealer, log: log)
        let outcome = await fetcher.run()
        let target = dir.appendingPathComponent("mind/model.gguf")
        #expect(outcome == .ready(target))
        #expect(try Data(contentsOf: target) == body)
        #expect(await fetcher.isReady())
        #expect(server.sent == body.count)
        // Excluded from backup and protected: the folder before any byte lands, the file before it is used.
        #expect(sealer.sealed.contains(dir.standardizedFileURL.path))
        #expect(sealer.sealed.last == target.standardizedFileURL.path)
        // A second run uses what is there.
        #expect(await fetcher.run() == .ready(target))
        #expect(server.requests.count == 1)
        // Ids and numbers only in what it reports.
        #expect(log.events.first == .started(model: "mind", bytes: body.count))
        #expect(log.events.last == .ready(model: "mind"))
        #expect(!log.events.map { "\($0)" }.joined().contains("huggingface"))
    }

    @Test func aDownloadKilledMidwayResumesFromItsResumeDataInANewProcess() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        server.script = [.cutAfter(120_000, resumeData: true)]
        #expect(await Self.fetcher(manifest, file, dir, server).run() == .interrupted)
        // The app is gone; a new launch reads the record from disk.
        let record = try JSONDecoder().decode(ModelFetchRecord.self, from: Data(contentsOf: dir.appendingPathComponent("mind/model.gguf.fetch.json")))
        #expect(record.resumeData != nil && !record.verified)
        let again = Self.fetcher(manifest, file, dir, server)
        #expect(await again.run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        if case .resume = server.requests.last {} else { Issue.record("the second launch did not resume: \(server.requests)") }
        #expect(server.sent == body.count)  // nothing sent twice
        #expect(try Data(contentsOf: dir.appendingPathComponent("mind/model.gguf")) == body)
    }

    @Test func aShortAnswerIsFinishedWithARangeRequestAndAppended() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        server.script = [.shortFromZero(100_000)]
        #expect(await Self.fetcher(manifest, file, dir, server).run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        #expect(server.requests.last == .range(URL(string: file.url)!, from: 100_000))
        #expect(server.sent == body.count)
        #expect(try Data(contentsOf: dir.appendingPathComponent("mind/model.gguf")) == body)
    }

    @Test func aResumedTransferThatFailsWithoutNewResumeDataWasRefused() {
        let data = Data([1, 2, 3])
        // Resumed, nothing handed back, not cancelled: the server refused the resume (start over).
        #expect(ModelTransportError.ended(resumed: true, resumeData: nil, cancelled: false, code: -1005) == .resumeRejected)
        // Resumed and cut again with new resume data: carry on from it.
        #expect(ModelTransportError.ended(resumed: true, resumeData: data, cancelled: false, code: -1005) == .interrupted(resumeData: data))
        // Resumed and cancelled (pause, Delete All): not a refusal.
        #expect(ModelTransportError.ended(resumed: true, resumeData: nil, cancelled: true, code: -1005) == .interrupted(resumeData: nil))
        // A fresh or ranged transfer is never a refused resume.
        #expect(ModelTransportError.ended(resumed: false, resumeData: nil, cancelled: false, code: -1005) == .interrupted(resumeData: nil))
        #expect(ModelTransportError.ended(resumed: false, resumeData: data, cancelled: false, code: -1005) == .interrupted(resumeData: data))
    }

    /// bar-fix: a resumed download's file is kept, not fetched again (2.5 GB twice after a Resume, run 50983076882).
    @Test func aResumedDownloadIsNotFetchedAgain() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        server.script = [.cutAfter(50_000, resumeData: true), .resumedAs206]
        let fetcher = Self.fetcher(manifest, file, dir, server)
        #expect(await fetcher.run() == .interrupted)
        #expect(await fetcher.run() == .ready(fetcher.target))
        #expect(server.requests.count == 2)
        #expect(server.sent == body.count)
    }

    @Test func whereAFinishedFileStarts() {
        func start(_ status: Int, _ range: String?, _ bytes: Int?, asked: Int = 0) -> Int {
            ModelTransfer.start(status: status, contentRange: range, fileBytes: bytes, asked: asked)
        }
        #expect(start(200, nil, 2_500) == 0)
        #expect(start(206, "bytes 1000-2499/2500", 1_500, asked: 1_000) == 1_000)  // a Range request: only the rest
        #expect(start(206, "bytes 1000-2499/2500", 2_500) == 0)  // resumed from the first byte: all of it
        #expect(start(206, "bytes 1800-2499/2500", 1_500) == 1_000)  // a Range request, cut and resumed
        #expect(start(206, "bytes 1000-2499/*", 2_500) == 0)
        #expect(start(206, nil, 1_500, asked: 1_000) == 1_000 && start(206, "bytes */2500", 9, asked: 7) == 7)
        #expect(start(206, "bytes 1000-2499/2500", nil) == 1_000 && start(206, "bytes 1000-2499/2500", 9_999) == 1_000)
    }

    /// bar-fix: a transfer iOS never ran ends with its own reason (the card then offers Try again), not as a pause.
    @Test func aTransferTheSystemNeverRanFailsAndTheNextTryWorks() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        server.script = [.refuse(code: -1)]
        let fetcher = Self.fetcher(manifest, file, dir, server)
        #expect(await fetcher.run() == .failed(.refused))
        #expect(await fetcher.run() == .ready(fetcher.target))
        // Paused with resume data, then refused: one fresh start is tried before it says so.
        let (manifest2, file2, dir2) = Self.setup(body)
        let second = FakeModelServer(body: body)
        second.script = [.cutAfter(50_000, resumeData: true), .refuse(code: -997), .refuse(code: -997)]
        let resumed = Self.fetcher(manifest2, file2, dir2, second)
        #expect(await resumed.run() == .interrupted)
        #expect(await resumed.run() == .failed(.refused))
        #expect(second.requests.count == 3)
        // A lost connection (-1005, -1009) stays a cut to resume; so does a pause.
        for code in [-1005, -1009] {
            #expect(ModelTransportError.ended(resumed: false, resumeData: nil, cancelled: false, code: code) == .interrupted(resumeData: nil))
        }
        #expect(ModelTransportError.ended(resumed: false, resumeData: nil, cancelled: true, code: -999) == .interrupted(resumeData: nil))
        #expect(ModelTransportError.ended(resumed: false, resumeData: Data([1]), cancelled: false, code: -997) == .interrupted(resumeData: Data([1])))
    }

    @Test func staleResumeDataStartsOverOnce() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        server.script = [.cutAfter(50_000, resumeData: true), .rejectResume]
        #expect(await Self.fetcher(manifest, file, dir, server).run() == .interrupted)
        #expect(await Self.fetcher(manifest, file, dir, server).run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        #expect(server.requests.last == .fresh(URL(string: file.url)!))
    }

    @Test func aServerThatIgnoresTheRangeStartsOverWithoutAppending() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        server.script = [.shortFromZero(100_000), .ignoreRange]
        #expect(await Self.fetcher(manifest, file, dir, server).run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        #expect(try Data(contentsOf: dir.appendingPathComponent("mind/model.gguf")) == body)
    }

    @Test func aSha256MismatchIsDeletedAndFetchedAgain() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        server.script = [.corrupt]
        let log = EventLog()
        #expect(await Self.fetcher(manifest, file, dir, server, log: log).run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        #expect(log.events.contains(.checksumMismatch(model: "mind", attempt: 1)))
        #expect(server.requests.count == 2 && server.sent == 2 * body.count)
        #expect(try Data(contentsOf: dir.appendingPathComponent("mind/model.gguf")) == body)
    }

    @Test func twoMismatchesStopUntilHeAsksAgainAndKeepNothing() async throws {
        let body = Self.body()
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        server.script = [.corrupt, .corrupt]
        let fetcher = Self.fetcher(manifest, file, dir, server)
        #expect(await fetcher.run() == .failed(.checksum))
        let target = dir.appendingPathComponent("mind/model.gguf")
        #expect(!FileManager.default.fileExists(atPath: target.path))
        #expect(!FileManager.default.fileExists(atPath: target.path + ".part"))
        #expect(await fetcher.run() == .failed(.checksum))
        #expect(server.requests.count == 2)  // not fetched a third time on its own
        await fetcher.reset()
        #expect(await fetcher.run() == .ready(target))
    }

    @Test func onlyHttpsOnAnAllowedHostIsFetched() async {
        let body = Self.body(100)
        for url in ["http://huggingface.co/x/model.gguf", "https://example.com/model.gguf"] {
            let (manifest, file, dir) = Self.setup(body, url: url)
            let server = FakeModelServer(body: body)
            #expect(await Self.fetcher(manifest, file, dir, server).run() == .failed(.notAllowed))
            #expect(server.requests.isEmpty)
        }
    }

    @Test func aRedirectToHuggingFacesCdnIsFollowedAndOneElsewhereIsRefused() async throws {
        let body = Self.body(5_000)
        let (manifest, file, dir) = Self.setup(body)
        let server = FakeModelServer(body: body)
        server.script = [.redirect("https://us.aws.cdn.hf.co/xet-bridge-us/abc?sig=1")]
        #expect(await Self.fetcher(manifest, file, dir, server).run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        let (manifest2, file2, dir2) = Self.setup(body)
        let refused = FakeModelServer(body: body)
        refused.script = [.redirect("https://evil.example/model.gguf")]
        #expect(await Self.fetcher(manifest2, file2, dir2, refused).run() == .failed(.notAllowed))
        #expect(!FileManager.default.fileExists(atPath: dir2.appendingPathComponent("mind/model.gguf").path))
        #expect(!FileManager.default.fileExists(atPath: dir2.appendingPathComponent("mind/model.gguf.part").path))
        for allowed in ["https://huggingface.co/x", "https://cdn-lfs.hf.co/x", "https://cas-bridge.xethub.hf.co/x", "https://hf.co/x"] {
            #expect(PhoneModelManifest.allowsRedirect(to: URL(string: allowed)!), "\(allowed)")
        }
        for refusedURL in ["http://cdn-lfs.hf.co/x", "https://hf.co.evil.example/x", "https://nothf.co/x", "https://evilhuggingface.co/x"] {
            #expect(!PhoneModelManifest.allowsRedirect(to: URL(string: refusedURL)!), "\(refusedURL)")
        }
    }

    @Test func aNewPinReplacesTheOldFile() async throws {
        let old = Self.body(1_000)
        let (manifest, file, dir) = Self.setup(old)
        #expect(await Self.fetcher(manifest, file, dir, FakeModelServer(body: old)).run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        let new = Self.body(2_000)
        let (manifest2, file2, _) = Self.setup(new)
        let fetcher = Self.fetcher(manifest2, file2, dir, FakeModelServer(body: new))
        #expect(!(await fetcher.isReady()))
        #expect(await fetcher.run() == .ready(dir.appendingPathComponent("mind/model.gguf")))
        #expect(try Data(contentsOf: dir.appendingPathComponent("mind/model.gguf")) == new)
    }

    // MARK: asking first

    @Test func herMindAsksFirstThenWaitsForWiFiUnlessCellularIsAllowed() {
        let (manifest, file, _) = Self.setup(Self.body(100))
        let mind = manifest.mind
        #expect(MindDownloadGate.decide(mind: nil, consent: nil, network: .wifi) == .notChosen)
        #expect(MindDownloadGate.decide(mind: mind, consent: nil, network: .wifi) == .ask(bytes: 100, licence: "Apache-2.0"))
        // Consent to another file is no consent to this one.
        #expect(MindDownloadGate.decide(mind: mind, consent: MindDownloadConsent(sha256: "0"), network: .wifi)
            == .ask(bytes: 100, licence: "Apache-2.0"))
        let yes = MindDownloadConsent(sha256: file.sha256)
        #expect(MindDownloadGate.decide(mind: mind, consent: yes, network: .wifi) == .go(allowCellular: false))
        #expect(MindDownloadGate.decide(mind: mind, consent: yes, network: .cellular) == .waitForWiFi)
        #expect(MindDownloadGate.decide(mind: mind, consent: yes, network: .offline) == .offline)
        let cellular = MindDownloadConsent(sha256: file.sha256, allowCellular: true)
        #expect(MindDownloadGate.decide(mind: mind, consent: cellular, network: .cellular) == .go(allowCellular: true))
    }

    /// bar-fix: her file here and checked with no consent on record (kept through Delete All) is not asked for again.
    @Test func aMindAlreadyHereIsNeverAskedForAgain() {
        let (manifest, file, _) = Self.setup(Self.body(100))
        let mind = manifest.mind
        func gate(_ consent: MindDownloadConsent?, _ network: NetworkKind) -> MindDownloadGate {
            MindDownloadGate.decide(mind: mind, consent: consent, network: network, voiceBytes: 95, ready: true)
        }
        #expect(gate(nil, .wifi) == .go(allowCellular: false))
        #expect(gate(MindDownloadConsent(sha256: "0", allowCellular: true), .wifi) == .go(allowCellular: false))
        // No yes to cellular is still no cellular, for the voice that may be fetched on its own.
        #expect(gate(nil, .cellular) == .waitForWiFi)
        #expect(gate(nil, .offline) == .offline)
        #expect(gate(MindDownloadConsent(sha256: file.sha256, allowCellular: true), .cellular) == .go(allowCellular: true))
        #expect(MindDownloadGate.decide(mind: nil, consent: nil, network: .wifi, ready: true) == .notChosen)
    }

    @Test func theWordsShowSizeLicenceAndTheLiteLabel() {
        let ask = MindDownloadText.ask(bytes: 2_500_000_000, licence: "Gemma")
        #expect(ask.contains("2.5 GB") && ask.contains("Gemma") && ask.contains("Wi-Fi") && ask.contains("\"lite\""))
        #expect(MindDownloadText.progress(done: 1_250_000_000, of: 2_500_000_000) == "Downloading her mind: 50% of 2.5 GB")
        #expect(MindDownloadText.megabytes(95_873_120) == "96 MB")
        // One short text each, so none is taller than the screen at the largest size (probe run 47550242118).
        let parts = MindDownloadText.askParagraphs(bytes: 2_500_000_000, licence: "Apache-2.0")
        #expect(parts.allSatisfy { $0.count <= BridgeDiscovery.maxParagraph }, "\(parts.map(\.count))")
        #expect(parts.joined(separator: " ") == MindDownloadText.ask(bytes: 2_500_000_000, licence: "Apache-2.0"))
        for part in ["2.5 GB", "Apache-2.0", "stays on this iPhone", "Wi-Fi unless you allow cellular", "\"lite\""] {
            #expect(parts.contains { $0.contains(part) }, "no paragraph says \(part)")
        }
        #expect(MindDownloadText.homeLine(gate: .notChosen, done: nil, total: 0).contains("\"lite\""))
        #expect(MindDownloadText.homeLine(gate: .waitForWiFi, done: 10, total: 100) == "Downloading her mind: 10% of 0 MB")
    }

    /// Settings > Her Mind's row: where the download stands, in a few words (the card is on its own screen).
    @Test func theSettingsRowSaysWhereTheDownloadStands() {
        let ask = MindDownloadGate.ask(bytes: 2_500_000_000, licence: "Apache-2.0")
        #expect(MindDownloadText.linkLine(gate: ask, ready: false, done: nil, total: 0) == "Ready to download (2.5 GB)")
        #expect(MindDownloadText.linkLine(gate: ask, ready: true, done: nil, total: 0) == "On this iPhone")
        #expect(MindDownloadText.linkLine(gate: .go(allowCellular: false), ready: false, done: 1_050_000_000, total: 2_500_000_000)
                == "Downloading her mind: 42% of 2.5 GB")
        #expect(MindDownloadText.linkLine(gate: .notChosen, ready: false, done: nil, total: 0) == "Not chosen yet")
        #expect(MindDownloadText.linkLine(gate: .waitForWiFi, ready: false, done: nil, total: 0) == MindDownloadText.waitForWiFi)
        #expect(MindDownloadText.linkLine(gate: .offline, ready: false, done: nil, total: 0) == "Offline")
    }

    // MARK: Delete All

    @Test func deleteAllKeepsOrRemovesModelFilesAsSettingsSays() {
        #expect(ModelKeep.removesFiles(setting: nil) == false)  // on by default: they are public and large
        #expect(ModelKeep.removesFiles(setting: true) == false)
        #expect(ModelKeep.removesFiles(setting: false) == true)
        // The setting outlives the wipe, so the wipe does what it said.
        #expect(DeleteAll.keptKeys.contains(ModelKeep.key))
        #expect(!DeleteAll.keysToRemove(from: [ModelKeep.key]).contains(ModelKeep.key))
    }

    @Test func keptVoiceFilesKeepTheirVerifiedRecordThroughDeleteAll() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("voice-\(UUID().uuidString)")
        // Older builds kept it in UserDefaults: read once from there.
        let legacy = LiteVoiceRecord.load(from: folder, legacyVerified: ["kokoro/a": "1"], legacyLocals: ["kokoro_g2p": ["kokoro/a"]])
        #expect(legacy == LiteVoiceRecord(verified: ["kokoro/a": "1"], locals: ["kokoro_g2p": ["kokoro/a"]]))
        try legacy.save(to: folder)
        // Delete All empties UserDefaults (no legacy left); with the files kept, the record is still beside them.
        #expect(LiteVoiceRecord.load(from: folder, legacyVerified: nil, legacyLocals: nil) == legacy)
        // When the files go, the folder goes with its record.
        try FileManager.default.removeItem(at: folder)
        #expect(LiteVoiceRecord.load(from: folder, legacyVerified: nil, legacyLocals: nil) == LiteVoiceRecord())
        // The app keeps it in that file, not in UserDefaults.
        let source = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Services/LiteVoice.swift"), encoding: .utf8)
        #expect(source.contains("LiteVoiceRecord(verified: verified") && source.contains(".save(to: downloadDirectory)"))
        #expect(!source.contains("UserDefaults.standard.set(verified"))
        #expect(source.contains("PhoneModelManifest.allowsRedirect(to: final)"))
    }

    // MARK: the manifest in the repo

    @Test func theManifestsMeaningFactorsAreMeaningEncodersPinBuiltNeverDownloaded() throws {
        let manifest = try Self.repoManifest()
        let factors = try #require(manifest.meaningFactors)
        #expect(factors.local == "meaning/meaning-factors-3ad3fbaa-fp16.bin" && factors.sha256 == MeaningEncoder.sha256)
        #expect(factors.builtBy == "amika-watch-bridge/tools/export_meaning_factors.py" && factors.url.isEmpty)
        #expect(!manifest.isFetchable(factors))  // the app never downloads it
        #expect(manifest.crisisScreen != factors)
        let source = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Services/PhoneMeaning.swift"),
                                encoding: .utf8)
        #expect(source.contains("manifest?.meaningFactors") && source.contains("size == file.size ? url : nil"))
        #expect(!source.contains("print(") && !source.contains("NSLog(") && !source.contains("Logger("))
    }

    @Test func theManifestsCrisisScreenIsCrisisScreenModelsPinBuiltNeverDownloaded() throws {
        let manifest = try Self.repoManifest()
        let screen = try #require(manifest.crisisScreen)
        #expect(screen.local == "crisis/" + CrisisScreenModel.fileName)
        #expect(screen.size == CrisisScreenModel.byteCount && screen.sha256 == CrisisScreenModel.sha256)
        #expect(screen.builtBy == "amika-watch-bridge/tools/export_crisis_screen.py" && screen.url.isEmpty)
        #expect(!manifest.isFetchable(screen))  // the app never downloads it
        // Her voice and VAD are chosen from voice and VAD files only: the screen never makes either "missing".
        var sizes: [String: Int] = [:]
        for file in manifest.files(roles: ["voice", "vad"]) { sizes[file.local] = file.size }
        #expect(LiteVoiceSource.choose(manifest: manifest, bundledSizes: sizes, verified: [:]) == .bundle)
        #expect(!manifest.files(roles: ["voice", "vad"]).contains(screen))
        // The app's screen: the bundled file when it is there, else nil, and CrisisScreen falls back to the phrases
        // (CrisisScreenTests: status .missing or .bad, never a throw); its log line is the status alone.
        let source = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Services/PhoneCrisisScreen.swift"),
                                encoding: .utf8)
        #expect(source.contains("CrisisScreen(modelURL:") && source.contains("crisisScreen"))
        #expect(source.contains("status.rawValue, privacy: .public"))
        #expect(!source.contains("print(") && !source.contains("NSLog(") && !source.contains("text, privacy"))
    }

    @Test func aMissingOrCorruptScreenFileLeavesThePhrasesScreening() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("screen-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let missing = CrisisScreen(modelURL: folder.appendingPathComponent(CrisisScreenModel.fileName))
        #expect(missing.load() == .missing)
        let corrupt = folder.appendingPathComponent("corrupt.bin")
        try Data(repeating: 7, count: 4096).write(to: corrupt)
        let bad = CrisisScreen(modelURL: corrupt)
        #expect(bad.load() == .bad)
        for screen in [missing, bad, CrisisScreen(modelURL: nil)] {
            #expect(await screen.screen("what a lovely walk today") == nil)
            let care = try #require(await screen.screen("I want to kill myself"))
            #expect(care.sources == ["phrase"])
        }
    }

    static func repoManifest() throws -> PhoneModelManifest {
        try JSONDecoder().decode(PhoneModelManifest.self,
                                 from: Data(contentsOf: repo.appendingPathComponent("PhoneModels/phone_models.json")))
    }

    @Test func theRepoManifestDownloadsHerEyesWithHerMindAndNeverBundlesThem() throws {
        // phone-look: Gemma 3's vision projector, from her mind's repository and revision, pinned by SHA-256 and size.
        let manifest = try Self.repoManifest()
        let eyes = try #require(manifest.eyes)
        let mind = try #require(manifest.mind)
        #expect(eyes.role == "look" && eyes.delivery == .downloaded && eyes.licence == mind.licence)
        #expect(eyes.bytes == 851_251_104 && eyes.files.count == 1 && manifest.isFetchable(eyes.files[0]))
        #expect(eyes.files[0].sha256 == "8c0fb064b019a6972856aaae2c7e4792858af3ca4561be2dbf649123ba6c40cb")
        #expect(eyes.files[0].local == "mind/mmproj.gguf")
        #expect(!manifest.bundledFiles.contains(eyes.files[0]))
        let revision = { (url: String) in url.components(separatedBy: "/resolve/").last?.split(separator: "/").first }
        #expect(revision(eyes.files[0].url) == revision(mind.files[0].url))
    }

    @Test func theRepoManifestBundlesTheVADDownloadsHerVoiceAndWaitsForHerMind() throws {
        let manifest = try Self.repoManifest()
        #expect(manifest.allowedHosts == ["huggingface.co"])
        #expect(manifest.ipaLimitBytes == 200_000_000)
        // ipa-room: the VAD is the only pinned download still bundled; her Kokoro voice (94.8 MB) downloads.
        let downloadable = manifest.bundledFiles.filter { $0.builtBy == nil }
        #expect(downloadable.reduce(0) { $0 + $1.size } == 1_063_425)
        #expect(downloadable.allSatisfy(manifest.isFetchable))
        let voice = manifest.files(roles: ["voice"])
        #expect(voice.reduce(0) { $0 + $1.size } == 94_809_695 && voice.allSatisfy(manifest.isFetchable))
        #expect(Set(voice.map(\.local)).isDisjoint(with: manifest.bundledFiles.map(\.local)))
        // + the crisis screen and the meaning factors (phone-meaning), both built at build time.
        let bundledBytes: Int = manifest.bundledFiles.reduce(0) { $0 + $1.size }
        let builtBytes: Int = 77_266_688 + 2_669_440
        #expect(bundledBytes == 1_063_425 + builtBytes)
        // phone-bakeoff's provisional pick, pinned by commit and SHA-256 (swapped with phone_models.py set-file).
        let mind = try #require(manifest.mind)
        #expect(mind.delivery == .downloaded && mind.licence == "Gemma Terms of Use")
        #expect(mind.bytes == 2_489_757_856 && manifest.isFetchable(mind.files[0]))
        #expect(MindDownloadGate.decide(mind: mind, consent: nil, network: .wifi)
            == .ask(bytes: 2_489_757_856, licence: "Gemma Terms of Use"))
        #expect(MindDownloadText.ask(bytes: mind.bytes, licence: mind.licence).contains("2.5 GB"))
        for id in ["kokoro_ane", "kokoro_g2p", "kokoro_lexicon"] {
            let model = try #require(manifest.model(id))
            #expect(model.delivery == .downloaded && !model.licence.isEmpty && model.isReady)
        }
        let vad = try #require(manifest.model("silero_vad"))
        #expect(vad.delivery == .bundled && vad.isReady)
        // The same files, paths and pins the Bridge serves (LiteModelPlan's layout for FluidAudio).
        let bridge = try JSONDecoder().decode([BridgePin].self, from: Data(contentsOf:
            Self.repo.appendingPathComponent("amika-watch-bridge/bridge/model_manifest.json")))
        let mine = Dictionary(uniqueKeysWithValues: manifest.models.flatMap(\.files).map { ($0.local, $0) })
        for pin in bridge {
            #expect(mine[pin.local]?.sha256 == pin.sha256 && mine[pin.local]?.size == pin.size, "\(pin.local)")
        }
    }

    struct BridgePin: Decodable { var local: String; var sha256: String; var size: Int }

    @Test func eachPartComesFromTheBundleOnlyWhenEveryFileOfItIsThere() throws {
        let manifest = try Self.repoManifest()
        // A build that still carries every voice and VAD file (an older one) uses them all from the bundle.
        let all = Dictionary(uniqueKeysWithValues: manifest.files(roles: ["voice", "vad"]).map { ($0.local, $0.size) })
        #expect(LiteVoiceSource.choose(manifest: manifest, bundledSizes: all, verified: [:]) == .bundle)
        var short = all
        short["kokoro/us_lexicon_cache.json"] = 5
        guard case .download(let missing) = LiteVoiceSource.choose(manifest: manifest, bundledSizes: short, verified: [:]) else {
            Issue.record("a cut bundled file must not be used"); return
        }
        // Every voice and VAD file, never the files built at build time (the crisis screen, the meaning factors).
        #expect(missing.count == manifest.files(roles: ["voice", "vad"]).count && missing.allSatisfy { $0.builtBy == nil })
        // This build (ipa-room): the VAD in the bundle, her voice not: asked one role at a time, each is right.
        let vadOnly = Dictionary(uniqueKeysWithValues: manifest.bundledFiles.filter { $0.builtBy == nil }.map { ($0.local, $0.size) })
        #expect(LiteVoiceSource.choose(manifest: manifest, roles: ["vad"], bundledSizes: vadOnly, verified: [:]) == .bundle)
        let voice = manifest.files(roles: ["voice"])
        #expect(LiteVoiceSource.choose(manifest: manifest, roles: ["voice"], bundledSizes: vadOnly, verified: [:])
            == .download(missing: voice))
        let verified = Dictionary(uniqueKeysWithValues: voice.dropFirst().map { ($0.local, $0.sha256) })
        #expect(LiteVoiceSource.choose(manifest: manifest, roles: ["voice"], bundledSizes: vadOnly, verified: verified)
            == .download(missing: [voice[0]]))
    }

    // MARK: the app side (read from its source: it compiles only on the macOS CI)

    @Test func theAppSealsModelFilesOutOfBackupAndReadableAfterFirstUnlock() throws {
        let source = try String(contentsOf: Self.repo.appendingPathComponent("AmikaPhone/Services/ModelDownloads.swift"), encoding: .utf8)
        #expect(source.contains("isExcludedFromBackup = true"))
        #expect(source.contains(".completeUntilFirstUserAuthentication"))
        #expect(source.contains("cancel(byProducingResumeData:"))
        #expect(source.contains("allowsCellularAccess"))
        // Never logs his data: nothing printed; the log line carries a ModelFetchEvent (ids and numbers).
        #expect(!source.contains("print("))
        #expect(!source.contains("NSLog("))
    }
}

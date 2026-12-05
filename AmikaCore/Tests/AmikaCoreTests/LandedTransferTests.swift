import Foundation
import Testing
@testable import AmikaCore

/// The app's BackgroundModelTransport, as far as the landed record goes: a kept transfer first, else the server.
struct LandingTransport: ModelTransport {
    let store: LandedTransferStore
    let server: FakeModelServer
    func transfer(_ request: ModelRequest, progress: @escaping @Sendable (Int) -> Void) async throws -> ModelTransfer {
        switch store.take() {
        case .success(let kept)?: return kept
        case .failure(.interrupted(let data?))?:
            if case .resume = request { break }
            return try await server.transfer(.resume(data, URL(string: "https://huggingface.co/x")!), progress: progress)
        default: break
        }
        return try await server.transfer(request, progress: progress)
    }
}

/// fable-review-app item 9: a background download that finished while nothing waited survives the app ending.
@Suite("A finished background download survives the app ending (fable-review-app 9)")
struct LandedTransferTests {
    /// The session's temporary file, as iOS hands it to didFinishDownloadingTo.
    static func sessionFile(_ bytes: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("CFNetworkDownload_\(UUID().uuidString).tmp")
        try bytes.write(to: url)
        return url
    }

    @Test func aTransferKeptByTheCallbackIsUsedAfterARelaunchWithoutANewDownload() async throws {
        let body = ModelFetchTests.body()
        let (manifest, file, dir) = ModelFetchTests.setup(body)
        let landedDir = dir.appendingPathComponent("landed")
        // The app that started the download has ended; the callback ran in the relaunched process with no one waiting.
        let location = try Self.sessionFile(body)
        _ = try LandedTransferStore(directory: landedDir).keep(file: location, startsAt: 0,
                                                              finalURL: URL(string: "https://us.aws.cdn.hf.co/x"))
        #expect(!FileManager.default.fileExists(atPath: location.path))  // moved before the callback returned
        // A later launch: a new store and a new fetcher read it from disk.
        let server = FakeModelServer(body: body)
        let transport = LandingTransport(store: LandedTransferStore(directory: landedDir), server: server)
        let fetcher = ModelFetcher(model: "mind", file: file, manifest: manifest, directory: dir, transport: transport,
                                   sealer: RecordingSealer())
        guard case .ready(let target) = await fetcher.run() else { Issue.record("not ready"); return }
        #expect(try Data(contentsOf: target) == body)  // SHA-256 checked by the fetcher
        #expect(server.sent == 0)
        #expect(server.requests.isEmpty)
        #expect(LandedTransferStore(directory: landedDir).take() == nil)  // used once
    }

    @Test func aCorruptKeptFileIsCheckedAndFetchedAgain() async throws {
        let body = ModelFetchTests.body()
        let (manifest, file, dir) = ModelFetchTests.setup(body)
        let landedDir = dir.appendingPathComponent("landed")
        var bad = body
        bad[bad.count / 2] ^= 0xff
        _ = try LandedTransferStore(directory: landedDir).keep(file: try Self.sessionFile(bad), startsAt: 0, finalURL: nil)
        let server = FakeModelServer(body: body)
        let fetcher = ModelFetcher(model: "mind", file: file, manifest: manifest, directory: dir,
                                   transport: LandingTransport(store: LandedTransferStore(directory: landedDir), server: server),
                                   sealer: RecordingSealer())
        guard case .ready(let target) = await fetcher.run() else { Issue.record("not ready"); return }
        #expect(try Data(contentsOf: target) == body)
        #expect(server.sent == body.count)  // one new download after the mismatch
    }

    @Test func resumeDataKeptWithNoOneWaitingResumesAfterARelaunch() async throws {
        let body = ModelFetchTests.body()
        let (manifest, file, dir) = ModelFetchTests.setup(body)
        let landedDir = dir.appendingPathComponent("landed")
        try LandedTransferStore(directory: landedDir).keepInterrupted(resumeData: Data("resume:100000".utf8))
        let server = FakeModelServer(body: body)
        let fetcher = ModelFetcher(model: "mind", file: file, manifest: manifest, directory: dir,
                                   transport: LandingTransport(store: LandedTransferStore(directory: landedDir), server: server),
                                   sealer: RecordingSealer())
        guard case .ready = await fetcher.run() else { Issue.record("not ready"); return }
        #expect(server.sent == body.count - 100_000)  // only the rest
    }

    @Test func aRecordWhoseFileIsGoneOrUnreadableIsDroppedAndANewerOneReplacesTheOld() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("landed-\(UUID().uuidString)")
        let store = LandedTransferStore(directory: dir)
        #expect(store.take() == nil)
        let first = try store.keep(file: try Self.sessionFile(Data("one".utf8)), startsAt: 0, finalURL: nil)
        let second = try store.keep(file: try Self.sessionFile(Data("two".utf8)), startsAt: 5, finalURL: nil)
        #expect(!FileManager.default.fileExists(atPath: first.file.path))  // only the newest counts
        guard case .success(let kept)? = store.take() else { Issue.record("no record"); return }
        #expect(kept.file == second.file && kept.startsAt == 5)
        // Used by the fetcher (moved away), then a stale record: nothing.
        _ = try store.keep(file: try Self.sessionFile(Data("three".utf8)), startsAt: 0, finalURL: nil)
        for name in try FileManager.default.contentsOfDirectory(atPath: dir.path) where name != "landed.json" {
            try FileManager.default.removeItem(at: dir.appendingPathComponent(name))
        }
        #expect(store.take() == nil)
        try Data("not json".utf8).write(to: store.recordURL)
        #expect(store.take() == nil)
        #expect(!FileManager.default.fileExists(atPath: store.recordURL.path))
    }

    @Test func aFileTakenButNeverUsedIsSweptAtTheNextTakeOrKeep() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("landed-\(UUID().uuidString)")
        let store = LandedTransferStore(directory: dir)
        // Taken, then the app ended before the fetcher moved it: no record, the file stays.
        _ = try store.keep(file: try Self.sessionFile(Data("big".utf8)), startsAt: 0, finalURL: nil)
        guard case .success(let orphan)? = store.take() else { Issue.record("no record"); return }
        #expect(FileManager.default.fileExists(atPath: orphan.file.path))
        // The next launch's take() finds no record and sweeps it.
        #expect(store.take() == nil)
        #expect(!FileManager.default.fileExists(atPath: orphan.file.path))
        // keep() sweeps too, and take() keeps only the recorded file.
        _ = try store.keep(file: try Self.sessionFile(Data("a".utf8)), startsAt: 0, finalURL: nil)
        guard case .success(let second)? = store.take() else { Issue.record("no record"); return }
        let third = try store.keep(file: try Self.sessionFile(Data("b".utf8)), startsAt: 0, finalURL: nil)
        #expect(!FileManager.default.fileExists(atPath: second.file.path))
        try Data("stray".utf8).write(to: dir.appendingPathComponent("stray"))
        guard case .success(let kept)? = store.take() else { Issue.record("no record"); return }
        #expect(kept.file == third.file)
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path) == [third.file.lastPathComponent])
    }

    @Test func theAppKeepsTheFileOnDiskInsideTheCallbackNotInTmpOrMemory() throws {
        let source = try String(contentsOf: ModelFetchTests.repo.appendingPathComponent("AmikaPhone/Services/ModelDownloads.swift"),
                                encoding: .utf8)
        guard let callback = source.range(of: "didFinishDownloadingTo location: URL)"),
              let next = source.range(of: "func urlSession(", range: callback.upperBound..<source.endIndex) else {
            Issue.record("callback not found"); return
        }
        let body = source[callback.upperBound..<next.lowerBound]
        #expect(body.contains("landed.keep(file: location"))
        #expect(source.contains("LandedTransferStore(directory: PhoneModels.directory"))
        #expect(source.contains("landed.keepInterrupted(resumeData:"))
        #expect(source.contains("landed.take()"))
        #expect(!source.contains("temporaryDirectory"))
        #expect(!source.contains("landed = result"))
    }
}

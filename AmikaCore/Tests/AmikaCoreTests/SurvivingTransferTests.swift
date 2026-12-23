import Foundation
import Testing
@testable import AmikaCore

// review-56 M1: "Download on cellular" after a relaunch adopted a Wi-Fi-only transfer that can never move on 5G. Now
// a live Wi-Fi-only transfer is cancelled once cellular is allowed, and its bytes go on in the cellular session. Fakes
// only: no network, no URLSession.

/// The transport's two sessions, made up: what is live in each, and the resume data a cancel hands back.
final class FakeSessions: MindSessions, @unchecked Sendable {
    private let lock = NSLock()
    private var live: [MindSession: Data?] = [:]
    private var _cancelled: [MindSession] = []

    init(wifi: Data?? = nil, cellular: Bool = false) {
        if let wifi { live[.wifi] = wifi }
        if cellular { live[.cellular] = .some(nil) }
    }

    var cancelled: [MindSession] { lock.withLock { _cancelled } }

    func hasLiveTask(_ session: MindSession) async -> Bool { lock.withLock { live[session] != nil } }

    func cancelLive(_ session: MindSession) async -> Data? {
        lock.withLock {
            _cancelled.append(session)
            return live.removeValue(forKey: session) ?? nil
        }
    }
}

/// A transport with both sessions over the fake server, on a cellular network: a Wi-Fi-only transfer that is adopted
/// never gets a byte (it ends cut, with nothing new), as on the person's 5G.
final class TwoSessionTransport: ModelTransport, @unchecked Sendable {
    let server: FakeModelServer
    let sessions: FakeSessions
    let allowsCellular: Bool
    private let lock = NSLock()
    private var _adopted: [MindSession] = []
    var adopted: [MindSession] { lock.withLock { _adopted } }

    init(server: FakeModelServer, sessions: FakeSessions, allowsCellular: Bool) {
        (self.server, self.sessions, self.allowsCellular) = (server, sessions, allowsCellular)
    }

    func transfer(_ request: ModelRequest, progress: @escaping @Sendable (Int) -> Void) async throws -> ModelTransfer {
        let plan = await SurvivingTransfer.plan(request, allowsCellular: allowsCellular, sessions: sessions)
        if let adopt = plan.adopt {
            lock.withLock { _adopted.append(adopt) }
            if adopt == .wifi { throw ModelTransportError.interrupted(resumeData: nil) }  // nothing comes on cellular
        }
        return try await server.transfer(plan.request, progress: progress)
    }
}

@Suite("Her mind's download: a transfer that survived the app (review-56 M1)")
struct SurvivingTransferTests {
    static let url = URL(string: "https://huggingface.co/org/mind/resolve/abc/model.gguf")!
    static let older = Data("resume:120000".utf8)

    @Test func withoutCellularTheSurvivingTransferIsAdoptedAsBefore() async {
        for (sessions, expected) in [(FakeSessions(wifi: .some(Self.older)), MindSession.wifi),
                                     (FakeSessions(cellular: true), .cellular)] {
            let plan = await SurvivingTransfer.plan(.fresh(Self.url), allowsCellular: false, sessions: sessions)
            #expect(plan == SurvivingTransfer.Plan(adopt: expected, request: .fresh(Self.url), cancelled: []))
            #expect(sessions.cancelled.isEmpty, "nothing is cancelled while cellular is not allowed")
        }
        let none = await SurvivingTransfer.plan(.fresh(Self.url), allowsCellular: false, sessions: FakeSessions())
        #expect(none.adopt == nil && none.request == .fresh(Self.url))
    }

    /// The person's case: Download on cellular after a relaunch, a Wi-Fi-only transfer still alive.
    @Test func withCellularALiveWiFiTransferIsCancelledAndItsBytesGoOn() async {
        let sessions = FakeSessions(wifi: .some(Self.older))
        let plan = await SurvivingTransfer.plan(.fresh(Self.url), allowsCellular: true, sessions: sessions)
        #expect(plan.adopt == nil, "never the Wi-Fi-only transfer")
        #expect(plan.request == .resume(Self.older, Self.url), "the bytes so far, on cellular")
        #expect(plan.cancelled == [.wifi] && sessions.cancelled == [.wifi])
    }

    @Test func withNoResumeDataItStartsAgainOnCellular() async {
        let sessions = FakeSessions(wifi: .some(nil))
        let plan = await SurvivingTransfer.plan(.fresh(Self.url), allowsCellular: true, sessions: sessions)
        #expect(plan == SurvivingTransfer.Plan(adopt: nil, request: .fresh(Self.url), cancelled: [.wifi]))
    }

    /// A range or a resume keeps the fetcher's own bytes on disk: the cancelled transfer's data is not added to them.
    @Test func aRangeOrAResumeKeepsItsOwnBytes() async {
        for request in [ModelRequest.range(Self.url, from: 50_000), .resume(Data("resume:7".utf8), Self.url)] {
            let plan = await SurvivingTransfer.plan(request, allowsCellular: true, sessions: FakeSessions(wifi: .some(Self.older)))
            #expect(plan == SurvivingTransfer.Plan(adopt: nil, request: request, cancelled: [.wifi]))
        }
    }

    @Test func aLiveCellularTransferIsAdoptedAndAWiFiOneBesideItCancelled() async {
        let sessions = FakeSessions(wifi: .some(Self.older), cellular: true)
        let plan = await SurvivingTransfer.plan(.fresh(Self.url), allowsCellular: true, sessions: sessions)
        #expect(plan.adopt == .cellular && plan.cancelled == [.wifi])
        let alone = await SurvivingTransfer.plan(.fresh(Self.url), allowsCellular: true, sessions: FakeSessions(cellular: true))
        #expect(alone == SurvivingTransfer.Plan(adopt: .cellular, request: .fresh(Self.url), cancelled: []))
    }

    /// End to end on the fake transport: an update over an older build whose Wi-Fi-only transfer is still alive, with
    /// cellular allowed. The download finishes, from the older transfer's bytes, checked; without cellular it stays cut.
    @Test func anUpdateOverAnOlderBuildWithAWiFiTaskAliveFinishesOnCellular() async throws {
        let body = ModelFetchTests.body()
        let (manifest, file, dir) = ModelFetchTests.setup(body)
        let server = FakeModelServer(body: body)
        let transport = TwoSessionTransport(server: server, sessions: FakeSessions(wifi: .some(Self.older)), allowsCellular: true)
        let fetcher = ModelFetcher(model: "mind", file: file, manifest: manifest, directory: dir, transport: transport,
                                   sealer: RecordingSealer(), log: { _ in })
        let target = dir.appendingPathComponent("mind/model.gguf")
        #expect(await fetcher.run() == .ready(target))
        #expect(try Data(contentsOf: target) == body)
        #expect(transport.adopted.isEmpty, "the Wi-Fi-only transfer was never waited on")
        #expect(server.requests.first == .resume(Self.older, URL(string: file.url)!))
        #expect(server.sent == body.count - 120_000, "the older transfer's bytes were not fetched again")

        // Before the fix, the same state without the cancel: the Wi-Fi transfer is adopted and nothing comes.
        let (manifest2, file2, dir2) = ModelFetchTests.setup(body)
        let stuck = TwoSessionTransport(server: FakeModelServer(body: body), sessions: FakeSessions(wifi: .some(Self.older)),
                                        allowsCellular: false)
        let before = ModelFetcher(model: "mind", file: file2, manifest: manifest2, directory: dir2, transport: stuck,
                                  sealer: RecordingSealer(), log: { _ in })
        #expect(await before.run() == .interrupted)
        #expect(stuck.adopted == [.wifi])
    }

    /// The app wires it: the transport asks the plan before it adopts anything, and a cancelled transfer's ending is
    /// not kept as one to resume.
    @Test func theAppsTransportUsesThePlan() {
        let text = EasySetupSourceTests.source("AmikaPhone/Services/ModelDownloads.swift")
        #expect(text.contains("let plan = await SurvivingTransfer.plan(request, allowsCellular: allowsCellular, sessions: self)"))
        #expect(text.contains("if let adopt = plan.adopt, let running = await liveTask(adopt)"))
        #expect(text.contains("if dropped && entry == nil { return }"))
        #expect(!text.contains("for session in [wifiSession!, cellularSession!] {\n            if let running"), "the old adopt-anything loop is gone")
    }
}

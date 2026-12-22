import Foundation
import Testing
@testable import AmikaCore

/// bar-fix: a pause, a lost connection, the app ending and a full disk keep what came, a finished file is fetched once,
/// and the row never falls without saying why. Judged on the app's own events, as the bar's log shows them.
@Suite("Her mind's download keeps its bytes (bar-fix)")
struct DownloadKeepsItsBytesTests {
    final class Row: @unchecked Sendable {
        private let lock = NSLock()
        private var _row = MindRow()
        private var _shown: [Int] = []
        let total: Int
        init(total: Int) { self.total = total }
        func note(_ bytes: Int) { lock.withLock { _row.note(bytes, total: total); _shown.append(_row.done ?? -1) } }
        func event(_ event: ModelFetchEvent) {
            guard case .startedOver(_, let why, let from) = event else { return }
            lock.withLock { _row.startOver(why, at: from); _shown = [from] }
        }
        var row: MindRow { lock.withLock { _row } }
        /// Every count shown since the last said restart.
        var shown: [Int] { lock.withLock { _shown } }
    }

    struct Rig {
        let body = ModelFetchTests.body()
        let manifest: PhoneModelManifest
        let file: PhoneModelFile
        let dir: URL
        let server: FakeModelServer
        let log = EventLog()
        let row: Row

        init(_ script: [FakeModelServer.Step]) {
            (manifest, file, dir) = ModelFetchTests.setup(body)
            server = FakeModelServer(body: body)
            server.script = script
            row = Row(total: body.count)
        }

        /// A new one each time: as after the app ended.
        func fetcher(_ transport: (any ModelTransport)? = nil) -> ModelFetcher {
            ModelFetcher(model: "mind", file: file, manifest: manifest, directory: dir, transport: transport ?? server,
                         sealer: RecordingSealer(), log: { [log, row] in log.add($0); row.event($0) },
                         progress: { [row] in row.note($0) })
        }

        var starts: Int { log.events.filter { if case .started = $0 { true } else { false } }.count }
        var overs: [ModelRestart] { log.events.compactMap { if case .startedOver(_, let why, _) = $0 { why } else { nil } } }
        var readies: Int { log.events.filter { $0 == .ready(model: "mind") }.count }
    }

    /// The lead's bar for one pause: bytes kept, one start, one resume from where it stopped, one ready, no fall.
    static func clean(_ rig: Rig, kept: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        let events = rig.log.events
        #expect(events == [.started(model: "mind", bytes: rig.body.count), .interrupted(model: "mind", bytes: kept),
                           .resumed(model: "mind", from: kept), .carriedOn(model: "mind", at: rig.body.count),
                           .ready(model: "mind")], sourceLocation: sourceLocation)
        #expect(rig.server.sent == rig.body.count, "no byte twice", sourceLocation: sourceLocation)
        #expect(rig.row.shown == rig.row.shown.sorted() && rig.row.row.restart == nil, sourceLocation: sourceLocation)
    }

    @Test func aPauseKeepsItsBytesAndSaysSo() async {
        let rig = Rig([.cutAfter(120_000, resumeData: true), .resumedAs206])
        let fetcher = rig.fetcher()
        #expect(await fetcher.run() == .interrupted)
        #expect(await fetcher.run() == .ready(fetcher.target))
        Self.clean(rig, kept: 120_000)
    }

    @Test func aLostConnectionKeepsItsBytes() async {
        for code in [-1005, -1009, -1001] {
            let rig = Rig([.fail(90_000, code: code, resumeData: true), .resumedAs206])
            let fetcher = rig.fetcher()
            #expect(await fetcher.run() == .interrupted)
            #expect(await fetcher.run() == .ready(fetcher.target))
            Self.clean(rig, kept: 90_000)
        }
    }

    /// The app ended after a cut: the next launch shows where it stood at once and carries on from there.
    @Test func afterARelaunchItCarriesOnFromWhereItStopped() async {
        let rig = Rig([.cutAfter(120_000, resumeData: true), .resumedAs206])
        #expect(await rig.fetcher().run() == .interrupted)
        let again = Row(total: rig.body.count)
        let fetcher = ModelFetcher(model: "mind", file: rig.file, manifest: rig.manifest, directory: rig.dir, transport: rig.server,
                                   sealer: RecordingSealer(), log: { [log = rig.log] in log.add($0) }, progress: { again.note($0) })
        #expect(await fetcher.run() == .ready(fetcher.target))
        #expect(again.shown.first == 120_000)
        Self.clean(rig, kept: 120_000)
    }

    /// The app was killed mid-download: iOS kept the transfer (finished, or cut with resume data) and the next launch
    /// takes it over. Not a second start.
    @Test func aTransferIOSKeptIsTakenOverNotStartedAgain() async throws {
        for cutAt in [nil, 100_000] as [Int?] {
            let rig = Rig([])
            let store = LandedTransferStore(directory: rig.dir.appendingPathComponent("landed"))
            if let cutAt {
                try store.keepInterrupted(resumeData: Data("resume:\(cutAt)".utf8), bytes: cutAt)
            } else {
                _ = try store.keep(file: try LandedTransferTests.sessionFile(rig.body), startsAt: 0, finalURL: nil)
            }
            let fetcher = rig.fetcher(LandingTransport(store: store, server: rig.server))
            #expect(await fetcher.run() == .ready(fetcher.target))
            #expect(rig.starts == 0 && rig.readies == 1 && rig.overs.isEmpty)
            #expect(rig.log.events.first == .resumed(model: "mind", from: cutAt ?? rig.body.count))
            #expect(rig.server.sent == (cutAt.map { rig.body.count - $0 } ?? 0))
        }
    }

    /// A full disk: said as such, and Try again carries on (it used to delete everything that came).
    @Test func aFullDiskKeepsWhatCame() async {
        #expect(ModelTransportError.ended(resumed: true, resumeData: nil, cancelled: false, code: -3003) == .noSpace(resumeData: nil))
        #expect(ModelFetchFailure.allStops.filter(\.dropsWhatCame) == [.checksum])
        let rig = Rig([.fail(150_000, code: -3003, resumeData: true), .fail(0, code: -3000, resumeData: false), .resumedAs206])
        let fetcher = rig.fetcher()
        #expect(await fetcher.run() == .failed(.disk))
        #expect(await fetcher.run() == .failed(.disk))  // still full, and nothing handed back: the first data stays
        #expect(await fetcher.run() == .ready(fetcher.target))
        #expect(rig.starts == 1 && rig.readies == 1 && rig.overs.isEmpty && rig.server.sent == rig.body.count)
        #expect(rig.log.events.contains(.resumed(model: "mind", from: 150_000)))
        #expect(rig.row.shown == rig.row.shown.sorted())
    }

    /// A Range request counts from its own first byte: the row counts the file's.
    @Test func aRangeRequestCountsWhatIsAlreadyHere() async {
        let rig = Rig([.shortFromZero(200_000)])
        let fetcher = rig.fetcher()
        #expect(await fetcher.run() == .ready(fetcher.target))
        #expect(rig.row.shown == rig.row.shown.sorted() && rig.row.shown.last == rig.body.count)
        #expect(rig.starts == 1 && rig.overs.isEmpty)
    }

    // MARK: going back is said

    @Test func everyStepBackSaysWhy() async {
        let nothing = Rig([.cutAfter(120_000, resumeData: false)])
        #expect(await nothing.fetcher().run() == .interrupted)
        #expect(nothing.log.events.last == .interrupted(model: "mind", bytes: 0))
        let next = nothing.fetcher()
        #expect(await next.run() == .ready(next.target))
        #expect(nothing.overs == [.nothingKept] && nothing.starts == 1)

        for step in [FakeModelServer.Step.rejectResume, .status(403), .status(416)] {
            let refused = Rig([.cutAfter(120_000, resumeData: true), step])
            let fetcher = refused.fetcher()
            #expect(await fetcher.run() == .interrupted)
            #expect(await fetcher.run() == .ready(fetcher.target))
            #expect(refused.overs == [.resumeRefused] && refused.starts == 1)
            #expect(refused.row.row.restart == .resumeRefused && refused.row.shown.first == 0)
        }

        let resent = Rig([.cutAfter(200_000, resumeData: true), .sentFromZero])
        let fetcher = resent.fetcher()
        #expect(await fetcher.run() == .interrupted)
        #expect(await fetcher.run() == .ready(fetcher.target))
        #expect(resent.overs == [.sentFromEarlier] && resent.row.row.restart == .sentFromEarlier)

        let wrong = Rig([.corrupt])
        let checked = wrong.fetcher()
        #expect(await checked.run() == .ready(checked.target))
        #expect(wrong.overs == [.checksum] && wrong.starts == 1)
    }

    /// A server error on a resume keeps the resume data for the next try.
    @Test func aServerErrorKeepsTheResumeData() async {
        let rig = Rig([.cutAfter(120_000, resumeData: true), .status(503), .resumedAs206])
        let fetcher = rig.fetcher()
        #expect(await fetcher.run() == .interrupted)
        #expect(await fetcher.run() == .failed(.network))
        #expect(await fetcher.run() == .ready(fetcher.target))
        #expect(rig.starts == 1 && rig.overs.isEmpty && rig.server.sent == rig.body.count)
    }

    @Test func theRowNeverFallsWithoutItsReason() {
        var row = MindRow()
        row.note(1_000, total: 100_000)
        row.note(49_000, total: 100_000)
        row.note(30_000, total: 100_000)
        #expect(row.done == 49_000 && row.restart == nil)
        row.startOver(.checksum, at: 0)
        #expect(row.done == 0 && row.restart == .checksum)
        row.note(5_000, total: 100_000)
        row.runAgain()
        #expect(row.done == 5_000 && row.restart == nil)
        let line = MindDownloadText.homeLine(gate: .go(allowCellular: false), done: 5_000, total: 100_000, restart: .nothingKept)
        #expect(line.hasPrefix("Downloading her mind: 5%") && line.contains("the percentage went back"))
        for why in ModelRestart.allCases {
            let inputs = SetupInputs(mind: .downloading(done: 5, total: 100), watch: WatchLink(supported: false, activated: false, paired: false, appInstalled: false, reachable: false), mindRestart: why)
            #expect(SetupStatus.mindRow(inputs).line.contains(MindDownloadText.startedOver(why)))
        }
    }
}

extension ModelFetchFailure {
    static let allStops: [ModelFetchFailure] = [.checksum, .network, .notAllowed, .disk, .refused]
}

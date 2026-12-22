import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/first-run.md, the Linux part: her look's step in the first run (offered only with no pack kept, Later
// skips, an import shows her new look then Continue, a pack kept elsewhere takes the step away), Home's card rule,
// her mind's download saying what it waits for (the network from the path, speed and time left from made-up seconds,
// every state's line and action, the cellular offer only on cellular), and the Watch's exact install path. No real
// date or hour anywhere (R-024): the speed is fed made-up seconds.

@Suite("First run: her look's step")
struct HerLookStepTests {
    private func atWelcome(offersLook: Bool) -> OnboardingFlow {
        var flow = OnboardingFlow(device: .phone, offersLook: offersLook)
        flow.skipChecksScreen()
        return flow
    }

    @Test func offeredItComesRightAfterTheGreeting() {
        var flow = atWelcome(offersLook: true)
        #expect(flow.step == .welcome && flow.position?.index == 1 && flow.position?.count == 11)
        let handled1 = flow.handle(.next)
        #expect(handled1 && flow.step == .look)
        #expect(flow.position?.index == 2 && flow.position?.count == 11)
        #expect(OnboardingText.title(.look) == "Her look")
        #expect(!flow.canGoNext, "Add her look or Later, each its own button")
        #expect(flow.canSkip && !flow.canUseDemoMode, "Later is the way on; Demo Mode is never read here")
    }

    @Test func laterSkipsToTheDisclaimer() {
        var flow = atWelcome(offersLook: true)
        flow.handle(.next)
        let handled2 = flow.handle(.skip)
        #expect(handled2 && flow.step == .disclaimer && flow.lookChoice == .later)
        #expect(flow.position?.index == 3 && flow.position?.count == 11, "the step stays in the count once shown")
        let handled3 = flow.handle(.lookAdded)
        #expect(!handled3, "nothing on the disclaimer takes an import")
    }

    @Test func anImportShowsHerNewLookThenContinue() {
        var flow = atWelcome(offersLook: true)
        flow.handle(.next)
        let handled4 = flow.handle(.lookAdded)
        #expect(handled4 && flow.step == .look && flow.lookChoice == .added, "her new look on the same screen")
        #expect(flow.canGoNext && !flow.canSkip)
        let handled5 = flow.handle(.skip)
        #expect(!handled5 && flow.step == .look, "Later is gone once she has her look")
        let handled6 = flow.handle(.next)
        #expect(handled6 && flow.step == .disclaimer)
    }

    @Test func notOfferedWhenAPackIsKeptAndTheCountStaysAsItWas() {
        var flow = atWelcome(offersLook: false)
        #expect(flow.position?.count == 10)
        let handled7 = flow.handle(.next)
        #expect(handled7 && flow.step == .disclaimer)
        let handled8 = flow.handle(.lookAdded)
        let handled9 = flow.handle(.skip)
        #expect(!handled8 && !handled9)
    }

    @Test func aPackKeptElsewhereTakesTheStepAway() {
        var waiting = atWelcome(offersLook: true)
        waiting.handle(.next)
        waiting.lookIsKept()  // imported in Settings, or the Mac's pack arrived, while the step waited
        #expect(waiting.step == .disclaimer && waiting.lookOffered == false && waiting.position?.count == 10)

        var before = atWelcome(offersLook: true)
        before.lookIsKept()
        let handled10 = before.handle(.next)
        #expect(handled10 && before.step == .disclaimer)

        var added = atWelcome(offersLook: true)
        added.handle(.next)
        added.handle(.lookAdded)
        added.lookIsKept()  // its own import: the step keeps its result
        #expect(added.step == .look && added.lookChoice == .added && added.position?.count == 11)
    }

    @Test func aFlowSavedBeforeTheStepDecodesWithoutIt() throws {
        var flow = atWelcome(offersLook: true)
        flow.handle(.next)
        let data = try JSONEncoder().encode(flow)
        var resumed = try JSONDecoder().decode(OnboardingFlow.self, from: data)
        resumed.resumed()
        #expect(resumed.step == .look && resumed.lookOffered == true, "a kill on the step comes back to it")

        var old = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(atWelcome(offersLook: false))) as? [String: Any])
        old.removeValue(forKey: "lookOffered")
        old.removeValue(forKey: "lookChoice")
        var decoded = try JSONDecoder().decode(OnboardingFlow.self, from: JSONSerialization.data(withJSONObject: old))
        let handled11 = decoded.handle(.next)
        #expect(decoded.lookOffered == nil && handled11 && decoded.step == .disclaimer)
    }

    @Test func theWholeFlowWithLaterReachesDoneLive() {
        var flow = atWelcome(offersLook: true)
        for _ in 0..<40 where flow.step != .done {
            let event: OnboardingEvent
            switch flow.step {
            case .look: event = .skip
            case .mind: event = .chooseMind(.later)
            case .permission(let p): event = flow.asksHere(p) ? .answered(granted: true) : .next
            case .crisisCountry: event = .skip
            default: event = .next
            }
            let handled12 = flow.handle(event)
            #expect(handled12, "stuck on \(flow.step)")
        }
        #expect(flow.step == .done && flow.mode == .live && flow.lookChoice == .later)
    }

    @Test func whatTheStepShows() {
        #expect(HerLookStep.of(choice: nil, importing: false, problem: nil) == .offer)
        #expect(HerLookStep.of(choice: nil, importing: true, problem: nil) == .adding)
        let refused = ArtPackImport.sentence(.notAZip)
        #expect(HerLookStep.of(choice: nil, importing: false, problem: refused) == .refused(refused),
                "the importer's own sentence, word for word")
        #expect(HerLookStep.of(choice: .added, importing: false, problem: refused) == .added)
    }

    /// one-look on first-run: setup shows her as every surface does, is not offered once her pack or her 3D model is
    /// here, and Home asks once ("Bring her look in"), not twice.
    @Test func setupShowsHerFromTheOneSourceAndHomeAsksOnce() throws {
        let views = EasySetupSourceTests.source("AmikaPhone/Onboarding/OnboardingViews.swift")
        let step = try #require(views.components(separatedBy: "struct HerLookSetupStep: View {").dropFirst().first)
        #expect(step.prefix(700).contains("HerLookStage(surface: .welcome, state: .happy, size: 200)"))
        let flow = EasySetupSourceTests.source("AmikaPhone/Onboarding/PhoneOnboarding.swift")
        #expect(flow.contains("static var lookKept: Bool { !ArtPackSync.shared.keptTargets.isEmpty || Her3DModel.shared.kept }"))
        #expect(flow.contains("offersLook: !Self.lookKept"))
        #expect(!EasySetupSourceTests.source("AmikaPhone/Views/PhoneViews.swift").contains("HerLookHomeCard"))
    }

    /// D-009: the words say where her look comes from, never what it is.
    @Test func noWordNamesOrDescribesThePrivateArt() {
        let all = HerLookText.paragraphs + [HerLookText.add, HerLookText.later, HerLookText.laterNote, HerLookText.adding,
                                            HerLookText.added, HerLookText.settingsFooter]
        let describing = ["hair", "eyes", "face", "dress", "skin", "blonde", "brunette", "anime", "photo", "girl", "woman",
                          "cute", "pretty", "outfit"]
        for text in all {
            for word in describing { #expect(!text.lowercased().contains(word), "\(text) says \(word)") }
            #expect(!text.contains("\u{2019}"), "straight apostrophes only")
        }
        #expect(HerLookText.paragraphs[0].contains("a soft glow") && HerLookText.paragraphs[1].contains("privately"))
    }
}

@Suite("First run: her mind's download says what it waits for")
struct MindDownloadStateTests {
    static let total: Int64 = 2_500_000_000
    static let mind = PhoneModelEntry(
        id: PhoneModelEntry.mindID, name: "Test mind", role: "mind", version: "test", licence: "Apache-2.0",
        licenceURL: "https://huggingface.co/example/test-mind", delivery: .downloaded,
        files: [PhoneModelFile(local: "mind/model.gguf", url: "https://huggingface.co/example/test-mind/model.gguf",
                               sha256: String(repeating: "a", count: 64), size: 2_500_000_000)])

    static func gate(cellularAllowed: Bool?, _ network: MindNetwork) -> MindDownloadGate {
        let consent = cellularAllowed.map { MindDownloadConsent(sha256: mind.files[0].sha256, allowCellular: $0) }
        return MindDownloadGate.decide(mind: mind, consent: consent, network: network.kind)
    }

    static func state(cellularAllowed: Bool? = false, _ network: MindNetwork = .wifi, lowPower: Bool = false,
                      running: Bool = true, done: Int64? = 0, failed: ModelFetchFailure? = nil, short: Int64? = nil,
                      speed: MindSpeed = MindSpeed(), now: TimeInterval = 0, ready: Bool = false,
                      cut: MindPause? = nil, inVoicePart: Bool = false) -> MindDownloadState {
        MindDownloadState.of(gate: gate(cellularAllowed: cellularAllowed, network), network: network, lowPower: lowPower,
                             ready: ready, running: running, done: done, total: total, failed: failed,
                             spaceShortBy: short, speed: speed, now: now, cut: cut, inVoicePart: inVoicePart)
    }

    /// Step 8 (the Fable first-day QA: "Paused at 0% of 2.5 GB" with Resume, nobody having paused it): "Paused" only
    /// after their Pause; a dropped connection or another cut says so, with Resume.
    @Test func aStopNobodyAskedForSaysWhy() {
        #expect(MindPause.ended(urlErrorCode: -999, pausedByPerson: false) == .stopped)
        #expect(MindPause.ended(urlErrorCode: -1005, pausedByPerson: true) == .stopped)
        #expect(MindPause.ended(urlErrorCode: -1009, pausedByPerson: false) == .connectionLost)
        #expect(MindPause.ended(urlErrorCode: -1001, pausedByPerson: false) == .connectionLost)
        #expect(MindPause.ended(urlErrorCode: -1, pausedByPerson: false) == .cutOff(code: -1))
        #expect(MindPause.ended(urlErrorCode: nil, pausedByPerson: false) == .cutOff(code: nil))

        let lost = Self.state(running: false, done: 0, cut: .connectionLost)
        #expect(lost == .paused(done: 0, total: Self.total, why: .connectionLost) && lost.action == .resume)
        #expect(MindDownloadStateText.line(lost).hasPrefix("Stopped at 0% of 2.5 GB: the connection dropped."))
        let cut = Self.state(running: false, done: 0, cut: .cutOff(code: -1))
        #expect(cut.action == .resume)
        #expect(MindDownloadStateText.line(cut) == "Stopped at 0% of 2.5 GB: the download was cut off (error -1). Tap Resume to try again.")
        for state in [lost, cut] {
            #expect(!MindDownloadStateText.line(state).hasPrefix("Paused"))
            #expect(WorkingCheck.mind(state).fix?.contains("tap Resume") == true)
        }
        // Their own Pause is still "Paused", and a running download ignores an old cut.
        #expect(MindDownloadStateText.line(Self.state(running: false, done: 0, cut: .stopped)) == "Paused at 0% of 2.5 GB.")
        if case .downloading = Self.state(running: true, done: 0, cut: .connectionLost) {} else { Issue.record("running reads as downloading") }
    }

    @Test func theNetworkFromThePath() {
        func net(_ satisfied: Bool = true, wifi: Bool = false, wired: Bool = false, cellular: Bool = false,
                 expensive: Bool = false, constrained: Bool = false) -> MindNetwork {
            MindNetwork.of(satisfied: satisfied, wifi: wifi, wired: wired, cellular: cellular, expensive: expensive,
                           constrained: constrained)
        }
        #expect(net(wifi: true) == .wifi && net(wired: true) == .wifi)
        // The first install: 5G that iOS did not call expensive. The Wi-Fi-only session can't use it.
        #expect(net(cellular: true) == .cellular, "cellular is cellular even when not called expensive")
        #expect(net(cellular: true, expensive: true) == .cellular)
        #expect(net(wifi: true, expensive: true) == .cellular, "a personal hotspot")
        #expect(net(wifi: true, constrained: true) == .lowData && net(cellular: true, constrained: true) == .lowData)
        #expect(net(false, wifi: true) == .offline)
        #expect(MindNetwork.wifi.kind == .wifi && MindNetwork.lowData.kind == .cellular && MindNetwork.offline.kind == .offline)
    }

    @Test func theFirstInstallOn5GWaitsForWiFiAndSaysSo() {
        let s = Self.state(.cellular)
        #expect(s == .waitingForWiFi(done: 0, total: Self.total))
        #expect(MindDownloadStateText.line(s).hasPrefix("Waiting for Wi-Fi."))
        #expect(!MindDownloadStateText.line(s).contains("0%"), "never a percent that does not move")
        #expect(s.action == .useCellular)
        #expect(MindDownloadStateText.button(.useCellular, total: Self.total) == "Download on cellular (2.5 GB)")
        #expect(MindDownloadStateText.cellularQuestion(total: Self.total) == "Download 2.5 GB on cellular?")
    }

    @Test func theCellularOfferAppearsOnlyOnCellular() {
        for network in MindNetwork.allCases {
            for allowed in [false, true] {
                let offered = Self.state(cellularAllowed: allowed, network).action == .useCellular
                #expect(offered == (network == .cellular && !allowed), "\(network) allowed=\(allowed)")
            }
        }
        #expect(Self.state(cellularAllowed: true, .cellular, done: 5).action == .pause, "allowed: it downloads")
    }

    @Test func downloadingShowsSpeedAndTimeLeftOnceKnown() {
        var speed = MindSpeed()
        speed.started(at: 100)
        speed.add(bytes: 0, at: 100)
        speed.add(bytes: 10_000_000, at: 101)
        let early = Self.state(done: 10_000_000, speed: speed, now: 101)
        #expect(early == .downloading(done: 10_000_000, total: Self.total, bytesPerSecond: nil, secondsLeft: nil, stalled: false))
        #expect(MindDownloadStateText.line(early) == "Downloading her mind: 0% of 2.5 GB")
        // The percentage went back (bar-fix's MindRow): why, on the same line, only while it downloads.
        #expect(MindDownloadStateText.line(early, restart: .nothingKept)
                == "Downloading her mind: 0% of 2.5 GB. " + MindDownloadText.startedOver(.nothingKept))
        #expect(MindDownloadStateText.line(.ready, restart: .nothingKept) == MindDownloadStateText.line(.ready))
        #expect(MindDownloadStateText.detail(early) == nil, "nothing until the speed is known")
        speed.add(bytes: 50_000_000, at: 110)  // 5 MB/s over 10 s
        let known = Self.state(done: 50_000_000, speed: speed, now: 110)
        guard case .downloading(_, _, let rate?, let left?, false) = known else {
            Issue.record("no speed: \(known)")
            return
        }
        #expect(abs(rate - 5_000_000) < 1 && left == 490)
        #expect(MindDownloadStateText.detail(known) == "5 MB/s, about 9 min left")
    }

    @Test func aStalledDownloadSaysSoAndLowPowerReadsAsPaused() {
        var speed = MindSpeed()
        speed.started(at: 0)
        speed.add(bytes: 100_000_000, at: 1)
        let stalled = Self.state(done: 100_000_000, speed: speed, now: 1 + MindSpeed.stallAfter)
        #expect(stalled == .downloading(done: 100_000_000, total: Self.total, bytesPerSecond: nil, secondsLeft: nil, stalled: true))
        #expect(MindDownloadStateText.detail(stalled)?.hasPrefix("Nothing has come in") == true)
        let held = Self.state(lowPower: true, done: 100_000_000, speed: speed, now: 1 + MindSpeed.stallAfter)
        #expect(held == .paused(done: 100_000_000, total: Self.total, why: .lowPowerMode) && held.action == nil)
        #expect(MindDownloadStateText.line(held).contains("Low Power Mode") && MindDownloadStateText.line(held).contains("4% so far"))
        let moving = Self.state(lowPower: true, done: 100_000_000, speed: speed, now: 2)
        if case .downloading = moving {} else { Issue.record("Low Power alone, still moving: \(moving)") }
    }

    @Test func lowDataModeOffersDownloadAnyway() {
        let s = Self.state(.lowData, done: 0)
        #expect(s == .paused(done: 0, total: Self.total, why: .lowDataMode) && s.action == .downloadAnyway)
        #expect(MindDownloadStateText.line(s).contains("Low Data Mode"))
        #expect(MindDownloadStateText.button(.downloadAnyway, total: Self.total) == "Download anyway (2.5 GB)")
    }

    @Test func pausedOfflineFailedNoSpaceAndReady() {
        let paused = Self.state(running: false, done: 1_250_000_000)
        #expect(paused == .paused(done: 1_250_000_000, total: Self.total, why: .stopped) && paused.action == .resume)
        #expect(MindDownloadStateText.line(paused) == "Paused at 50% of 2.5 GB.")
        let offline = Self.state(.offline, done: 250_000_000)
        #expect(offline.action == nil && MindDownloadStateText.line(offline).hasSuffix("10% so far."))
        let failed = Self.state(failed: .network)
        #expect(failed == .failed(.network) && failed.action == .retry)
        #expect(MindDownloadStateText.line(failed) == SetupMind.failedLine(.network, shortBy: nil))
        let disk = Self.state(failed: .disk, short: 1_200_000_000)
        #expect(disk == .noSpace(needed: 3_500_000_000, shortBy: 1_200_000_000) && disk.action == .checkSpace)
        #expect(MindDownloadStateText.line(disk) == "Not enough space. Her mind needs 3.5 GB free. Free 1.2 GB on this iPhone, then tap Check again.")
        let midway = Self.state(done: 2_000_000_000, short: 300_000_000)
        #expect(midway == .noSpace(needed: 1_500_000_000, shortBy: 300_000_000), "room for what is still to come")
        let asked = Self.state(cellularAllowed: nil, short: 900_000_000)
        #expect(asked == .noSpace(needed: 3_500_000_000, shortBy: 900_000_000))
        #expect(Self.state(cellularAllowed: nil) == .ask(bytes: Self.total, licence: "Apache-2.0"))
        #expect(Self.state(ready: true) == .ready && !MindDownloadState.ready.showsOnHome)
        let none = MindDownloadState.of(gate: .notChosen, network: .wifi, lowPower: false, ready: false, running: false,
                                        done: nil, total: 0, failed: nil, spaceShortBy: nil, speed: MindSpeed(), now: 0)
        #expect(none == .notOffered && !none.showsOnHome)
    }

    @Test func everyStateThatWaitsSaysWhatToDoOrThatItGoesOnByItself() {
        let states: [MindDownloadState] = [
            Self.state(.cellular), Self.state(.lowData), Self.state(.offline), Self.state(running: false),
            Self.state(failed: .checksum), Self.state(failed: .notAllowed), Self.state(failed: .disk, short: 1),
            .paused(done: 1, total: Self.total, why: .lowPowerMode),
        ]
        for s in states {
            let line = MindDownloadStateText.line(s)
            #expect(s.action != nil || line.contains("when this iPhone is back online") || line.contains("goes on when"),
                    "\(s): \(line)")
            #expect(!line.contains("\u{2019}"))
        }
    }

    @Test func speedWindowRestartAndTimeLeftWords() {
        var speed = MindSpeed()
        speed.add(bytes: 0, at: 0)
        speed.add(bytes: 100, at: 30)
        #expect(speed.samples.count == 1 && speed.bytesPerSecond == nil, "samples older than the window drop")
        speed.add(bytes: 50, at: 31)
        #expect(speed.samples.count == 1 && speed.samples[0].bytes == 50, "a count that goes down starts over")
        #expect(!speed.stalled(at: 31))
        speed.reset()
        #expect(speed.lastMoveAt == nil && !speed.stalled(at: 1_000))
        #expect(MindDownloadStateText.timeLeft(30) == "less than a minute left")
        #expect(MindDownloadStateText.timeLeft(61) == "about 2 min left")
        #expect(MindDownloadStateText.timeLeft(3600) == "about 1 h left")
        #expect(MindDownloadStateText.timeLeft(3900) == "about 1 h 5 min left")
    }
}

@Suite("First run: the Watch step gives the exact path")
struct WatchInstallPathTests {
    @Test func theRowGivesBothWaysAndUpdatesFromTheLink() {
        let noApp = WatchLink(supported: true, activated: true, paired: true, appInstalled: false, reachable: false)
        let row = SetupStatus.watchRow(SetupInputs(mind: .ready, watch: noApp))
        #expect(row.action == .installOnWatch && row.state == .needsAction)
        // TestFlight first (review-56): a TestFlight build is not in the Watch's App Store Purchased list.
        #expect(SetupWatchInstall.ways.first?.hasPrefix("In TestFlight on your iPhone") == true)
        #expect(row.line.contains("In TestFlight on your iPhone: open Amika, then install it on your Apple Watch."))
        #expect(!row.line.contains("Purchased"))
        #expect(SetupWatchInstall.deviceCheck.contains("TestFlight"), "marked as a device check")
        #expect(row.line.contains("My Watch \u{2192} Available Apps \u{2192} Amika \u{2192} Install"))
        let installed = WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: true)
        let next = SetupStatus.watchRow(SetupInputs(mind: .ready, watch: installed, hello: .answered(at: Date(timeIntervalSince1970: 0))))
        #expect(next.state == .done, "once isWatchAppInstalled turns true the row moves on by itself")
        #expect(SetupWatchInstall.appURL == "itms-watchs://")
    }
}

@Suite("First run: the app wires one path for each")
struct FirstRunSourceTests {
    static func source(_ path: String) -> String { EasySetupSourceTests.source(path) }

    @Test func everyAddHerLookRunsTheSettingsImport() {
        let views = Self.source("AmikaPhone/Views/HerLookViews.swift")
        #expect(views.contains("allowedContentTypes: [.zip]"), "the Files picker, .zip only")
        #expect(views.contains("ArtPackSync.shared.importPack(from:"), "the same ArtPackImport path as Settings")
        let sync = Self.source("AmikaPhone/Services/ArtPackSync.swift")
        #expect(sync.contains("ArtPackImport.run(zip: url, into: store)"), "the importer's checks stay in force")
        #expect(sync.contains(".herLookPicker("), "Settings opens the same picker")
        let onboarding = Self.source("AmikaPhone/Onboarding/OnboardingViews.swift")
        #expect(onboarding.contains("case .look:") && onboarding.contains("HerLookSetupStep("))
    }

    @Test func theNetworkIsReadFromThePathItself() {
        let downloads = Self.source("AmikaPhone/Services/ModelDownloads.swift")
        #expect(downloads.contains("MindNetwork.of(") && downloads.contains("usesInterfaceType(.cellular)"))
        #expect(downloads.contains("isLowPowerModeEnabled"))
        #expect(downloads.contains("func allowCellularForThisDownload()"))
    }
}

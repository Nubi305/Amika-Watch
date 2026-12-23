import Foundation
import Testing
@testable import AmikaCore

/// crash-shield (docs/briefs/crash-shield.md). A "launch" is a new CrashShield on the same folder, as the next launch of
/// the app reads it; a "crash" is a run whose shield is dropped while in front, or inside a subsystem's work. Every
/// time is a made-up number of seconds (R-024): no test reads the real date or hour.
@Suite("Crash shield")
struct CrashShieldTests {
    /// A steady clock a test moves by hand.
    final class Clock: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Double = 1000
        func read() -> Double { lock.withLock { value } }
        func advance(_ seconds: Double) { lock.withLock { value += seconds } }
    }

    private func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("crash-shield-\(UUID().uuidString)", isDirectory: true)
    }

    private func launch(_ dir: URL, clock: Clock = Clock(), now: Double = 1_800_000_000, build: String = "41",
                        ignorePrevious: Bool = false) -> CrashShield {
        CrashShield(folder: dir, app: "iPhone", version: "1.5", build: build, device: "iPhone18,2", os: "iOS 27.2.1",
                    now: now, clock: { clock.read() }, ignorePrevious: ignorePrevious)
    }

    /// A made-up turn: words that must never reach a breadcrumb or a report (none of them is a substring of the
    /// fixed event, subsystem or field names, so a hit is a leak).
    private let secretWords = "Marisol Quintavalle walks past Elmhurst Okafor clinic 4417"

    // MARK: - step 1: breadcrumbs

    @Test func theRingKeepsTheLast200AndStaysUnder32KB() throws {
        let dir = folder()
        let clock = Clock()
        let log = BreadcrumbLog(folder: dir, clock: { clock.read() })
        for i in 0..<500 {
            clock.advance(0.25)
            log.record(.thermal, value: i % 4)
            log.started(.voice)
            log.finished(.voice)
        }
        log.flush()
        #expect(log.crumbs.count == BreadcrumbLog.capacity)
        let data = try Data(contentsOf: log.fileURL)
        #expect(data.count <= BreadcrumbLog.maxBytes)
        #expect(BreadcrumbLog.read(log.fileURL) == log.crumbs)
    }

    @Test func noPersonalTextCanEnterTheBreadcrumbs() throws {
        let dir = folder()
        let clock = Clock()
        let shield = launch(dir, clock: clock)
        // A whole turn as the app records it: screen, turn, her mind, her voice. The words exist only in this test.
        let turn = secretWords
        shield.breadcrumbs.screen(.chat)
        shield.breadcrumbs.turnBegan()
        shield.begin(.mind, at: .full)
        clock.advance(1.5)
        shield.end(.mind)
        shield.begin(.voice)
        shield.end(.voice)
        shield.breadcrumbs.turnEnded()
        shield.breadcrumbs.memoryWarning()
        shield.breadcrumbs.background()
        let bytes = try String(contentsOf: shield.breadcrumbs.fileURL, encoding: .utf8)
        for word in turn.split(separator: " ") where word.count > 3 {
            #expect(!bytes.contains(word), "\(word) reached the breadcrumbs")
        }
        // The type has no field a sentence fits in: a file with one is not read at all.
        let planted = #"[{"t":1,"kind":"screen","screen":"\#(turn)"}]"#
        try planted.write(to: shield.breadcrumbs.fileURL, atomically: true, encoding: .utf8)
        #expect(BreadcrumbLog.read(shield.breadcrumbs.fileURL).isEmpty)
    }

    @Test func aStartOrFinishIsWrittenOffTheCallersThreadAndBackgroundAtOnce() throws {
        let dir = folder()
        let log = BreadcrumbLog(folder: dir, clock: { 5 })
        log.started(.artPack)
        log.waitForQueuedWrite()
        #expect(BreadcrumbLog.read(log.fileURL).last?.subsystem == .artPack)
        log.screen(.settings)  // not written by itself
        #expect(BreadcrumbLog.read(log.fileURL).last?.kind == .started)
        log.background()
        #expect(BreadcrumbLog.read(log.fileURL).suffix(2).map(\.kind) == [.screen, .background])
    }

    // MARK: - step 2: did the last run end badly?

    @Test func aRunThatLeftTheFrontIsClean() {
        let dir = folder()
        let first = launch(dir)
        first.ledger.cameToFront()
        first.breadcrumbs.background()
        first.ledger.leftFront()
        let next = launch(dir)
        #expect(next.ledger.lastEnding == nil && next.offer == nil && !next.safeMode)
    }

    @Test func aRunThatDiedInFrontIsSeenWithTheSubsystemItDiedIn() {
        let dir = folder()
        let clock = Clock()
        let first = launch(dir, clock: clock)
        first.ledger.cameToFront()
        first.breadcrumbs.screen(.chat)
        clock.advance(12)
        first.begin(.testOnly)  // the app dies here: no end, no background
        first.breadcrumbs.waitForQueuedWrite()
        let next = launch(dir, clock: clock)
        let ending = try? #require(next.ledger.lastEnding)
        #expect(ending?.subsystem == .testOnly)
        #expect(ending?.ranFor == 12)
        #expect(ending?.early == true)
        #expect(next.offer?.kind == .crash)
        #expect(next.offer?.summary.contains("12 s after opening") == true)
        #expect(next.shelf.all().count == 1)
        // The right guard steps down: the test-only subsystem is off for the rest of this build, nothing else is.
        #expect(next.guards.crashedIn == .testOnly && next.guards.level(.testOnly) == .off)
        #expect(next.allows(.mind) && next.allows(.voice) && next.allows(.look3D))
        #expect(next.offer?.steppedDown == [ShieldReport.Step(subsystem: .testOnly, level: .off)])
    }

    @Test func aLaunchThatNeverReachesTheFrontKeepsTheLoopAndTheCard() {
        let dir = folder()
        let clock = Clock()
        let crashed = launch(dir, clock: clock)
        crashed.ledger.cameToFront()
        crashed.begin(.testOnly)  // first early bad ending
        crashed.breadcrumbs.waitForQueuedWrite()
        let offered = launch(dir, clock: clock)
        let card = try? #require(offered.offer)
        #expect(offered.ledger.badStreak == 1)
        // A background launch (a refresh, a Watch wake): never in front, then ended by the system.
        let background = launch(dir, clock: clock)
        #expect(background.offer?.id == card?.id)  // the card is still owed
        // The next run in front crashes early again: two in a row, the background launch between them does not count.
        let again = launch(dir, clock: clock)
        #expect(again.offer?.id == card?.id)
        again.ledger.cameToFront()
        again.begin(.download)
        again.breadcrumbs.waitForQueuedWrite()
        let safe = launch(dir, clock: clock)
        #expect(safe.safeMode && safe.ledger.badStreak == 2)
        // one-look: her pack rests, and one still picture of it may load; a crash in it sets that aside too.
        #expect(!safe.allows(.artPack) && safe.allowsStill && !again.allowsStill)
        safe.ledger.markLaunching()  // the iPhone does this first of all; the Watch loads the still only in front
        safe.begin(.artPack)
        safe.breadcrumbs.waitForQueuedWrite()
        #expect(!launch(dir, clock: clock).allowsStill)
        // Safe Mode itself survives a background launch.
        #expect(launch(dir, clock: clock).safeMode)
        // Answering the card ends the offer for good.
        let answering = launch(dir, clock: clock)
        answering.answeredOffer()
        #expect(launch(dir, clock: clock).offer == nil)
    }

    @Test func theHeartbeatSaysHowLongAQuietRunLived() {
        let dir = folder()
        let clock = Clock()
        let run = launch(dir, clock: clock)
        run.ledger.cameToFront()
        run.breadcrumbs.screen(.home)
        run.breadcrumbs.foreground()
        run.breadcrumbs.waitForQueuedWrite()
        // Idle on Home for ten minutes, no breadcrumb written; the hang watch's heartbeat still beats.
        clock.advance(600)
        run.ledger.heartbeat(secondsSinceLaunch: clock.read() - 1000)
        let next = launch(dir, clock: clock)
        #expect(next.ledger.lastEnding?.early == false)
        #expect(!next.safeMode && next.ledger.badStreak == 0)
    }

    /// D-56405 (review-59 MUST): a run the system ended in the background steps nothing down, her mind included.
    /// This test used to pin the opposite for her mind ("worth taking either way"); D-56405 rejected that: in the
    /// background her mind always runs on the CPU (MindGovernor), so one iOS reclaim during a Watch turn turned it off.
    @Test func aRunEndedInTheBackgroundStepsNothingDownHerMindIncluded() {
        let dir = folder()
        let run = launch(dir)
        run.begin(.voice)  // never in front: the system may end a background run at any time
        #expect(launch(dir).guards.level(.voice) == .full)
        let gpu = launch(dir)
        gpu.begin(.mind, at: .full)
        #expect(launch(dir).guards.level(.mind) == .full)
        let cpu = launch(dir)
        cpu.begin(.mind, at: .reduced)  // a Watch turn in the background: always on the CPU, then iOS ends the app
        let after = launch(dir)
        #expect(after.guards.level(.mind) == .full && after.guards.crashedIn == nil)
        #expect(MindCrashGuard(subsystems: after.guards).rung == .gpu)
    }

    /// crash-hunt's lost test (workLeftRunningInTheBackgroundIsNoCrash), against SubsystemGuard: a reply still running
    /// when they leave the app (send, then lock the phone) and ended there by iOS is no crash; back in front with the
    /// reply still running, a crash counts again.
    @Test func workLeftRunningWhenTheyLeaveIsNoCrashButBackInFrontItCounts() {
        let dir = folder()
        let run = launch(dir)
        run.ledger.cameToFront()
        run.begin(.mind, at: .full)
        run.ledger.leftFront()  // the app went to the background mid-reply, then iOS ended it
        #expect(launch(dir).guards.level(.mind) == .full)
        let back = launch(dir)
        back.ledger.cameToFront()
        back.begin(.mind, at: .full)
        back.ledger.leftFront()
        back.ledger.cameToFront()  // in front again with the reply still running: a crash now counts
        let next = launch(dir)
        #expect(next.guards.crashedIn == .mind && next.guards.level(.mind) == .reduced)
    }

    @Test func aFinishedWatchLinkIsNeverBlamed() {
        let dir = folder()
        let run = launch(dir)
        run.ledger.cameToFront()
        run.breadcrumbs.started(.watchSession)
        run.breadcrumbs.finished(.watchSession)
        run.breadcrumbs.screen(.chat)
        run.breadcrumbs.background()  // last crumb written; the app then dies in front
        let next = launch(dir)
        #expect(next.ledger.lastEnding != nil && next.ledger.lastEnding?.subsystem == nil)
    }

    @Test func aCrashWhileTheAppIsBeingMadeCountsAndALoopOfThemStartsSafeMode() {
        let dir = folder()
        for _ in 0..<2 {
            let run = launch(dir)
            run.ledger.markLaunching()  // App.init, first: no scene yet
            run.begin(.artPack)  // the first screen loads a pack that traps
            run.breadcrumbs.waitForQueuedWrite()
        }
        let safe = launch(dir)
        #expect(safe.safeMode && safe.ledger.badStreak == 2)
        #expect(safe.guards.level(.artPack) == .off)  // stepped down though no scene had come to the front
        #expect(safe.offer?.kind == .crash)
    }

    @Test func aLaunchIntoTheBackgroundIsNoEvidenceAndAScenePromotesTheMark() {
        let dir = folder()
        let first = launch(dir)
        first.ledger.cameToFront()
        first.begin(.testOnly)
        first.breadcrumbs.waitForQueuedWrite()
        let woken = launch(dir)  // a Watch wake: marked, then no scene came
        #expect(woken.ledger.badStreak == 1)
        woken.ledger.markLaunching()
        #expect(woken.ledger.launching)
        woken.ledger.launchWasBackground()
        #expect(!woken.ledger.launching && !woken.ledger.running)
        let opened = launch(dir)  // the streak and the card were carried
        #expect(opened.ledger.badStreak == 1 && opened.offer != nil)
        opened.ledger.markLaunching()
        opened.cameToFront()  // the scene came: the mark is the front now
        #expect(!opened.ledger.launching && opened.ledger.running)
        opened.ledger.launchWasBackground()  // too late to undo it
        #expect(opened.ledger.running)
    }

    @Test func aShortVisitToTheFrontIsNeverCalledABackgroundLaunch() {
        let dir = folder()
        for _ in 0..<2 {
            let run = launch(dir)
            run.ledger.cameToFront()
        }
        let safe = launch(dir)
        #expect(safe.safeMode)
        safe.ledger.markLaunching()  // in front from launch; left before any foreground signal was seen
        safe.breadcrumbs.background()
        safe.ledger.leftFront()  // opened and closed again within the 2 s
        safe.ledger.launchWasBackground()  // the 2 s check then finds the app in the background: nothing to undo
        #expect(!launch(dir).safeMode)  // a clean run in front ended the loop
    }

    @Test func earlyCountsFromComingToTheFrontNotFromTheLaunch() {
        let dir = folder()
        let clock = Clock()
        for _ in 0..<2 {
            let run = launch(dir, clock: clock)
            clock.advance(1200)  // woken in the background twenty minutes before the person opens it
            run.breadcrumbs.foreground()
            run.cameToFront()
            clock.advance(3)
            run.begin(.testOnly)  // dies 3 s after opening
            run.breadcrumbs.waitForQueuedWrite()
        }
        let next = launch(dir, clock: clock)
        #expect(next.ledger.lastEnding?.ranFor == 3 && next.ledger.lastEnding?.early == true)
        #expect(next.safeMode)
    }

    @Test func theHeartbeatWritesEvery5SecondsAtFirstThenOnceAMinute() throws {
        let dir = folder()
        let run = launch(dir)
        run.ledger.cameToFront(at: 0)
        func stored() throws -> Double? {
            let data = try Data(contentsOf: dir.appendingPathComponent("run.json"))
            return try JSONDecoder().decode(RunLedger.State.self, from: data).aliveFor
        }
        run.ledger.heartbeat(secondsSinceLaunch: 5)
        run.ledger.heartbeat(secondsSinceLaunch: 7)  // too soon: not written
        #expect(try stored() == 5)
        run.ledger.heartbeat(secondsSinceLaunch: 10)
        #expect(try stored() == 10)
        run.ledger.heartbeat(secondsSinceLaunch: 125)
        run.ledger.heartbeat(secondsSinceLaunch: 150)  // past two minutes: once a minute
        #expect(try stored() == 125)
        run.ledger.heartbeat(secondsSinceLaunch: 185)
        #expect(try stored() == 185)
    }

    @Test func hangsNeverPushOutTheReportTheCardStillOffers() {
        let dir = folder()
        let first = launch(dir)
        first.ledger.cameToFront()
        first.begin(.testOnly)
        first.breadcrumbs.waitForQueuedWrite()
        let next = launch(dir)
        let card = try? #require(next.offer)
        for i in 0..<30 { next.recordHang(seconds: 9, now: 1_800_000_100 + Double(i)) }
        #expect(next.shelf.all().count == ShieldReportShelf.limit)
        #expect(next.shelf.all().contains { $0.id == card?.id })
        #expect(launch(dir).offer?.id == card?.id)
    }

    @Test func theBreadcrumbsNameTheSubsystemWhenNoGuardDid() {
        let dir = folder()
        let first = launch(dir)
        first.ledger.cameToFront()
        first.begin(.download)  // a download does not step down: only its breadcrumb knows
        first.breadcrumbs.waitForQueuedWrite()
        let next = launch(dir)
        #expect(next.ledger.lastEnding?.subsystem == .download)
        #expect(next.guards.steppedDown.isEmpty)
    }

    @Test func theSimulatorNeverCountsTheLastRun() {
        let dir = folder()
        let first = launch(dir)
        first.ledger.cameToFront()
        let next = launch(dir, ignorePrevious: true)
        #expect(next.ledger.lastEnding == nil && next.offer == nil)
    }

    // MARK: - step 3: crash-loop safety

    @Test func twoEarlyBadEndingsInARowStartSafeModeAndOneCleanRunLeavesIt() {
        let dir = folder()
        let clock = Clock()
        for _ in 0..<2 {
            let run = launch(dir, clock: clock)
            #expect(!run.safeMode)
            run.ledger.cameToFront()
            clock.advance(5)
            run.begin(.testOnly)  // dies 5 s after launch
            run.breadcrumbs.waitForQueuedWrite()
        }
        let safe = launch(dir, clock: clock)
        #expect(safe.safeMode)
        #expect(safe.ledger.badStreak == 2)
        for held in SafeMode.heldBack { #expect(!safe.allows(held)) }
        #expect(safe.allows(.crisisScreen))  // R-022
        #expect(safe.breadcrumbs.crumbs.contains { $0.kind == .safeMode })
        // A clean Safe Mode run: the next launch is a normal one.
        safe.ledger.cameToFront()
        safe.breadcrumbs.background()
        safe.ledger.leftFront()
        let after = launch(dir, clock: clock)
        #expect(!after.safeMode && after.allows(.mind))
    }

    @Test func aLateBadEndingIsNoLoop() {
        let dir = folder()
        let clock = Clock()
        let early = launch(dir, clock: clock)
        early.ledger.cameToFront()
        clock.advance(3)
        early.breadcrumbs.background()  // writes a crumb at 3 s, but the app stays "in front" and dies
        let late = launch(dir, clock: clock)
        late.ledger.cameToFront()
        clock.advance(300)
        late.breadcrumbs.background()  // dies 5 minutes in
        let next = launch(dir, clock: clock)
        #expect(next.ledger.lastEnding?.early == false)
        #expect(!next.safeMode)
    }

    @Test func tryEverythingAgainLeavesSafeModeAtOnce() {
        let dir = folder()
        for _ in 0..<2 {
            let run = launch(dir)
            run.ledger.cameToFront()
        }
        let safe = launch(dir)
        #expect(safe.safeMode)
        safe.tryEverythingAgain()
        #expect(!safe.safeMode && safe.allows(.mind) && safe.allows(.voice))
        #expect(!launch(dir).safeMode)  // and the count started over
    }

    @Test func theCrisisCardStillWorksInSafeMode() async {
        let dir = folder()
        for _ in 0..<2 { launch(dir).ledger.cameToFront() }
        let safe = launch(dir)
        #expect(safe.safeMode)
        // Safe Mode never holds the crisis screen back; the phrases backstop answers without her mind (R-022).
        #expect(safe.allows(.crisisScreen))
        #expect(!SafeMode.heldBack.contains(.crisisScreen))
        let care = CrisisBackstop.care(forUserText: "I want to kill myself", cardEnabled: true)
        #expect(care != nil)
    }

    // MARK: - step 4: subsystem guards

    @Test func aCrashInsideASubsystemStepsItDownForThisBuildAndANewBuildBringsItBack() {
        let dir = folder()
        let first = launch(dir)
        first.ledger.cameToFront()
        first.begin(.look3D)  // dies inside her 3D look
        let next = launch(dir)
        #expect(next.guards.crashedIn == .look3D)
        #expect(next.guards.level(.look3D) == .off && !next.allows(.look3D))
        #expect(next.allows(.mind) && next.allows(.voice))
        let lines = next.guards.takeAnnouncements()
        #expect(lines.count == 1 && lines[0].contains("art pack"))
        #expect(next.guards.takeAnnouncements().isEmpty)  // said once
        #expect(next.offer?.steppedDown == [ShieldReport.Step(subsystem: .look3D, level: .off)])
        #expect(launch(dir).guards.level(.look3D) == .off)  // the rest of this build
        #expect(launch(dir, build: "42").guards.level(.look3D) == .full)  // a fix
    }

    @Test func herMindGoesGPUThenCPUThenOff() {
        let dir = folder()
        let first = launch(dir)
        first.ledger.cameToFront()  // in front: only those count (D-56405)
        first.begin(.mind, at: .full)
        let second = launch(dir)
        second.ledger.cameToFront()
        #expect(second.guards.level(.mind) == .reduced)
        #expect(MindCrashGuard(subsystems: second.guards).rung == .cpu)
        second.begin(.mind, at: .reduced)
        let third = launch(dir)
        #expect(third.guards.level(.mind) == .off)
        #expect(MindCrashGuard(subsystems: third.guards).crashedIn == .cpu)
    }

    /// D-56401 (review-59 SHOULD 1, the lead's ruling): one crash on the CPU, with no GPU crash before it (the
    /// simulator, a hot phone), keeps her on the CPU; a second one turns her mind off.
    @Test func oneCPUCrashAloneKeepsHerOnTheCPU() {
        let dir = folder()
        let first = launch(dir)
        first.ledger.cameToFront()
        first.begin(.mind, at: .reduced)
        let second = launch(dir)
        #expect(second.guards.level(.mind) == .reduced)
        #expect(MindCrashGuard(subsystems: second.guards).rung == .cpu)
        second.ledger.cameToFront()
        second.begin(.mind, at: .reduced)
        #expect(MindCrashGuard(subsystems: launch(dir).guards).rung == .off)
    }

    /// review-59 SHOULD 2: Try again from off gives the GPU again, at once and at the next launch.
    @Test func tryAgainFromOffGivesTheGPU() {
        let dir = folder()
        for level in [GuardLevel.full, .reduced] {
            let run = launch(dir)
            run.ledger.cameToFront()
            run.begin(.mind, at: level)
        }
        let off = launch(dir)
        let mind = MindCrashGuard(subsystems: off.guards)
        #expect(mind.rung == .off)
        mind.reset()
        #expect(mind.rung == .gpu && MindCrashGuard(subsystems: launch(dir).guards).rung == .gpu)
    }

    /// The UI tests' seed (`-AmikaUITestMindSteppedDown`): her mind on the CPU, its line already said.
    @Test func aSeededStepDownIsReadAndNotAnnouncedAgain() {
        let dir = folder()
        SubsystemGuard.seedStepDown(folder: dir, build: "41", subsystem: .mind, level: .reduced)
        let run = launch(dir)
        #expect(MindCrashGuard(subsystems: run.guards).rung == .cpu)
        #expect(run.guards.takeAnnouncements().isEmpty)
    }

    @Test func theNewestOpenWorkIsBlamed() {
        let dir = folder()
        let run = launch(dir)
        run.ledger.cameToFront()
        run.begin(.mind, at: .full)
        run.begin(.voice)  // she speaks while her mind still writes; the app dies
        let next = launch(dir)
        #expect(next.guards.crashedIn == .voice)
        #expect(next.guards.level(.voice) == .off && next.guards.level(.mind) == .full)
    }

    @Test func tryAgainBringsOneSubsystemBack() {
        let dir = folder()
        let run = launch(dir)
        run.ledger.cameToFront()
        run.begin(.artPack)
        let next = launch(dir)
        #expect(next.guards.level(.artPack) == .off)
        next.guards.tryAgain(.artPack)
        #expect(next.allows(.artPack) && launch(dir).allows(.artPack))
    }

    @Test func workThatEndsOrThrowsIsNoCrash() {
        let dir = folder()
        let run = launch(dir)
        run.begin(.voice)
        run.fail(.voice)
        run.begin(.testOnly)
        run.end(.testOnly)
        #expect(launch(dir).guards.steppedDown.isEmpty)
    }

    // MARK: - step 5: hangs

    @Test func theWatchdogMarksAStallAtTwoSecondsAndAHangAtEightOnce() {
        var dog = HangWatchdog()
        #expect(dog.observe(late: 0.5) == nil)
        #expect(dog.observe(late: 2.1) == .stall(seconds: 2.1))
        #expect(dog.observe(late: 4) == nil)
        #expect(dog.observe(late: 8.2) == .hang(seconds: 8.2))
        #expect(dog.observe(late: 12) == nil)
        #expect(dog.observe(late: 0.1) == .ended(seconds: 12))
        #expect(dog.observe(late: 0.1) == nil)
        #expect(dog.observe(late: 9) == .hang(seconds: 9))  // a long stall seen first past 8 s: a hang, not a stall
    }

    @Test func aHangIsRecordedWithTheSubsystemThatWasRunning() {
        let dir = folder()
        let clock = Clock()
        let run = launch(dir, clock: clock)
        run.begin(.mind, at: .full)
        clock.advance(9)
        let report = run.recordHang(seconds: 8.4, now: 1_800_000_100)
        #expect(report.kind == .hang && report.hangSubsystem == .mind)
        #expect(report.summary.contains("her mind"))
        #expect(BreadcrumbLog.read(run.breadcrumbs.fileURL).last?.kind == .hang)
        #expect(run.shelf.all().first?.id == report.id)
        // The system kills the frozen app: the next launch says it froze.
        run.ledger.cameToFront()
        let next = launch(dir, clock: clock)
        #expect(next.ledger.lastEnding?.froze == true)
    }

    // MARK: - step 6: the report

    @Test func theReportHoldsNoPersonalText() throws {
        let dir = folder()
        let clock = Clock()
        let run = launch(dir, clock: clock)
        run.ledger.cameToFront()
        run.breadcrumbs.screen(.chat)
        run.breadcrumbs.turnBegan()
        run.begin(.testOnly)
        let next = launch(dir, clock: clock)
        let payload = #"{"crashDiagnostics":[{"diagnosticMetaData":{"exceptionType":1,"signal":11,"exceptionReason":{"composedMessage":"\#(secretWords)"}},"callStackTree":{"callStacks":[]}}]}"#
        let report = next.withDiagnostics(try #require(next.offer), [payload])
        let text = report.text
        for word in secretWords.split(separator: " ") where word.count > 3 {
            #expect(!text.contains(word), "\(word) reached the report")
        }
        #expect(text.contains("signal"))  // the payload itself is kept
        #expect(text.contains("test_only"))
        // A version string carrying a sentence keeps only a version's characters.
        let odd = ShieldReport(id: "x", app: "iPhone", kind: .crash, version: "1.5 \(secretWords)\nlong", build: "41",
                               device: "iPhone18,2", os: "iOS", madeAt: 0)
        #expect(odd.version.count <= 40 && !odd.version.contains("Okafor"))
    }

    @Test func aSeededDiedInFrontStartsSafeModeOrTheCard() {
        let safeDir = folder()
        RunLedger.seedDiedInFront(folder: safeDir, build: "41", streak: 1)
        let safe = launch(safeDir)
        #expect(safe.safeMode && safe.offer != nil)
        let cardDir = folder()
        RunLedger.seedDiedInFront(folder: cardDir, build: "41", streak: 0)
        let card = launch(cardDir)
        #expect(!card.safeMode && card.offer?.kind == .crash)
    }

    @Test func theShelfKeepsTheNewest20AndMarksSent() {
        let shelf = ShieldReportShelf(directory: folder())
        for i in 0..<25 {
            shelf.save(ShieldReport(id: "r\(i)", app: "iPhone", kind: .hang, version: "1", build: "1", device: "d", os: "o",
                                    madeAt: Double(i)))
        }
        let all = shelf.all()
        #expect(all.count == ShieldReportShelf.limit && all.first?.id == "r24")
        shelf.markSent("r24")
        #expect(shelf.all().first?.sent == true)
    }

    // MARK: - step 7: the Watch's reports reach the iPhone

    @Test func aWatchReportCrossesTheLinkAndIsCleanedAgain() throws {
        let dir = folder()
        let watch = CrashShield(folder: dir, app: "Apple Watch", version: "1.5", build: "41", device: "Watch7,3",
                                os: "watchOS 26.2", now: 1_800_000_000, clock: { 1 })
        watch.ledger.cameToFront()
        watch.begin(.voice)
        let next = CrashShield(folder: dir, app: "Apple Watch", version: "1.5", build: "41", device: "Watch7,3",
                               os: "watchOS 26.2", now: 1_800_000_050, clock: { 2 })
        let report = try #require(next.offer)
        let wire = report.wire()
        // WatchConnectivity carries property-list types: the dictionary round-trips through one.
        let plist = try PropertyListSerialization.data(fromPropertyList: wire, format: .binary, options: 0)
        let back = try #require(try PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any])
        let onPhone = try #require(ShieldReport(wire: back))
        #expect(onPhone.app == "Apple Watch" && onPhone.ending?.subsystem == .voice)
        #expect(onPhone.id == report.id)
        #expect(ShieldReport(wire: ["type": "phone_link"]) == nil)
    }
}

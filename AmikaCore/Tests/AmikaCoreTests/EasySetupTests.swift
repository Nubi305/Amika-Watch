import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/easy-setup.md, "The judge", Linux part: the default path needs no Mac and takes a stated number of taps;
// flows saved by the version before decode and land on the right step; SetupStatus over every combination of its
// inputs; the hello (sent, answered, timed out, no Watch app); the new wire kinds against recorded fixtures.

private func setupFixture(_ path: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/\(path)", withExtension: nil))
    return try Data(contentsOf: url)
}

@Suite("Easy setup: the first run needs no Mac")
struct EasySetupFlowTests {
    /// The default path from a fresh install, each tap as the user makes it. Her mind: Download. The Mac: "Just my
    /// iPhone and Watch". Try her: "Say hi" (the first real reply), then Continue.
    static let defaultPath: [OnboardingEvent] = [
        .next,  // Welcome: Continue
        .next,  // Before we start: I understand
        .chooseMind(.download),  // Her mind: Download
        .answered(granted: true),  // Notifications: Allow
        .next,  // Microphone (the Watch asks): Continue
        .next,  // Your Apple Watch: Continue
        .next,  // Your Mac (optional): Just my iPhone and Watch
        .tried(.talk),  // Try her out: Say hi
        .next,  // Try her out: Continue
        .chooseCrisisCountry(OnboardingText.crisisCountryUntouched),  // Your helpline country: Continue, untouched
        .next,  // Pick your defaults: Finish
    ]

    /// Taps from first launch to her first real reply (Say hi) on the default path, and to Home.
    /// Health and Camera are asked at first use (OnboardingPermission.inFirstRun), so not counted here.
    static let tapsToFirstReply = 8
    static let tapsToHome = 11  // 10 before the helpline country screen (after Try, so the first reply stays at 8)

    @Test func theDefaultPathNeedsNoMacAndCountsItsTaps() {
        var flow = OnboardingFlow()
        flow.skipChecksScreen()  // the app does this before the first screen: not a tap
        var steps: [OnboardingStep] = [flow.step]
        for event in Self.defaultPath {
            let at = flow.step
            let handled = flow.handle(event)
            #expect(handled, "\(event) at \(at)")
            steps.append(flow.step)
        }
        #expect(steps == [.welcome, .disclaimer, .mind, .permission(.notifications), .permission(.microphone),
                          .watch, .mac, .demo, .demo, .crisisCountry, .defaults, .done])
        #expect(flow.settings.crisisCountry == "", "Continue untouched saves no country (round 41-1)")
        #expect(!steps.contains(.bridgeSetup) && !steps.contains(.permission(.mail)), "no Mac, no Bridge, no mail screen")
        #expect(!steps.contains(.permission(.health)) && !steps.contains(.permission(.camera)), "asked at first use")
        #expect(flow.answers[.health] == nil && flow.answers[.camera] == nil && !flow.settings.healthContext,
                "nothing answered for them: Health Context stays off (its default), the camera undetermined")
        #expect(flow.mode == .live && flow.macChoice == .phoneOnly && flow.mindChoice == .download)
        #expect(flow.connection == nil)
        #expect(Self.defaultPath.count == Self.tapsToHome)
        #expect(Self.defaultPath.firstIndex(of: .tried(.talk)).map { $0 + 1 } == Self.tapsToFirstReply)
        // Every screen on the way says where it is; the count matches the screens shown.
        var counted = OnboardingFlow()
        counted.skipChecksScreen()
        #expect(counted.position?.count == 10 && counted.position?.index == 1)
    }

    @Test func laterAndNoMacIsDemoModeAndNothingDeadEnds() {
        var flow = OnboardingFlow()
        flow.skipChecksScreen()
        for event in [OnboardingEvent.next, .next, .chooseMind(.later), .answered(granted: false), .next,
                      .next, .next, .next, .skip, .next] {  // Try, the helpline country (Skip), defaults
            let at = flow.step
            let handled = flow.handle(event)
            #expect(handled, "\(event) at \(at)")
        }
        // Review E1: Later with no Mac ends live: she answers as Lite on this iPhone (the app's Demo Mode then
        // depends on Lite being there, DemoMode.shouldUse answersOnPhone). "Use Demo Mode" is still offered.
        #expect(flow.step == .done && flow.mode == .live, "Later, no Mac: live (Lite on the iPhone)")

        // No mind in this build: she is Lite, the flow still ends, live.
        var none = OnboardingFlow()
        none.skipChecksScreen()
        for event in [OnboardingEvent.next, .next, .chooseMind(.none)] { none.handle(event) }
        #expect(none.step == .permission(.notifications) && none.isLive && none.canUseDemoMode)
    }

    @Test func herMindIsAskedAndNothingGoesOnWithoutAChoice() {
        var flow = OnboardingFlow()
        flow.skipChecksScreen()
        flow.handle(.next)
        flow.handle(.next)
        #expect(flow.step == .mind && !flow.canGoNext && !flow.canUseDemoMode, "Later is the way on, not Demo")
        let continued = flow.handle(.next)
        #expect(!continued && flow.step == .mind, "Download or Later: nothing is requested before the tap")
        flow.handle(.chooseMind(.download))
        #expect(flow.isLive && !flow.canUseDemoMode, "her mind chosen: she is live, nothing to skip")
    }

    @Test func theWatchStepNeverBlocksAndTheMacIsOptional() {
        var flow = OnboardingFlow(known: Dictionary(uniqueKeysWithValues: OnboardingPermission.allCases.map { ($0, .granted) }))
        flow.skipChecksScreen()
        for event in [OnboardingEvent.next, .next, .chooseMind(.later)] { flow.handle(event) }
        #expect(flow.step == .watch && flow.canGoNext)
        flow.handle(.next)
        #expect(flow.step == .mac && flow.canGoNext)
        // "Add my Mac", then "Not now" on its screen: back on the default path, no dead end.
        flow.handle(.addMac)
        #expect(flow.step == .bridgeSetup && !flow.canGoNext && flow.canSkip == false)
        let notNow = flow.handle(.skip)
        #expect(notNow)
        #expect(flow.step == .demo && flow.macChoice == .phoneOnly && flow.connection == nil)
        // The Bridge moved: only Bridge setup, and Not now does not apply there (its own way out is Demo Mode).
        var moved = OnboardingFlow.reonboarding(settings: AmikaSettings(), known: [:])
        let skipped = moved.handle(.skip)
        #expect(!skipped && moved.step == .bridgeSetup)
    }

    @Test func addingTheMacThenAsksForMailAndEndsLive() {
        var flow = OnboardingFlow()
        flow.skipChecksScreen()
        for event in [OnboardingEvent.next, .next, .chooseMind(.later), .answered(granted: true), .next, .skip,
                      .skip, .next, .addMac, .tested(ConnectionTest(bridge: .ok, openAmika: .ok)), .next] {
            flow.handle(event)
        }
        #expect(flow.step == .permission(.mail), "mail lives on the Mac: asked once the Mac answered")
        flow.handle(.skip)
        #expect(flow.step == .demo)
        flow.handle(.next)
        flow.handle(.next)  // the helpline country
        flow.handle(.next)
        #expect(flow.mode == .live)
    }

    @Test func aFlowSavedBeforeEasySetupDecodesAndLandsOnTheRightStep() throws {
        // Recorded with the version before (the branch base 078dd8f), at its Bridge step with a failed test.
        var bridge = try JSONDecoder().decode(OnboardingFlow.self, from: try setupFixture("onboarding/saved_before_easy_setup_bridge.json"))
        #expect(bridge.step == .bridgeSetup && bridge.macChoice == nil && bridge.mindChoice == nil)
        bridge.resumed()
        // Review E6: her mind's step first (the flow never had it), then back where it stood: the Mac step, not a gate.
        #expect(bridge.step == .mind && bridge.connection == nil)
        bridge.handle(.chooseMind(.later))
        #expect(bridge.step == .mac, "the Mac is optional now: the Mac step, not a gate")
        let justPhone = bridge.handle(.next)
        #expect(justPhone && bridge.step == .demo, "Just my iPhone and Watch goes on")

        // At the mail screen (mail used to come before the Bridge): it is answered, then the Watch and the Mac.
        var mail = try JSONDecoder().decode(OnboardingFlow.self, from: try setupFixture("onboarding/saved_before_easy_setup_mail.json"))
        mail.resumed()
        #expect(mail.step == .mind)
        mail.handle(.chooseMind(.download))
        #expect(mail.step == .permission(.mail) && mail.position != nil)
        mail.handle(.skip)
        #expect(mail.step == .watch)

        // Past the Bridge (Try her out, the Bridge answered): kept as it was, and it ends live.
        var demo = try JSONDecoder().decode(OnboardingFlow.self, from: try setupFixture("onboarding/saved_before_easy_setup_demo.json"))
        demo.resumed()
        #expect(demo.step == .mind)
        demo.handle(.chooseMind(.later))
        #expect(demo.step == .demo && demo.connection?.bridgeOK == true)
        demo.handle(.next)
        demo.handle(.next)  // the helpline country
        demo.handle(.next)
        #expect(demo.mode == .live)

        // A flow saved by this version round-trips with its new fields.
        var fresh = OnboardingFlow()
        for event in [OnboardingEvent.next, .next, .next, .chooseMind(.download)] { fresh.handle(event) }
        let back = try JSONDecoder().decode(OnboardingFlow.self, from: try JSONEncoder().encode(fresh))
        #expect(back == fresh && back.mindChoice == .download)
    }

    @Test func demoModeIsNotUsedOnceHerMindIsChosen() {
        #expect(DemoMode.shouldUse(skippedSetup: true, bridgeConfigured: false, bridgeReachable: nil, hasRealDigest: false))
        #expect(!DemoMode.shouldUse(skippedSetup: true, bridgeConfigured: false, bridgeReachable: nil, hasRealDigest: false,
                                    mindChosen: true))
        #expect(!DemoMode.shouldUse(skippedSetup: true, bridgeConfigured: true, bridgeReachable: false, hasRealDigest: false,
                                    mindChosen: true))
        // The digest keeps its Demo label with no Mac: shownDigest is asked with demo on when no Bridge is set up.
        let digest = DemoMode.shownDigest(real: nil, demoMode: true, bridgeConfigured: false, now: Date(), timeZone: .current)
        #expect(digest.map(DemoMode.isDemo) == true)
    }

    @Test func theNewScreensSayYourMacNotBridgeOnTheDefaultPath() {
        let defaultPath = [OnboardingText.mindTitle, OnboardingText.mindLater, OnboardingText.mindLaterNote,
                           OnboardingText.mindNone, OnboardingText.mindChosen, OnboardingText.watchTitle,
                           OnboardingText.watchNote, OnboardingText.macTitle, OnboardingText.macWhy,
                           OnboardingText.justPhone, OnboardingText.addMac, OnboardingText.tryLiteNote,
                           OnboardingText.mindReadyNotice, OnboardingText.mindReadyBody, OnboardingText.welcomeBody,
                           OnboardingText.mindAsk(bytes: 2_500_000_000), OnboardingText.mindLicence("Apache-2.0"),
                           OnboardingText.madeUp, LookWithMe.needsMac, DemoMode.digestNote, DemoMode.lookLine]
            + OnboardingText.terms + SetupAction.allCases.map(\.title) + SetupRowID.allCases.map(\.title)
        for text in defaultPath {
            #expect(!text.contains("Bridge"), "\(text)")
        }
        for text in defaultPath.dropLast(2) {  // digestNote and lookLine are Demo Mode's own (Later, no Mac)
            #expect(!text.contains("Demo"), "\(text)")
        }
        // The no-Mac walk: the Mac only where it is offered as optional (its own step and the Add button).
        // Demo Mode's and Look's lines invite a Mac ("Add your Mac in Settings"); they never say one is missing or down.
        let offersTheMac: Set<String> = [OnboardingText.macTitle, OnboardingText.macWhy, OnboardingText.addMac,
                                         LookWithMe.needsMac, DemoMode.digestNote, DemoMode.lookLine]
        for text in defaultPath.dropLast(2) where !offersTheMac.contains(text) && !SetupAction.allCases.map(\.title).contains(text)
                                                  && !SetupRowID.allCases.map(\.title).contains(text) {
            #expect(!text.contains("Mac"), "\(text)")
        }
        #expect(OnboardingText.mindAsk(bytes: 2_500_000_000) == "Her mind is a 2.5 GB download. It needs Wi-Fi unless you allow cellular.")
        #expect(OnboardingText.title(.mind) == "Her mind" && OnboardingText.title(.mac) == "Your Mac (optional)")
        #expect(OnboardingText.title(.watch) == "Your Apple Watch")
        #expect(MacSetupCommand.line.contains("install-amika.sh") && MacSetupCommand.line.hasSuffix("install-amika.sh) --mac-brain-only"))
    }

    /// phone-ship's finding: Settings' root showed "Bridge & Pairing" to a person with no Mac.
    @Test func settingsMacGroupSaysYourMacWithNoMacPaired() {
        #expect(SettingsMacGroup.title(macPaired: false) == "Your Mac (optional)")
        #expect(SettingsMacGroup.title(macPaired: false) == OnboardingText.macTitle)
        #expect(SettingsMacGroup.sectionHeader(macPaired: false) == "Mac (optional)")
        for text in [SettingsMacGroup.title(macPaired: false), SettingsMacGroup.sectionHeader(macPaired: false),
                     SetupStatus.macRow(.notPaired).line] {
            #expect(!text.contains("Bridge"), "\(text)")
        }
        #expect(SettingsMacGroup.title(macPaired: true) == "Bridge & Pairing")
        #expect(SettingsMacGroup.sectionHeader(macPaired: true) == "Bridge")
    }
}

/// The lead's gap check 7 (b): before the 2.5 GB mind is offered, enough memory for it, in plain words, with what she
/// does without it. The bar is phone-mind's measured peak (macOS runner, CPU, run 47581414656: 3,012,100,096 B peak
/// RSS); the phone's own footprint with Metal is not measured, so a reading under the bar warns and does not block, and
/// no reading (0 off a device) says "not measured".
@Suite("Easy setup: the memory check before her mind is offered")
struct MindMemoryTests {
    @Test func theBarIsPhoneMindsMeasuredPeak() {
        #expect(MindMemory.needed == 3_012_100_096)
    }

    @Test func aReadingIsJudgedAgainstTheBar() {
        #expect(MindMemory.verdict(availableBytes: nil) == .notMeasured)
        #expect(MindMemory.verdict(availableBytes: 0) == .notMeasured, "0 off a device: unknown, not too little")
        #expect(MindMemory.verdict(availableBytes: MindMemory.needed) == .enough)
        #expect(MindMemory.verdict(availableBytes: MindMemory.needed - 1) == .tooLittle(available: MindMemory.needed - 1))
    }

    @Test func eachVerdictInPlainWordsWithWhatSheDoesWithoutIt() {
        #expect(MindMemory.line(.enough) == nil)
        #expect(MindMemory.line(.tooLittle(available: 2_000_000_000))
            == "Her mind needs about 3.0 GB of memory while she thinks, and this iPhone gives Amika 2.0 GB now. "
            + "You can still download her mind, but it may not load. " + MindMemory.withoutHerMind)
        #expect(MindMemory.line(.notMeasured)
            == "Memory for her mind: not measured on this iPhone. " + MindMemory.withoutHerMind)
        #expect(MindMemory.withoutHerMind == "Without her mind, Amika still answers as Lite: shorter replies, on this iPhone.")
    }

    @Test func theSpaceLineSaysWhatSheDoesWithoutHerMindToo() {
        let line = MindSpace.shortLine(fileBytes: SetupStatusTests.mindBytes, shortBy: 1_489_757_856)
        #expect(line.hasSuffix(MindMemory.withoutHerMind))
    }

    @Test func neverAMacWord() {
        for verdict in [MindMemory.Verdict.notMeasured, .tooLittle(available: 1_000_000_000)] {
            let line = MindMemory.line(verdict) ?? ""
            #expect(!FirstReplyWithNoMacTests.hasMacWording(line), "\(line)")
        }
    }
}

@Suite("Easy setup: free space, the hello, SetupStatus, the Watch's line, the wire")
struct SetupStatusTests {
    let now = Date(timeIntervalSince1970: 1_764_979_200)
    static let mindBytes: Int64 = 2_489_757_856

    @Test func freeSpaceIsTheFilePlusAMargin() {
        let file = Self.mindBytes
        #expect(MindSpace.shortBy(fileBytes: file, freeBytes: nil) == nil, "unknown: not blocked")
        #expect(MindSpace.shortBy(fileBytes: file, freeBytes: file + MindSpace.margin) == nil)
        #expect(MindSpace.shortBy(fileBytes: file, freeBytes: file + MindSpace.margin - 1) == 1)
        #expect(MindSpace.shortBy(fileBytes: file, freeBytes: 2_000_000_000) == 1_489_757_856)
        let line = MindSpace.shortLine(fileBytes: file, shortBy: 1_489_757_856)
        #expect(line == "Her mind needs 3.5 GB free (2.5 GB and 1.0 GB to spare). Free 1.5 GB on this iPhone, then tap Check again. "
            + MindMemory.withoutHerMind)
        #expect(SetupBytes.text(350_000_000) == "350 MB" && SetupBytes.percent(done: 1_075_000_000, of: Self.mindBytes) == 43)
        #expect(SetupBytes.percent(done: 5, of: 0) == 0 && SetupBytes.percent(done: 20, of: 10) == 100)
    }

    static let connected = WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: true)

    /// Home's short card at accessibility sizes (the lead, D-425 follow-up): the row the user is on, nil when done.
    @Test func theShortCardShowsTheRowTheUserIsOn() {
        let noWatch = WatchLink(supported: true, activated: true, paired: false, appInstalled: false, reachable: false)
        let unsupported = WatchLink(supported: false, activated: false, paired: false, appInstalled: false, reachable: false)
        func first(_ mind: SetupMind, _ link: WatchLink, _ hello: SetupHello.State = .idle) -> SetupRow? {
            SetupStatus(SetupInputs(mind: mind, watch: link, hello: hello), now: now).firstUnfinished
        }
        // Her mind not asked: its Download is the next thing, so its row.
        #expect(first(.notAsked(bytes: 100), noWatch)?.id == .mind)
        // Her mind moving on its own, no Watch paired: the Watch row and its action.
        let pairing = first(.downloading(done: 10, total: 100), noWatch)
        #expect(pairing?.id == .watch && pairing?.action != nil)
        // Her mind moving on its own and no Watch possible here: her mind's row, with nothing to tap.
        #expect(first(.downloading(done: 10, total: 100), unsupported)?.id == .mind)
        // Her mind ready and the Watch answered: nothing unfinished (the card has left Home).
        #expect(first(.ready, Self.connected, .answered(at: now)) == nil)
        #expect(SetupStatus(SetupInputs(mind: .ready, watch: Self.connected, hello: .answered(at: now)), now: now).requiredDone)
        // Review F1: her mind downloading (nothing to tap) and an install near expiry (How to renew): her mind leads.
        let expiring = SetupStatus(SetupInputs(mind: .downloading(done: 10, total: 100), watch: unsupported,
                                               expiry: .expiringSoon(warning: "Renew in 2 days.")), now: now)
        #expect(expiring.row(.expiry)?.action != nil, "the expiry row offers its action")
        #expect(expiring.firstUnfinished?.id == .mind)
        // The Mac is optional: never the short card's row.
        for mind: SetupMind in [.notAsked(bytes: 100), .ready, .downloading(done: 1, total: 2)] {
            for link in [noWatch, unsupported, Self.connected] {
                #expect(first(mind, link)?.id != .mac)
            }
        }
    }

    @Test func theHelloSentAnsweredTimedOutAndNoWatchApp() {
        var hello = SetupHello()
        // Sent, answered: connected.
        let sent = hello.send(link: Self.connected, id: "h1", now: now)
        #expect(sent == .hello(id: "h1", timestamp: now.timeIntervalSince1970))
        let second = hello.send(link: Self.connected, id: "h2", now: now.addingTimeInterval(1))
        #expect(second == nil, "one at a time")
        let stray = hello.received(ackFor: "other", now: now)
        #expect(!stray, "only the hello that waits counts")
        let answered = hello.received(ackFor: "h1", now: now.addingTimeInterval(0.4))
        #expect(answered && hello.connected)
        var again = hello
        let unasked = hello.send(link: Self.connected, id: "h3", now: now)
        #expect(unasked == nil, "answered: no new hello unless asked")
        let asked = again.send(link: Self.connected, id: "h3", now: now, again: true)
        #expect(asked != nil, "Try again")

        // Timed out.
        var silent = SetupHello()
        _ = silent.send(link: Self.connected, id: "t1", now: now)
        silent.tick(now: now.addingTimeInterval(SetupHello.timeout - 0.1))
        #expect(silent.state == .waiting(id: "t1", since: now))
        silent.tick(now: now.addingTimeInterval(SetupHello.timeout))
        #expect(silent.state == .timedOut && !silent.connected)
        // The row then says what to do, with Try again; Try again sends a fresh hello with a new id, and an answer to
        // the old id is ignored.
        let timedOutRow = SetupStatus(SetupInputs(mind: .ready, watch: Self.connected, hello: silent.state), now: now).row(.watch)
        #expect(timedOutRow?.line.contains("Open Amika on your Watch") == true && timedOutRow?.state == .needsAction)
        #expect(timedOutRow?.action == .helloAgain && SetupAction.helloAgain.title == "Try again")
        let retry = silent.send(link: Self.connected, id: "t2", now: now.addingTimeInterval(10), again: true)
        #expect(retry == .hello(id: "t2", timestamp: now.addingTimeInterval(10).timeIntervalSince1970), "a new id")
        let oldAnswer = silent.received(ackFor: "t1", now: now.addingTimeInterval(10.5))
        #expect(!oldAnswer && !silent.connected, "the old hello's answer does not count")
        let newAnswer = silent.received(ackFor: "t2", now: now.addingTimeInterval(10.6))
        #expect(newAnswer && silent.connected)
        // The send failed at once.
        var failed = SetupHello()
        _ = failed.send(link: Self.connected, id: "f1", now: now)
        failed.failed(id: "f1")
        #expect(failed.state == .timedOut)

        // The Watch app is not installed: nothing is sent.
        var missing = SetupHello()
        var noApp = Self.connected
        noApp.appInstalled = false
        let none = missing.send(link: noApp, id: "m1", now: now)
        #expect(none == nil && missing.state == .appMissing)
        // Amika removed after an answer: the answer is forgotten.
        var gone = hello
        gone.linkChanged(noApp)
        #expect(gone.state == .appMissing && !gone.connected)
        var unpaired = Self.connected
        unpaired.paired = false
        gone.linkChanged(unpaired)
        #expect(gone.state == .idle)
    }

    // MARK: every combination

    static let minds: [SetupMind] = [.unavailable, .notAsked(bytes: mindBytes), .downloading(done: 1_000, total: mindBytes),
                                     .paused(done: 1_000, total: mindBytes), .waitingForWiFi(done: 0, total: mindBytes),
                                     .offline(done: 0, total: mindBytes), .failed(.checksum), .ready]
    static var links: [WatchLink] {
        var all: [WatchLink] = []
        for bits in 0..<32 {
            all.append(WatchLink(supported: bits & 1 != 0, activated: bits & 2 != 0, paired: bits & 4 != 0,
                                 appInstalled: bits & 8 != 0, reachable: bits & 16 != 0))
        }
        return all
    }

    static let hellos: [SetupHello.State] = [.idle, .waiting(id: "x", since: Date(timeIntervalSince1970: 0)),
                                              .answered(at: Date(timeIntervalSince1970: 0)), .timedOut, .appMissing]
    static let macs: [SetupMac] = [.notPaired, .paired(reachable: true), .paired(reachable: false), .paired(reachable: nil)]
    static func expiries(_ now: Date) -> [SideloadExpiry.Status] {
        [.unknown, .ok(expiresAt: now.addingTimeInterval(5 * 86_400)), .expiringSoon(warning: "Amika expires in 3 h - Re-sideload from Xcode"),
         .expired]
    }

    @Test func everyCombinationHasOneNextThingOrNoneAndNoDeadEnd() {
        var combinations = 0
        for mind in Self.minds {
            for short in [nil, Int64(1_500_000_000)] as [Int64?] {
                for link in Self.links {
                    for hello in Self.hellos {
                        for mac in Self.macs {
                            for expiry in Self.expiries(now) {
                                let inputs = SetupInputs(mind: mind, spaceShortBy: short, watch: link, hello: hello, mac: mac,
                                                         expiry: expiry)
                                check(SetupStatus(inputs, now: now), inputs)
                                combinations += 1
                            }
                        }
                    }
                }
            }
        }
        #expect(combinations == 8 * 2 * 32 * 5 * 4 * 4)
    }

    private func check(_ status: SetupStatus, _ inputs: SetupInputs) {
        let label = "\(inputs)"
        #expect(status.deadEnds.isEmpty, "dead end: \(label)")
        #expect(status.rows.map(\.id).prefix(3) == [.mind, .watch, .mac], "\(label)")
        #expect(status.rows.allSatisfy { !$0.line.isEmpty && !$0.line.contains("Bridge") }, "\(label)")
        // Exactly one next thing (the primary action, from a row that offers it), or none when nothing is left to do.
        let open = status.rows.filter { $0.state != .done && $0.state != .notApplicable && $0.state != .optional }
        let actionable = open.filter { $0.action != nil }
        if actionable.isEmpty {
            #expect(status.primary == nil, "\(label)")
            // What is left moves on its own (downloading, a hello waiting, offline): never a needs-action row.
            #expect(open.allSatisfy { $0.state == .inProgress || $0.state == .waiting }, "\(label)")
        } else {
            #expect(status.primary != nil && actionable.contains { $0.action == status.primary }, "\(label)")
        }
        if status.rows.allSatisfy({ $0.state == .done || $0.state == .notApplicable || $0.state == .optional }) {
            #expect(status.primary == nil, "done: no action \(label)")
        }
        // Her mind and the Watch decide the card.
        let mindDone = inputs.mind == .ready || inputs.mind == .unavailable
        let watchDone = !inputs.watch.supported
            || (inputs.watch.activated && inputs.watch.paired && inputs.watch.appInstalled && SetupHello(state: inputs.hello).connected)
        #expect(status.requiredDone == (mindDone && watchDone), "\(label)")
        // The Mac never blocks: optional or done, and "Add my Mac" whenever it is not added.
        let mac = status.row(.mac)
        #expect(mac?.state == .optional || mac?.state == .done, "\(label)")
        if inputs.mac == .notPaired { #expect(mac?.action == .addMac) }
        // The expiry row only for a sideloaded build.
        #expect((status.row(.expiry) == nil) == (inputs.expiry == .unknown), "\(label)")
    }

    @Test func theWatchRowHasOneLineAndOneActionForEachState() {
        func row(_ link: WatchLink, _ hello: SetupHello.State = .idle) -> SetupRow? {
            SetupStatus(SetupInputs(mind: .ready, watch: link, hello: hello), now: now).row(.watch)
        }
        var noWatch = Self.connected
        noWatch.paired = false
        #expect(row(noWatch)?.line == "No Apple Watch is paired with this iPhone." && row(noWatch)?.action == .pairWatch)
        var noApp = Self.connected
        noApp.appInstalled = false
        #expect(row(noApp)?.action == .installOnWatch && row(noApp)?.line.contains("Available Apps") == true)
        // Reachable is not proof: without the hello's answer it is "not answering now".
        #expect(row(Self.connected, .timedOut)?.action == .helloAgain && row(Self.connected, .timedOut)?.state == .needsAction)
        #expect(row(Self.connected)?.line == "Saying hello to your Watch..." && row(Self.connected)?.action == nil,
                "before the first hello: it is about to go (review E7)")
        #expect(row(Self.connected, .answered(at: now))?.line == "Connected." && row(Self.connected, .answered(at: now))?.action == nil)
        #expect(row(Self.connected, .waiting(id: "a", since: now))?.state == .inProgress)
        #expect(row(Self.connected, .timedOut)?.line == "Amika is on your Watch but not answering now. Open Amika on your Watch.")
    }

    @Test func herMindsRowFollowsTheDownload() {
        func mind(_ mind: SetupMind, short: Int64? = nil) -> SetupRow? {
            SetupStatus(SetupInputs(mind: mind, spaceShortBy: short, watch: Self.connected, hello: .answered(at: now)),
                        now: now).row(.mind)
        }
        #expect(mind(.notAsked(bytes: Self.mindBytes))?.action == .downloadMind)
        #expect(mind(.notAsked(bytes: Self.mindBytes))?.line.contains("2.5 GB") == true)
        #expect(mind(.notAsked(bytes: Self.mindBytes), short: 10)?.action == .checkSpace)
        #expect(mind(.downloading(done: 1_075_000_000, total: Self.mindBytes))?.line == "Downloading: 43% of 2.5 GB")
        #expect(mind(.waitingForWiFi(done: 0, total: Self.mindBytes))?.action == .allowCellular)
        #expect(mind(.failed(.checksum))?.action == .retryMind && mind(.paused(done: 1, total: 2))?.action == .resumeMind)
        #expect(mind(.ready)?.state == .done)
        // From the app's state: AmikaCore's gate plus running / ready / failed.
        #expect(SetupMind.of(gate: .ask(bytes: 10, licence: "x"), ready: false, running: false, done: nil, total: 10,
                             failed: nil) == .notAsked(bytes: 10))
        #expect(SetupMind.of(gate: .go(allowCellular: false), ready: false, running: true, done: 4, total: 10,
                             failed: nil) == .downloading(done: 4, total: 10))
        #expect(SetupMind.of(gate: .go(allowCellular: false), ready: false, running: false, done: 4, total: 10,
                             failed: nil) == .paused(done: 4, total: 10))
        #expect(SetupMind.of(gate: .waitForWiFi, ready: false, running: false, done: nil, total: 10, failed: nil)
                == .waitingForWiFi(done: 0, total: 10))
        #expect(SetupMind.of(gate: .notChosen, ready: false, running: false, done: nil, total: 0, failed: nil) == .unavailable)
        #expect(SetupMind.of(gate: .go(allowCellular: true), ready: true, running: false, done: nil, total: 10,
                             failed: nil) == .ready)
        #expect(SetupMind.of(gate: .go(allowCellular: true), ready: false, running: false, done: nil, total: 10,
                             failed: .disk) == .failed(.disk))
        #expect(!SetupMind.notAsked(bytes: 1).chosen && SetupMind.downloading(done: 0, total: 1).chosen && SetupMind.ready.chosen)
    }

    @Test func theWatchSaysTheNextThing() {
        let ready = now.timeIntervalSince1970
        #expect(SetupStage.of(firstRunDone: false, mind: .ready, macPaired: false, readySince: ready) == .finishOnPhone)
        #expect(SetupStage.of(firstRunDone: true, mind: .downloading(done: 1_075_000_000, total: Self.mindBytes),
                              macPaired: false, readySince: ready) == .mindDownloading(percent: 43))
        // Later: the Watch says nothing (review E4, the lead: not a nag); the iPhone's Setup card carries her mind.
        #expect(SetupStage.of(firstRunDone: true, mind: .notAsked(bytes: 1), macPaired: false, readySince: ready) == .ready(since: 0))
        #expect(SetupStage.of(firstRunDone: true, mind: .notAsked(bytes: 1), macPaired: true, readySince: ready) == .ready(since: ready))
        #expect(SetupStage.of(firstRunDone: true, mind: .ready, macPaired: false, readySince: ready) == .ready(since: ready))

        #expect(SetupWatchLine.text(.finishOnPhone, now: now) == "Finish setup on your iPhone")
        #expect(SetupWatchLine.text(.mindDownloading(percent: 43), now: now) == "Her mind is downloading on your iPhone: 43%")
        #expect(SetupWatchLine.text(.ready(since: ready), now: now) == "Ready")
        #expect(SetupWatchLine.text(.ready(since: ready), now: now.addingTimeInterval(SetupWatchLine.readyShownFor)) == nil)
        #expect(SetupWatchLine.text(nil, now: now) == nil, "an older iPhone app sends no stage: nothing shown")
    }

    @Test func theWireKindsMatchTheirFixturesBothWays() throws {
        let cases: [(String, SetupWire)] = [
            ("setup_hello.json", .hello(id: "hello-0001", timestamp: 1_764_979_200.5)),
            ("setup_hello_ack.json", .helloAck(id: "hello-0001", timestamp: 1_764_979_201.25)),
            ("setup_status_finish.json", .status(.finishOnPhone, timestamp: 1_764_979_200)),
            ("setup_status_mind.json", .status(.mindDownloading(percent: 43), timestamp: 1_764_979_200)),
            ("setup_status_ready.json", .status(.ready(since: 1_764_979_100), timestamp: 1_764_979_200)),
        ]
        for (file, expected) in cases {
            let object = try #require(try JSONSerialization.jsonObject(with: try setupFixture("watch/\(file)")) as? [String: Any])
            #expect(SetupWire(dictionary: object) == expected, "\(file)")
            // Written back, it is the recorded dictionary.
            #expect(NSDictionary(dictionary: expected.dictionary()) == NSDictionary(dictionary: object), "\(file)")
            #expect(PropertyListSerialization.propertyList(expected.dictionary(), isValidFor: .binary), "\(file): plist types only")
            // Not something WCMessage or the other wires take.
            #expect(WCMessage(dictionary: object).map { if case .unknown = $0 { true } else { false } } ?? true, "\(file)")
        }
        #expect(SetupWire(dictionary: ["type": "setup_hello"]) == nil, "a hello without an id")
        #expect(SetupWire(dictionary: ["type": "setup_status", "stage": "later"]) == nil)
        #expect(SetupWire(dictionary: ["type": "settings"]) == nil)
        #expect(SetupWire(dictionary: ["type": "setup_status", "stage": "mind", "percent": 140])
                == .status(.mindDownloading(percent: 100), timestamp: 0))
    }

    @Test func theApplicationContextKeepsSettingsAndSetupTogether() {
        let settings: [String: Any] = ["type": "settings", "id": "s1", "voice": true]
        let status = SetupWire.status(.mindDownloading(percent: 10), timestamp: 1)
        // Setup first, then settings: setup is kept.
        let first = SetupWire.context(previous: [:], settings: nil, setup: status)
        let both = SetupWire.context(previous: first, settings: settings, setup: nil)
        #expect(both["type"] as? String == "settings" && both["voice"] as? Bool == true)
        #expect(SetupWire.status(inContext: both) == status)
        // Then a new setup stage: settings are kept.
        let ready = SetupWire.status(.ready(since: 5), timestamp: 6)
        let next = SetupWire.context(previous: both, settings: nil, setup: ready)
        #expect(next["id"] as? String == "s1" && SetupWire.status(inContext: next) == ready)
    }

    /// A Watch build from before easy setup reads its settings from a context that also carries `setup` (WCMessage's
    /// decoder, unchanged by easy setup, ignores keys it does not know). Recorded with the iPhone's own encoders.
    @Test func anOldWatchStillReadsItsSettingsFromAContextWithSetup() throws {
        let data = try setupFixture("watch/setup_context_with_settings.json")
        let context = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(context[SetupWire.contextKey] != nil, "the recorded context carries the setup half")
        guard case .settings(let sync)? = WCMessage(dictionary: context) else {
            Issue.record("the settings did not decode beside setup")
            return
        }
        #expect(sync.id == "settings-1" && sync.settings == AmikaSettings())
        #expect(SetupWire.status(inContext: context) == .status(.mindDownloading(percent: 43), timestamp: 1764979050))
        // And the iPhone's next settings push keeps that setup half; its next setup push keeps the settings.
        let resent = SetupWire.context(previous: context, settings: WCMessage.settings(sync).dictionary(), setup: nil)
        #expect(SetupWire.status(inContext: resent) == SetupWire.status(inContext: context))
        let staged = SetupWire.context(previous: context, settings: nil, setup: .status(.finishOnPhone, timestamp: 1))
        guard case .settings(let kept)? = WCMessage(dictionary: staged) else {
            Issue.record("a setup push dropped the settings")
            return
        }
        #expect(kept == sync)
    }
}

extension OnboardingFlow {
    /// A flow as the version before easy setup could have saved it, standing on `step` (step is private(set): set
    /// through its saved JSON, as a relaunch reads it).
    static func saved(at step: OnboardingStep, from flow: OnboardingFlow) -> OnboardingFlow {
        let encoder = JSONEncoder()
        var object = (try? JSONSerialization.jsonObject(with: encoder.encode(flow))) as? [String: Any] ?? [:]
        object["step"] = (try? JSONSerialization.jsonObject(with: encoder.encode(step), options: .fragmentsAllowed)) ?? NSNull()
        let data = (try? JSONSerialization.data(withJSONObject: object)) ?? Data()
        return (try? JSONDecoder().decode(OnboardingFlow.self, from: data)) ?? flow
    }
}

@Suite("Easy setup: what moved out of first run still asks at first use; the fake model host is debug-only")
struct EasySetupSourceTests {
    static func source(_ path: String) -> String {
        DeleteAllTests.appSources().first { $0.path == path }?.text ?? ""
    }

    /// The UI no-Mac walk copies the demos' Mac offers as text (UI tests can't import AmikaCore); they must match
    /// (Compile 49017790121: the Digest's demo note was missing from the walk's allowed set).
    @Test func theNoMacWalkAllowsTheDemosMacOffersWordForWord() throws {
        let url = DeleteAllTests.repo.appendingPathComponent("AmikaPhoneUITests/EasySetupUITests.swift")
        let walk = try String(contentsOf: url, encoding: .utf8)
        for offer in [DemoMode.digestNote, DemoMode.lookLine, LookWithMe.needsMac] {
            #expect(walk.contains("\"\(offer)\""), "the walk's allowed set has \(offer)")
        }
    }

    /// The nightly 49032989540: the audit's second pass left the notice's OK under the tab bar and the test tapped it
    /// anyway, then a slow retry took 2157 s. Every audit pass is followed by a restore, OK is placed again and must be
    /// in reach before the tap, and the audit tests run against a stated budget.
    @Test func theNoticesOkIsPlacedAndInReachBeforeTheTapWithinABudget() throws {
        let url = DeleteAllTests.repo.appendingPathComponent("AmikaPhoneUITests/EasySetupUITests.swift")
        let ui = try String(contentsOf: url, encoding: .utf8)
        let restore = try #require(ui.range(of: "            restore?()\n            print(\"AUDIT-EASYSETUP-STEP"))
        let audit = try #require(ui.range(of: "    private func audit("))
        #expect(audit.lowerBound < restore.lowerBound, "the restore runs inside audit, after each pass")
        let placed = try #require(ui.range(of: "placeIfMoved(app, notice, \"\\(tag)-home-notice-tap\")"))
        let guarded = try #require(ui.range(of: "guard reachable else {"))
        let tapped = try #require(ui.range(of: "            ok.tap()"))
        #expect(placed.lowerBound < guarded.lowerBound && guarded.lowerBound < tapped.lowerBound, "placed, then checked, then tapped")
        #expect(ui.contains("restore: { self.placeIfMoved(app, notice,"), "the notice's audit restores its placement")
        #expect(ui.contains("private static let auditBudget: TimeInterval = 900"))
        // The lead, after Compile 49059247519 (863 s, no frame moved during any wait): the largest size in two parts
        // with their own 600 s budget, and 2 s of rest after the test's own drag.
        for name in ["LargestLightFirstRun", "LargestLightNotice", "LargestLightSetup", "LargestDarkFirstRun", "LargestDarkNotice", "LargestDarkSetup"] {
            #expect(ui.contains("func testNewScreensPassTheAudit\(name)() throws"), "the split has \(name)")
        }
        #expect(!ui.contains("func testNewScreensPassTheAuditLargestLight() throws"), "the whole Light test is split")
        #expect(ui.contains("budget = part == .all ? (Self.auditBudget, 600) : (600, 300)"))
        // The lead, after the nightly 49441321361: the budget at every screen, audited or tapped through, and the app
        // ended by the test that launched it.
        #expect(ui.contains("try withinBudget(\"\\(tag)-\\(screen)-reached\")\n            guard audits(screen) else { return }"))
        #expect(ui.contains("override func tearDown()") && ui.contains("app.terminate()") && ui.contains("launched = app"))
        // The lead, after Compile 49632014130: two successive snapshots with the same frames for the group are rest.
        #expect(!ui.contains("quietAfterDrag") && !ui.contains("stillSince"))
        #expect(ui.contains("            } else {\n                restTree = tree\n                return\n            }"))
        // The lead's (a) and (b): waitStill and auditInGroups read frames from one snapshot, no per-element scan.
        for (start, stop) in [("    private func waitStill(", "    /// One slow drag"),
                              ("    private func auditInGroups(", "        var skipped: [[String]] = []")] {
            let from = try #require(ui.range(of: start))
            let to = try #require(ui.range(of: stop, range: from.upperBound..<ui.endIndex))
            let body = String(ui[from.lowerBound..<to.lowerBound])
            #expect(body.contains("snapshotNodes(app)") || body.contains("textAndButtonNodes(app)"), "\(start) reads a snapshot")
            #expect(!body.contains("allElementsBoundByIndex"), "\(start) reads no element one by one")
        }
        // Compile 49050320424: a frame query per element cost about 150 s per placement; one snapshot instead.
        let edges = try #require(ui.range(of: "    private func edgeShift("))
        let edgesBody = String(ui[edges.lowerBound...].prefix(2400))
        #expect(edgesBody.contains("for frame in now.texts") && !edgesBody.contains("allElementsBoundByIndex"),
                "the edges' move is worked out on one snapshot's frames")
        // The lead, after Compile 49632014130 (each test at most 480 s): one drag per round for the centring and the
        // edges together, no wait repeated while the tree is the one last seen at rest, and the evidence's frames
        // from one snapshot.
        let place = try #require(ui.range(of: "    private func place("))
        let placeBody = String(ui[place.lowerBound...].prefix(2600))
        #expect(placeBody.contains("let shift: CGFloat = centre + edgeShift(now, offset: centre, name)"))
        #expect(placeBody.contains("for round in 0..<6 {") && !placeBody.contains("clearTheEdges"))
        #expect(ui.contains("if let rest = restTree, rest == tree {") && ui.contains("        restTree = nil\n        let slop"),
                "the rest wait is skipped only for the same tree, and any drag forgets it")
        let rules = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhoneUITests/AuditRules.swift"), encoding: .utf8)
        #expect(rules.contains("flag.framesAtEvidence = evidenceFramesFromSnapshot(app) ?? evidenceFramesFromQueries(app)"),
                "evidence reads one snapshot first, the queries as the fallback")
        let pin = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaPhoneUITests/AuditRulesEvidenceUITests.swift"), encoding: .utf8)
        #expect(pin.contains("XCTAssertEqual(snapped, queried,"), "the two forms held equal on one screen in one run")
    }

    /// Review S1 (D-290): Delete All during her mind's download, files kept, stopped nothing; S3: its failure stayed.
    @Test func deleteAllStopsHerMindsDownloadBeforeItForgetsTheConsent() throws {
        let downloads = Self.source("AmikaPhone/Services/ModelDownloads.swift")
        let start = try #require(downloads.range(of: "    func wipe() {"))
        let body = String(downloads[start.lowerBound...].prefix(700))
        let bumped = try #require(body.range(of: "wipes += 1"))
        let paused = try #require(body.range(of: "pause()"))
        let forgot = try #require(body.range(of: "consent = nil"))
        let kept = try #require(body.range(of: "guard ModelKeep.removesFiles"))
        #expect(bumped.lowerBound < paused.lowerBound && paused.lowerBound < forgot.lowerBound && forgot.lowerBound < kept.lowerBound,
                "stopped first, whatever is kept, then the consent forgotten")
        #expect(body.contains("failure = nil") && body.range(of: "failure = nil")!.lowerBound < kept.lowerBound, "S3")
        // A run begun before Delete All sets neither ready nor failure when it ends (the real run and the fake host).
        #expect(downloads.contains("guard wipes == wipesBefore else { return }  // Delete All came meanwhile"))
        #expect(downloads.contains("if wipes == wipesBefore { ready = true }"))
        // With no consent the network coming back starts nothing.
        #expect(downloads.contains("if case .go = gate, !running, !ready, failure == nil, consent != nil { start() }"))
    }

    /// Review S2: Hide was read once at launch, so after Delete All the card stayed hidden until relaunch.
    @Test func deleteAllBringsTheSetupCardBackOnHomeAtOnce() throws {
        let setup = Self.source("AmikaPhone/Onboarding/PhoneSetup.swift")
        let start = try #require(setup.range(of: "    func deletedAll() {"))
        let body = String(setup[start.lowerBound...].prefix(200))
        #expect(body.contains("dismissedFromHome = false") && body.contains("mindReadyNotice = false") && body.contains("sheet = nil"))
        let onboarding = Self.source("AmikaPhone/Onboarding/PhoneOnboarding.swift")
        let restart = try #require(onboarding.range(of: "    func deletedAll() {"))
        #expect(String(onboarding[restart.lowerBound...].prefix(250)).contains("PhoneSetup.shared.deletedAll()"))
        // PhoneModel calls it on every Delete All.
        #expect(Self.source("AmikaPhone/Models/PhoneModel.swift").contains("PhoneOnboarding.shared.deletedAll()"))
    }

    /// Review S4: with her file kept, the Watch said "Ready" between Delete All and first run's return. It says
    /// "finish on your iPhone" from Delete All's start until first run is done again.
    @Test func theWatchIsNotToldReadyAfterDeleteAll() {
        let setup = Self.source("AmikaPhone/Onboarding/PhoneSetup.swift")
        #expect(setup.contains("let firstRunDone = PhoneOnboarding.shared.firstRunDone && !(model?.isWipingAll ?? false)"))
        #expect(Self.source("AmikaPhone/Onboarding/PhoneOnboarding.swift")
            .contains("var firstRunDone: Bool { flow == nil && !restartPending }"))
        #expect(Self.source("AmikaPhone/Models/PhoneModel.swift").contains("var isWipingAll: Bool { watchDoor.wiping }"))
        // Her mind ready and kept, first run not done: the Watch's stage is finish-on-phone, not ready.
        #expect(SetupStage.of(firstRunDone: false, mind: .ready, macPaired: false, readySince: 0) == .finishOnPhone)
    }

    /// The lead's D-425 follow-up: Home's card is short at accessibility sizes; Settings > Setup has every row.
    @Test func homesSetupCardIsShortAtAccessibilitySizes() {
        let views = Self.source("AmikaPhone/Views/SetupViews.swift")
        #expect(views.contains("let short = onHome && typeSize.isAccessibilitySize"))
        #expect(views.contains("let rows = short ? status.firstUnfinished.map { [$0] } ?? [] : status.rows"))
        #expect(views.contains("CardSecondaryButton(title: \"Show all\") { setup.sheet = .all }"))
        #expect(views.contains("case .all: SetupScreen(model: model)"))
    }

    @Test func onlyTheSelectedTabsSetupCardShowsItsSheet() {
        // Home's card stays alive in its tab while Settings > Setup shows another; both on `setup.sheet` presented at
        // once and Settings' Add my Mac opened nothing (probe 47610355484).
        let views = Self.source("AmikaPhone/Views/SetupViews.swift")
        #expect(views.contains(".sheet(item: shownSheet)"))
        #expect(!views.contains(".sheet(item: $setup.sheet)"))
        #expect(views.contains("let mine: PhoneTab = onHome ? .amika : .settings"))
        #expect(views.contains("AppNavigator.shared.tab == mine ? setup.sheet : nil"))
    }

    @Test func cameraIsAskedAtFirstUseNotLeftUndetermined() {
        // Look takes its photo through CameraManager: undetermined asks (in context), denied says so, never a dead Look.
        let camera = Self.source("AmikaPhone/Services/PhoneServices.swift")
        #expect(camera.contains("case .notDetermined: return await AVCaptureDevice.requestAccess(for: .video)"))
        #expect(camera.contains("guard await Self.authorization() else { throw CameraError.denied }"))
        // The Home camera window asks the same way before its preview.
        let window = Self.source("AmikaPhone/Views/HomeStageViews.swift")
        #expect(window.contains("case .notDetermined:\n            guard await AVCaptureDevice.requestAccess(for: .video)"))
        #expect(!OnboardingPermission.camera.inFirstRun(withMac: false) && !OnboardingPermission.camera.inFirstRun(withMac: true))
    }

    @Test func healthIsAskedOnTheWatchOnceAHealthSwitchIsOn() {
        // Health Context is off by default (spec 2.7) and turned on in Settings; the Watch then asks HealthKit once,
        // on the settings sync that brings the switch (HealthKitManager.start), with no relaunch.
        #expect(!AmikaSettings().healthContext)
        let watch = Self.source("AmikaWatch/Services/HealthKitManager.swift")
        #expect(watch.contains("private var needed: Bool { settings().healthContext || settings().momentStress }"))
        #expect(watch.contains("await requestAuthorizationIfNeeded()"))
        #expect(Self.source("AmikaWatch/ViewModels/WatchViewModel.swift").contains("HealthKitManager.shared.start()"))
        #expect(Self.source("AmikaPhone/Views/SettingsGroupViews.swift").contains("Toggle(\"Health Context\""))
        #expect(!OnboardingPermission.health.inFirstRun(withMac: false) && !OnboardingPermission.health.inFirstRun(withMac: true))
    }

    /// Stress moments are on by default, so the Watch asks for Health with no first-run step: its own one-line reason
    /// shows on the Watch's Home first (WatchFirstRun.healthReason), for a few seconds, then watchOS's prompt with
    /// the Info.plist's why.
    @Test func theWatchSaysWhyBeforeItAsksForHealth() throws {
        #expect(AmikaSettings().momentStress, "on by default: the reason the Watch may ask with no first-run step")
        let reason = WatchFirstRun.healthReason
        #expect(!reason.contains("\n") && reason.count <= 100 && reason.contains("Health") && reason.contains("Not medical advice"))
        #expect(!reason.contains("Bridge") && !reason.contains("Demo"))
        #expect(WatchFirstRun.healthReasonSeconds >= 2)
        let health = Self.source("AmikaWatch/Services/HealthKitManager.swift")
        let start = try #require(health.range(of: "    func start() {"))
        let body = String(health[start.lowerBound...].prefix(600))
        let said = try #require(body.range(of: "onWillAsk()"))
        let waited = try #require(body.range(of: "try? await Task.sleep(for: .seconds(WatchFirstRun.healthReasonSeconds))"))
        let asked = try #require(body.range(of: "await requestAuthorizationIfNeeded()"))
        #expect(said.lowerBound < waited.lowerBound && waited.lowerBound < asked.lowerBound, "reason, a pause, then the prompt")
        #expect(health.contains("private var willAsk: Bool { available && needed && !asked }"))
        #expect(health.contains("guard willAsk else { return }"), "the reason shows exactly when the prompt would")
        #expect(Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
            .contains("health.onWillAsk = { [weak self] in self?.banner = WatchFirstRun.healthReason }"))
        // watchOS's own prompt carries the Info.plist's why.
        let plist = try String(contentsOf: DeleteAllTests.repo.appendingPathComponent("AmikaWatch/Info.plist"), encoding: .utf8)
        let key = try #require(plist.range(of: "<key>NSHealthShareUsageDescription</key>"))
        let why = plist[key.upperBound...].drop { $0 != ">" }.dropFirst().prefix { $0 != "<" }
        #expect(why.contains("Not medical advice") && why.count > 40)
    }

    /// Her mind chosen and no Mac: a Look from the Watch gets LookWithMe.needsMac, the same plain line as on the iPhone,
    /// not a timeout or "Bridge offline". Both Watch paths (the Look button's .lookRequest and "Amika, look" in Talk)
    /// first try her turn, which needs a Bridge client (none: false, no photo), then lookNow, whose guard answers.
    @Test func aWatchLookWithNoMacGetsTheNeedsMacLine() throws {
        #expect(!BridgePairing.isPaired(saved: nil, apiKey: "") && !BridgePairing.isPaired(saved: "", apiKey: "made-up-key"))
        #expect(throws: BridgeError.self) { try BridgePairing.client(saved: nil, apiKey: "", transport: URLSessionTransport()) }
        #expect(LookWithMe.needsMac.contains("Mac") && !LookWithMe.needsMac.contains("Bridge"))
        let phone = Self.source("AmikaPhone/Models/PhoneModel.swift")
        // client() throws when not paired, so neither of her look turns takes a photo or answers.
        #expect(phone.contains("guard let url = BridgePairing.address(saved: saved, apiKey: apiKey) else { throw BridgeError.unreachable(BridgePairing.notPaired) }"))
        for turn in ["fileprivate func lookAsHerTurn(_ ask: LookAsk) async -> Bool {",
                     "fileprivate func lookTurnForTalk(id: String, sessionId: String, camera side: CameraSide) async -> Bool {"] {
            let at = try #require(phone.range(of: turn), "\(turn)")
            let body = String(phone[at.upperBound...].prefix(400))
            let bridge = try #require(body.range(of: "let bridge = try? client() else { return false }"))
            let photo = try #require(body.range(of: "camera.takePhoto("))
            #expect(bridge.lowerBound < photo.lowerBound, "no Mac: no photo, false")
        }
        // lookNow answers needsMac before any photo.
        let look = try #require(phone.range(of: "    func lookNow(camera side: CameraSide = .back, source: LookSource = .phoneButton) async -> LookAnswer {"))
        let body = String(phone[look.upperBound...].prefix(1200))
        let guardLine = try #require(body.range(of: "description: LookWithMe.needsMac, timestamp: stamp, photoTaken: false, error: \"no_mac\")"))
        let photo = try #require(body.range(of: "camera.takePhoto("))
        #expect(guardLine.lowerBound < photo.lowerBound)
        // The Look button: her turn first, then lookNow's answer goes back as the .lookReply.
        #expect(phone.contains("""
                        if await lookAsHerTurn(ask) { return }  // docs/LOOK.md: she answers, in her voice
                        var answer = await lookNow(camera: ask.camera, source: ask.source)
                        answer.id = ask.id
                        connectivity.send(.lookReply(answer))
        """))
        // "Amika, look" in Talk: lookNow's description is the reply's text.
        #expect(phone.contains("if await lookTurnForTalk(id: id, sessionId: sessionId, camera: side) { return }"))
        #expect(phone.contains("relay(TalkResponse(text: answer.description, avatarState: answer.error.isEmpty ? \"talking\" : \"sad\""))
        // The Watch shows a failed Look's description (needsMac), not its error code; a reply cancels the timeout.
        #expect(Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
            .contains("look = .failed(r.description.isEmpty ? r.error : r.description)"))
    }

    @Test func notificationsAndMicrophoneStayAndMailOnlyWithTheMac() {
        #expect(OnboardingPermission.allCases.filter { $0.inFirstRun(withMac: false) } == [.notifications, .microphone])
        #expect(OnboardingPermission.allCases.filter { $0.inFirstRun(withMac: true) } == [.notifications, .microphone, .mail])
    }

    /// Every line of the app that names the fake host sits inside `#if DEBUG`, and a release build's seed is nil, so
    /// the real manifest (its pinned size and SHA-256) is the only mind a release build can download.
    @Test func aReleaseBuildHasNoFakeModelHost() {
        var mentions = 0
        for (path, text) in DeleteAllTests.appSources() {
            var depth: [Bool] = []  // one per open #if: true when it is (or is inside) #if DEBUG
            for (index, line) in text.components(separatedBy: "\n").enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("#if") {
                    depth.append(trimmed == "#if DEBUG" || depth.last == true)
                } else if trimmed.hasPrefix("#else") || trimmed.hasPrefix("#elseif") {
                    if !depth.isEmpty { depth[depth.count - 1] = depth.count > 1 && depth[depth.count - 2] }
                } else if trimmed.hasPrefix("#endif") {
                    _ = depth.popLast()
                } else if line.contains("FakeModelHost") || line.contains("fakeHostDownload") || line.contains("\"fakehost\"") {
                    mentions += 1
                    #expect(depth.last == true, "\(path):\(index + 1) names the fake host outside #if DEBUG")
                }
            }
        }
        #expect(mentions >= 5)
        // FakeModelHost.swift is wholly inside #if DEBUG: past its comments, its first line opens it and its last closes it.
        let host = Self.source("AmikaPhone/Onboarding/FakeModelHost.swift").components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && !$0.hasPrefix("//") }
        #expect(host.first == "#if DEBUG" && host.last == "#endif" && host.filter { $0.hasPrefix("#if") }.count == 1)
        let downloads = Self.source("AmikaPhone/Services/ModelDownloads.swift")
        #expect(downloads.contains("#else\n    static let seed: String? = nil\n    #endif"), "release: no seed, the real manifest")
    }
}

/// The review of d281946 (docs/reviews/fable-app.md "Easy setup", E1-E10 on claude/v15-fable-review-app). Made-up
/// inputs only. Three of the reviewer's four probes are here as they were written; E1's is answered differently
/// (spec 16.2 fixes Demo Mode's banner words): a phone that answers by itself is never in Demo Mode.
@Suite("Easy setup: the review's findings")
struct EasySetupReviewTests {
    private let link = WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: true)
    private let now = Date(timeIntervalSince1970: 1_764_979_050)

    /// E1 (the reviewer's probe, as written): Demo Mode, and with it "Connect the Bridge", is not what a phone with
    /// no Mac gets: only "Skip Setup, Use Demo Mode" leads there (the lead's decision).
    @Test func laterWithNoMacIsNeverToldToConnectTheBridge() {
        let demo = DemoMode.shouldUse(bridgeConfigured: false, bridgeReachable: nil, hasRealDigest: false, mindChosen: false)
        let words = [DemoMode.banner, DemoMode.greeting, DemoMode.watchLine]
        #expect(!demo || words.allSatisfy { !$0.contains("Bridge") })
    }

    /// E1: Later with no Mac finishes live on Lite; the line above every tab says so, with no Demo, Bridge or Connect.
    /// Demo Mode only after Skip (or on an install that never ran first run, as before easy setup).
    @Test func laterIsLiveOnLiteAndOnlySkipIsDemoMode() {
        var later = OnboardingFlow()
        later.skipChecksScreen()
        for event in [OnboardingEvent.next, .next, .chooseMind(.later)] { later.handle(event) }
        #expect(later.mindChoice == .later && later.isLive && later.canUseDemoMode)
        #expect(DemoMode.shouldUse(skippedSetup: true, bridgeConfigured: false, bridgeReachable: nil, hasRealDigest: false))
        #expect(!DemoMode.shouldUse(skippedSetup: true, bridgeConfigured: false, bridgeReachable: nil, hasRealDigest: false,
                                    mindChosen: true))
        #expect(DemoMode.banner == "Demo Mode - Connect Bridge in Settings", "spec 16.2's words, only after Skip")
        let lite = OnboardingText.liteForNow
        #expect(lite == "Lite for now. Download her mind to hear her properly.")
        for word in ["Demo", "Bridge", "Connect"] { #expect(!lite.contains(word)) }
        #expect(!OnboardingFlow().isLive)
        let phone = Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(phone.contains("DemoMode.shouldUse(skippedSetup: PhoneOnboarding.shared.skippedSetup,"))
        let onboarding = Self.source("AmikaPhone/Onboarding/PhoneOnboarding.swift")
        #expect(onboarding.contains("endedLive = saved?.endsLive ?? false"))
        #expect(onboarding.contains("endedLive = next.mode == .live"))
        let setup = Self.source("AmikaPhone/Onboarding/PhoneSetup.swift")
        #expect(setup.contains("guard PhoneOnboarding.shared.endedLive, mac == .notPaired, case .notAsked = mind else { return false }"))
        let tabs = Self.source("AmikaPhone/Views/PhoneViews.swift")
        #expect(tabs.components(separatedBy: ".liteBanner(!model.isDemoMode && PhoneSetup.shared.showsLiteBanner").count == 6,
                "the Lite line on all five tabs")
        // At the accessibility sizes on Home only (Compile 49060850008: 35% of the window stacked): Home says so.
        #expect(tabs.components(separatedBy: "PhoneSetup.shared.showsLiteBanner, home: true)").count == 2, "Home's line at every size")
        let slot = Self.source("AmikaPhone/Views/SetupViews.swift")
        #expect(slot.contains("if on && (home || !typeSize.isAccessibilitySize) { LiteBanner() }"))
        // The Watch: no Demo Mode row ("Connect the Bridge in the iPhone app") once the iPhone sends a stage.
        let watch = Self.source("AmikaWatch/Views/WatchFirstRunView.swift")
        #expect(watch.contains("if WatchSetupLine.shared.iPhoneRunsSetup { return false }"))
        // Home's digest error ("Bridge offline - Check Mac is on") only once a Mac is paired.
        #expect(tabs.contains("if let error = model.digestError, !model.apiKey.isEmpty {"))
        // The Watch hears no Bridge status while no Mac is paired (its "Bridge offline" banner).
        let model = Self.source("AmikaPhone/Models/PhoneModel.swift")
        // The decision is BridgeStatusReport's (tested in BridgeStatusReportTests); the app sends only what it returns.
        #expect(model.contains("if let report = BridgeStatusReport.message(apiKey: apiKey, bridgeUp: bridgeUp, brainUp: brainUp) {\n            connectivity.sendOrQueue(report)"))
        #expect(!model.contains("sendOrQueue(.bridgeStatus("), "no other way to send it")
        // fable-review-app N1: her mind's sheet names every stopped download, with the card's Try again.
        let sheet = Self.source("AmikaPhone/Views/ModelDownloadViews.swift")
        #expect(sheet.contains("Text(SetupMind.failedLine(failure, shortBy: nil))"))
        #expect(sheet.contains("Button(\"Try again\") { PhoneSetup.shared.perform(.retryMind) }"))
        // N4: a stage that failed to send is not recorded as sent.
        let services = Self.source("AmikaPhone/Services/PhoneServices.swift")
        #expect(services.contains("} catch {\n            return false\n        }\n        return true"))
    }

    /// E6: a first run saved before her mind's step existed goes back to it, and then finishes live.
    @Test func anOldSavedFirstRunGetsHerMindsStep() {
        let steps: [OnboardingStep] = [.permission(.health), .watch, .mac, .bridgeSetup, .demo, .defaults]
        for at in steps {
            var old = OnboardingFlow.saved(at: at, from: OnboardingFlow())
            #expect(old.step == at && old.mindChoice == nil)
            old.resumed()
            #expect(old.step == .mind, "saved at \(at)")
            // A half-done Bridge setup goes back to the Mac step (the Mac is optional now), the rest where they stood.
            let back: OnboardingStep = at == .bridgeSetup ? .mac : at
            #expect(old.handle(.chooseMind(.later)) && old.isLive && old.step == back, "back where it stood: \(at)")
        }
        var done = OnboardingFlow.saved(at: .done, from: OnboardingFlow())
        done.resumed()
        #expect(done.step == .done)
    }

    /// N3 (the lead): a first run that finished in Demo Mode before easy setup (recorded with the branch base fdf73bf:
    /// Welcome, then "Skip Setup, Use Demo Mode") is live after the upgrade: no Demo Mode, no "Connect Bridge", the
    /// Setup card with her mind's row first and the Lite line. Demo Mode taken now, after her mind's step, stays.
    @Test func anOldDemoInstallIsUpgradedToTheIPhonePath() throws {
        let old = try JSONDecoder().decode(OnboardingFlow.self,
                                           from: try setupFixture("onboarding/saved_before_easy_setup_done_demo.json"))
        #expect(old.step == .done && old.mode == .demo && old.mindChoice == nil)
        #expect(old.endsLive, "an old Demo install is live now")
        let skippedSetup = !old.endsLive  // PhoneOnboarding.skippedSetup
        #expect(!DemoMode.shouldUse(skippedSetup: skippedSetup, bridgeConfigured: false, bridgeReachable: nil,
                                    hasRealDigest: false), "no Demo Mode banner ('Connect Bridge in Settings')")
        let status = SetupStatus(SetupInputs(mind: .notAsked(bytes: 2_489_757_856),
                                             watch: WatchLink(supported: true, activated: true, paired: false,
                                                              appInstalled: false, reachable: false)), now: Date(timeIntervalSince1970: 0))
        #expect(status.rows.first?.id == .mind && status.rows.first?.action == .downloadMind, "her mind's row first")
        #expect(!status.requiredDone, "the Setup card shows on Home")
        for row in status.rows {
            #expect(!row.line.contains("Bridge") && !row.line.contains("Demo"), "\(row.id): \(row.line)")
        }
        #expect(status.row(.mac)?.line == "Not added. Amika works without it.", "your Mac, optional")

        // Demo Mode taken now (after her mind's step) stays Demo Mode.
        var now = OnboardingFlow()
        for _ in 0..<20 where now.step != .done {
            if now.step == .mind { now.handle(.chooseMind(.later)); continue }
            if now.handle(.useDemoMode) { continue }
            _ = now.handle(.next)
        }
        #expect(now.step == .done && now.mode == .demo && now.mindChoice == .later && !now.endsLive)
    }

    /// N4 (the lead): a stage that could not be sent to a Watch that answered says "not answering now", with Say hello
    /// again, as a hello that timed out does; with no Watch app the row keeps saying so.
    @Test func aStageThatCouldNotBeSentSaysNotAnsweringNow() {
        let link = WatchLink(supported: true, activated: true, paired: true, appInstalled: true, reachable: true)
        let start = Date(timeIntervalSince1970: 1_000)
        var hello = SetupHello()
        _ = hello.send(link: link, id: "h1", now: start)
        hello.received(ackFor: "h1", now: start.addingTimeInterval(1))
        #expect(hello.connected)
        hello.stageNotSent()
        #expect(hello.state == .timedOut && !hello.connected)
        let row = SetupStatus(SetupInputs(mind: .ready, watch: link, hello: hello.state), now: start).row(.watch)
        #expect(row?.line == "Amika is on your Watch but not answering now. Open Amika on your Watch.")
        #expect(row?.action == .helloAgain)
        // Say hello again, answered: connected again.
        _ = hello.send(link: link, id: "h2", now: start.addingTimeInterval(2), again: true)
        #expect(hello.received(ackFor: "h2", now: start.addingTimeInterval(3)) && hello.connected)

        var missing = SetupHello(state: .appMissing)
        missing.stageNotSent()
        #expect(missing.state == .appMissing)
        let setup = Self.source("AmikaPhone/Onboarding/PhoneSetup.swift")
        #expect(setup.contains("} else {\n            hello.stageNotSent()"))
    }

    /// E8: "Connected." is taken back when the Watch app goes away (or the Watch is unpaired).
    @Test func connectedIsTakenBackWhenTheWatchAppGoesAway() {
        var hello = SetupHello()
        _ = hello.send(link: link, id: "h1", now: now)
        hello.received(ackFor: "h1", now: now)
        #expect(hello.connected)
        var gone = link
        gone.appInstalled = false
        hello.linkChanged(gone)
        #expect(!hello.connected)
        let row = SetupStatus(SetupInputs(mind: .ready, watch: gone, hello: hello.state, mac: .notPaired, expiry: .unknown),
                              now: now).row(.watch)
        #expect(row?.line != "Connected." && row?.action == .installOnWatch)
        var back = SetupHello()
        _ = back.send(link: link, id: "h2", now: now)
        back.received(ackFor: "h2", now: now)
        var unpaired = link
        unpaired.paired = false
        back.linkChanged(unpaired)
        #expect(!back.connected && back.state == .idle)
    }

    /// QUICKSTART's "Her bigger brain" line with --mac-brain-only is the app's Copy text, read from the installer's
    /// branch constant and from the doc.
    @Test func addMyMacCopiesTheQuickstartLine() throws {
        let repo = DeleteAllTests.repo
        let installer = try String(contentsOf: repo.appendingPathComponent("install-amika.sh"), encoding: .utf8)
        let branchLine = try #require(installer.components(separatedBy: "\n").first { $0.hasPrefix("AMIKA_BRANCH=") })
        let branch = branchLine.dropFirst("AMIKA_BRANCH=".count).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        #expect(MacSetupCommand.line ==
                "bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/\(branch)/install-amika.sh) --mac-brain-only")
        let doc = try String(contentsOf: repo.appendingPathComponent("docs/QUICKSTART.md"), encoding: .utf8)
        let brain = try #require(doc.components(separatedBy: "\n").first { $0.hasPrefix("bash <(curl") && $0.hasSuffix(" --mac-brain") })
        #expect(MacSetupCommand.line == brain + "-only")
        #expect(doc.contains("Open Amika on the iPhone: it walks you through the rest (her mind, the Watch, the Mac if you want it)"))
    }

    /// E4 (the reviewer's probe): after Later the Watch does not keep saying "Finish setup on your iPhone".
    @Test func afterLaterTheWatchDoesNotKeepSayingFinishSetup() {
        let stage = SetupStage.of(firstRunDone: true, mind: .notAsked(bytes: 2_489_757_856), macPaired: false, readySince: 0)
        let aMonthOn = Date(timeIntervalSince1970: 86_400 * 30)
        #expect(SetupWatchLine.text(stage, now: aMonthOn) != SetupWatchLine.finish)
        for failure in [ModelFetchFailure.checksum, .network, .notAllowed, .disk] {
            #expect(SetupStage.of(firstRunDone: true, mind: .failed(failure), macPaired: false, readySince: 5) == .ready(since: 0))
        }
        // Not a nag (the lead): after Later or a stopped download the Watch says nothing at all, even before an hour.
        let soon = Date(timeIntervalSince1970: 60)
        #expect(SetupWatchLine.text(SetupStage.of(firstRunDone: true, mind: .notAsked(bytes: 1), macPaired: false,
                                                  readySince: 30), now: soon) == nil)
        #expect(SetupWatchLine.text(SetupStage.of(firstRunDone: true, mind: .failed(.network), macPaired: false,
                                                  readySince: 30), now: soon) == nil)
        // Her mind ready: "Ready", once (for an hour from readySince).
        #expect(SetupWatchLine.text(SetupStage.of(firstRunDone: true, mind: .ready, macPaired: false, readySince: 30),
                                    now: soon) == SetupWatchLine.ready)
        #expect(SetupStage.of(firstRunDone: false, mind: .ready, macPaired: true, readySince: 0) == .finishOnPhone)
    }

    /// E5 (the reviewer's probe): the Watch's answer after the 8 seconds still counts; an older hello's does not.
    @Test func aLateAnswerStillCounts() {
        var hello = SetupHello()
        let start = Date(timeIntervalSince1970: 1_000)
        #expect(hello.send(link: link, id: "h1", now: start) != nil)
        hello.tick(now: start.addingTimeInterval(SetupHello.timeout + 1))
        #expect(hello.state == .timedOut)
        hello.received(ackFor: "h1", now: start.addingTimeInterval(SetupHello.timeout + 2))
        #expect(hello.connected)
        // Try again sends a new id; the first hello's answer after that is ignored.
        var again = SetupHello()
        _ = again.send(link: link, id: "h1", now: start)
        again.tick(now: start.addingTimeInterval(SetupHello.timeout + 1))
        _ = again.send(link: link, id: "h2", now: start.addingTimeInterval(SetupHello.timeout + 3))
        #expect(!again.received(ackFor: "h1", now: start.addingTimeInterval(SetupHello.timeout + 4)) && !again.connected)
        #expect(again.received(ackFor: "h2", now: start.addingTimeInterval(SetupHello.timeout + 5)) && again.connected)
    }

    /// E7 (the reviewer's probe): before the first hello nothing says the Watch is "not answering".
    @Test func beforeTheFirstHelloNothingSaysNotAnswering() {
        let status = SetupStatus(SetupInputs(mind: .ready, watch: link, hello: .idle, mac: .notPaired, expiry: .unknown), now: now)
        #expect(status.row(.watch)?.line.contains("not answering") == false)
        #expect(status.row(.watch)?.action == nil)
    }

    /// E9: "Looking for your Watch..." offers no Try again (there is nothing to say hello to yet).
    @Test func lookingForTheWatchOffersNothingThatDoesNothing() {
        let off = WatchLink(supported: true, activated: false, paired: false, appInstalled: false, reachable: false)
        let row = SetupStatus(SetupInputs(mind: .ready, watch: off, mac: .notPaired, expiry: .unknown), now: now).row(.watch)
        #expect(row?.line == "Looking for your Watch..." && row?.action == nil)
    }

    /// E2: each way a download stops says its own why; only the checksum says "Nothing was kept"; a full disk says how
    /// much to free and offers Check again (not a Try again that fills the disk again).
    @Test func eachStoppedDownloadSaysWhy() {
        func row(_ failure: ModelFetchFailure, short: Int64? = nil) -> SetupRow? {
            SetupStatus(SetupInputs(mind: .failed(failure), spaceShortBy: short, watch: link, hello: .answered(at: now),
                                    mac: .notPaired, expiry: .unknown), now: now).row(.mind)
        }
        let lines = [ModelFetchFailure.checksum, .network, .notAllowed, .disk].compactMap { row($0)?.line }
        #expect(Set(lines).count == 4)
        #expect(lines.filter { $0.contains("Nothing was kept") } == [row(.checksum)?.line])
        #expect(row(.network)?.action == .retryMind && row(.notAllowed)?.action == .retryMind)
        let full = row(.disk, short: 300_000_000)
        #expect(full?.action == .checkSpace && full?.line.contains("Free") == true && full?.line.contains("300") == true)
        #expect(row(.disk)?.action == .retryMind, "room again (or not known): Try again")
        let setup = Self.source("AmikaPhone/Onboarding/PhoneSetup.swift")
        #expect(setup.contains("case .failed(.disk): short = MindSpace.shortBy("))
        #expect(Self.source("AmikaPhone/Onboarding/OnboardingViews.swift").contains("Text(SetupMind.failedLine(failure, shortBy: nil))"))
    }

    /// E3: the Watch's stage is remembered as sent only once it went, so it goes when the Watch app appears.
    @Test func theStageIsSentAgainOnceTheWatchAppAppears() {
        let setup = Self.source("AmikaPhone/Onboarding/PhoneSetup.swift")
        #expect(setup.contains("""
                if PhoneConnectivityManager.shared.pushSetup(.status(stage, timestamp: Date().timeIntervalSince1970)) {
                    lastStage = stage
                }
        """))
        let services = Self.source("AmikaPhone/Services/PhoneServices.swift")
        #expect(services.contains("WCSession.default.isWatchAppInstalled else { return false }"))
    }

    /// E10: Say hi's "Her mind" label only when her mind answered (mode .phone): the app passes the line's mode to
    /// OnboardingText.firstReplyWithNoMac, which labels "Her mind" for .phone only (FirstReplyWithNoMacTests).
    @Test func sayHiSaysHerMindOnlyWhenSheAnswered() {
        #expect(Self.source("AmikaPhone/Onboarding/PhoneOnboarding.swift")
            .contains("OnboardingText.firstReplyWithNoMac(reply: line.map { ($0.text, $0.mode) }"))
        #expect(OnboardingText.firstReplyWithNoMac(reply: ("Hi.", .lite), mind: .ready) == "Lite: Hi.")
    }

    static func source(_ path: String) -> String { EasySetupSourceTests.source(path) }
}

/// Home's "Her mind is ready" notice (SetupHomeCard, a success Banner with an OK glass button) measured from its own
/// tokens, in every phone theme and both appearances. At the accessibility sizes Apple's contrast audit does not
/// complete on that notice (-56 "Audit failed to complete in time", probe 47680948323, 4 of 4, 0 failures each time),
/// so this is its contrast check there (the lead's call); the audit still runs every other check on it, and contrast
/// at the default size. The audit's own read of the OK at a5002081 was 6.18:1, text L 0.357 (Brand.pink, the dark
/// accentText) on L 0.016 (the card's surface under the button's glass).
@Suite("Easy setup: her mind's ready notice passes 4.5:1 from its tokens")
struct SetupReadyNoticeContrastTests {
    @Test func noticeTitleAndOKPassAAOnTheCardInEveryPhoneTheme() {
        for theme in AmikaTheme.allCases {
            for scheme in [Scheme.light, .dark] {
                let p = AmikaPalette.phone(theme, scheme)
                // The button's glass over the card: up to a 10% white (dark) or black (light) veil, which the system
                // draws; each text is held to 4.5:1 on the bare card and on that veil both.
                let veil: RGB = scheme == .dark ? RGB("#FFFFFF") : RGB("#000000")
                let grounds: [(String, RGB)] = [("card", p.surface), ("card under glass", veil.over(p.surface, alpha: 0.1))]
                let texts: [(String, RGB)] = [("title (text)", p.text), ("OK (accentText, the app's tint)", p.accentText)]
                for (groundName, ground) in grounds {
                    for (textName, text) in texts {
                        let ratio = Contrast.ratio(text, ground)
                        #expect(ratio >= 4.5, "\(theme) \(scheme) \(textName) on \(groundName): \(ratio)")
                    }
                }
            }
        }
    }
}

/// Home's Setup card (SetupViews: palette text on the card's surface, AmikaCardButtonStyle's text on the surface,
/// AmikaButton's onAccent on accentFill) measured from its tokens in every phone theme and both appearances. At the
/// accessibility sizes Apple's contrast audit did not complete on the card either (probe 47693731443, light, -56 three
/// times, 0 failures each time), so this and the pixel measure in EasySetupUITests are its contrast check there.
@Suite("Easy setup: Home's Setup card passes 4.5:1 from its tokens")
struct SetupCardContrastTests {
    @Test func setupCardTextsAndButtonsPassAAInEveryPhoneTheme() {
        for theme in AmikaTheme.allCases {
            for scheme in [Scheme.light, .dark] {
                let p = AmikaPalette.phone(theme, scheme)
                let pairs: [(String, RGB, RGB)] = [("row title and line (text) on the card", p.text, p.surface),
                                                   ("Show all, Hide (card button text) on the card", p.text, p.surface),
                                                   ("the row's action (onAccent) on accentFill", p.onAccent, p.accentFill)]
                for (name, text, ground) in pairs {
                    let ratio = Contrast.ratio(text, ground)
                    #expect(ratio >= 4.5, "\(theme) \(scheme) \(name): \(ratio)")
                }
            }
        }
    }
}

/// The lead's gap check (docs/COMPANION_NEXT.md, problem 7 (a)): a person who never paired a Mac never sees Mac wording.
/// Read from the code: with no Mac and no Apple Intelligence, setup's "Say hi" could show "Lite: Bridge offline - Check
/// Mac is on" (PhoneOnboarding.tryOut, when the turn gave nothing or gave the Bridge's error line). What setup shows
/// is her mind's reply, a real Lite reply, or a plain line about her mind; never the Mac or the Bridge.
@Suite("Easy setup: the first reply with no Mac never speaks of a Mac")
struct FirstReplyWithNoMacTests {
    static let macWords = ["Mac", "Bridge", "PC is on"]

    static func hasMacWording(_ text: String) -> Bool { macWords.contains { text.contains($0) } }

    @Test func herMindsReplyIsShownAsHers() {
        let shown = OnboardingText.firstReplyWithNoMac(reply: ("Hi! Nice to meet you.", .phone), mind: .ready)
        #expect(shown == "Her mind: Hi! Nice to meet you.")
    }

    @Test func aRealLiteReplyIsShownAsLite() {
        let shown = OnboardingText.firstReplyWithNoMac(reply: ("Hello there.", .lite), mind: .downloading(percent: 40))
        #expect(shown == "Lite: Hello there.")
    }

    @Test(arguments: [nil, "Bridge offline - Check Mac is on", "Bridge offline - Check PC is on",
                      "Lite Amika: Mac asleep or out of reach. On-device, no memory or tools."])
    func noReplyOrAnErrorNeverShowsMacWording(_ text: String?) {
        let reply: (String, ReplyMode)? = text.map { ($0, .lite) }
        let states: [OnboardingText.FirstReplyMind] = [.ready, .downloading(percent: 40), .downloading(percent: nil),
                                                       .notDownloaded]
        for mind in states {
            let shown = OnboardingText.firstReplyWithNoMac(reply: reply, mind: mind)
            #expect(!Self.hasMacWording(shown), "\(mind): \(shown)")
            #expect(!shown.isEmpty)
        }
        #expect(OnboardingText.firstReplyWithNoMac(reply: reply, mind: .downloading(percent: 40))
            == "Her mind is still downloading (40%). She'll answer here as soon as it's ready.")
        #expect(OnboardingText.firstReplyWithNoMac(reply: reply, mind: .notDownloaded)
            == "Her mind isn't on this iPhone yet. Download it in Setup and she'll answer here.")
    }
    /// The lead's Task #4: Home's Show all sheet at the largest size, its Mac section, audited in the open (no
    /// firstGroupOnly, no ignore) and measured (MEASURE lines), in light and dark.
    @Test func showAllsMacSectionIsAuditedAndMeasuredAtTheLargestSize() throws {
        let url = DeleteAllTests.repo.appendingPathComponent("AmikaPhoneUITests/EasySetupUITests.swift")
        let ui = try String(contentsOf: url, encoding: .utf8)
        #expect(ui.contains("func testShowAllsMacSectionPassesTheAuditAtTheLargestSizeLight() throws { try auditShowAllsMac(scheme: \"light\") }"))
        #expect(ui.contains("func testShowAllsMacSectionPassesTheAuditAtTheLargestSizeDark() throws { try auditShowAllsMac(scheme: \"dark\") }"))
        let start = try #require(ui.range(of: "    private func auditShowAllsMac("))
        let end = try #require(ui.range(of: "    func testNewScreensPassTheAuditLight()", range: start.upperBound..<ui.endIndex))
        let body = String(ui[start.upperBound..<end.lowerBound])
        #expect(body.contains("Self.largest"))
        #expect(body.contains("showAll.tap()"))
        #expect(body.contains("try auditInGroups(app, [title], through: addMac, tag,"))
        #expect(!body.contains("firstGroupOnly"), "the Mac section is audited, not skipped")
        #expect(!body.contains("AUDIT-IGNORED"))
        #expect(body.contains("AUDIT-EASYSETUP-MEASURE"))
        #expect(body.contains("budget = (600, 500)"))
        #expect(body.contains("addMac.isHittable"))
        // Compile 49082925229: the audit failed first and no MEASURE line printed. The measure comes before the audit.
        let measure = try #require(body.range(of: "print(\"AUDIT-EASYSETUP-MEASURE"))
        let audited = try #require(body.range(of: "try auditInGroups("))
        #expect(measure.lowerBound < audited.lowerBound, "the measure prints before the audit")
    }

    /// The lead's ruling after Compile 49082925229: one exception, by geometry only. Crossing the navigation bar's lower
    /// edge sets a contrast failure aside; wholly below it fails; wholly above it is not this rule.
    @Test func theBarEdgeRuleSetsAsideOnlyAFrameCrossingTheEdge() {
        let edge = 130.0
        #expect(AuditBarEdge.crosses(top: 31.3, bottom: 156.7, edge: edge), "Compile 49082925229's 'Apple Watch'")
        #expect(!AuditBarEdge.crosses(top: 160.7, bottom: 290, edge: edge), "wholly below: the failure stands")
        #expect(!AuditBarEdge.crosses(top: 130.0, bottom: 200, edge: edge), "starting on the edge: wholly below")
        #expect(!AuditBarEdge.crosses(top: 129.7, bottom: 200, edge: edge), "within half a point: wholly below")
        #expect(!AuditBarEdge.crosses(top: 20, bottom: 129.8, edge: edge), "wholly above: not this rule")
        #expect(!AuditBarEdge.crosses(top: 20, bottom: 130.4, edge: edge), "ending within half a point: not this rule")
    }

    /// The lead's ruling (b) after Compile 49596890056: inside a large sheet over the tab bar, the zone ends at the
    /// sheet's own floor (the window's bottom less the home indicator, no band); a bar at the sheet's bottom brings its
    /// band back; with no sheet, every screen keeps the tab bar's top less the band (791 - 83 on the probe's simulator).
    @Test func theZonesFloorIsTheSheetsOwnOnlyWhileASheetCoversTheTabBar() {
        let down = AuditZone.bottom(windowBottom: 874, tabBarTop: 791, band: 83, sheetCoversTabBar: false, sheetBottomBarTop: nil)
        #expect(down.floor == 791 && down.bottom == 708, "sheet down: the tab bar's band")
        let up = AuditZone.bottom(windowBottom: 874, tabBarTop: 791, band: 83, sheetCoversTabBar: true, sheetBottomBarTop: nil)
        #expect(up.floor == 840 && up.bottom == 840, "sheet up: the window less the home indicator, no band")
        #expect(up.bottom >= 804, "Compile 49596890056's section end, 804, fits")
        let barred = AuditZone.bottom(windowBottom: 874, tabBarTop: 791, band: 83, sheetCoversTabBar: true, sheetBottomBarTop: 790)
        #expect(barred.floor == 790 && barred.bottom == 707, "a bar at the sheet's bottom: its band again")
        let noBar = AuditZone.bottom(windowBottom: 874, tabBarTop: nil, band: 83, sheetCoversTabBar: false, sheetBottomBarTop: nil)
        #expect(noBar.floor == 874 && noBar.bottom == 791, "no tab bar and no sheet: the window's bottom less the band")
    }

    /// The sheet's floor is set only in the Show all test, only after the tab bar was found not hittable, with both
    /// conditions asserted and printed, and cleared when the sheet goes; the audit then judges against no tab bar.
    @Test func theSheetFloorIsShowAllsAloneAndChecked() throws {
        let url = DeleteAllTests.repo.appendingPathComponent("AmikaPhoneUITests/EasySetupUITests.swift")
        let ui = try String(contentsOf: url, encoding: .utf8)
        #expect(ui.components(separatedBy: "sheetCover = SheetCover(").count == 2, "one place sets the sheet's floor")
        let from = try #require(ui.range(of: "    private func auditShowAllsMac("))
        let to = try #require(ui.range(of: "    func testNewScreensPassTheAuditLight()", range: from.upperBound..<ui.endIndex))
        let body = String(ui[from.lowerBound..<to.lowerBound])
        #expect(body.contains("if !tabBarHittable { sheetCover = SheetCover(bottomBarTop: bottomBars.map { $0.minY }.min()) }"))
        #expect(body.contains("XCTAssertFalse(tabBarHittable,") && body.contains("XCTAssertTrue(bottomBars.isEmpty,"))
        #expect(body.contains("sheet floor: tab bar") && body.contains("defer { sheetCover = nil }"))
        let set = try #require(body.range(of: "sheetCover = SheetCover("))
        let measure = try #require(body.range(of: "place(app, title, addMac, \"\\(tag)-measure\")"))
        #expect(set.lowerBound < measure.lowerBound, "set before the measure")
        #expect(ui.contains("sheetCoversTabBar: sheetCover != nil"), "the zone reads it through AuditZone")
        #expect(ui.contains("tabBar: auditTabBar(app), in: self"), "the audit's rules judge against no covered tab bar")
    }

    /// The exception is the Show all test's alone, contrast only, by frame never by label, and printed as AUDIT-IGNORED
    /// with the measured ratio and the frame.
    @Test func theBarEdgeExceptionIsShowAllsAloneAndContrastOnly() throws {
        let url = DeleteAllTests.repo.appendingPathComponent("AmikaPhoneUITests/EasySetupUITests.swift")
        let ui = try String(contentsOf: url, encoding: .utf8)
        #expect(ui.components(separatedBy: "barEdge: Double(").count - 1 == 1, "one caller passes a bar edge")
        let start = try #require(ui.range(of: "    private func auditShowAllsMac("))
        let caller = try #require(ui.range(of: "barEdge: Double(sheetBar.maxY))"))
        #expect(start.lowerBound < caller.lowerBound, "the caller is the Show all test")
        let judgeStart = try #require(ui.range(of: "        func judge(_ screenPass: String, _ tabBar: CGRect)"))
        let judgeEnd = try #require(ui.range(of: "        for (pass, types) in passes", range: judgeStart.upperBound..<ui.endIndex))
        let judge = String(ui[judgeStart.upperBound..<judgeEnd.lowerBound])
        #expect(judge.contains("guard let edge = barEdge else { return nil }"), "no bar edge, no judge: the shared rules")
        #expect(judge.contains("if issue.auditType == .contrast, let element = issue.element, element.exists {"))
        #expect(judge.contains("AuditBarEdge.crosses(top: Double(f.minY), bottom: Double(f.maxY), edge: edge)"))
        #expect(!judge.contains(".label"), "by geometry only, never by label")
        #expect(judge.contains("print(\"AUDIT-IGNORED (crosses the navigation bar's lower edge"))
        #expect(judge.contains("measured \\(ratio)"))
        #expect(judge.contains("frame=\\(f)"))
        #expect(judge.contains("_ = AuditRules.handle(issue, prefix: \"AUDIT-EASYSETUP\""), "everything else: the shared rules")
    }
}

/// The lead's gap check, problem 7 (c): the crisis card's helpline country is asked in first run, one screen, skippable,
/// suggested from the device's region, so the card's numbers are right from the first day. Codes only; no person's
/// detail.
@Suite("Easy setup: the helpline country in first run")
struct CrisisCountryStepTests {
    static func atCountryStep() -> OnboardingFlow {
        var flow = OnboardingFlow()
        flow.skipChecksScreen()
        for event in [OnboardingEvent.next, .next, .chooseMind(.download), .answered(granted: true), .next, .next, .next,
                      .next] {
            flow.handle(event)
        }
        return flow
    }

    @Test func itComesAfterTryAndBeforeTheDefaults() {
        let flow = Self.atCountryStep()
        #expect(flow.step == .crisisCountry)
        #expect(flow.canGoNext && flow.canSkip)
        #expect(OnboardingText.title(.crisisCountry) == "Your helpline country")
        #expect(flow.position?.index == 9 && flow.position?.count == 10)
    }

    @Test func continueSavesOnlyARowThePersonPicked() {
        var flow = Self.atCountryStep()
        let handled = flow.handle(.chooseCrisisCountry("ca"))
        #expect(handled)
        #expect(flow.settings.crisisCountry == "CA" && flow.step == .defaults)
        #expect(CrisisCountry.resolve(setting: flow.settings.crisisCountry).source == .chosen)
        #expect(AmikaSettings(wc: flow.settings.wcDictionary()).crisisCountry == "CA", "the picked row reaches the Watch")
    }

    /// Round 41-1 (the lead's MUST for D-441): Continue on the row as it opened saves nothing, on the iPhone or the
    /// Watch, so a later region is followed; in a region not in the table the card keeps "Choose your country".
    @Test func continueUntouchedSavesNoCountryAndALaterRegionIsFollowed() {
        var flow = Self.atCountryStep()
        let handled = flow.handle(.chooseCrisisCountry(OnboardingText.crisisCountryUntouched))
        #expect(handled && flow.step == .defaults)
        #expect(flow.settings.crisisCountry == "", "nothing saved on the iPhone")
        let watch = AmikaSettings(wc: flow.settings.wcDictionary())
        #expect(watch.crisisCountry == "", "nothing saved on the Watch")
        for settings in [flow.settings, watch] {
            #expect(CrisisCountry.resolve(setting: settings.crisisCountry, region: "GB").helpline.code == "GB")
            #expect(CrisisCountry.resolve(setting: settings.crisisCountry, region: "CA").helpline.code == "CA", "a move is followed")
            #expect(CrisisCountry.resolve(setting: settings.crisisCountry, region: "AQ").source == .noRegionMatch)
        }
        let unlisted = CrisisCard.forReply(CareNotice(categories: [.selfHarm]), settings: flow.settings, region: "AQ")
        #expect(unlisted?.countryNote.contains("Choose your country in Settings") == true, "\(unlisted?.countryNote ?? "no card")")
        // The row names what it shows, from the region, without saving it.
        #expect(CrisisCountry.settingsName(OnboardingText.crisisCountryUntouched, region: "GB") == "United Kingdom (from your region)")
    }

    @Test func skipLeavesNothingChosenAndTheCardsStatedDefault() {
        var flow = Self.atCountryStep()
        let handled = flow.handle(.skip)
        #expect(handled)
        #expect(flow.settings.crisisCountry == "" && flow.step == .defaults)
        #expect(CrisisCountry.resolve(setting: flow.settings.crisisCountry, region: "AQ").source == .noRegionMatch)
    }

    @Test func theSuggestionFollowsTheRegion() {
        #expect(OnboardingText.crisisCountrySuggestion(region: "GB") == "GB")
        #expect(OnboardingText.crisisCountrySuggestion(region: "US") == "US")
        #expect(OnboardingText.crisisCountrySuggestion(region: "uk") == "GB")
        #expect(OnboardingText.crisisCountrySuggestion(region: "AQ") == HelplineTable.internationalCode)  // not in the table
        #expect(OnboardingText.crisisCountrySuggestion(region: nil) == HelplineTable.internationalCode)  // unknown: never one country's numbers
        #expect(OnboardingText.crisisCountrySuggestion(region: "001") == HelplineTable.internationalCode)  // not a country
    }

    @Test func aFlowSavedBeforeTheStepStillDecodesAndGoesOn() throws {
        var flow = OnboardingFlow()
        flow.skipChecksScreen()
        for event in [OnboardingEvent.next, .next, .chooseMind(.later), .answered(granted: true), .next, .next, .next] {
            flow.handle(event)
        }
        #expect(flow.step == .demo)
        let decoded = try JSONDecoder().decode(OnboardingFlow.self, from: JSONEncoder().encode(flow))
        var resumed = decoded
        let handled = resumed.handle(.next)
        #expect(handled && resumed.step == .crisisCountry)
    }
}

/// The lead's no-Mac walk: the Watch's "Bridge offline" banner comes only from a bridgeStatus message, and the iPhone
/// sends one only with a Mac paired.
@Suite("Easy setup: the Bridge's status reaches the Watch only with a Mac")
struct BridgeStatusReportTests {
    @Test func noKeyNoMessage() {
        for key in ["", "  ", "\n"] {
            for up in [true, false] {
                #expect(BridgeStatusReport.message(apiKey: key, bridgeUp: up, brainUp: up) == nil, "key '\(key)'")
            }
        }
    }

    @Test func aKeySendsTheStatusAsMeasured() {
        let sent = BridgeStatusReport.message(apiKey: "made-up-key", bridgeUp: false, brainUp: true, id: "s1", at: 7)
        #expect(sent == .bridgeStatus(BridgeStatus(id: "s1", timestamp: 7, bridgeConnected: false, openAmikaConnected: true)))
    }
}

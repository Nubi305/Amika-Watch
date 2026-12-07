import Foundation
import Testing
@testable import AmikaCore

@Suite("First-run screens: texts, the gate, the Watch's first run, Demo Mode for real (spec 16.2, 16.15, 19.3, 20.2, 20.3)")
struct OnboardingScreensTests {
    let okTest = ConnectionTest(bridge: .ok, openAmika: .ok)

    @Test func theDisclaimerIsItsOwnStepAndCannotBeSkippedIntoDemoMode() {
        var flow = OnboardingFlow()
        flow.skipChecksScreen()
        #expect(flow.step == .welcome)
        flow.skipChecksScreen()
        #expect(flow.step == .welcome, "only the checks screen is skipped")
        flow.handle(.next)
        #expect(flow.step == .disclaimer && !flow.canUseDemoMode && flow.canGoNext)
        let skipped = flow.handle(.useDemoMode)
        #expect(!skipped && flow.step == .disclaimer)
        flow.handle(.next)
        #expect(flow.step == .mind && !flow.canUseDemoMode, "Later is the way on here")
    }

    @Test func theTermsSayWhatTheSpecAsks() {
        // 16.15-b: personal use, not for children, not medical advice, an AI, not a human or a therapist.
        let terms = OnboardingText.terms.joined(separator: " ")
        for words in ["AI", "not a human", "therapist", "medical advice", "not for children", "personal", "Delete All"] {
            #expect(terms.contains(words), "\(words)")
        }
        #expect(OnboardingText.title(.disclaimer) == "Before we start")
        #expect(OnboardingText.title(.welcome) == OnboardingFlow.welcomeTitle)
        #expect(OnboardingText.title(.permission(.camera)) == "Camera")
    }

    @Test func theMicrophoneStepSaysAudioIsProcessedAndDeleted() {
        // 20.3 Recording Consent.
        let note = OnboardingPermission.microphone.note ?? ""
        #expect(note.contains("listens when you tap Talk") && note.contains("processed and deleted") && note.contains("never stored"))
    }

    @Test func aPermissionOfTheOtherDeviceIsExplainedHereAndAskedThere() {
        #expect(OnboardingText.permissionButton(.notifications, on: .phone) == "Allow")
        #expect(OnboardingText.permissionButton(.camera, on: .phone) == "Allow")
        #expect(OnboardingText.permissionButton(.microphone, on: .phone) == "Continue")
        #expect(OnboardingText.permissionButton(.microphone, on: .watch) == "Allow")
        #expect(OnboardingText.permissionButton(.health, on: .phone) == "Turn on Health Context")
        #expect(OnboardingText.askedLater(.microphone, on: .phone)?.contains("Watch asks") == true)
        #expect(OnboardingText.askedLater(.microphone, on: .watch) == nil)
        #expect(OnboardingText.askedLater(.health, on: .phone)?.hasPrefix("Off unless you turn it on") == true)
        #expect(OnboardingText.askedLater(.notifications, on: .phone) == nil)
        #expect(OnboardingText.localNetworkWhy.contains("local network") && OnboardingText.localNetworkWhy.contains("Bridge"))
    }

    @Test func healthStaysOffWhenSkippedOrRefused() {
        for event in [OnboardingEvent.skip, .answered(granted: false)] {
            // A flow saved on Health by the version before (Health is now asked at first use) still answers it.
            var flow = OnboardingFlow.saved(at: .permission(.health),
                                            from: OnboardingFlow(known: [.notifications: .granted, .microphone: .later]))
            #expect(flow.step == .permission(.health))
            flow.handle(event)
            #expect(!flow.settings.healthContext && flow.step == .watch, "Camera is asked at first use, not next")
        }
    }

    @Test func progressCountsOnlyTheScreensThisFlowShows() {
        var flow = OnboardingFlow()
        #expect(flow.position == nil, "the checks run behind Welcome")
        flow.skipChecksScreen()
        // Welcome, disclaimer, her mind, Notifications and Microphone (Health and Camera at first use, mail is the
        // Mac's), Watch, Mac, Try, the helpline country, defaults.
        #expect(flow.position?.index == 1 && flow.position?.count == 10)
        #expect(OnboardingText.progress((2, 10)) == "Step 2 of 10")
        for event in [OnboardingEvent.next, .next, .chooseMind(.later), .answered(granted: true), .next, .next] {
            flow.handle(event)
        }
        #expect(flow.step == .mac && flow.position?.index == 7 && flow.position?.count == 10)
        flow.handle(.addMac)  // the Bridge and mail join the count
        #expect(flow.step == .bridgeSetup && flow.position?.index == 8 && flow.position?.count == 12)
        flow.handle(.useDemoMode)
        #expect(flow.position == nil && flow.mode == .demo)

        var known = OnboardingFlow(known: [.notifications: .granted, .camera: .denied])
        known.skipChecksScreen()
        #expect(known.position?.count == 9)
        let onHealth = OnboardingFlow.saved(at: .permission(.health), from: OnboardingFlow())
        #expect(onHealth.position?.index == 6 && onHealth.position?.count == 11, "an old flow on Health counts it")
        let moved = OnboardingFlow.reonboarding(settings: AmikaSettings(), known: [:])
        #expect(moved.position?.index == 1 && moved.position?.count == 1)
    }

    @Test func checkLinesSayWhatToFix() {
        #expect(OnboardingText.checkLine(.watchPaired, .ok) == "Watch paired: OK")
        #expect(OnboardingText.checkLine(.bridgeReachable, .unknown) == "Bridge reachable: not checked yet")
        #expect(OnboardingText.checkLine(.openAmikaUp, .failed).contains(OnboardingCheck.openAmikaUp.fix))
    }

    @Test func firstRunIsOnOnADeviceAndOptInInTheSimulator() {
        #expect(OnboardingGate.isEnabled(arguments: [], simulator: false))
        #expect(!OnboardingGate.isEnabled(arguments: ["-AmikaSkipOnboarding"], simulator: false))
        #expect(!OnboardingGate.isEnabled(arguments: [], simulator: true), "other UI tests launch straight into the app")
        #expect(!OnboardingGate.isEnabled(arguments: ["-AmikaUITest"], simulator: true))
        #expect(OnboardingGate.isEnabled(arguments: ["-AmikaResetOnboarding"], simulator: true))
        #expect(OnboardingGate.isEnabled(arguments: ["-AmikaOnboarding"], simulator: true))
        #expect(OnboardingGate.resets(arguments: ["-AmikaResetOnboarding"]) && !OnboardingGate.resets(arguments: ["-AmikaOnboarding"]))
        #expect(OnboardingGate.shows(finished: false, arguments: [], simulator: false))
        #expect(!OnboardingGate.shows(finished: true, arguments: [], simulator: false))
        #expect(!OnboardingGate.shows(finished: false, arguments: [], simulator: true))
    }

    @Test func deleteAllRemovesTheSavedFlowSoFirstRunStartsAgain() {
        // Spec 20.2: the saved flow is one more key of the app's defaults, and not a kept one.
        #expect(DeleteAll.keysToRemove(from: [OnboardingGate.defaultsKey, "amika.bridgeURL"]) == [OnboardingGate.defaultsKey])
        #expect(OnboardingGate.shows(finished: false, arguments: [], simulator: false))
    }

    @Test func nothingAsksWhileFirstRunIsOnScreen() {
        #expect(!OnboardingGate.mayAskInContext(firstRunOnScreen: true))
        #expect(OnboardingGate.mayAskInContext(firstRunOnScreen: false), "the fallback ask for a skipped step")
    }

    @Test func theWatchFirstRunAsksItsTwoPromptsInOrder() throws {
        var run = WatchFirstRun()
        #expect(run.step == .welcome && run.permission == nil)
        let early = run.handle(.skip)
        #expect(!early && run.step == .welcome)
        run.handle(.next)
        #expect(run.step == .disclaimer)
        run.handle(.next)
        #expect(run.step == .notifications && run.permission == .notifications)
        let next = run.handle(.next)
        #expect(!next, "a prompt step needs an answer or Not now")
        run.handle(.answered(granted: true))
        #expect(run.step == .microphone && run.permission == .microphone)
        let restored = try JSONDecoder().decode(WatchFirstRun.self, from: try JSONEncoder().encode(run))
        #expect(restored == run, "resumes where it stopped")
        run.handle(.skip)
        #expect(run.isDone && run.answers == [.notifications: .granted, .microphone: .skipped])
    }

    @Test func theWatchFirstRunLeavesOutAnsweredPrompts() {
        var both = WatchFirstRun(known: [.notifications: .granted, .microphone: .denied])
        both.handle(.next)
        both.handle(.next)
        #expect(both.isDone)
        var mic = WatchFirstRun(known: [.notifications: .denied])
        mic.handle(.next)
        mic.handle(.next)
        #expect(mic.step == .microphone)
        mic.handle(.answered(granted: false))
        #expect(mic.isDone && mic.answers[.microphone] == .denied)
        var notes = WatchFirstRun(known: [.microphone: .granted])
        notes.handle(.next)
        notes.handle(.next)
        #expect(notes.step == .notifications)
        notes.handle(.skip)
        #expect(notes.isDone)
    }

    @Test func demoModeShowsTheMockDigestOnlyWhenThereIsNoRealOne() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let zone = try #require(TimeZone(identifier: "UTC"))
        #expect(DemoMode.shownDigest(real: nil, demoMode: false, bridgeConfigured: false, now: now, timeZone: zone) == nil)
        let mock = try #require(DemoMode.shownDigest(real: nil, demoMode: true, bridgeConfigured: false, now: now, timeZone: zone))
        #expect(DemoMode.isDemo(mock) && mock.items.count == 3 && mock.items.allSatisfy(DemoMode.isDemo))
        var real = mock
        real.digestId = "d-1"
        real.items = [DigestItem(id: "t-1", senderName: "A", senderEmail: "a@example.com", subject: "s", snippet: "x",
                                 urgency: .waiting, urgencyReason: "", receivedAt: mock.timestamp, source: .gmail)]
        let shown = try #require(DemoMode.shownDigest(real: real, demoMode: true, bridgeConfigured: true, now: now, timeZone: zone))
        #expect(shown == real && !DemoMode.isDemo(shown) && !DemoMode.isDemo(real.items[0]), "mock is never mixed with real")
        #expect(DemoMode.label == "Demo" && DemoMode.replyNotSent.contains("nothing was sent"))
    }

    @Test func theWatchIsInDemoModeWithNoDigestAndNoBridge() {
        #expect(DemoMode.watchShouldUse(iPhoneReachable: false, bridgeConnected: true, hasRealDigest: false))
        #expect(DemoMode.watchShouldUse(iPhoneReachable: true, bridgeConnected: false, hasRealDigest: false))
        #expect(!DemoMode.watchShouldUse(iPhoneReachable: true, bridgeConnected: true, hasRealDigest: false))
        #expect(!DemoMode.watchShouldUse(iPhoneReachable: false, bridgeConnected: false, hasRealDigest: true))
        #expect(DemoMode.watchLine.contains("Demo Mode"))
    }

    @Test func everyStepHasATitleAndEveryTryAName() {
        let steps: [OnboardingStep] = [.welcome, .disclaimer, .bridgeSetup, .demo, .defaults] + OnboardingPermission.allCases.map { .permission($0) }
        #expect(steps.allSatisfy { !OnboardingText.title($0).isEmpty })
        #expect(DemoTry.allCases.allSatisfy { !OnboardingText.tryTitle($0).isEmpty })
    }
}

@Suite("Onboarding texts: the computer is a Mac")
struct OnboardingMacTextTests {
    @Test("No first-run text says PC")
    func noPC() {
        var texts = OnboardingText.terms + [
            OnboardingText.bridgeWhy, OnboardingText.localNetworkWhy, OnboardingText.pairByCode, OnboardingText.welcomeBody,
            DemoMode.digestNote, DemoMode.lookLine, DemoMode.watchLine, WatchFirstRun.setupHint,
        ]
        texts += ConnectionTest.hints(for: .unreachable("x"))
        texts += OnboardingCheck.allCases.map(\.fix)
        for permission in OnboardingPermission.allCases {
            texts += [permission.why, permission.note, OnboardingText.askedLater(permission, on: .phone)].compactMap { $0 }
        }
        for text in texts {
            #expect(text.range(of: #"\bPC\b"#, options: .regularExpression) == nil, "\(text)")
        }
        #expect(OnboardingText.pairByCode.contains("Mac"))
    }
}

@Suite("Onboarding: review of v15-onboarding")
struct OnboardingReviewTests {
    private func atBridge(settings: AmikaSettings = AmikaSettings()) -> OnboardingFlow {
        var flow = OnboardingFlow(known: Dictionary(uniqueKeysWithValues: OnboardingPermission.allCases.map { ($0, .granted) }),
                                  settings: settings)
        flow.handle(.next)
        flow.handle(.next)
        flow.handle(.next)
        flow.handle(.chooseMind(.later))
        flow.handle(.next)
        flow.handle(.addMac)
        return flow
    }

    @Test("Skipping Health turns Health Context off, also when it was on before")
    func healthSkipTurnsOff() {
        var settings = AmikaSettings()
        settings.healthContext = true
        var flow = OnboardingFlow.saved(at: .permission(.health),
                                        from: OnboardingFlow(known: [.notifications: .granted, .microphone: .granted],
                                                             settings: settings))
        #expect(flow.step == .permission(.health))
        flow.handle(.skip)
        #expect(flow.settings.healthContext == false)
        #expect(flow.answers[.health] == .skipped)
    }

    @Test("Once the Bridge answered, Demo Mode is not offered and the flow ends live")
    func noDemoAfterPassingTest() {
        var flow = atBridge()
        #expect(flow.step == .bridgeSetup)
        #expect(flow.canUseDemoMode)
        flow.handle(.tested(ConnectionTest(bridge: .ok, openAmika: .ok)))
        #expect(!flow.canUseDemoMode)
        let refused = flow.handle(.useDemoMode)
        #expect(!refused)
        flow.handle(.next)
        #expect(!flow.canUseDemoMode)
        flow.handle(.next)
        let refusedAgain = flow.handle(.useDemoMode)
        #expect(!refusedAgain)
        flow.handle(.next)  // the helpline country
        flow.handle(.next)
        #expect(flow.mode == .live)
    }

    @Test("A resumed flow tests the Bridge again before Continue")
    func resumedForgetsTheTest() throws {
        var flow = atBridge()
        flow.handle(.tested(ConnectionTest(bridge: .ok, openAmika: .ok)))
        var saved = try JSONDecoder().decode(OnboardingFlow.self, from: JSONEncoder().encode(flow))
        saved.resumed()
        #expect(saved.step == .bridgeSetup)
        #expect(!saved.canGoNext)
        // Past the Bridge step the result is kept: it decides live or demo at Finish.
        flow.handle(.next)
        flow.resumed()
        #expect(flow.connection?.bridgeOK == true)
    }

    @Test("Finished is its own flag; an install paired before first-run existed counts as finished")
    func finishedFlag() {
        #expect(OnboardingGate.finishedKey != OnboardingGate.defaultsKey)
        #expect(!DeleteAll.keptKeys.contains(OnboardingGate.finishedKey))
        #expect(OnboardingGate.countsAsFinished(finishedFlag: true, hasSavedFlow: false, bridgeKeySaved: false, arguments: []))
        #expect(OnboardingGate.countsAsFinished(finishedFlag: false, hasSavedFlow: false, bridgeKeySaved: true, arguments: []))
        #expect(!OnboardingGate.countsAsFinished(finishedFlag: false, hasSavedFlow: false, bridgeKeySaved: false, arguments: []))
        // After Delete All a fresh flow is saved and the key is still in the Keychain: first-run starts again.
        #expect(!OnboardingGate.countsAsFinished(finishedFlag: false, hasSavedFlow: true, bridgeKeySaved: true, arguments: []))
        #expect(!OnboardingGate.countsAsFinished(finishedFlag: true, hasSavedFlow: true, bridgeKeySaved: true,
                                                 arguments: [OnboardingGate.resetArgument]))
    }

    @Test("After Delete All first-run waits for a tab change or a return from the background")
    func restartAfterDeleteAll() {
        #expect(!OnboardingGate.restartsAfterDeleteAll(tabChanged: false, cameBackFromBackground: false))
        #expect(OnboardingGate.restartsAfterDeleteAll(tabChanged: true, cameBackFromBackground: false))
        #expect(OnboardingGate.restartsAfterDeleteAll(tabChanged: false, cameBackFromBackground: true))
    }

    @Test("A paired user whose Bridge is out of reach never sees the mock digest")
    func noMockDigestWhenPaired() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(DemoMode.shownDigest(real: nil, demoMode: true, bridgeConfigured: true, now: now, timeZone: .gmt) == nil)
        #expect(DemoMode.shownDigest(real: nil, demoMode: true, bridgeConfigured: false, now: now, timeZone: .gmt) != nil)
    }
}

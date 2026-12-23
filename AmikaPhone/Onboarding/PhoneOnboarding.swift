// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// First run on the iPhone (spec 16.2, 19.3; docs/briefs/onboarding.md). The steps, their order, the skips and every
// text are AmikaCore's (OnboardingFlow, OnboardingText, OnboardingGate: tested on Linux); this wires them to the
// system prompts, the Bridge and the saved state. The screens are OnboardingViews.swift.
import AVFoundation
import Foundation
import Observation
import UserNotifications
import WatchConnectivity
import AmikaCore

@MainActor
@Observable
final class PhoneOnboarding {
    static let shared = PhoneOnboarding()

    /// The flow on screen; nil when first-run is not showing.
    private(set) var flow: OnboardingFlow?
    private(set) var testing = false
    /// She is saying her welcome line (the avatar talks).
    private(set) var speaking = false
    private(set) var busyTry: DemoTry?
    private(set) var tryResults: [DemoTry: String] = [:]
    /// The mock digest's rows under "Try Digest" (empty when the real digest answered).
    private(set) var tryDigestItems: [DigestItem] = []

    @ObservationIgnored private weak var model: PhoneModel?
    @ObservationIgnored private let voice = PhoneVoice()
    @ObservationIgnored private let arguments = ProcessInfo.processInfo.arguments
    /// Delete All happened: first-run starts again once the user leaves its result (spec 20.2).
    @ObservationIgnored private var restartPending = false

    private init() {}

    /// UI tests: no system prompts, no network, no sound.
    private var uiTest: Bool { arguments.contains("-AmikaUITest") }

    private static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    private var enabled: Bool { OnboardingGate.isEnabled(arguments: arguments, simulator: Self.isSimulator) }

    var isOnScreen: Bool { flow != nil }
    /// First run is behind the user: not on screen and not waiting to start again after Delete All (review S4: in
    /// that gap the Watch was told "Ready" with her file kept).
    var firstRunDone: Bool { flow == nil && !restartPending }

    /// Whether an in-context permission ask elsewhere in the app may show its system prompt now (OnboardingGate).
    var mayAskInContext: Bool { OnboardingGate.mayAskInContext(firstRunOnScreen: isOnScreen) }

    // MARK: - Start, resume, restart

    /// Called once from the app's init: shows first-run when it was never finished, where it stopped.
    func attach(_ model: PhoneModel) {
        self.model = model
        PhoneSetup.shared.attach(model)  // easy setup: the Watch's hello and line, the Setup card's inputs
        let defaults = UserDefaults.standard
        if OnboardingGate.resets(arguments: arguments) {
            defaults.removeObject(forKey: OnboardingGate.defaultsKey)
            defaults.removeObject(forKey: OnboardingGate.finishedKey)
        }
        var saved = Self.load()
        endedLive = saved?.endsLive ?? false  // an old Demo install (before her mind's step) is live now (N3)
        // Finished is its own flag (a saved flow from an older version may not decode); an install that was paired
        // before first-run existed counts as finished (OnboardingGate.countsAsFinished).
        let finished = saved?.step == .done || OnboardingGate.countsAsFinished(
            finishedFlag: defaults.bool(forKey: OnboardingGate.finishedKey),
            hasSavedFlow: defaults.data(forKey: OnboardingGate.defaultsKey) != nil,
            bridgeKeySaved: !model.apiKey.isEmpty, arguments: arguments)
        if finished, enabled { defaults.set(true, forKey: OnboardingGate.finishedKey) }
        guard OnboardingGate.shows(finished: finished, arguments: arguments, simulator: Self.isSimulator) else { return }
        saved?.resumed()  // the Bridge is tested again before [Continue]
        if Self.lookKept { saved?.lookIsKept() }  // her look came another way meanwhile: nothing to offer
        if let saved {
            flow = saved
            runChecks()
        } else {
            begin()
        }
    }

    /// Settings > "Show setup again", and a fresh start. Every screen shows again; a prompt the system has already
    /// answered comes back at once with that answer.
    func begin() {
        guard let model else { return }
        var fresh = OnboardingFlow(known: [:], settings: model.settings, device: .phone, offersLook: !Self.lookKept)
        fresh.skipChecksScreen()
        lookProblem = nil
        endedLive = false  // first run again (Show setup again, Delete All): it decides anew
        tryResults = [:]
        tryDigestItems = []
        flow = fresh
        UserDefaults.standard.removeObject(forKey: OnboardingGate.finishedKey)
        Self.save(fresh)
        runChecks()
    }

    /// Delete All removed the saved flow with every other key (DeleteAll.keysToRemove). First-run comes back when the
    /// user leaves Settings or returns to the app, not on top of the result line they are reading.
    func deletedAll() {
        restartPending = enabled
        PhoneSetup.shared.deletedAll()  // the card back on Home, no notice or sheet left from before (review S2)
        // A fresh saved flow: a relaunch before the user moves on starts first-run too, although the Bridge key is
        // still in the Keychain (OnboardingGate.countsAsFinished).
        if enabled, let model {
            // Delete All removed the pack too (ArtPackSync.deleteAll): her look's step is offered again.
            var fresh = OnboardingFlow(known: [:], settings: model.settings, device: .phone, offersLook: true)
            fresh.skipChecksScreen()
            Self.save(fresh)
        }
    }

    /// The user moved to another tab, or the app came back from the background (not from `.inactive` alone: Control
    /// Center or a Face ID sheet must not cover the result line).
    func userMovedOn(tabChanged: Bool, cameBackFromBackground: Bool) {
        guard restartPending, flow == nil,
              OnboardingGate.restartsAfterDeleteAll(tabChanged: tabChanged, cameBackFromBackground: cameBackFromBackground)
        else { return }
        restartPending = false
        begin()
    }

    /// Pairing by code inside first-run saved an address and a key: test them at once, so [Continue] shows without
    /// another tap on Test Connection.
    func pairedByCode() async {
        guard flow?.step == .bridgeSetup else { return }
        await testConnection()
    }

    /// Notifications for a post made outside first-run (an alert, a locked Look, an idea). While first-run is on
    /// screen nothing shows the system prompt before its "why": the post goes out only if already allowed.
    static func notificationsAllowed(options: UNAuthorizationOptions) async -> Bool {
        let center = UNUserNotificationCenter.current()
        if shared.mayAskInContext { return (try? await center.requestAuthorization(options: options)) ?? false }
        return await alreadyAllowed()
    }

    nonisolated static func alreadyAllowed() async -> Bool {
        // review-62: iOS's answer waited for at most AwaitBound.settings; without one the booking is tried, and iOS's
        // own answer to it (bounded too) says whether it took it: never "you turned it off" on a guess.
        await Deadline.value(within: AwaitBound.settings) { () async -> Bool? in
            await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
                UNUserNotificationCenter.current().getNotificationSettings { settings in
                    let status = settings.authorizationStatus
                    done.resume(returning: status == .authorized || status == .provisional)
                }
            }
        } ?? true
    }

    // MARK: - Events

    func send(_ event: OnboardingEvent) {
        guard var next = flow, next.handle(event) else { return }
        commit(next)
    }

    /// The defaults screen's toggles.
    var settings: AmikaSettings {
        get { flow?.settings ?? AmikaSettings() }
        set {
            guard var next = flow else { return }
            next.settings = newValue
            commit(next)
        }
    }

    private func commit(_ next: OnboardingFlow) {
        Self.save(next)
        guard next.step == .done else {
            flow = next
            return
        }
        UserDefaults.standard.set(true, forKey: OnboardingGate.finishedKey)
        endedLive = next.mode == .live
        flow = nil
        guard let model else { return }
        model.settings = next.settings
        model.pushSettings()
        if next.mode == .live {
            Task {
                await model.testConnection()
                await model.refreshDigest()
            }
        }
    }

    /// This install's first run finished live (her mind, Later on Lite, or a Mac). Then Demo Mode never shows: it is
    /// only for "Skip Setup, Use Demo Mode" (the lead's decision on review E1), and, as before easy setup, for an
    /// install that never ran first run (no Bridge key: the UI tests' launches, a build from before first run).
    private(set) var endedLive = false
    var skippedSetup: Bool { !endedLive }

    // MARK: - Her look (docs/briefs/first-run.md)

    /// Her art pack is kept on this iPhone (from a file or the Mac), or her 3D model is: her look's step has nothing
    /// to offer.
    static var lookKept: Bool { !ArtPackSync.shared.keptTargets.isEmpty || Her3DModel.shared.kept }

    /// The step's refusal: the importer's own sentence (ArtPackImport.sentence), or nil.
    private(set) var lookProblem: String?

    /// The step's import ended (HerLookViews.herLookPicker ran ArtPackSync.importPack, the Settings path): her new
    /// look shows on the same screen, then Continue; or the importer's sentence and the offer again.
    func lookImported(_ kept: Bool) {
        guard flow?.step == .look else { return }
        if kept {
            lookProblem = nil
            send(.lookAdded)
        } else {
            lookProblem = ArtPackSync.shared.lastProblem ?? ArtPackImport.sentence(.notAZip)
        }
    }

    /// What her look's step shows now.
    var lookStep: HerLookStep {
        HerLookStep.of(choice: flow?.lookChoice, importing: ArtPackSync.shared.importing, problem: lookProblem)
    }

    // MARK: - Her mind (docs/briefs/easy-setup.md)

    /// Her mind's step: Download asks MindDownload (size and licence were on screen; Wi-Fi unless cellular was
    /// allowed, D-290) and the flow goes on at once; Later goes on without.
    func chooseMind(download: Bool, allowCellular: Bool) {
        guard flow?.step == .mind else { return }
        if download { MindDownload.shared.accept(allowCellular: allowCellular) }
        send(.chooseMind(download ? .download : .later))
    }

    /// The Bridge answered in this first run (the Mac was added): Try her uses it.
    var bridgeLive: Bool { flow?.connection?.bridgeOK == true && !uiTest }

    // MARK: - Permissions, each asked from its own screen (spec 16.2 step 2)

    /// The main button of a permission screen.
    func allow(_ permission: OnboardingPermission) async {
        guard let flow, flow.step == .permission(permission) else { return }
        guard flow.asksHere(permission) else {
            send(.next)  // the Watch's prompt: explained here, asked there
            return
        }
        switch permission {
        case .notifications:
            let granted = uiTest ? true
                : ((try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false)
            send(.answered(granted: granted))
        case .camera:
            let granted = uiTest ? true : await CameraManager.authorization()
            send(.answered(granted: granted))
        case .health:
            send(.answered(granted: true))  // the switch; HealthKit's own prompt is the Watch's
        case .mail:
            send(.skip)  // connected on the Mac (OnboardingText.askedLater)
        case .microphone:
            send(.next)
        }
    }

    // MARK: - Step 0's checks and the Bridge step

    private func watchStatus() -> CheckStatus {
        guard !uiTest, WCSession.isSupported(), WCSession.default.activationState == .activated else { return .unknown }
        return WCSession.default.isPaired ? .ok : .failed
    }

    private func runChecks() {
        send(.checked([.watchPaired: watchStatus()]))
    }

    /// [Test Connection]: saves the address and key, asks the Bridge, shows its and OpenAmika's status or the exact
    /// error with how to fix it (ConnectionTest).
    func testConnection() async {
        guard let model, !testing else { return }
        testing = true
        defer { testing = false }
        model.saveConnection()
        let result: ConnectionTest
        if arguments.contains("-AmikaUITestBridgeOK") {
            result = ConnectionTest(bridge: .ok, openAmika: .ok)
        } else if uiTest {
            let down = BridgeError.unreachable("Could not connect to the server.")
            result = ConnectionTest.evaluate(health: .failure(down), keyCheck: .failure(down))
        } else {
            result = await Self.ask(model)
        }
        send(.tested(result))
        runChecks()
        if !uiTest { await model.testConnection() }  // the app's own status lines and the Watch
    }

    private static func ask(_ model: PhoneModel) async -> ConnectionTest {
        let client: BridgeClient
        do {
            client = try model.client()
        } catch {
            let refused = (error as? BridgeError) ?? .invalidResponse
            return ConnectionTest.evaluate(health: .failure(refused), keyCheck: .failure(refused))
        }
        let health: Result<HealthResponse, BridgeError>
        do {
            health = .success(try await client.health())
        } catch {
            health = .failure((error as? BridgeError) ?? .invalidResponse)
        }
        // /health needs no key, so a wrong key shows only on an authenticated call.
        let key: Result<Void, BridgeError>
        do {
            _ = try await client.settings()
            key = .success(())
        } catch {
            key = .failure((error as? BridgeError) ?? .invalidResponse)
        }
        return ConnectionTest.evaluate(health: health, keyCheck: key)
    }

    // MARK: - Her voice

    /// Welcome: she says hi when asked to (system voice; her own voice needs the Bridge).
    func sayHello() async {
        guard !speaking else { return }
        speaking = true
        if uiTest {
            try? await Task.sleep(for: .milliseconds(300))
        } else {
            await voice.say(text: OnboardingText.welcomeLine, audio: nil, speed: .normal)
        }
        speaking = false
    }

    // MARK: - Step 4: try her out

    /// Her mind's state for the no-Mac "Say hi" line: ready, downloading (with its percent when known), or not here.
    static func firstReplyMind(_ download: MindDownload) -> OnboardingText.FirstReplyMind {
        if download.ready { return .ready }
        guard download.running || download.done != nil else { return .notDownloaded }
        let total: Int = download.total
        let percent: Int? = download.done.flatMap { done in total > 0 ? min(99, done * 100 / total) : nil }
        return .downloading(percent: percent)
    }

    func tryOut(_ what: DemoTry) async {
        guard let model, let flow, flow.step == .demo, busyTry == nil else { return }
        busyTry = what
        defer { busyTry = nil }
        let live = flow.connection?.bridgeOK == true && !uiTest
        switch what {
        case .talk where !live:
            // No Mac: the path that is real now, on this iPhone (her mind when ready, else Lite), labelled. Never a
            // canned line shown as her mind. The turn speaks for itself as any typed turn does.
            // Her mind only when she answered (E10). A person who never paired a Mac never reads Mac wording here
            // (the lead's gap check, problem 7 (a)): no reply, or the Bridge's error line, becomes a plain line about
            // her mind instead (OnboardingText.firstReplyWithNoMac, AmikaCore's FirstReplyWithNoMacTests).
            let line = await model.firstRunPhoneTurn(DemoMode.sayHi)
            tryResults[.talk] = OnboardingText.firstReplyWithNoMac(reply: line.map { ($0.text, $0.mode) },
                                                                   mind: Self.firstReplyMind(MindDownload.shared))
            send(.tried(.talk))
        case .talk:
            let reply = await model.firstRunTalk(DemoMode.sayHi)
            let shown = reply ?? DemoMode.reply(to: DemoMode.sayHi)
            tryResults[.talk] = reply == nil ? "\(DemoMode.label): \(shown.text)" : shown.text
            send(.tried(.talk))
            if !uiTest {
                let audio = shown.audioBase64.flatMap { Data(base64Encoded: $0) }
                await voice.say(text: shown.text, audio: audio, speed: flow.settings.voiceSpeed)
            }
        case .look:
            if live {
                // The camera is asked at first use (easy setup): this tap on Look is that use, so lookNow asks.
                tryResults[.look] = await model.lookNow().description
            } else if flow.isLive {
                tryResults[.look] = LookWithMe.needsMac  // her mind, no Mac: Look needs the Mac; no photo
            } else {
                tryResults[.look] = "\(DemoMode.label): \(DemoMode.lookLine)"
            }
            send(.tried(.look))
        case .digest:
            if live, !flow.showsMockDigest { await model.refreshDigest(force: true) }
            if live, !flow.showsMockDigest, let real = model.digest {
                tryResults[.digest] = real.summary
                tryDigestItems = []
            } else {
                let mock = DemoMode.digest(now: Date(), timeZone: .current)
                // Her mind chosen with no Mac: made-up mail, labelled "Made up" (mail comes through the Mac).
                tryResults[.digest] = "\(flow.isLive ? OnboardingText.madeUp : DemoMode.label): \(mock.summary)"
                tryDigestItems = mock.items
            }
            send(.tried(.digest))
        }
    }

    // MARK: - Saved state (one UserDefaults key; Delete All removes it)

    private static func load() -> OnboardingFlow? {
        guard let data = UserDefaults.standard.data(forKey: OnboardingGate.defaultsKey) else { return nil }
        return try? JSONDecoder().decode(OnboardingFlow.self, from: data)
    }

    private static func save(_ flow: OnboardingFlow) {
        if let data = try? JSONEncoder().encode(flow) { UserDefaults.standard.set(data, forKey: OnboardingGate.defaultsKey) }
    }
}

// MARK: - What first-run and Demo Mode need from the model

extension PhoneModel {
    /// "Say hi" in first-run with the Bridge connected: one typed turn, shown on that screen only.
    func firstRunTalk(_ text: String) async -> TalkResponse? {
        let context = TalkContext(time: ISO8601.string(Date(), timeZone: .current), timezone: TimeZone.current.identifier,
                                  device: "phone", quietHours: settings.quietHours.contains(Date(), calendar: .current))
        guard let reply = try? await client().talk(TalkRequest(sessionId: "onboarding-\(UUID().uuidString)", text: text, context: context)) else { return nil }
        return careChecked(reply, id: nil, his: text)  // message E: her words pass the care check here too
    }

    /// "Say hi" in first-run with no Mac: one typed turn on this iPhone (her mind, else Lite), the way Chat sends it.
    /// Her reply line, or nil when none came within a minute.
    func firstRunPhoneTurn(_ text: String) async -> ChatLine? {
        let before = chat.count
        streaming.input = text
        sendTyped()
        for _ in 0..<600 {
            try? await Task.sleep(for: .milliseconds(100))
            if !phoneTurnActive, !streaming.isBusy { break }
        }
        return chat.dropFirst(before).last { $0.fromAmika }
    }

    /// Demo Mode for real (spec 16.2): the real digest when there is one, else in Demo Mode the mock one. Mail lives
    /// on the Mac: with no Mac set up the digest stays the labelled Demo one, also when her mind makes her live.
    var shownDigest: DigestResponse? {
        DemoMode.shownDigest(real: digest, demoMode: isDemoMode || apiKey.isEmpty, bridgeConfigured: !apiKey.isEmpty,
                             now: Date(), timeZone: .current)
    }

    var showsDemoDigest: Bool { shownDigest.map(DemoMode.isDemo) ?? false }

    /// app-pro step 2 (AmikaCore PhoneTabs): Digest is a tab only with mail behind it or in Demo Mode. With no Mac
    /// set up and her mind live there is nothing real to list, so there is no tab and no "2 need you" chip on Home.
    /// UI tests of the Digest's own screens ask for it by name (the launch argument -AmikaUITestDigestTab).
    var showsDigestTab: Bool {
        if ProcessInfo.processInfo.arguments.contains("-AmikaUITestDigestTab") { return true }
        return PhoneTabs.showsDigest(macSetUp: !apiKey.isEmpty, demoMode: isDemoMode, hasRealDigest: digest != nil)
    }
}

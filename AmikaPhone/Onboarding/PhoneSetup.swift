// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// Easy setup on the iPhone (docs/briefs/easy-setup.md): the inputs of AmikaCore SetupStatus, read from the app (her
// mind's download, free space, the Watch link and the hello's round trip, the Mac's pairing, the sideload expiry),
// the hello itself, the Watch's one status line (sent in the application context) and the "Her mind is ready" notice.
// Every decision is AmikaCore's (SetupStatus, SetupHello, SetupStage, MindSpace), tested on Linux. On a real iPhone
// and Watch: not measured (the round trip, the download's time, the notice).
import Foundation
import Observation
import UserNotifications
import WatchConnectivity
import AmikaCore

@MainActor
@Observable
final class PhoneSetup {
    static let shared = PhoneSetup()

    private enum Keys {
        /// When the iPhone first saw setup done (the Watch says "Ready" for a while after).
        static let readySince = "amika.setup.readySince"
        /// The Setup card was dismissed from Home (Settings > Setup always has it).
        static let dismissed = "amika.setup.dismissedFromHome"
        /// Real tasks step 3: "Turn on everything" walked the iOS permissions once.
        static let abilitiesWalked = "amika.setup.abilitiesWalked"
        /// ship-fix 7: the download whose "Her mind is ready" has not been shown yet (AmikaCore MindReadyNotice).
        static let mindAwaited = "amika.setup.mindAwaited"
    }

    private(set) var hello = SetupHello()
    private(set) var link = WatchLink(supported: false, activated: false, paired: false, appInstalled: false, reachable: false)
    private(set) var freeBytes: Int64?
    /// What the app may still allocate (os_proc_available_memory), nil off a device: her mind's memory check.
    private(set) var availableMemory: UInt64?
    /// "Her mind is ready": shown once per download (MindReadyNotice), never again at a later launch.
    var mindReadyNotice = false
    /// The Setup card's open sheet (her mind's card, the Mac, renewing the install).
    var sheet: SetupSheet?
    var dismissedFromHome = UserDefaults.standard.bool(forKey: Keys.dismissed) {
        didSet { UserDefaults.standard.set(dismissedFromHome, forKey: Keys.dismissed) }
    }

    var abilitiesWalked = UserDefaults.standard.bool(forKey: Keys.abilitiesWalked) {
        didSet { UserDefaults.standard.set(abilitiesWalked, forKey: Keys.abilitiesWalked) }
    }

    @ObservationIgnored private weak var model: PhoneModel?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var mindNotice = MindReadyNotice(awaiting: UserDefaults.standard.string(forKey: Keys.mindAwaited))
    @ObservationIgnored private var lastStage: SetupStage?
    @ObservationIgnored private var spaceReadAt = Date.distantPast
    @ObservationIgnored private let arguments = ProcessInfo.processInfo.arguments

    private init() {}

    /// Delete All: Hide is forgotten at once, not at the next launch (review S2; the defaults sweep removed its key
    /// but this copy stayed), and nothing from before is left showing.
    func deletedAll() {
        dismissedFromHome = false
        abilitiesWalked = false
        mindReadyNotice = false
        sheet = nil
        mindNotice.forget()
        UserDefaults.standard.removeObject(forKey: Keys.mindAwaited)
    }

    private var uiTest: Bool { arguments.contains("-AmikaUITest") }

    // MARK: - What SetupStatus reads

    var mind: SetupMind {
        let download = MindDownload.shared
        return SetupMind.of(gate: download.gate, ready: download.ready, running: download.running,
                            done: download.done.map(Int64.init), total: Int64(download.total),
                            failed: download.failure)
    }

    var mac: SetupMac {
        guard let model else { return .notPaired }
        let paired = BridgePairing.isPaired(saved: UserDefaults.standard.string(forKey: "amika.bridgeURL"), apiKey: model.apiKey)
        guard paired else { return .notPaired }
        if model.bridgeStatus == "Not checked" { return .paired(reachable: nil) }
        return .paired(reachable: model.bridgeStatus.hasPrefix("Connected"))
    }

    var inputs: SetupInputs {
        var short: Int64?
        switch mind {
        case .notAsked(let bytes): short = MindSpace.shortBy(fileBytes: bytes, freeBytes: freeBytes)
        // A full disk stopped the download: how much to free before Try again can work (review E2).
        case .failed(.disk): short = MindSpace.shortBy(fileBytes: Int64(MindDownload.shared.total), freeBytes: freeBytes)
        // Mid-download: room for what is still to come (free space is read again every 30 s while it runs).
        case .downloading(let done, let total): short = MindSpace.shortBy(fileBytes: total - done, freeBytes: freeBytes)
        default: break
        }
        return SetupInputs(mind: mind, spaceShortBy: short, watch: link, hello: hello.state, mac: mac,
                           expiry: SideloadExpiry.status(expiresAt: InstallProfile.expiresAt, now: Date()),
                           abilitiesWalked: abilitiesWalked, mindRestart: MindDownload.shared.restart)
    }

    var status: SetupStatus { SetupStatus(inputs, now: Date()) }

    /// Her mind's download as the screens say it (setup, Home, Settings): what it waits for, in words (first-run brief).
    var mindState: MindDownloadState { MindDownload.shared.state(spaceShortBy: inputs.spaceShortBy) }

    /// Later and no Mac, after a first run that ended live: the one line above every tab (LiteBanner).
    var showsLiteBanner: Bool {
        guard PhoneOnboarding.shared.endedLive, mac == .notPaired, case .notAsked = mind else { return false }
        return true
    }

    /// Home shows the card until her mind and the Watch are done, or it was dismissed.
    var showsOnHome: Bool { !dismissedFromHome && !status.requiredDone }

    // MARK: - Start

    /// Called once from the app's init (with PhoneOnboarding.attach): reads the link and free space, says hello to the
    /// Watch, and keeps the Watch's line up to date. A one-second tick while the app runs: the inputs are cheap reads.
    func attach(_ model: PhoneModel) {
        self.model = model
        refreshFreeSpace()
        loop?.cancel()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func tick() {
        let now = Date()
        let fresh = Self.readLink(uiTest: uiTest)
        if fresh != link {
            let becameReachable = fresh.reachable && !link.reachable
            link = fresh
            hello.linkChanged(fresh)
            if becameReachable { sayHello() }
        }
        // On a copy, written back only on a change (swiftui-pro round 1): Home reads `hello` through `showsOnHome`, and an
        // @Observable write re-renders it even when equal, so an unguarded write here redrew Home every second.
        var nextHello = hello
        nextHello.tick(now: now)
        if nextHello != hello { hello = nextHello }
        if hello.state == .idle { sayHello() }
        if case .downloading = mind, now.timeIntervalSince(spaceReadAt) >= 30 {  // review E2: space mid-download
            spaceReadAt = now
            refreshFreeSpace()
        }
        MindDownload.shared.tick()  // Low Power Mode and a stalled transfer, for the download's line
        noticeMindReady()
        pushStage()
    }

    private static func readLink(uiTest: Bool) -> WatchLink {
        #if DEBUG
        // UI tests: a made-up Watch, paired with Amika not installed, so the Watch step's install ways show (review-56).
        if uiTest, ProcessInfo.processInfo.arguments.contains("-AmikaUITestWatchNoApp") {
            return WatchLink(supported: true, activated: true, paired: true, appInstalled: false, reachable: false)
        }
        #endif
        guard WCSession.isSupported() else {
            return WatchLink(supported: false, activated: false, paired: false, appInstalled: false, reachable: false)
        }
        let session = WCSession.default
        let active = session.activationState == .activated
        return WatchLink(supported: true, activated: active, paired: active && session.isPaired,
                         appInstalled: active && session.isWatchAppInstalled, reachable: active && session.isReachable)
    }

    func refreshFreeSpace() {
        if uiTest {  // UI tests: a fixed answer (-AmikaUITestLowSpace: 2 GB free, short of her mind's file and margin;
                     // -AmikaUITestLowMemory: 2 GB for the app, under her mind's measured peak; else not measured)
            freeBytes = arguments.contains("-AmikaUITestLowSpace") ? 2_000_000_000 : nil
            availableMemory = arguments.contains("-AmikaUITestLowMemory") ? 2_000_000_000 : nil
            return
        }
        availableMemory = PhonePocket.availableMemory()
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        freeBytes = values?.volumeAvailableCapacityForImportantUsage
    }

    // MARK: - The hello

    /// Sends a hello when there is a Watch app to send it to. `again`: "Try again" on the Watch row.
    func sayHello(again: Bool = false) {
        guard let wire = hello.send(link: link, id: UUID().uuidString, now: Date(), again: again),
              case .hello(let id, _) = wire else { return }
        PhoneConnectivityManager.shared.sendSetupHello(wire) { [weak self] answered in
            _ = self?.hello.received(ackFor: answered, now: Date())
        } failed: { [weak self] in
            self?.hello.failed(id: id)
        }
    }

    // MARK: - The Watch's line

    private func pushStage() {
        let defaults = UserDefaults.standard
        // S4: not "Ready" from Delete All's start (the defaults sweep comes before first run is set to restart) until
        // first run is done again.
        let firstRunDone = PhoneOnboarding.shared.firstRunDone && !(model?.isWipingAll ?? false)
        var since = defaults.double(forKey: Keys.readySince)
        // "Ready" counts from the moment setup is really done (her mind ready or a Mac), not from Later (review E4).
        if firstRunDone, SetupStage.isReady(mind: mind, macPaired: mac != .notPaired), since == 0 {
            since = Date().timeIntervalSince1970
            defaults.set(since, forKey: Keys.readySince)
        }
        let stage = SetupStage.of(firstRunDone: firstRunDone, mind: mind, macPaired: mac != .notPaired, readySince: since)
        guard stage != lastStage else { return }
        // Remembered only once it went: with no Watch app yet nothing is sent, and it goes when the app appears (E3).
        if PhoneConnectivityManager.shared.pushSetup(.status(stage, timestamp: Date().timeIntervalSince1970)) {
            lastStage = stage
        } else {
            hello.stageNotSent()  // N4: the Watch row says it is not answering now, with Say hello again
        }
    }

    // MARK: - "Her mind is ready"

    /// Once per download (ship-fix 7; kept across launches): a line on Home, and a local notification only if
    /// notifications were already allowed (nothing asks for them here). Every launch starts "not ready" until her
    /// file is checked: that edge alone showed this again at each launch, days after the download.
    private func noticeMindReady() {
        let download = MindDownload.shared
        let before = mindNotice
        let show = mindNotice.see(ready: download.ready, downloading: download.running, download: download.mind?.files.first?.sha256)
        if mindNotice != before { UserDefaults.standard.set(mindNotice.awaiting, forKey: Keys.mindAwaited) }
        guard show else { return }
        mindReadyNotice = true
        guard !uiTest else { return }
        Task {
            guard await PhoneOnboarding.alreadyAllowed() else { return }
            let content = UNMutableNotificationContent()
            content.title = OnboardingText.mindReadyNotice
            content.body = OnboardingText.mindReadyBody
            let request = UNNotificationRequest(identifier: "amika-mind-ready", content: content, trigger: nil)
            try? await UNUserNotificationCenter.current().add(request)
        }
    }
}

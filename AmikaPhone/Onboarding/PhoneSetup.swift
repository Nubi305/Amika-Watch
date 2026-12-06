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
    }

    private(set) var hello = SetupHello()
    private(set) var link = WatchLink(supported: false, activated: false, paired: false, appInstalled: false, reachable: false)
    private(set) var freeBytes: Int64?
    /// "Her mind is ready": shown once on Home when the download ends while the app runs.
    var mindReadyNotice = false
    /// The Setup card's open sheet (her mind's card, the Mac, renewing the install).
    var sheet: SetupSheet?
    var dismissedFromHome = UserDefaults.standard.bool(forKey: Keys.dismissed) {
        didSet { UserDefaults.standard.set(dismissedFromHome, forKey: Keys.dismissed) }
    }

    @ObservationIgnored private weak var model: PhoneModel?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var lastMindReady: Bool?
    @ObservationIgnored private var lastStage: SetupStage?
    @ObservationIgnored private let arguments = ProcessInfo.processInfo.arguments

    private init() {}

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
        default: break
        }
        return SetupInputs(mind: mind, spaceShortBy: short, watch: link, hello: hello.state, mac: mac,
                           expiry: SideloadExpiry.status(expiresAt: InstallProfile.expiresAt, now: Date()))
    }

    var status: SetupStatus { SetupStatus(inputs, now: Date()) }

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
        hello.tick(now: now)
        if hello.state == .idle { sayHello() }
        noticeMindReady()
        pushStage()
    }

    private static func readLink(uiTest: Bool) -> WatchLink {
        guard WCSession.isSupported() else {
            return WatchLink(supported: false, activated: false, paired: false, appInstalled: false, reachable: false)
        }
        let session = WCSession.default
        let active = session.activationState == .activated
        return WatchLink(supported: true, activated: active, paired: active && session.isPaired,
                         appInstalled: active && session.isWatchAppInstalled, reachable: active && session.isReachable)
    }

    func refreshFreeSpace() {
        if uiTest {  // UI tests: a fixed answer (-AmikaUITestLowSpace: 2 GB free, short of her mind's file and margin)
            freeBytes = arguments.contains("-AmikaUITestLowSpace") ? 2_000_000_000 : nil
            return
        }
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
        let firstRunDone = !PhoneOnboarding.shared.isOnScreen
        let talks = model?.liteAvailability.isAvailable ?? false
        let probe = SetupStage.of(firstRunDone: firstRunDone, mind: mind, macPaired: mac != .notPaired, readySince: 0,
                                  answersOnPhone: talks)
        var since = defaults.double(forKey: Keys.readySince)
        if case .ready = probe, since == 0 {
            since = Date().timeIntervalSince1970
            defaults.set(since, forKey: Keys.readySince)
        }
        let stage = SetupStage.of(firstRunDone: firstRunDone, mind: mind, macPaired: mac != .notPaired, readySince: since,
                                  answersOnPhone: talks)
        guard stage != lastStage else { return }
        // Remembered only once it went: with no Watch app yet nothing is sent, and it goes when the app appears (E3).
        if PhoneConnectivityManager.shared.pushSetup(.status(stage, timestamp: Date().timeIntervalSince1970)) {
            lastStage = stage
        }
    }

    // MARK: - "Her mind is ready"

    /// Once, when her mind's download ends while the app runs: a line on Home, and a local notification only if
    /// notifications were already allowed (nothing asks for them here).
    private func noticeMindReady() {
        let ready = MindDownload.shared.ready
        defer { lastMindReady = ready }
        guard ready, lastMindReady == false else { return }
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

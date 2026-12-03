// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
import Foundation
import Observation
import SwiftUI
import UIKit
import AmikaCore

/// Resilience on the iPhone (docs/SPEC_STATUS.md 2.9): the network (No internet, Airplane Mode, cellular, public
/// Wi-Fi), the Bridge health check with backoff, WatchConnectivity's state for Settings > Debug, Low Power, storage,
/// and the crash marker. Every decision and text is AmikaCore's (Resilience.swift, CrashMarker.swift); this class
/// feeds it what the system reports and holds what the views show.
@MainActor
@Observable
final class PhoneResilience {
    static let shared = PhoneResilience()

    private(set) var network: NetworkState = .unknown
    /// Why the Bridge does not answer; nil while it does (or before the first check).
    private(set) var bridgeDown: BridgeDownCause?
    private(set) var wifi: PublicWiFi.Verdict = .unknown
    private(set) var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    private(set) var storageFull = false
    private(set) var watchLink = WatchLinkStatus()
    /// "Amika crashed last time - Send report?" is waiting for an answer.
    var crashOffer = false
    /// The fetch refreshDigest last asked about was skipped (cellular or Low Power, spec 21.4).
    @ObservationIgnored private(set) var lastDigestFetchSkipped = false

    @ObservationIgnored private weak var model: PhoneModel?
    @ObservationIgnored private var path: NetworkPathSnapshot?
    @ObservationIgnored private var schedule = BridgeRetrySchedule()
    @ObservationIgnored private var healthTimer: Timer?
    @ObservationIgnored private var lastDigestFetch: Date?
    @ObservationIgnored private var digestFetchBefore: Date?
    @ObservationIgnored private var lastSubnet: IPv4Subnet?
    @ObservationIgnored private var digestAskedByUser = false
    @ObservationIgnored private var marker = CrashMarker(running: UserDefaults.standard.bool(forKey: CrashMarker.runningKey),
                                                         offer: UserDefaults.standard.bool(forKey: CrashMarker.offerKey))
    @ObservationIgnored private var outbox = PhoneResilience.loadOutbox()
    @ObservationIgnored private var flushing = false
    private let uiTest = ProcessInfo.processInfo.arguments.contains("-AmikaUITest")

    private static let homeSubnetKey = "amika.homeSubnet"

    /// From PhoneModel.init: WatchConnectivity's callbacks, the network monitor, Low Power, the health timer.
    func attach(_ model: PhoneModel) {
        self.model = model
        let connectivity = PhoneConnectivityManager.shared
        if !ProcessInfo.processInfo.arguments.contains("-AmikaUITestWatchLinkFailed") { watchLink = connectivity.linkStatus }
        // -AmikaUITestWatchLinkFailed keeps its seeded failure: the simulator's real activation ("not paired")
        // replaced it before the test read Debug (CI run 47009983251).
        let keepSeededLink = ProcessInfo.processInfo.arguments.contains("-AmikaUITestWatchLinkFailed")
        connectivity.onLinkStatus = { [weak self] status in
            if !keepSeededLink { self?.watchLink = status }
        }
        connectivity.onActivated = { [weak self] in
            // Spec 16.1: settings are pushed again once the session is up, so a Watch app installed or re-paired
            // later (or an application context lost with the old pairing) gets them without a settings change.
            self?.model?.pushSettings()
            self?.reportToWatch()
        }
        connectivity.onResilience = { [weak self] wire in
            if case .crashReport(let report) = wire { self?.queueCrashReport(report) }
        }
        marker.launched()
        #if targetEnvironment(simulator)
        marker.answered()  // Xcode and the UI tests end the app in front every time: never a crash to report
        #endif
        saveMarker()
        if marker.offer { AmikaLog.app.notice("the last run ended in front without leaving: offering a crash report") }
        guard !uiTest else {
            seedForUITest()
            return
        }
        crashOffer = marker.offer
        updateWiFiVerdict()  // before the monitor's first report: a request at launch is already judged (review)
        NetworkMonitor.shared.onChange = { [weak self] in self?.pathChanged($0) }
        NetworkMonitor.shared.start()
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { @Sendable [weak self] _ in
            Task { @MainActor in self?.lowPowerChanged() }
        }
        scheduleHealthCheck()
        checkStorage()
    }

    // MARK: - network (spec 16.3, 16.10, 20.1 T7, 21.4)

    private func pathChanged(_ snapshot: NetworkPathSnapshot) {
        let before = network
        path = snapshot
        network = NetworkState.of(snapshot)
        let subnet = WiFiSubnet.current()
        let otherWiFi = subnet != lastSubnet  // one Wi-Fi swapped for another: the snapshot alone looks the same
        lastSubnet = subnet
        updateWiFiVerdict()
        AmikaLog.network.info("network \(self.network.rawValue, privacy: .public) wifi_check=\(self.wifi.rawValue, privacy: .public)")
        if network.isOffline {
            // Spec 16.3 Airplane: "no retry loop"; spec 16.10: "Retry on WiFi back".
            healthTimer?.invalidate()
            bridgeDown = BridgeDownCause.of(network: network, unreachable: true, onHomeNetwork: nil)
            reportToWatch()
        } else if before != network || otherWiFi {
            // Back online, or on another network: ask the Bridge now instead of waiting out the backoff.
            Task { await model?.testConnection() }
        }
    }

    private func updateWiFiVerdict() {
        guard !uiTest, let model else { return }
        let subnet = WiFiSubnet.current()
        // Before NWPathMonitor's first report (a cold launch), "on Wi-Fi" is "there is a Wi-Fi address".
        let known = path ?? NetworkPathSnapshot(satisfied: true, wifi: subnet != nil)
        let home = UserDefaults.standard.string(forKey: Self.homeSubnetKey).flatMap { IPv4Subnet($0) }
        let verdict = PublicWiFi.verdict(bridgeURL: URL(string: model.bridgeURL), path: known, wifiSubnet: subnet, homeSubnet: home)
        guard verdict != wifi else { return }
        if verdict == .publicWiFi { AmikaLog.network.notice("public Wi-Fi: plain HTTP to the Bridge is held back") }
        wifi = verdict
    }

    /// PhoneModel.client(): true when `url` is plain HTTP and this Wi-Fi is not home (spec 16.13). The Wi-Fi address
    /// is read again for every request, so a network swapped without a path update is still caught.
    func blocksPlainHTTP(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "http" else { return false }
        updateWiFiVerdict()
        return wifi == .publicWiFi
    }

    /// Save & Test Connection, or a new pairing: the Bridge may be on another network now.
    func connectionSaved() {
        UserDefaults.standard.removeObject(forKey: Self.homeSubnetKey)
        updateWiFiVerdict()
    }

    // MARK: - Bridge health with backoff (spec 16.10 "Retry every 5 min, backoff", 17.3)

    /// After every PhoneModel.testConnection().
    func healthChecked(bridgeUp: Bool, unreachable: Bool) {
        guard !uiTest else { return }  // the seeded states stay
        schedule.record(bridgeUp: bridgeUp)
        if bridgeUp, let path, let model,
           let home = PublicWiFi.homeToRemember(bridgeURL: URL(string: model.bridgeURL), path: path, wifiSubnet: WiFiSubnet.current()) {
            UserDefaults.standard.set(home.text, forKey: Self.homeSubnetKey)  // the Bridge answered here: this is home
        }
        updateWiFiVerdict()
        let onHome: Bool? = wifi == .home ? true : (wifi == .publicWiFi ? false : nil)
        bridgeDown = bridgeUp ? nil : BridgeDownCause.of(network: network, unreachable: unreachable, onHomeNetwork: onHome)
        if !bridgeUp {
            AmikaLog.bridge.notice("health check failed (\(self.bridgeDown?.rawValue ?? "", privacy: .public)), \(self.schedule.failures, privacy: .public) in a row")
        }
        scheduleHealthCheck()
        reportToWatch()
        checkStorage()
        if bridgeUp { Task { await flushCrashReports() } }
    }

    private func scheduleHealthCheck() {
        healthTimer?.invalidate()
        guard !uiTest, let delay = schedule.nextCheck(network: network) else { return }
        healthTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { @Sendable [weak self] _ in
            Task { @MainActor in await self?.model?.testConnection() }
        }
    }

    private func reportToWatch() {
        guard !uiTest else { return }
        let report = PhoneLinkReport(network: network, bridgeDown: bridgeDown, lowPower: lowPower, timestamp: Date().timeIntervalSince1970)
        PhoneConnectivityManager.shared.sendResilience(.phoneLink(report))
    }

    // MARK: - digest cadence (spec 21.4 cellular, 16.3 Low Power)

    func userAskedForDigest() {
        digestAskedByUser = true
    }

    /// PhoneModel.refreshDigest(): whether this fetch runs.
    func allowsDigestFetch(userAsked: Bool) -> Bool {
        let asked = userAsked || digestAskedByUser
        digestAskedByUser = false
        let now = Date()
        let allowed = uiTest || DigestFetchPolicy.shouldFetch(now: now, lastFetch: lastDigestFetch, network: network, lowPower: lowPower,
                                                              userAsked: asked)
        lastDigestFetchSkipped = !allowed
        if allowed {
            digestFetchBefore = lastDigestFetch
            lastDigestFetch = now
        }
        return allowed
    }

    /// The fetch just allowed failed: it does not count against the hourly limit, so the next refresh tries again.
    func digestFetchFailed() {
        lastDigestFetch = digestFetchBefore
    }

    // MARK: - Low Power and storage (spec 16.3, 23.5)

    private func lowPowerChanged() {
        lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        AmikaLog.app.info("low power \(self.lowPower, privacy: .public)")
        reportToWatch()
    }

    private func checkStorage() {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let free = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage
        let full = StorageCheck.isFull(availableBytes: free)
        if full, !storageFull { AmikaLog.app.error("storage is nearly full") }
        storageFull = full
    }

    /// A save that threw: if it was for want of space, say so instead of failing silently (spec 23.5).
    func noteWriteFailure(_ error: Error) {
        let error = error as NSError
        guard StorageCheck.isOutOfSpace(domain: error.domain, code: error.code) else { return }
        AmikaLog.app.error("a write failed: no space left")
        storageFull = true
    }

    // MARK: - crash marker and report (spec 21.1)

    /// From the app's scenePhase: in front, or left the front the normal way.
    func sceneChanged(_ phase: ScenePhase) {
        guard !uiTest else { return }
        switch phase {
        case .active:
            marker.cameToFront()
            checkStorage()
        case .background:
            marker.leftFront()
        default:
            return  // inactive: still the frontmost app (Control Centre, a system sheet)
        }
        saveMarker()
    }

    /// [Send]: versions only, to the Bridge's /feedback; kept until the Bridge takes it.
    func sendCrashReport() {
        let info = Bundle.main.infoDictionary
        let device = UIDevice.current
        queueCrashReport(CrashReport(app: "phone", version: info?["CFBundleShortVersionString"] as? String ?? "",
                                     build: info?["CFBundleVersion"] as? String ?? "",
                                     os: "\(device.systemName) \(device.systemVersion)", at: Date().timeIntervalSince1970))
        dismissCrash()
    }

    /// [Dismiss].
    func dismissCrash() {
        marker.answered()
        saveMarker()
        crashOffer = false
    }

    private func queueCrashReport(_ report: CrashReport) {
        outbox.add(report)
        saveOutbox()
        Task { await flushCrashReports() }
    }

    private func flushCrashReports() async {
        guard !flushing, !outbox.isEmpty, let model, let client = try? model.client() else { return }
        flushing = true
        defer { flushing = false }
        for report in outbox.reports {
            guard (try? await client.sendFeedback(report.feedbackRequest)) != nil else { return }  // the next health check tries again
            outbox.sent(report)
            saveOutbox()
            AmikaLog.app.info("crash report sent (\(report.app, privacy: .public))")
        }
    }

    private func saveMarker() {
        UserDefaults.standard.set(marker.running, forKey: CrashMarker.runningKey)
        UserDefaults.standard.set(marker.offer, forKey: CrashMarker.offerKey)
    }

    private static func loadOutbox() -> CrashReportOutbox {
        guard let data = UserDefaults.standard.data(forKey: CrashReportOutbox.storageKey),
              let saved = try? JSONDecoder().decode(CrashReportOutbox.self, from: data) else { return CrashReportOutbox() }
        return saved
    }

    private func saveOutbox() {
        if let data = try? JSONEncoder().encode(outbox) { UserDefaults.standard.set(data, forKey: CrashReportOutbox.storageKey) }
    }

    // MARK: - UI tests

    /// -AmikaUITest never touches the network monitor or the stored marker; these arguments show the states instead.
    private func seedForUITest() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-AmikaUITestAirplane") {
            network = .airplane
            bridgeDown = .airplane
        }
        if arguments.contains("-AmikaUITestPublicWiFi") { wifi = .publicWiFi }
        if arguments.contains("-AmikaUITestLowPower") { lowPower = true }
        if arguments.contains("-AmikaUITestStorageFull") { storageFull = true }
        if arguments.contains("-AmikaUITestWatchLinkFailed") { watchLink = WatchLinkStatus(activation: .failed(code: 7001)) }
        if arguments.contains("-AmikaUITestCrashed") { crashOffer = true }
    }
}

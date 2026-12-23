// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
// crash-shield on the iPhone (docs/briefs/crash-shield.md): what AmikaCore's CrashShield needs from the system.
// - At launch (AmikaPhoneApp.init, first): the shield, the art pack's guard hook, memory and thermal observers, the
//   main-thread watchdog. A launch into the background (a refresh, a Watch wake) never counts as "in front".
// - Each scene phase: in front, or left the front (the breadcrumbs written at once, the running marker cleared).
// - The report card at the next launch after a bad ending, and Safe Mode's banner (CrashShieldViews.swift).
// Nothing is sent from here: a report leaves the iPhone only through the share sheet, by the person's tap (D-188).
import Foundation
import Observation
import SwiftUI
import UIKit
import AmikaCore

@MainActor
@Observable
final class PhoneCrashShield {
    static let shared = PhoneCrashShield()

    /// The card "Amika closed unexpectedly. Send a report?" is up, for this report.
    var offer: ShieldReport?
    /// Safe Mode, as the banner shows it (AppCrashShield.shared.safeMode; false after "Try everything again").
    private(set) var safeMode = false
    /// The step-down lines to say once (a guard stepped a subsystem down after a crash in it).
    private(set) var announcements: [String] = []
    /// Bumped when a report arrives from the Watch or is made here: the Crashes and Hangs list reads the shelf again.
    private(set) var shelfRevision = 0

    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var started = false

    private var shield: CrashShield { AppCrashShield.shared }

    /// AmikaPhoneApp.init, before anything else starts.
    func start() {
        guard !started else { return }
        started = true
        // KSCrash next to the shield (local-only, NativeCrashCatcher; its folder is the shield's, so the shield is made
        // just before): its handlers catch a crash in anything made after this line.
        NativeCrashCatcher.install(shieldFolder: AppCrashShield.folder)
        let shield = self.shield
        // Marked before anything else App.init makes can crash (re-review: a crash while the app was being made, or
        // while its first screen opened, never counted, so Safe Mode could not break a launch loop). Not in a prewarm:
        // iOS may run App.init and then keep the process asleep for hours, with nothing ever in front.
        if ProcessInfo.processInfo.environment["ActivePrewarm"] != "1" { shield.ledger.markLaunching() }
        AliveArtLibrary.shield = ArtPackShield(
            allows: { AppCrashShield.allows(.artPack) },
            begin: { AppCrashShield.shared.begin(.artPack) },
            end: { AppCrashShield.shared.end(.artPack) },
            still: { AppCrashShield.shared.allowsStill })
        HerLookSource.model3D = { Live3DModel.ready }
        HerLookSource.model3DResting = { Her3DModel.shared.kept && !AppCrashShield.allows(.look3D) }
        safeMode = shield.safeMode
        offer = shield.offer
        // Said once, on the banner; not in Safe Mode, whose banner covers it.
        if !shield.safeMode { announcements = shield.guards.takeAnnouncements() }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil) { @Sendable _ in
            AppCrashShield.shared.breadcrumbs.memoryWarning()  // written at once: the system may end the app next
        })
        observers.append(center.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: nil) { @Sendable _ in
            AppCrashShield.shared.breadcrumbs.thermal(ProcessInfo.processInfo.thermalState.rawValue)
        })
        observers.append(center.addObserver(forName: UIApplication.willTerminateNotification, object: nil, queue: nil) { @Sendable _ in
            AppCrashShield.shared.breadcrumbs.record(.terminate)
            AppCrashShield.shared.breadcrumbs.flush()
            AppCrashShield.shared.ledger.leftFront()
        })
        // A scene coming to the foreground is a launch for the front (not a scene connecting: UIKit may connect one in
        // the background on a background launch, re-review): the launch mark becomes the front, and the watchdog runs.
        observers.append(center.addObserver(forName: UIScene.willEnterForegroundNotification, object: nil, queue: nil) { @Sendable _ in
            AppCrashShield.shared.cameToFront()
            PhoneHangWatch.shared.setActive(true)
        })
        shield.breadcrumbs.thermal(ProcessInfo.processInfo.thermalState.rawValue)
        PhoneHangWatch.shared.start()
        PhoneFreezeProbe.shared.start()  // what main was doing in each stop of 0.25 s or more
        // What KSCrash recorded about the last run (off the main thread): the cause on the card's report.
        NativeCrashCatcher.readAndAttach { report in PhoneCrashShield.shared.nativeArrived(report) }
        #if DEBUG
        NativeCrashCatcher.forceTestCrashIfAsked()
        PhoneFreezeProbe.forceTestFreezeIfAsked()
        #endif
        // UIApplication.shared is not read in App.init (it runs before UIApplicationMain). Two seconds on, a launch
        // still marked with the app in the background connected no scene: it was a launch into the background, which
        // proves nothing either way (not measured: a background launch suspended within those 2 s and then ended by
        // the system would count as an early bad ending; docs/KNOWN_ISSUES.md). Counted from the first main-queue turn,
        // not from here: a slow App.init must not use up the 2 s before any scene could come (re-review).
        DispatchQueue.main.async { @Sendable in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { @Sendable in
                MainActor.assumeIsolated {
                    let ledger = AppCrashShield.shared.ledger
                    guard ledger.launching, UIApplication.shared.applicationState == .background else { return }
                    ledger.launchWasBackground()
                    AppCrashShield.shared.breadcrumbs.record(.background)
                }
            }
        }
    }

    /// From the app's scenePhase.
    func sceneChanged(_ phase: ScenePhase) {
        switch phase {
        case .active:
            shield.breadcrumbs.foreground()
            shield.cameToFront()
            PhoneHangWatch.shared.setActive(true)
        case .background:
            PhoneHangWatch.shared.setActive(false)  // suspended is not hung (review: a false hang after each return)
            shield.breadcrumbs.background()  // written now
            shield.ledger.leftFront()
        default:
            return  // inactive: still the frontmost app (Control Centre, a system sheet)
        }
    }

    /// The card's report with Apple's latest crash and hang payloads attached (made once, off the main thread, when the
    /// card opens: reading MetricKit's files is disk work).
    nonisolated func reportForSending(_ report: ShieldReport) async -> ShieldReport {
        await Task.detached(priority: .userInitiated) {
            AppCrashShield.shared.withDiagnostics(report, DeviceDiagnostics.shared.crashAndHangPayloads())
        }.value
    }

    /// The card was closed (Done, Not now or a swipe down): it is not offered again; the report stays in Crashes and
    /// Hangs. `id`: the report the closed card showed; a newer offer (a Watch report arriving meanwhile) stays up.
    func answered(_ id: String?) {
        shield.answeredOffer()
        if offer == nil || offer?.id == id { offer = nil }
        shelfRevision += 1
    }

    /// KSCrash's cause for the last run (NativeCrashCatcher.readAndAttach): the card shows it if it is still up.
    func nativeArrived(_ report: ShieldReport) {
        if offer?.id == report.id { offer = report }
        shelfRevision += 1
    }

    func markSent(_ id: String) {
        shield.shelf.markSent(id)
        shelfRevision += 1
    }

    func reports() -> [ShieldReport] { shield.shelf.all() }

    /// The banner's "Try everything again": out of Safe Mode, every guard back; her mind is made again at her next turn.
    func tryEverythingAgain() {
        shield.tryEverythingAgain()
        safeMode = false
        announcements = []
        AliveArtLibrary.shared.reload()
    }

    /// The banner's "Send report": the report of the bad ending that started Safe Mode, as the card shows it.
    func offerLastReport() {
        let crashes = shield.shelf.all().filter { $0.kind == .crash }
        offer = crashes.first { $0.ending != nil } ?? crashes.first  // a crash out of sight did not start Safe Mode
    }

    func dismissAnnouncements() { announcements = [] }

    /// A report from the Watch (WatchConnectivity): kept on this iPhone's shelf and offered here.
    func receivedFromWatch(_ report: ShieldReport) {
        shield.shelf.save(report)
        shelfRevision += 1
        if offer == nil { offer = report }
    }

    /// Delete All: the reports, the breadcrumbs and KSCrash's reports (the guards' levels stay: they are about this build).
    func deleteAll() {
        PhoneFreezeProbe.shared.forget()
        AppCrashShield.deleteAll()
        offer = nil
        shelfRevision += 1
    }

    /// Running from TestFlight: its feedback is in the TestFlight app (no API opens it from here).
    var fromTestFlight: Bool {
        Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
    }
}

/// crash-shield step 5: the iPhone's main-thread watchdog (the Watch has MainStallWatch). A thread of its own pings
/// the main queue every 0.5 s; HangWatchdog (AmikaCore) says what to record: a stall over 2 s is a breadcrumb, over
/// 8 s a hang, kept as a report with the subsystem that was running. Off under the UI tests' debugger-heavy runs only
/// when asked (`-AmikaNoHangWatch`): a stall there is still a real stall.
final class PhoneHangWatch: @unchecked Sendable {
    static let shared = PhoneHangWatch()

    private let lock = NSLock()
    private var lastAnswer = ProcessInfo.processInfo.systemUptime
    private var started = false
    /// Only while the app is in front: a suspended app's main thread does not answer, and that is not a hang.
    private var active = false
    /// Bumped on each change of `active`: the watch thread starts its count again.
    private var epoch = 0
    /// Her checkup's window (Settings > About > Run her checkup reads this watch, not a second one): while it is open
    /// the pings come every 0.1 s and each answer is timed; a wait over `CheckupBars.hangMs` counts once per stall.
    private var windowOpen = false
    private var slowAnswers = 0
    /// Uptime of the oldest ping main has not answered yet, and of the answer that ended the last counted stall.
    private var unanswered: Double?
    private var lastSlowEnd: Double = 0

    /// From the scene phase (and the first main-queue turn after launch).
    func setActive(_ on: Bool) {
        lock.withLock {
            active = on
            epoch += 1
            lastAnswer = ProcessInfo.processInfo.systemUptime
        }
    }

    /// Opens the checkup's window.
    func openCheckupWindow() {
        lock.withLock {
            windowOpen = true
            slowAnswers = 0
            unanswered = nil
            lastSlowEnd = ProcessInfo.processInfo.systemUptime
        }
    }

    /// Closes it: the stalls over the bar while it was open, a ping still unanswered past the bar included. Nil when
    /// the watch is off (`-AmikaNoHangWatch`): the checkup then says not measured, not 0.
    func closeCheckupWindow() -> Int? {
        let now = ProcessInfo.processInfo.systemUptime
        return lock.withLock {
            windowOpen = false
            guard started else { return nil }
            if let asked = unanswered, asked >= lastSlowEnd, (now - asked) * 1000 > CheckupBars.hangMs { slowAnswers += 1 }
            unanswered = nil
            return slowAnswers
        }
    }

    /// Main answered the ping sent at `asked` (uptime).
    private func answered(_ asked: Double) {
        let now = ProcessInfo.processInfo.systemUptime
        lock.withLock {
            lastAnswer = now
            unanswered = nil
            guard windowOpen, asked >= lastSlowEnd, (now - asked) * 1000 > CheckupBars.hangMs else { return }
            slowAnswers += 1
            lastSlowEnd = now
        }
    }

    func start() {
        let go: Bool = lock.withLock {
            guard !started, !ProcessInfo.processInfo.arguments.contains("-AmikaNoHangWatch") else { return false }
            started = true
            return true
        }
        guard go else { return }
        let thread = Thread { [self] in run() }
        thread.name = "PhoneHangWatch"
        thread.qualityOfService = .userInitiated
        thread.start()
    }

    private func run() {
        var dog = HangWatchdog()
        var seenEpoch = -1
        var lastHeartbeat = ProcessInfo.processInfo.systemUptime
        while true {
            let interval: TimeInterval = lock.withLock { windowOpen } ? 0.1 : 0.5  // 0.1 s while her checkup times answers
            Thread.sleep(forTimeInterval: interval)
            let (on, epoch) = lock.withLock { (active, self.epoch) }
            if epoch != seenEpoch {  // came to the front or left it: a fresh count
                seenEpoch = epoch
                dog = HangWatchdog()
            }
            guard on else { continue }
            let asked = ProcessInfo.processInfo.systemUptime
            lock.withLock { if unanswered == nil { unanswered = asked } }
            DispatchQueue.main.async { @Sendable [self] in answered(asked) }
            let shield = AppCrashShield.shared
            if asked - lastHeartbeat >= 5 {  // every 5 s, off main: how long this run has lived (BadEnding.ranFor)
                lastHeartbeat = asked
                shield.ledger.heartbeat(secondsSinceLaunch: shield.breadcrumbs.now)
            }
            let late = ProcessInfo.processInfo.systemUptime - lock.withLock { lastAnswer }
            guard let event = dog.observe(late: late) else { continue }
            switch event {
            case .stall(let seconds):
                shield.breadcrumbs.record(.stall, subsystem: shield.guards.newestOpen, value: Int((seconds * 1000).rounded()))
            case .hang(let seconds):
                shield.recordHang(seconds: seconds, now: Date().timeIntervalSince1970)  // written now, from this thread
                AmikaLog.app.error("crash-shield: main did not answer for \(seconds, format: .fixed(precision: 1), privacy: .public) s")
            case .ended(let seconds):
                shield.breadcrumbs.record(.stall, value: Int((seconds * 1000).rounded()))
                Task { @MainActor in PhoneCrashShield.shared.hangEnded() }
            }
        }
    }
}

extension PhoneCrashShield {
    /// After a hang ended: Crashes and Hangs lists it.
    func hangEnded() { shelfRevision += 1 }
}

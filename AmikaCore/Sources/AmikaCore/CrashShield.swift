import Foundation

// crash-shield (docs/briefs/crash-shield.md): the breadcrumbs, the subsystem guard, the run ledger and the report
// shelf, put together the same way on the iPhone and the Watch. One per app run, made at launch before anything
// starts (AmikaPhone/Services/PhoneCrashShield.swift, AmikaWatch/Services/WatchCrashShield.swift).
//
// The order at launch matters: the breadcrumbs read what the last run left, the guard reads its markers and steps the
// crashed subsystem down, the ledger decides whether the last run ended badly and whether this one is in Safe Mode,
// and a report of the bad ending is put on the shelf for the person to see and send (by their tap only).

public final class CrashShield: @unchecked Sendable {
    public let breadcrumbs: BreadcrumbLog
    public let guards: SubsystemGuard
    public let ledger: RunLedger
    public let shelf: ShieldReportShelf

    /// "iPhone" or "Apple Watch".
    public let app: String
    public let version: String
    public let build: String
    public let device: String
    public let os: String

    private let lock = NSLock()
    private var offered: ShieldReport?
    private var sequence = 0

    /// `folder`: the app's own (Application Support/CrashShield). `now`: seconds since 1970; `clock`: a steady clock
    /// for breadcrumbs (ProcessInfo.systemUptime). `ignorePrevious`: the simulator, where Xcode and the UI tests end
    /// the app in front every time; the last run then never counts as a bad ending.
    public init(folder: URL, app: String, version: String, build: String, device: String, os: String, now: Double,
                clock: @escaping @Sendable () -> Double, ignorePrevious: Bool = false) {
        self.app = app
        self.version = version
        self.build = build
        self.device = device
        self.os = os
        breadcrumbs = BreadcrumbLog(folder: folder, clock: clock)
        guards = SubsystemGuard(folder: folder, build: build,
                                diedInFront: !ignorePrevious && RunLedger.diedInFront(folder: folder))
        ledger = RunLedger(folder: folder, build: build, now: now, previous: breadcrumbs.previousRun,
                           guardCrash: guards.crashedIn, ignorePrevious: ignorePrevious)
        shelf = ShieldReportShelf(directory: folder.appendingPathComponent("Reports", isDirectory: true))
        for step in guards.steppedDown where step.subsystem == guards.crashedIn {
            breadcrumbs.record(.stepDown, subsystem: step.subsystem, value: step.level.rawValue)
        }
        if ledger.safeMode { breadcrumbs.record(.safeMode, value: ledger.badStreak) }
        if let ending = ledger.lastEnding {
            let report = ShieldReport(id: reportID(now), app: app, kind: .crash, version: version, build: build,
                                      device: device, os: os, madeAt: now, ending: ending, steppedDown: steps(),
                                      safeMode: ledger.safeMode, breadcrumbs: breadcrumbs.previousRun)
            shelf.save(report)
            offered = report
            ledger.setPendingReport(report.id)
        } else if let pending = ledger.pendingReport {
            // Unanswered when the last run ended (it never reached the front): the card is still owed.
            offered = shelf.all().first { $0.id == pending }
            if offered == nil { ledger.setPendingReport(nil) }
        }
    }

    private func reportID(_ now: Double) -> String {
        sequence += 1
        return "\(app == "Apple Watch" ? "watch" : "phone")-\(Int(now))-\(sequence)"
    }

    private func steps() -> [ShieldReport.Step] {
        guards.steppedDown.map { ShieldReport.Step(subsystem: $0.subsystem, level: $0.level) }
    }

    /// This run is in Safe Mode.
    public var safeMode: Bool { ledger.safeMode }

    /// Whether `subsystem` may start now: not held back by Safe Mode, not stepped off by its guard. The crisis screen
    /// is always allowed (R-022).
    public func allows(_ subsystem: ShieldSubsystem) -> Bool {
        if subsystem == .crisisScreen { return true }
        return SafeMode.allows(subsystem, safeMode: ledger.safeMode) && guards.allows(subsystem)
    }

    /// Risky work in `subsystem` begins: the guard's marker (written now) and a breadcrumb.
    public func begin(_ subsystem: ShieldSubsystem, at level: GuardLevel? = nil) {
        if subsystem.stepsDown { guards.begin(subsystem, at: level) }
        breadcrumbs.started(subsystem)
    }

    /// It returned.
    public func end(_ subsystem: ShieldSubsystem) {
        if subsystem.stepsDown { guards.end(subsystem) }
        breadcrumbs.finished(subsystem)
    }

    /// It threw (no crash, but worth a breadcrumb).
    public func fail(_ subsystem: ShieldSubsystem) {
        if subsystem.stepsDown { guards.end(subsystem) }
        breadcrumbs.failed(subsystem)
    }

    /// The report of the last run's bad ending, until the person answers the card (Send or Not now).
    public var offer: ShieldReport? { lock.withLock { offered } }

    /// The app came to the front (scenePhase active): the ledger counts "how long it ran" from now.
    public func cameToFront() { ledger.cameToFront(at: breadcrumbs.now) }

    public func answeredOffer() {
        lock.withLock { offered = nil }
        ledger.setPendingReport(nil)
    }

    /// The hang watchdog crossed 8 s: a breadcrumb (written now, from the watchdog's thread) and a report on the shelf.
    @discardableResult
    public func recordHang(seconds: Double, now: Double) -> ShieldReport {
        let blamed = guards.newestOpen ?? breadcrumbs.crumbs.lastUnfinished
        breadcrumbs.record(.hang, subsystem: blamed, value: Int((seconds * 1000).rounded()))
        breadcrumbs.flush()
        let report = lock.withLock {
            ShieldReport(id: reportID(now), app: app, kind: .hang, version: version, build: build, device: device, os: os,
                         madeAt: now, hangSeconds: seconds, hangSubsystem: blamed, steppedDown: steps(),
                         safeMode: ledger.safeMode, breadcrumbs: breadcrumbs.crumbs)
        }
        shelf.save(report, keeping: ledger.pendingReport)  // a stuttering run never pushes out the card's report
        return report
    }

    /// The banner's "Try everything again": out of Safe Mode, every guard back at full for this build.
    public func tryEverythingAgain() {
        ledger.tryEverythingAgain()
        guards.tryAgain()
        breadcrumbs.record(.safeMode, value: 0)
    }

    /// The report with Apple's diagnostics attached (made at the person's tap; MetricKit hands them over later).
    public func withDiagnostics(_ report: ShieldReport, _ payloads: [String]) -> ShieldReport {
        ShieldReport(id: report.id, app: report.app, kind: report.kind, version: report.version, build: report.build,
                     device: report.device, os: report.os, madeAt: report.madeAt, ending: report.ending,
                     hangSeconds: report.hangSeconds, hangSubsystem: report.hangSubsystem, steppedDown: report.steppedDown,
                     safeMode: report.safeMode, breadcrumbs: report.breadcrumbs, diagnostics: payloads)
    }

    /// Delete All: reports and breadcrumbs (the guard's levels stay: they are about this build, not about them).
    public func deleteAll() {
        shelf.deleteAll()
        breadcrumbs.clear()
        lock.withLock { offered = nil }
        ledger.setPendingReport(nil)
    }
}

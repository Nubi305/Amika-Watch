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
    /// This run's hang report, whichever watch made it (the last one): the freezes go on it.
    private var hangReport: ShieldReport?
    /// The freeze probe made `hangReport` (it sees a long stop at 2 s, the hang watch at 8): the hang watch takes it over.
    private var hangReportIsProbes = false
    /// Held over the freezes' disk work, never by main but in Delete All: a log from before it is refused after it.
    private let freezeLock = NSLock()
    private var generation = 0
    /// This run's freezes, for the next launch, with this run's launch time: an older run's file is told apart.
    private struct FreezeFile: Codable {
        var launchedAt: Double
        var log: FreezeLog
    }
    private let freezeFile: URL
    private let launchedAt: Double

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
        freezeFile = folder.appendingPathComponent("freezes.json")
        launchedAt = now
        for step in guards.steppedDown where step.subsystem == guards.crashedIn {
            breadcrumbs.record(.stepDown, subsystem: step.subsystem, value: step.level.rawValue)
        }
        if ledger.safeMode { breadcrumbs.record(.safeMode, value: ledger.badStreak) }
        if let ending = ledger.lastEnding {
            // Read only after a bad ending, and only the log of the run that ended so.
            let freezes = (try? Data(contentsOf: freezeFile)).flatMap { try? JSONDecoder().decode(FreezeFile.self, from: $0) }
                .flatMap { abs($0.launchedAt - ending.launchedAt) < 1 ? $0.log : nil }
            let report = ShieldReport(id: reportID(now), app: app, kind: .crash, version: version, build: build,
                                      device: device, os: os, madeAt: now, ending: ending, steppedDown: steps(),
                                      safeMode: ledger.safeMode, breadcrumbs: breadcrumbs.previousRun,
                                      freezes: freezes)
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

    /// Whether one still picture from her art pack may load where the pack itself may not: in Safe Mode, while the pack's
    /// own guard has not set it aside (no crash was in it on this build).
    public var allowsStill: Bool { ledger.safeMode && guards.allows(.artPack) }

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
            let probes = hangReportIsProbes ? hangReport : nil
            let made = ShieldReport(id: probes?.id ?? reportID(now), app: app, kind: .hang, version: version, build: build, device: device, os: os,
                                    madeAt: now, hangSeconds: max(seconds, probes?.hangSeconds ?? 0), hangSubsystem: blamed,
                                    steppedDown: steps(), safeMode: ledger.safeMode, breadcrumbs: breadcrumbs.crumbs,
                                    freezes: probes?.freezes)
            hangReport = made
            hangReportIsProbes = false
            return made
        }
        shelf.save(report, keeping: ledger.pendingReport)  // a stuttering run never pushes out the card's report
        return report
    }

    /// The freeze probe's log (off the main thread, after a freeze ended or while a long one goes on): kept for the next
    /// launch, whose crash report then says what main was doing if the app died in it; and once the longest passes
    /// `FreezeLog.reportAfter`, on this run's hang report, made here if the hang watch made none. One such report a run.
    /// `generation`: `freezeGeneration` when the log was begun; after a Delete All an older log is dropped.
    @discardableResult
    public func recordFreezes(_ log: FreezeLog, generation: Int, now: Double) -> ShieldReport? {
        freezeLock.lock()
        defer { freezeLock.unlock() }
        guard generation == self.generation else { return nil }
        if let data = try? JSONEncoder().encode(FreezeFile(launchedAt: launchedAt, log: log)) {
            try? FileManager.default.createDirectory(at: freezeFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: freezeFile, options: .atomic)
        }
        guard log.longestSeconds >= FreezeLog.reportAfter else { return nil }
        let report = lock.withLock {
            if hangReport == nil { hangReportIsProbes = true }
            var made = hangReport ?? ShieldReport(id: reportID(now), app: app, kind: .hang, version: version, build: build,
                                                  device: device, os: os, madeAt: now, steppedDown: steps(),
                                                  safeMode: ledger.safeMode, breadcrumbs: breadcrumbs.crumbs)
            made.freezes = log.cleaned()
            made.hangSeconds = max(made.hangSeconds ?? 0, log.longestSeconds)
            hangReport = made
            return made
        }
        shelf.save(report, keeping: ledger.pendingReport)
        return report
    }

    /// Goes up at each Delete All: the probe begins a new log when it changes.
    public var freezeGeneration: Int { freezeLock.withLock { generation } }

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
                     safeMode: report.safeMode, breadcrumbs: report.breadcrumbs, diagnostics: payloads, native: report.native,
                     freezes: report.freezes)
    }

    /// What KSCrash left about the last run (NativeCrash, read off the main thread after its install), newest first.
    /// With a bad ending: the cause goes on the card's report (a run that froze is the watchdog's kill even with no
    /// report). With none, a real crash still goes on the shelf, without a card: it happened out of sight (a launch
    /// or a moment in the background). Returns the report it changed or made.
    @discardableResult
    public func attachNative(_ reports: [NativeCrash], now: Double) -> ShieldReport? {
        let ending = ledger.lastEnding
        guard let cause = NativeCrash.cause(reports: reports, ending: ending) else { return nil }
        if ending != nil {
            let updated: ShieldReport? = lock.withLock {
                // The card's report; if the card was already answered, the shelf's report of this same ending.
                guard var report = offered ?? shelf.all().first(where: { $0.kind == .crash && $0.ending == ending })
                else { return nil }
                report.native = cause
                if offered != nil { offered = report }
                return report
            }
            if let updated { shelf.save(updated, keeping: ledger.pendingReport) }
            return updated
        }
        guard cause.source != "termination", cause.source != "breadcrumbs" else { return nil }  // a kill out of sight is normal
        let report = lock.withLock {
            ShieldReport(id: reportID(now), app: app, kind: .crash, version: version, build: build, device: device, os: os,
                         madeAt: now, steppedDown: steps(), safeMode: ledger.safeMode, breadcrumbs: breadcrumbs.previousRun,
                         native: cause)
        }
        shelf.save(report, keeping: ledger.pendingReport)
        return report
    }

    /// Delete All: reports and breadcrumbs (the guard's levels stay: they are about this build, not about them).
    public func deleteAll() {
        freezeLock.lock()
        defer { freezeLock.unlock() }
        generation += 1
        shelf.deleteAll()
        breadcrumbs.clear()
        try? FileManager.default.removeItem(at: freezeFile)
        lock.withLock {
            offered = nil
            hangReport = nil
            hangReportIsProbes = false
        }
        ledger.setPendingReport(nil)
    }
}

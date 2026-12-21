import Foundation

// crash-shield steps 2 and 3 (docs/briefs/crash-shield.md): did the last run end badly, and is the app in a crash loop?
//
// A "running" marker is set while the app is in front and cleared when it leaves the front the normal way (background,
// terminate). A launch that finds it set means the last run ended in front without leaving: a crash, or the system
// killing a frozen app. The breadcrumbs it left (BreadcrumbLog.previousRun) say how long it ran and whether it froze;
// the SubsystemGuard's marker, else the last unfinished subsystem in the breadcrumbs, says inside what.
//
// Crash-loop safety: two bad endings in a row, each within 60 s of its launch, and the next launch starts in Safe Mode
// (her mind, voice, 3D look and art pack not started; crisis help always works, R-022). One run that ends cleanly
// leaves Safe Mode by itself, and "Try everything again" leaves it at once.
// A launch into the background (a refresh, a Watch wake) never sets the marker: the system ends those without notice.
// The file holds a build, flags, counts and seconds: nothing the person said.

/// A run that ended badly: when (its launch, seconds since 1970), how long it ran, inside what, and whether it froze.
public struct BadEnding: Codable, Sendable, Equatable {
    public var build: String
    public var launchedAt: Double
    /// Seconds from its launch to its last breadcrumb (nil: it left none).
    public var ranFor: Double?
    public var subsystem: ShieldSubsystem?
    /// Its last breadcrumb was a hang: the system most likely ended it for not answering (the watchdog's 8 s).
    public var froze: Bool

    public init(build: String, launchedAt: Double, ranFor: Double?, subsystem: ShieldSubsystem?, froze: Bool) {
        self.build = build
        self.launchedAt = launchedAt
        self.ranFor = ranFor
        self.subsystem = subsystem
        self.froze = froze
    }

    /// Within 60 s of its launch (no breadcrumb at all: it died before the first write, so early).
    public var early: Bool { (ranFor ?? 0) <= RunLedger.earlyWindow }

    /// One plain line: "It closed 14 s after opening, while her mind was working."
    public var plain: String {
        let when = ranFor.map { $0 < 120 ? "\(Int($0.rounded())) s after opening" : "\(Int(($0 / 60).rounded())) min after opening" }
            ?? "while opening"
        let how = froze ? "It stopped answering and closed" : "It closed"
        let inside = subsystem.map { ", while \($0.title) was working" } ?? ""
        return "\(how) \(when)\(inside)."
    }
}

public final class RunLedger: @unchecked Sendable {
    /// A bad ending this soon after launch counts toward a crash loop.
    public static let earlyWindow: Double = 60
    /// Bad early endings in a row that start Safe Mode.
    public static let loopCount = 2

    /// Whether the run that left `folder` ended in front (read before the ledger is made: SubsystemGuard steps a
    /// subsystem with no slower way down only for a run that died in front, not for one ended in the background).
    public static func diedInFront(folder: URL) -> Bool {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("run.json")),
              let state = try? JSONDecoder().decode(State.self, from: data) else { return false }
        return state.running
    }

    struct State: Codable, Equatable {
        var build: String = ""
        var running = false
        var launchedAt: Double = 0
        var badStreak = 0
        var safeMode = false
        /// The run came to the front at least once (nil in an older file: taken as yes). A run that never did (a
        /// refresh, a Watch wake, a download's events) is no evidence either way: it carries the streak, Safe Mode
        /// and the unanswered card forward (review: a background launch between two crashes reset the loop).
        var fronted: Bool?
        /// Seconds from launch the run was last known alive (the heartbeat): bounds "how long it ran" when no
        /// breadcrumb was written for a while.
        var aliveFor: Double?
        /// The report the card offers, until the person answers it (kept across launches that never reach the front).
        var pendingReport: String?
    }

    private let lock = NSLock()
    private let url: URL
    private let build: String
    private var state: State
    /// How the last run ended: nil when it ended cleanly, never ran, or ran in the background only.
    public let lastEnding: BadEnding?
    /// This launch started in Safe Mode (stays true for the run unless `tryEverythingAgain`).
    public var safeMode: Bool { lock.withLock { _safeMode } }
    private var _safeMode: Bool

    /// At launch, before anything starts. `previous`: the breadcrumbs the last run left; `guardCrash`: the subsystem
    /// SubsystemGuard found the last run ended inside. `now`: seconds since 1970 (tests pass their own).
    public init(folder: URL, build: String, now: Double, previous: [Breadcrumb], guardCrash: ShieldSubsystem?,
                ignorePrevious: Bool = false) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("run.json")
        self.build = build
        var state = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(State.self, from: $0) } ?? State()
        var ending: BadEnding?
        if state.running, !ignorePrevious {
            let last = previous.last
            let ranFor = [last?.t, state.aliveFor].compactMap { $0 }.max()
            ending = BadEnding(build: state.build, launchedAt: state.launchedAt, ranFor: ranFor,
                               subsystem: guardCrash ?? previous.lastUnfinished,
                               froze: last?.kind == .hang)
        }
        if let ending {
            state.badStreak = ending.early ? state.badStreak + 1 : 0
            state.safeMode = state.badStreak >= Self.loopCount
        } else if state.fronted == false {
            // Never in front: no evidence the loop ended. Streak, Safe Mode and the pending card stay as they were.
        } else {
            state.badStreak = 0  // a clean run in front (or a first one) ends any loop
            state.safeMode = false
        }
        state.running = false
        state.fronted = false
        state.aliveFor = nil
        state.build = build
        state.launchedAt = now
        lastEnding = ending
        _safeMode = state.safeMode
        self.state = state
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(state) { try? data.write(to: url, options: .atomic) }
    }

    /// The app is in front: a crash from here on is a bad ending.
    public func cameToFront() {
        lock.withLock {
            guard !state.running else { return }
            state.running = true
            state.fronted = true
            save()
        }
    }

    /// Off the main thread every few seconds while in front (the iPhone's hang watchdog): how long this run has lived.
    public func heartbeat(secondsSinceLaunch: Double) {
        lock.withLock {
            guard state.running else { return }
            state.aliveFor = secondsSinceLaunch
            save()
        }
    }

    /// The report the card offers until the person answers (CrashShield).
    public var pendingReport: String? { lock.withLock { state.pendingReport } }

    public func setPendingReport(_ id: String?) {
        lock.withLock {
            state.pendingReport = id
            save()
        }
    }

    /// Left the front the normal way (background, terminate).
    public func leftFront() {
        lock.withLock {
            guard state.running else { return }
            state.running = false
            save()
        }
    }

    public var running: Bool { lock.withLock { state.running } }

    /// Bad endings in a row within 60 s of launch, counting the last one.
    public var badStreak: Int { lock.withLock { state.badStreak } }

    /// UI tests: the state a run that died in front leaves, with `streak` early bad endings before it (1: the next
    /// launch starts in Safe Mode; 0: it only offers the report). Written into a fresh folder before the shield is made.
    public static func seedDiedInFront(folder: URL, build: String, streak: Int) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let state = State(build: build, running: true, launchedAt: 0, badStreak: streak, safeMode: false, fronted: true)
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: folder.appendingPathComponent("run.json"), options: .atomic)
        }
    }

    /// The banner's "Try everything again": out of Safe Mode now, and the loop count starts over.
    public func tryEverythingAgain() {
        lock.withLock {
            _safeMode = false
            state.safeMode = false
            state.badStreak = 0
            save()
        }
    }
}

/// What Safe Mode holds back, and its words. Crisis help is never in the list (R-022).
public enum SafeMode {
    /// Not started in Safe Mode.
    public static let heldBack: [ShieldSubsystem] = [.mind, .voice, .look3D, .artPack]

    /// Whether `subsystem` may start: in Safe Mode only what is not held back; the crisis screen always.
    public static func allows(_ subsystem: ShieldSubsystem, safeMode: Bool) -> Bool {
        !safeMode || !heldBack.contains(subsystem)
    }

    public static let title = "Safe Mode"
    public static let banner = "Amika closed unexpectedly twice, so she started in Safe Mode: her mind, voice and 3D look are resting. Chat and crisis help work."
    public static let tryAgainButton = "Try everything again"
    public static let sendReportButton = "Send report"
    /// Said in Chat in Safe Mode when nothing else on the iPhone can answer (no Lite, no Mac).
    public static let chatLine = "I'm in Safe Mode after closing unexpectedly, so my mind is resting. Tap Try everything again at the top when you're ready. If you need help now, crisis help still works."
}

import Foundation

// crash-hunt (docs/briefs/crash-hunt.md): the person's iPhone crashed each time they texted her, and her mind's Metal
// path runs nowhere in CI (the simulator and the CI Macs are CPU only, F-phone-03). Whatever kills the app while her
// mind loads or replies (a ggml abort on Metal, a jetsam kill for memory), it must not kill it on every message.
//
// A marker file is written as a load or a reply begins, saying on what (GPU or CPU), and removed when it returns or
// throws. A marker found at launch means the app ended inside that work: it counts as one crash there, for this
// build. Each crash steps her down one rung for the rest of this build: GPU -> CPU -> no mind of hers (Lite, the Mac
// or the fixed line answer; the crisis card never needs her mind, R-022). A new build (a fix) starts again at the GPU.
// Only a run that ended in front counts (D-56405): a swipe-away or an iOS reclaim during a reply in the background
// steps nothing down (SubsystemGuard reads RunLedger.diedInFront).
// Never the user's words, a path or a token here: the files hold a rung, a build and counts.

/// What her mind may run on now, after the crashes this build had (`MindCrashGuard`).
public enum MindRung: String, Codable, Sendable, Equatable {
    case gpu, cpu, off
}

public final class MindCrashGuard: @unchecked Sendable {
    /// crash-shield step 4: the one guard every subsystem shares (her mind is `.mind` there).
    public let subsystems: SubsystemGuard
    /// The work the last run ended inside, found at this launch (nil: it ended cleanly or never ran her mind).
    public let crashedIn: MindCompute?

    /// crash-shield: her mind's loads and replies as breadcrumbs too (nil: none kept).
    public let breadcrumbs: BreadcrumbLog?

    /// Her mind's view of the app's SubsystemGuard (crash-shield): one guard, one record, one set of markers.
    public init(subsystems: SubsystemGuard, breadcrumbs: BreadcrumbLog? = nil) {
        self.subsystems = subsystems
        self.breadcrumbs = breadcrumbs
        if subsystems.crashedIn == .mind {
            crashedIn = subsystems.crashedAtLevel == .full ? .gpu : .cpu
        } else {
            crashedIn = nil
        }
    }

    /// Reads the marker the last run left, counts it, and removes it. `folder` is created if missing.
    public convenience init(folder: URL, build: String) {
        self.init(subsystems: SubsystemGuard(folder: folder, build: build))
    }

    /// Where her mind may run, for the rest of this build.
    public var rung: MindRung {
        switch subsystems.level(.mind) {
        case .full: .gpu
        case .reduced: .cpu
        case .off: .off
        }
    }

    /// Before a load or a reply on `compute`: the marker that a crash inside it leaves behind.
    public func begin(_ compute: MindCompute) {
        subsystems.begin(.mind, at: compute == .gpu ? .full : .reduced)
        breadcrumbs?.started(.mind)
    }

    /// After it returned or threw: no crash there.
    public func end() {
        subsystems.end(.mind)
        breadcrumbs?.finished(.mind)
    }

    /// Delete All keeps the count (it is about this build, not about them); a Lab reset clears it.
    public func reset() { subsystems.tryAgain(.mind) }

    /// One plain line for Settings > Crashes and Hangs, nil while she runs as usual.
    public var note: String? { subsystems.note(.mind) }
}

/// Her engine with the crash guard around each load and reply (MindGovernor runs it as any MindEngine).
public final class GuardedMindEngine: MindEngine, @unchecked Sendable {
    public let inner: MindEngine
    public let crashGuard: MindCrashGuard

    public init(_ inner: MindEngine, crashGuard: MindCrashGuard) {
        self.inner = inner
        self.crashGuard = crashGuard
    }

    public var loaded: MindCompute? { inner.loaded }

    public func load(compute: MindCompute, threads: Int) throws {
        crashGuard.begin(compute)
        defer { crashGuard.end() }
        try inner.load(compute: compute, threads: threads)
    }

    public func unload() { inner.unload() }
    public func cancel() { inner.cancel() }
    /// speed-root: her engine's own answer (the app's governor holds this wrapper, never the engine itself).
    public func setThreads(_ threads: Int) -> Bool { inner.setThreads(threads) }

    public func reply(_ request: MindRequest, onToken: (String) -> Bool) throws -> (MindCounts, MindStop) {
        crashGuard.begin(inner.loaded ?? .cpu)
        defer { crashGuard.end() }
        return try inner.reply(request, onToken: onToken)
    }

    public var residentBytes: Int64? { inner.residentBytes }
    public var lastTurn: MindTurnRecord? { inner.lastTurn }
    public func cancelLoad() { inner.cancelLoad() }
    public func clearCancel() { inner.clearCancel() }
    public func forget() { inner.forget() }
}

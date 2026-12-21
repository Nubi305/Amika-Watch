import Foundation

// crash-hunt (docs/briefs/crash-hunt.md): the person's iPhone crashed each time they texted her, and her mind's Metal
// path runs nowhere in CI (the simulator and the CI Macs are CPU only, F-phone-03). Whatever kills the app while her
// mind loads or replies (a ggml abort on Metal, a jetsam kill for memory), it must not kill it on every message.
//
// A marker file is written as a load or a reply begins, saying on what (GPU or CPU), and removed when it returns or
// throws. A marker found at launch means the app ended inside that work: it counts as one crash there, for this
// build. A crash steps her down for the rest of this build: GPU -> CPU, and off (Lite, the Mac or a fixed line answer;
// the crisis card never needs her mind, R-022) after a crash on each, or two on the CPU. A new build (a fix) starts
// again at the GPU, and "Try her mind again" on Crashes and Hangs starts this build again.
// Only work in front counts: a reply still running when the app leaves the foreground (send, then lock the phone)
// may be suspended and then ended by iOS or swiped away, which is no crash of hers (review, Fable).
// Never the user's words, a path or a token here: the files hold a rung, a build and counts.

/// What her mind may run on now, after the crashes this build had (`MindCrashGuard`).
public enum MindRung: String, Codable, Sendable, Equatable {
    case gpu, cpu, off
}

public final class MindCrashGuard: @unchecked Sendable {
    struct Record: Codable, Equatable {
        var build: String
        var gpuCrashes = 0
        var cpuCrashes = 0
    }

    private struct Marker: Codable {
        var compute: MindCompute
        var build: String
    }

    private let lock = NSLock()
    private let markerURL: URL
    private let recordURL: URL
    private let build: String
    private var record: Record
    private var open = 0
    private var inFront = true
    private var openOn: MindCompute = .cpu
    /// The work the last run ended inside, found at this launch (nil: it ended cleanly or never ran her mind).
    public let crashedIn: MindCompute?

    /// Reads the marker the last run left, counts it, and removes it. `folder` is created if missing.
    public init(folder: URL, build: String) {
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        markerURL = folder.appendingPathComponent("mind-working.json")
        recordURL = folder.appendingPathComponent("mind-crashes.json")
        self.build = build
        var record = (try? Data(contentsOf: recordURL)).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }
            ?? Record(build: build)
        if record.build != build { record = Record(build: build) }  // a new build: the GPU again
        var crashed: MindCompute?
        if let data = try? Data(contentsOf: markerURL), let marker = try? JSONDecoder().decode(Marker.self, from: data) {
            if marker.build == build {
                crashed = marker.compute
                switch marker.compute {
                case .gpu: record.gpuCrashes += 1
                case .cpu: record.cpuCrashes += 1
                }
            }
            try? fm.removeItem(at: markerURL)
        }
        crashedIn = crashed
        self.record = record
        if let data = try? JSONEncoder().encode(record) { try? data.write(to: recordURL, options: .atomic) }
    }

    /// Where her mind may run, for the rest of this build.
    public var rung: MindRung {
        lock.lock(); defer { lock.unlock() }
        return Self.rung(record)
    }

    static func rung(_ record: Record) -> MindRung {
        if record.cpuCrashes >= 2 || (record.cpuCrashes >= 1 && record.gpuCrashes >= 1) { return .off }
        if record.gpuCrashes > 0 || record.cpuCrashes > 0 { return .cpu }
        return .gpu
    }

    /// Before a load or a reply on `compute`: the marker that a crash inside it leaves behind.
    public func begin(_ compute: MindCompute) {
        lock.lock(); defer { lock.unlock() }
        open += 1
        openOn = compute
        if inFront { writeMarker() }
    }

    /// The app came to the front (true) or went to the background (false). In the background no marker is kept, so
    /// work iOS suspends and ends there counts nothing; back in front with work still open, it is marked again.
    public func setInFront(_ front: Bool) {
        lock.lock(); defer { lock.unlock() }
        inFront = front
        if !front { try? FileManager.default.removeItem(at: markerURL) } else if open > 0 { writeMarker() }
    }

    private func writeMarker() {
        guard let data = try? JSONEncoder().encode(Marker(compute: openOn, build: build)) else { return }
        try? data.write(to: markerURL, options: .atomic)
    }

    /// After it returned or threw: no crash there.
    public func end() {
        lock.lock(); defer { lock.unlock() }
        open = max(0, open - 1)
        if open == 0 { try? FileManager.default.removeItem(at: markerURL) }
    }

    /// "Try her mind again" (Settings > About > Crashes and Hangs): this build starts again at the GPU. Delete All
    /// keeps the count (it is about this build, not about them).
    public func reset() {
        lock.lock(); defer { lock.unlock() }
        record = Record(build: build)
        try? FileManager.default.removeItem(at: recordURL)
        try? FileManager.default.removeItem(at: markerURL)
    }

    /// One plain line for Settings > Crashes and Hangs, nil while she runs as usual.
    public var note: String? {
        switch rung {
        case .gpu: return nil
        case .cpu: return "Amika's mind stopped the app on this version, so it now runs on the processor (slower replies)."
        case .off: return "Amika's mind stopped the app on this version, so it is turned off until the next update. Lite Amika or your Mac answers, and crisis help always works."
        }
    }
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

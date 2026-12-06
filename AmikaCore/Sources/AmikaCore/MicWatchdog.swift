import Foundation

// The Watch mic's watchdog (watch-real, docs/COMPANION_NEXT.md problem 3). The engine tap has never run on a real
// Watch, and a report we could not read says it can deliver silence there (not verified). So the Watch checks every
// turn: no buffer within 1 s of the start, or 1.5 s of buffers that are all zero, and the turn stops with plain words
// and a way to type. The first real buffer is also what makes the start haptic and "Listening" show: never before the
// mic is live. Pure and clock-driven; the Watch feeds it from the tap and checks it on its tick.

public enum MicFault: String, Sendable, Equatable, CaseIterable {
    /// No buffer came from the tap within `MicWatchdog.firstBufferDeadline`.
    case noBuffers = "no_buffers"
    /// Buffers came, but every sample was zero for `MicWatchdog.silentLimit`.
    case allZero = "all_zero"
    /// The session or engine would not start (an error before any buffer).
    case startFailed = "start_failed"

    /// The words on the Watch. Plain, and the same for every cause: the cause goes to the Lab.
    public static let message = "I can't hear the microphone"
    /// The second line, under the message: typing works.
    public static let offer = "You can type instead"
}

public struct MicWatchdog: Sendable, Equatable {
    /// Talk's line while the mic is starting: "Listening..." waits for the first real buffer.
    public static let startingLabel = "Starting the mic..."
    public static let firstBufferDeadline: TimeInterval = 1.0
    public static let silentLimit: TimeInterval = 1.5

    public enum Verdict: Sendable, Equatable {
        /// Waiting for the first buffer, still in time.
        case waiting
        /// The mic is live: real samples came.
        case live
        case fault(MicFault)
    }

    public let startedAt: TimeInterval
    /// When the first buffer came (any buffer), nil before.
    public private(set) var firstBufferAt: TimeInterval?
    /// When the first buffer with a non-zero sample came: the mic is live from then on.
    public private(set) var liveAt: TimeInterval?
    /// The start of the current run of all-zero buffers.
    private var zeroSince: TimeInterval?
    public private(set) var fault: MicFault?

    public init(startedAt: TimeInterval) {
        self.startedAt = startedAt
    }

    /// One buffer from the tap at `at`. `peak`: its largest absolute sample (0: all zero). Returns true the first
    /// time the mic proves live (the caller plays the start haptic and shows "Listening").
    @discardableResult
    public mutating func buffer(peak: Int32, at: TimeInterval) -> Bool {
        guard fault == nil else { return false }
        if firstBufferAt == nil { firstBufferAt = at }
        if peak != 0 {
            zeroSince = nil
            if liveAt == nil {
                liveAt = at
                return true
            }
            return false
        }
        if zeroSince == nil { zeroSince = at }
        _ = check(at: at)
        return false
    }

    /// The session or the engine would not start.
    public mutating func startFailed() {
        if fault == nil { fault = .startFailed }
    }

    /// Called on every buffer and on the Watch's tick. Once a fault is found it stays.
    public mutating func check(at now: TimeInterval) -> Verdict {
        if let fault { return .fault(fault) }
        if firstBufferAt == nil {
            if now - startedAt >= Self.firstBufferDeadline {
                fault = .noBuffers
                return .fault(.noBuffers)
            }
            return .waiting
        }
        // All zero for the limit: from the first zero buffer of the current run. A Watch mic in a quiet room still
        // reads a little noise; exactly zero for 1.5 s means nothing reaches the tap.
        if let since = zeroSince, now - since >= Self.silentLimit {
            fault = .allZero
            return .fault(.allZero)
        }
        return liveAt == nil ? .waiting : .live
    }

    public var isLive: Bool { liveAt != nil && fault == nil }
}

/// The second capture path: `AVAudioRecorder` to a file that is deleted when the turn ends. Built, and off.
/// PRIVACY.md promises voice audio is never written to disk; this path changes that promise, so it stays off until
/// the real Watch proves the tap silent and the person says yes to the changed wording (docs/COMPANION_NEXT.md,
/// the person's decision 5). Nothing turns it on at run time.
public enum MicFileFallback {
    public static let enabled = false

    /// Whether a turn whose tap failed with `fault` may retry through the file path.
    public static func mayRetry(after fault: MicFault, enabled: Bool = MicFileFallback.enabled) -> Bool {
        guard enabled else { return false }
        return fault == .noBuffers || fault == .allZero
    }
}

/// The Lab's lines for the Watch audio path (docs/LAB.md, the device script): what the person reads out on their
/// Watch. Each line ends in a number or "none"; nothing here is a claim about a Watch until it ran there.
public struct WatchAudioTally: Sendable, Equatable {
    /// Mic faults this launch, by cause.
    public private(set) var faults: [MicFault: Int] = [:]
    /// Tap to live mic, per turn, in ms (the first-turn time is the first of them).
    public private(set) var micStartMs: [Int] = []
    public private(set) var activations = 0
    public private(set) var deactivations = 0
    /// Turns ended this launch.
    public private(set) var turnsEnded = 0

    public init() {}

    public mutating func fault(_ fault: MicFault) { faults[fault, default: 0] += 1 }

    public mutating func micStarted(afterMs ms: Int) { micStartMs.append(max(0, ms)) }

    public mutating func session(activations: Int, deactivations: Int, turnsEnded: Int) {
        self.activations = activations
        self.deactivations = deactivations
        self.turnsEnded = turnsEnded
    }

    public var lines: [String] {
        let faultText = MicFault.allCases.compactMap { f in faults[f].map { "\(f.rawValue) \($0)" } }.joined(separator: ", ")
        var out = ["Mic faults: " + (faultText.isEmpty ? "none" : faultText)]
        out.append("First turn, tap to live mic: " + (micStartMs.first.map { "\($0) ms" } ?? "not measured"))
        if micStartMs.count > 1, let last = micStartMs.last { out.append("Last turn, tap to live mic: \(last) ms") }
        out.append("Session: \(activations) on, \(deactivations) off, \(turnsEnded) turns ended")
        return out
    }
}

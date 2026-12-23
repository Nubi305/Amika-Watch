import Foundation

// crash-shield, the freeze probe: every time the iPhone's main thread stopped for a quarter of a second or more, how
// long, and what it was doing (AmikaPhone/Services/PhoneFreezeProbe.swift takes the samples with KSCrash's own
// backtrace call). The decisions only, no clock in here: the app passes seconds (R-024).
//
// A sample is code names alone: an image and its symbol (or an offset in the image, for the dSYM), cut by
// NativeCrash's rules. Nothing the person said or wrote can be in one, and nothing is sent: the log rides in the
// ShieldReport the person sees first and shares by their own tap.

/// What the main thread was doing at one moment of a freeze.
public struct FreezeSample: Codable, Sendable, Equatable {
    /// Seconds into the freeze.
    public var after: Double
    /// Innermost first, each with its depth: "0 libsystem_kernel.dylib mach_msg2_trap".
    public var frames: [String]

    public static let innermost = 14
    public static let own = 16

    /// `stack`: the whole stack, innermost first. Kept: the innermost frames, and past them the app's own (`isOwn`): a
    /// SwiftUI stack is a hundred frames deep, and the app's own code that started it is far out.
    public init(after: Double, stack: [(frame: String, isOwn: Bool)]) {
        self.after = after
        var kept: [String] = []
        var outer = 0
        for (depth, entry) in stack.enumerated() {
            if depth >= Self.innermost {
                guard entry.isOwn, outer < Self.own else { continue }
                outer += 1
            }
            kept.append("\(depth) \(NativeCrash.cleanFrame(entry.frame))")
        }
        frames = kept
    }

    /// Decoded from a file or the wire: every frame cut again.
    func cleaned() -> FreezeSample {
        var copy = self
        copy.frames = frames.prefix(Self.innermost + Self.own).compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 1)
            guard parts.count == 2, let depth = Int(parts[0]) else { return nil }
            return "\(depth) \(NativeCrash.cleanFrame(String(parts[1])))"
        }
        return copy
    }
}

/// One stop of the main thread.
public struct Freeze: Codable, Sendable, Equatable {
    /// Seconds since launch.
    public var startedAt: Double
    public var seconds: Double
    /// false: it was still stopped when this was last written (the app was then ended in it, if the log is an older run's).
    public var ended: Bool
    public var samples: [FreezeSample]

    /// The launch itself, before the main run loop's first turn: said as such, and never a report by itself.
    public var isLaunch: Bool { Self.isLaunch(startedAt: startedAt) }
    public static func isLaunch(startedAt: Double) -> Bool { startedAt < 0.1 }

    public init(startedAt: Double, seconds: Double, ended: Bool, samples: [FreezeSample]) {
        self.startedAt = startedAt
        self.seconds = seconds
        self.ended = ended
        self.samples = samples
    }
}

/// One run's freezes: how many, and the longest few with their samples.
public struct FreezeLog: Codable, Sendable, Equatable {
    /// Apple's definition of a hang, and KSCrash's threshold.
    public static let threshold: Double = 0.25
    /// A freeze this long makes a report of its own.
    public static let reportAfter: Double = 2
    public static let kept = 4
    public static let maxSamples = 8

    public private(set) var count = 0
    public private(set) var overASecond = 0
    public private(set) var totalSeconds: Double = 0
    /// Longest first.
    public private(set) var longest: [Freeze] = []

    public init() {}

    public var isEmpty: Bool { count == 0 && longest.isEmpty }
    /// The longest stop after the launch.
    public var longestSeconds: Double { longest.first { !$0.isLaunch }?.seconds ?? 0 }

    /// A freeze that ended is counted; one still going is shown, and replaced when it is recorded again.
    public mutating func record(_ freeze: Freeze) {
        longest.removeAll { $0.startedAt == freeze.startedAt }
        if freeze.ended {
            count += 1
            if freeze.seconds >= 1 { overASecond += 1 }
            totalSeconds += freeze.seconds
        }
        longest.append(freeze)
        longest = Array(longest.sorted { $0.seconds > $1.seconds }.prefix(Self.kept))
    }

    /// A stop that turned out to be the app suspended: its entry, written while it went on, goes.
    public mutating func drop(startedAt: Double) { longest.removeAll { $0.startedAt == startedAt } }

    /// From a file or the wire: bounded and every frame cut again.
    public func cleaned() -> FreezeLog {
        var copy = self
        copy.longest = longest.prefix(Self.kept).map { freeze in
            var freeze = freeze
            freeze.samples = freeze.samples.prefix(Self.maxSamples).map { $0.cleaned() }
            return freeze
        }
        return copy
    }

    /// For the report's text.
    public var lines: [String] {
        guard !isEmpty else { return [] }
        var out = [String(format: "Main thread stops of 0.25 s or more: %d (%d of a second or more), %.1f s in all",
                          count, overASecond, totalSeconds)]
        for freeze in longest {
            out.append(String(format: "Stopped %.2f s, %.1f s after launch", freeze.seconds, freeze.startedAt)
                + (freeze.isLaunch ? " (the launch itself)" : "")
                + (freeze.ended ? "" : " (not over when this was written)"))
            if freeze.samples.isEmpty { out.append("No sample: it was over before the probe's look") }
            for sample in freeze.samples {
                out.append(String(format: "Main thread %.2f s into it (innermost first):", sample.after))
                out += sample.frames
            }
        }
        return out
    }
}

/// What the main run loop's observers note, and when the probe's thread may park. The app holds it in a lock; main and the
/// probe's thread both use it. Seconds of uptime throughout.
public struct FreezeClock: Sendable {
    /// When the main run loop's pass now running began, nil while it waits.
    public private(set) var running: Double?
    /// How many passes have begun.
    public private(set) var passes = 0
    /// The probe's thread waits to be signalled by the next pass to begin.
    public private(set) var parked = false
    private var stops: [(from: Double, to: Double)] = []
    private var wokenAt: Double?

    public init() {}

    /// A pass begins. true: the probe is parked and must be signalled, once.
    public mutating func begin(_ now: Double) -> Bool {
        close(now)
        running = now
        passes &+= 1
        guard parked else { return false }
        parked = false
        wokenAt = now
        return true
    }

    /// The pass ends: main waits for work.
    public mutating func end(_ now: Double) {
        close(now)
        running = nil
    }

    private mutating func close(_ now: Double) {
        guard let running, now - running >= FreezeLog.threshold, stops.count < 50 else { return }
        stops.append((running, now))
    }

    /// The probe's look: the stops since the last one are handed over, and when it was woken.
    public mutating func look() -> (running: Double?, passes: Int, stops: [(from: Double, to: Double)], wokenAt: Double?) {
        defer {
            stops = []
            wokenAt = nil
        }
        return (running, passes, stops, wokenAt)
    }

    /// true: the probe must now wait for its signal. Only if nothing has begun since the look that saw `passes`; a pass
    /// that began in between would never signal.
    public mutating func park(seen passes: Int) -> Bool {
        parked = running == nil && self.passes == passes && stops.isEmpty
        return parked
    }

    /// The pass that began at `pass` is no stop: main turns in a loop inside it. Its clock starts again at `now`, or stops
    /// (nil). false: that pass is over already, and nothing changed.
    public mutating func turnedOut(_ pass: Double, now: Double?) -> Bool {
        guard running == pass else { return false }
        running = now
        return true
    }

    /// Delete All: the stops not yet taken, and the pass it runs in, whose end would write the log again.
    public mutating func forget() {
        stops = []
        running = nil
    }
}

/// When to look at the main thread, and which freeze a look belongs to. The main run loop says when a pass begins and
/// ends; the probe's own thread asks `next` and does as told. While main is idle it waits for the next pass to begin and
/// wakes for nothing; while main works it looks at the clock about five times a second.
public struct FreezeWatch: Sendable {
    /// Seconds into a freeze at which a sample is taken: early, then further apart, so a 29 s stop gives seven. The first
    /// is before `FreezeLog.threshold`, so a stop just past it was looked at too.
    public static let sampleAt: [Double] = [0.2, 0.5, 1, 2, 4, 8, 16, 32]
    /// While main works: the clock is read again after this long. No longer than the first sample's time, so a pass that
    /// begins during the wait is still looked at on time.
    public static let busyWait: Double = 0.2
    /// The probe's own thread woke this much later than it asked: the whole app was suspended (or starved), and the time
    /// is not a freeze of the main thread.
    public static let sleptThrough: Double = 1.5
    /// After a look, more: its first name lookups and its save can be slow on a busy phone, and must not cost the freeze.
    public static let sleptThroughInLook: Double = 5

    public enum Step: Sendable, Equatable {
        /// Main is idle: wait, with no end, until the next pass begins.
        case park
        case wait(Double)
        /// Sample now: the pass that began at `pass` has run this long.
        case sample(pass: Double, after: Double)
    }

    private var pass: Double?
    private var seen = 0
    private var taken = 0
    private var expected: Double?
    private var looked = false
    /// The last time the whole app slept: from when the probe should have woken to when it did.
    private var slept: (from: Double, to: Double)?

    public init() {}

    /// `running`: when the main run loop's current pass began, nil while it waits for work. `passes`: how many have begun.
    /// `wokenAt`: after `.park`, when the pass that ended it began (the probe was asked to wake then).
    public mutating func next(now: Double, running: Double?, passes: Int, wokenAt: Double? = nil) -> Step {
        if let expected = wokenAt ?? expected, now - expected > (looked ? Self.sleptThroughInLook : Self.sleptThrough) {
            slept = (expected, now)
        }
        looked = false
        expected = nil
        let worked = passes != seen
        seen = passes
        if running != pass {
            pass = running
            taken = 0
        }
        // Idle, and nothing since the last look: only then a park, or every short pass of an animation would wake the probe.
        guard let running else { return worked ? waiting(Self.busyWait, now) : .park }
        let age = now - running
        guard taken < Self.sampleAt.count, !sleptIn(from: running, to: now) else { return waiting(Self.busyWait, now) }
        guard age >= Self.sampleAt[taken] else {
            return waiting(min(Self.busyWait, Self.sampleAt[taken] - age + 0.005), now)
        }
        while taken < Self.sampleAt.count, Self.sampleAt[taken] <= age { taken += 1 }  // late: one look, not several
        expected = now
        looked = true
        return .sample(pass: running, after: age)
    }

    /// The app slept during this pass: its length says nothing about the main thread.
    public func sleptIn(from: Double, to: Double) -> Bool {
        guard let slept else { return false }
        return from < slept.to && to > slept.from
    }

    private mutating func waiting(_ seconds: Double, _ now: Double) -> Step {
        expected = now + seconds
        return .wait(seconds)
    }

    /// What a pass that seems long really is, asked before a look. The observers sit in the run loop's common modes; a
    /// loop run inside a pass in a mode of its own (some system sheets do) turns without them.
    public enum Pass: Sendable, Equatable {
        /// Main is in this pass's work: sample it.
        case working
        /// The run loop waits for work: main answers, whatever the clock says.
        case idle
        /// The run loop turns in a mode the probe does not watch yet: watch it, and count from now.
        case unwatched(mode: String)
    }

    /// `mode`: the run loop's current mode, nil outside it (the launch).
    public static func judge(loopWaits: Bool, mode: String?, watched: Set<String>) -> Pass {
        if let mode, !watched.contains(mode) { return .unwatched(mode: mode) }
        return loopWaits ? .idle : .working
    }
}

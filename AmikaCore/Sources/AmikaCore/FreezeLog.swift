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
    public var isLaunch: Bool { startedAt < 0.1 }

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
            for sample in freeze.samples {
                out.append(String(format: "Main thread %.2f s into it (innermost first):", sample.after))
                out += sample.frames
            }
        }
        return out
    }
}

/// When to look at the main thread, and which freeze a look belongs to. The main run loop says when a pass begins and
/// ends; the probe's own thread asks `next` and waits as told.
public struct FreezeWatch: Sendable {
    /// Seconds into a freeze at which a sample is taken: early, then further apart, so a 29 s stop gives seven.
    public static let sampleAt: [Double] = [0.25, 0.5, 1, 2, 4, 8, 16, 32]
    /// With nothing running, look again after this long.
    public static let idleWait: Double = 0.25
    /// The probe's own thread woke this much later than it asked: the whole app was suspended (or starved), and the time
    /// is not a freeze of the main thread.
    public static let sleptThrough: Double = 1.5
    /// After a look, more: its first name lookups and its save can be slow on a busy phone, and must not cost the freeze.
    public static let sleptThroughInLook: Double = 5

    public enum Step: Sendable, Equatable {
        case wait(Double)
        /// Sample now: the pass that began at `pass` has run this long.
        case sample(pass: Double, after: Double)
    }

    private var pass: Double?
    private var taken = 0
    private var expected: Double?
    private var looked = false
    /// The last time the whole app slept: from when the probe should have woken to when it did.
    private var slept: (from: Double, to: Double)?

    public init() {}

    /// `running`: when the main run loop's current pass began, nil while it waits for work.
    public mutating func next(now: Double, running: Double?) -> Step {
        if let expected, now - expected > (looked ? Self.sleptThroughInLook : Self.sleptThrough) { slept = (expected, now) }
        looked = false
        expected = nil
        if running != pass {
            pass = running
            taken = 0
        }
        guard let running, !sleptIn(from: running, to: now) else { return waiting(Self.idleWait, now) }
        let age = now - running
        guard taken < Self.sampleAt.count else { return waiting(Self.idleWait, now) }
        guard age >= Self.sampleAt[taken] else {
            return waiting(min(Self.idleWait, Self.sampleAt[taken] - age + 0.005), now)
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
}

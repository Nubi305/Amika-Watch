import Foundation

// docs/briefs/float.md: her small window over the iPhone's screen, through Picture in Picture (the one way iOS lets an
// app show over the Home Screen and other apps). What she does in it each frame and how often a frame is drawn are
// decided here, on Linux and tested (FloatLifeTests); the iPhone only renders it (AmikaPhone/Float). Every hour here
// is passed in: tests never read the clock (R-024).

/// How hot the phone is (ProcessInfo.ThermalState, mirrored so the logic is Foundation only on every platform).
public enum FloatHeat: Int, Sendable, Comparable, CaseIterable {
    case nominal, fair, serious, critical

    public static func < (a: FloatHeat, b: FloatHeat) -> Bool { a.rawValue < b.rawValue }
}

/// What the window's rendering depends on besides her state.
public struct FloatConditions: Sendable, Equatable {
    public var lowPower: Bool
    public var heat: FloatHeat
    /// A care episode or the check-in window after a flagged turn (R-2200): calm, breathing only.
    public var care: Bool
    /// The system said memory is low: no frames until it passes.
    public var memoryLow: Bool
    /// The local hour, 0...24 (asleep late at night); nil: no time of day.
    public var hour: Double?

    public init(lowPower: Bool = false, heat: FloatHeat = .nominal, care: Bool = false, memoryLow: Bool = false,
                hour: Double? = nil) {
        self.lowPower = lowPower
        self.heat = heat
        self.care = care
        self.memoryLow = memoryLow
        self.hour = hour
    }

    /// She stays where she stands: no walks, no waves, no proactive lines (care), or she is asleep, or the phone is
    /// saving power or warm.
    public var still: Bool { care || FloatSleep.asleep(hour: hour) || lowPower || heat >= .serious }

    /// The life layer's conditions for her director: care keeps her soft; low power and heat calm her.
    public var alive: AliveConditions {
        AliveConditions(lowPower: lowPower || heat >= .serious, hour: hour, care: care)
    }
}

/// Late at night she sleeps in her window.
public enum FloatSleep {
    public static func asleep(hour: Double?) -> Bool {
        guard let h = hour.map({ $0.truncatingRemainder(dividingBy: 24) }) else { return false }
        return h >= 23 || h < 6
    }
}

/// How many frames a second her window gets. A small window needs few: 15 while she moves, 5 when she only breathes
/// (asleep, in care, on Low Power Mode or a warm phone), none on a critical heat or low memory.
public enum FloatCadence {
    public static let lively = 15.0
    public static let calm = 5.0

    /// Frames per second, or nil: paused.
    public static func fps(_ c: FloatConditions) -> Double? {
        if c.memoryLow || c.heat == .critical { return nil }
        return c.still ? calm : lively
    }
}

/// Which frames to draw: one per 1/fps from an anchor, never two in one slot, re-anchored when the rate changes. The
/// driver asks it on each wake; it answers with the frame's presentation time, or nil when no new frame is due.
public struct FloatClock: Sendable, Equatable {
    public private(set) var anchor: TimeInterval
    public private(set) var fps: Double?
    /// Frames handed out so far.
    public private(set) var drawn = 0
    private var lastIndex = -1

    public init(start: TimeInterval) { anchor = start }

    public mutating func due(at t: TimeInterval, fps rate: Double?) -> TimeInterval? {
        if rate != fps {
            fps = rate
            anchor = t
            lastIndex = -1
        }
        guard let rate, rate > 0, t >= anchor else { return nil }
        let index = Int(((t - anchor) * rate).rounded(.down))
        guard index > lastIndex else { return nil }
        lastIndex = index
        drawn += 1
        return anchor + Double(index) / rate
    }

    /// How long the driver should sleep before asking again: the next slot, or a second while paused (to see the
    /// conditions change).
    public func wait(after t: TimeInterval) -> TimeInterval {
        guard let fps, fps > 0 else { return 1 }
        let next = anchor + Double(lastIndex + 1) / fps
        return min(1, max(0.005, next - t))
    }
}

/// Where she is in the window this frame.
public struct FloatStrollFrame: Sendable, Equatable {
    /// Her offset from the window's middle, as a fraction of its width (-reach...reach).
    public var x: Double
    public var walking: Bool
    /// 0..<1 through the current pair of steps (only while walking).
    public var step: Double
    /// Up from the ground, design units: each footfall lifts her a little.
    public var lift: Double
    /// -1: weight on her left leg, 1: right (BodyPose.weight), while walking.
    public var weight: Double

    public init(x: Double = 0, walking: Bool = false, step: Double = 0, lift: Double = 0, weight: Double = 0) {
        self.x = x
        self.walking = walking
        self.step = step
        self.lift = lift
        self.weight = weight
    }
}

/// Her walks in the window: she rests in the middle, walks a few steps to one side, lingers, and walks back. Seeded
/// (the same seed walks the same way). When `still`, she stands where she is and starts no walk.
public struct FloatStroll: Sendable, Equatable {
    /// How far from the middle she goes, as a fraction of the window's width.
    public static let reach = 0.18
    public static let nearest = 0.08
    /// Window widths a second.
    public static let speed = 0.06
    /// Pairs of steps a second.
    public static let stepRate = 1.0
    public static let rest: ClosedRange<Double> = 6...14
    public static let linger: ClosedRange<Double> = 2...5
    public static let liftHeight = 3.0

    enum Leg: Sendable, Equatable {
        case resting(until: TimeInterval)
        case walking(from: Double, to: Double, start: TimeInterval, end: TimeInterval)
    }

    private var random: AliveRandom
    private(set) var leg: Leg
    /// Where she stands (or stood when the walk began).
    public private(set) var x = 0.0

    public init(seed: UInt64, start: TimeInterval) {
        random = AliveRandom(seed: seed)
        leg = .resting(until: start)
        leg = .resting(until: start + random.uniform(Self.rest))
    }

    public mutating func frame(at t: TimeInterval, still: Bool) -> FloatStrollFrame {
        if case .walking(let from, let to, let start, let end) = leg {
            let k = end > start ? min(1, max(0, (t - start) / (end - start))) : 1
            let here = from + (to - from) * k
            if still {
                // Calm: she stops where she is.
                x = here
                leg = .resting(until: t + random.uniform(Self.rest))
                return FloatStrollFrame(x: x)
            }
            if k < 1 {
                let step = ((t - start) * Self.stepRate).truncatingRemainder(dividingBy: 1)
                let phase = step * 2 * Double.pi
                return FloatStrollFrame(x: here, walking: true, step: step, lift: abs(sin(phase)) * Self.liftHeight,
                                        weight: sin(phase))
            }
            x = to
            // Back home: a long rest; away: a short linger, then home.
            let pause = abs(x) < 0.001 ? Self.rest : Self.linger
            leg = .resting(until: t + random.uniform(pause))
            return FloatStrollFrame(x: x)
        }
        if case .resting(let until) = leg, t >= until {
            if still {
                leg = .resting(until: t + random.uniform(Self.rest))
                return FloatStrollFrame(x: x)
            }
            let to: Double
            if abs(x) > 0.001 {
                to = 0
            } else {
                let side: Double = random.unit() < 0.5 ? -1 : 1
                to = side * random.uniform(Self.nearest...Self.reach)
            }
            leg = .walking(from: x, to: to, start: t, end: t + abs(to - x) / Self.speed)
            return frame(at: t, still: false)
        }
        return FloatStrollFrame(x: x)
    }
}

/// The window's shape: portrait, 3:4, small enough to keep cheap (pixels, at the sample buffer's size).
public enum FloatWindowSize {
    public static let width = 300
    public static let height = 400
}

/// The person's switch and the words around it (docs/briefs/float.md step 2; R-016: a switch they control).
public enum FloatSwitchText {
    public static let title = "Let her float over your screen"
    public static let footer = "When you leave the app she comes with you, in a small window you can drag anywhere. Tap it to come back to her; close it and she stays in the app until you let her out again."
    public static let offer = "She can float over your screen in a small window when you leave the app."
    public static let offerYes = "Let her out"
    public static let offerNo = "Not now"
}

/// "Amika, come with me": a closed set of whole sayings (nothing else starts floating). The crisis screen never sees
/// these as anything but what they are: they hold no words it screens for.
public enum FloatAsk {
    static let sayings: Set<String> = [
        "come with me", "come with me amika", "amika come with me", "hey amika come with me",
        "float", "float with me", "amika float", "come out", "come out amika", "amika come out",
    ]

    public static func matches(_ text: String) -> Bool {
        let words = text.lowercased()
            .map { $0.isLetter || $0 == " " ? $0 : " " }
        let said = String(words).split(separator: " ").joined(separator: " ")
        return sayings.contains(said)
    }
}

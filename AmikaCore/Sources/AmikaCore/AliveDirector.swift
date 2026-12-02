import Foundation

// Amika is fully alive (D-27, notes D-016): she blinks at natural intervals, breathes, sways a little, looks up while
// thinking and at you while listening, changes emotion smoothly, and lip-syncs to her own voice (LipSync.swift).
// Plain values and an injected clock and seed, so every behaviour is tested on Linux. The SwiftUI players (the drawn
// AmikaFace and the layered sprite player in Shared/) only read `AliveFrame`.
//
// Replaces PetFrame's fixed timings (blink every 4 s, flap every 0.3 s) where the alive players are used; PetFrame
// stays for the gallery and the complication's still frame.

/// What her eyes do this instant. The same keys as the art manifest's eye variants (art/MANIFEST.md).
public enum AliveEyes: String, Sendable, CaseIterable, Codable {
    case open, half, closed, happyClosed, surprised, lookUp
}

/// Mouth shapes: closed, the five vowels LipSync estimates, and the two expression mouths. Same keys as the manifest.
public enum AliveMouth: String, Sendable, CaseIterable, Codable {
    case closed, a, i, u, e, o, smile, frown
}

public enum AliveBrows: String, Sendable, CaseIterable, Codable {
    case none, worried, focused
}

/// The conditions under which she must be a calm still (spec 19.1 Reduce Motion; Always On dims the screen and
/// refreshes about once a minute; Low Power saves the battery).
public struct AliveConditions: Sendable, Equatable {
    public var reduceMotion: Bool
    public var luminanceReduced: Bool
    public var lowPower: Bool

    public init(reduceMotion: Bool = false, luminanceReduced: Bool = false, lowPower: Bool = false) {
        self.reduceMotion = reduceMotion
        self.luminanceReduced = luminanceReduced
        self.lowPower = lowPower
    }

    public var calm: Bool { reduceMotion || luminanceReduced || lowPower }
}

/// One frame for the players.
public struct AliveFrame: Sendable, Equatable {
    public var state: PetState
    /// The state being left, while `transition` < 1 (the players cross-fade); nil once settled.
    public var fromState: PetState?
    /// 0...1 progress of the emotion transition.
    public var transition: Double
    public var eyes: AliveEyes
    /// 0 = closed, 1 = fully open (the drawn face scales the eye height with it).
    public var eyeOpenness: Double
    /// Where she looks, -1...1 each way (x right, y down). (0, 0) = at you.
    public var gazeX: Double
    public var gazeY: Double
    public var mouth: AliveMouth
    /// 0 = closed, 1 = wide open.
    public var mouthOpen: Double
    public var brows: AliveBrows
    public var blush: Bool
    /// Breathing scale, 1.0 ... 1.03 (spec 19.1).
    public var scale: Double
    /// Idle micro-sway, degrees, about the neck.
    public var swayDegrees: Double
    /// Vertical offset in points per 100 pt of face (breath lift plus the happy/waiting bounce).
    public var bobY: Double
    /// True when nothing moves: the player can stop its timeline.
    public var still: Bool
}

extension AliveFrame {
    /// The look being left during an emotion change, with this frame's motion (breath, sway, gaze, blink), for the
    /// players' cross-fade: drawn under the new look at opacity 1 - `transition`. nil once settled.
    public var outgoing: AliveFrame? {
        guard let fromState, transition < 1 else { return nil }
        var old = AliveDirector.still(fromState)
        old.transition = transition
        old.still = still
        old.scale = scale
        old.swayDegrees = swayDegrees
        old.bobY = bobY
        old.gazeX = gazeX
        old.gazeY = gazeY
        if !AliveDirector.eyesClosedFor(fromState) {
            old.eyes = eyes
            old.eyeOpenness = eyeOpenness
        }
        return old
    }

    /// The new look's opacity: `transition` while it fades in over the old one, else 1.
    public var incomingOpacity: Double { outgoing == nil ? 1 : transition }
}

/// A small, fast, seedable PRNG (SplitMix64), so blink timing is natural but reproducible in tests.
public struct AliveRandom: Sendable, Equatable {
    private var state: UInt64

    public init(seed: UInt64) { state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in [0, 1).
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }

    public mutating func uniform(_ range: ClosedRange<Double>) -> Double {
        range.lowerBound + unit() * (range.upperBound - range.lowerBound)
    }
}

/// When she blinks. Intervals 2...6 s (people blink roughly every 2-6 s at rest), skewed short; about 1 in 6 blinks is
/// a double blink. One blink: 60 ms closing, 50 ms closed, 90 ms opening (200 ms, the natural range is 100-400 ms).
public struct BlinkSchedule: Sendable, Equatable {
    public static let interval: ClosedRange<Double> = 2...6
    public static let doubleChance = 1.0 / 6
    public static let doubleGap: TimeInterval = 0.12
    public static let closing: TimeInterval = 0.06
    public static let closed: TimeInterval = 0.05
    public static let opening: TimeInterval = 0.09
    public static var duration: TimeInterval { closing + closed + opening }

    private var random: AliveRandom
    /// Start times of planned blinks, ascending; the oldest are dropped as time passes.
    public private(set) var starts: [TimeInterval] = []
    private var horizon: TimeInterval

    public init(seed: UInt64, start: TimeInterval) {
        random = AliveRandom(seed: seed)
        horizon = start
        plan(until: start + 1)
    }

    private mutating func plan(until t: TimeInterval) {
        while horizon <= t + Self.interval.upperBound {
            // Skewed toward the short end: the square of a uniform, mapped onto 2...6 s.
            let u = random.unit()
            let gap = Self.interval.lowerBound + (u * u * 0.6 + u * 0.4) * (Self.interval.upperBound - Self.interval.lowerBound)
            horizon += gap
            starts.append(horizon)
            if random.unit() < Self.doubleChance {
                let second = horizon + Self.duration + Self.doubleGap
                starts.append(second)
                horizon = second
            }
        }
    }

    /// Beyond this many seconds past the plan, the schedule jumps forward instead of planning every missed blink.
    public static let catchUp: TimeInterval = 30

    /// Eye openness 0...1 from blinking alone at time `t` (1 = not blinking). Time only moves forward here: an earlier
    /// `t` than the last call is not replanned, and blinks planned up to 10 s before the latest call still count.
    public mutating func openness(at t: TimeInterval) -> Double {
        if t - horizon > Self.catchUp {
            // Long unseen (an app suspended for hours): no one saw the missed blinks, so plan from now.
            starts.removeAll()
            horizon = t
        }
        plan(until: t)
        if let keep = starts.firstIndex(where: { $0 + Self.duration >= t - 10 }), keep > 0 {
            starts.removeFirst(keep)
        }
        for start in starts where t >= start && t < start + Self.duration {
            let d = t - start
            if d < Self.closing { return 1 - d / Self.closing }
            if d < Self.closing + Self.closed { return 0 }
            return (d - Self.closing - Self.closed) / Self.opening
        }
        return 1
    }

    /// The planned blink start times in [from, to): for tests and the Lab.
    public mutating func blinks(from: TimeInterval, to: TimeInterval) -> [TimeInterval] {
        plan(until: to)
        return starts.filter { $0 >= from && $0 < to }
    }
}

/// Small, slow glances while idle (saccades every 1.5-4 s to a nearby point, then back toward you).
public struct GazeSchedule: Sendable, Equatable {
    private var random: AliveRandom
    private var nextAt: TimeInterval
    private var target: (x: Double, y: Double) = (0, 0)
    private var previous: (x: Double, y: Double) = (0, 0)
    private var movedAt: TimeInterval

    public init(seed: UInt64, start: TimeInterval) {
        random = AliveRandom(seed: seed ^ 0xA11CE)
        nextAt = start + 1.5
        movedAt = start - 1
    }

    public static func == (a: GazeSchedule, b: GazeSchedule) -> Bool {
        a.random == b.random && a.nextAt == b.nextAt && a.target == b.target && a.movedAt == b.movedAt
    }

    /// Idle gaze at `t`. A saccade takes 80 ms; between them the eyes hold still.
    public mutating func idle(at t: TimeInterval) -> (x: Double, y: Double) {
        if t - nextAt > BlinkSchedule.catchUp { nextAt = t }  // long unseen: glance from now, not every missed one
        while t >= nextAt {
            previous = target
            // Mostly at you; every other glance a little to the side.
            target = random.unit() < 0.5 ? (0, 0) : (random.uniform(-0.45...0.45), random.uniform(-0.2...0.25))
            movedAt = nextAt
            nextAt += random.uniform(1.5...4)
        }
        let k = min(1, max(0, (t - movedAt) / 0.08))
        return (previous.x + (target.x - previous.x) * k, previous.y + (target.y - previous.y) * k)
    }
}

/// Drives one Amika on one screen. Hold one per visible face (the players keep it in a reference box).
public struct AliveDirector: Sendable, Equatable {
    /// Emotion cross-fade length.
    public static let transitionTime: TimeInterval = 0.25
    /// Breathing: 1.0 -> 1.03 over 2 s, eased, and back (spec 19.1: "over 2s, easeInOut, repeat"): a 4 s breath.
    public static let breathPeriod: TimeInterval = 4
    public static let breathAmplitude = 0.03
    /// Idle sway, degrees; a slow pair of sines so it never looks like a metronome.
    public static let swayAmplitude = 1.2

    private var blinks: BlinkSchedule
    private var gaze: GazeSchedule
    private var current: PetState?
    private var previous: PetState?
    private var changedAt: TimeInterval = -.infinity
    private let swayPhase: Double

    public init(seed: UInt64 = UInt64.random(in: 0...UInt64.max), start: TimeInterval) {
        blinks = BlinkSchedule(seed: seed, start: start)
        gaze = GazeSchedule(seed: seed, start: start)
        var r = AliveRandom(seed: seed ^ 0x5A5A)
        swayPhase = r.uniform(0...(2 * .pi))
    }

    /// Eyes an emotion holds closed (a blink would make no sense there).
    public static func eyesClosedFor(_ state: PetState) -> Bool {
        let eyes = PetLook.of(state).eyes
        return eyes == .closed || eyes == .happyArcs
    }

    /// The resting look of a state, in alive terms.
    public static func baseEyes(_ state: PetState) -> AliveEyes {
        switch PetLook.of(state).eyes {
        case .open, .focused, .droopy: .open
        case .closed: .closed
        case .happyArcs: .happyClosed
        case .lookUp: .lookUp
        case .wide: .surprised
        }
    }

    public static func baseMouth(_ state: PetState) -> AliveMouth {
        switch PetLook.of(state).mouth {
        case .smile, .bigSmile: .smile
        case .frown: .frown
        case .flat: .closed
        case .small: .o
        case .open: .a
        }
    }

    public static func brows(_ state: PetState) -> AliveBrows {
        switch PetLook.of(state).eyes {
        case .focused: .focused
        case .droopy: .worried
        default: .none
        }
    }

    /// The calm still of a state: no blink, no sway, no breath; eyes and mouth at rest. Talking shows a half-open "a".
    public static func still(_ state: PetState) -> AliveFrame {
        let talking = state == .talking
        return AliveFrame(state: state, fromState: nil, transition: 1, eyes: baseEyes(state),
                          eyeOpenness: eyesClosedFor(state) ? 0 : 1, gazeX: 0, gazeY: state == .thinking ? -0.6 : 0,
                          mouth: talking ? .a : baseMouth(state), mouthOpen: talking ? 0.4 : (baseMouth(state) == .o ? 0.25 : 0),
                          brows: brows(state), blush: PetLook.of(state).blush, scale: 1, swayDegrees: 0, bobY: 0, still: true)
    }

    /// The frame at time `t` (seconds, any monotonic clock). `speech` is LipSync's mouth for her voice right now, nil
    /// when no audio is playing (a talking state without audio, e.g. the system voice, gets a gentle generated flap).
    public mutating func frame(at t: TimeInterval, state: PetState, speech: MouthShape? = nil,
                               conditions: AliveConditions = AliveConditions()) -> AliveFrame {
        if state != current {
            previous = current
            current = state
            changedAt = t
        }
        // V15_DESIGN 8: asleep in quiet hours she does not move; Reduce Motion / Always On / Low Power: calm stills.
        if conditions.calm || state == .sleeping {
            var still = Self.still(state)
            if let speech, state == .talking, !conditions.reduceMotion, !conditions.luminanceReduced {
                // Low Power keeps her mouth following her voice (it is what tells you she is speaking) but nothing else.
                still.mouth = speech.mouth
                still.mouthOpen = speech.open
                still.still = false
            }
            return still
        }

        let progress = min(1, max(0, (t - changedAt) / Self.transitionTime))
        var frame = Self.still(state)
        frame.still = false
        frame.fromState = progress < 1 ? previous : nil
        frame.transition = progress

        // Breath: eased rise and fall, 4 s.
        let breath = (1 - cos(2 * .pi * t / Self.breathPeriod)) / 2
        frame.scale = 1 + Self.breathAmplitude * breath
        frame.bobY = -0.6 * breath
        if state == .waitingForYou || state == .happy {
            frame.bobY += -abs(sin(t * .pi * (state == .happy ? 2 : 1))) * 4
        }
        frame.swayDegrees = Self.swayAmplitude * (0.7 * sin(2 * .pi * t / 7.3 + swayPhase) + 0.3 * sin(2 * .pi * t / 3.1))

        // Gaze: up while thinking (with a slow drift), at you while listening or talking, glances while idle.
        switch state {
        case .thinking:
            frame.gazeX = 0.35 * sin(2 * .pi * t / 5)
            frame.gazeY = -0.7
        case .listening, .listeningForWakeWord, .talking, .waitingForYou:
            frame.gazeX = 0
            frame.gazeY = 0
        default:
            let g = gaze.idle(at: t)
            frame.gazeX = g.x
            frame.gazeY = g.y
        }

        // Blinks, never while an emotion holds the eyes closed, and not in the first half of an emotion change.
        let blink = blinks.openness(at: t)
        if !Self.eyesClosedFor(state), progress >= 0.5 {
            frame.eyeOpenness = blink
            if blink <= 0.05 {
                frame.eyes = .closed
            } else if blink < 0.7 {
                frame.eyes = .half
            }
        }

        // Mouth: her voice when it plays; otherwise a soft generated flap while talking, else the emotion's mouth.
        if let speech {
            frame.mouth = speech.mouth
            frame.mouthOpen = speech.open
        } else if state == .talking {
            let flap = (1 - cos(2 * .pi * t / 0.3)) / 2
            frame.mouth = flap > 0.5 ? .a : .closed
            frame.mouthOpen = 0.15 + 0.6 * flap
        }
        return frame
    }

    /// How often the player should redraw. Paused when still; 30 fps when lip-syncing or blinking matters, else 20.
    public static func frameInterval(state: PetState, speaking: Bool, conditions: AliveConditions) -> TimeInterval? {
        if conditions.reduceMotion || conditions.luminanceReduced { return nil }
        if conditions.lowPower { return speaking ? 1.0 / 15 : nil }
        if state == .sleeping { return nil }
        return speaking || state == .talking ? 1.0 / 30 : 1.0 / 20
    }
}

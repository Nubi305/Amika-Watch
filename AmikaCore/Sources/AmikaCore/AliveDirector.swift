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
    /// The local hour, 0...24, for her time of day (sleepy late at night, a stretch in the morning: BodyLife). The
    /// players pass the device's; tests pass a made-up one; nil means no time-of-day behaviour.
    public var hour: Double?
    /// A care turn (her crisis screen flagged the person's words): she is still and soft. Her body makes no fidget, no
    /// stretch, no weight shift and no glance at a touch; she breathes and blinks (docs/briefs/alive-body.md).
    public var care: Bool

    public init(reduceMotion: Bool = false, luminanceReduced: Bool = false, lowPower: Bool = false, hour: Double? = nil,
                care: Bool = false) {
        self.reduceMotion = reduceMotion
        self.luminanceReduced = luminanceReduced
        self.lowPower = lowPower
        self.hour = hour
        self.care = care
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
    /// Her head on her shoulders (grouped art and the drawn face): a turn in degrees, clockwise on screen, about the
    /// neck, then a shift in hundredths of the face's width (x right, y down). All 0 at rest.
    public var headRoll: Double = 0
    public var headX: Double = 0
    public var headY: Double = 0
    /// How far her chin is dropped, 0...1 (follows the mouth's openness).
    public var jaw: Double = 0
    /// The mouth shape being left while `mouthMix` < 1 (the players draw `mouth` over it at opacity `mouthMix`);
    /// nil once settled.
    public var mouthFrom: AliveMouth?
    public var mouthMix: Double = 1
    /// Her body this instant (BodyLife; drawn by BodyFigure when the full body shows). At rest in a calm still.
    public var body: BodyPose = .rest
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
        old.headRoll = headRoll
        old.headX = headX
        old.headY = headY
        old.body = body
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
    // 0x1p53 is 2^53 as a Double: `1 << 53` is an Int, and the Watch's Int is 32 bits (arm64_32), where it is 0.
    public mutating func unit() -> Double { Double(next() >> 11) / 0x1p53 }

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
    private var head: HeadMotion
    private var mouthBlend = MouthBlend()
    private var body: BodyLife

    /// The most her head turns, degrees: the art's (AliveManifest.headTurnLimit); the drawn face keeps HeadMotion's.
    public var headTurnLimit: Double {
        get { head.turnLimit }
        set { head.turnLimit = newValue }
    }

    public init(seed: UInt64 = UInt64.random(in: 0...UInt64.max), start: TimeInterval) {
        blinks = BlinkSchedule(seed: seed, start: start)
        gaze = GazeSchedule(seed: seed, start: start)
        head = HeadMotion(seed: seed)
        body = BodyLife(seed: seed, start: start)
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
                          brows: brows(state), blush: PetLook.of(state).blush, scale: 1, swayDegrees: 0, bobY: 0, still: true,
                          jaw: talking ? 0.4 : (baseMouth(state) == .o ? 0.25 : 0), body: BodyPose.still(state))
    }

    /// How far the chin drops for a mouth: its openness for the speaking shapes, none for a smile or frown.
    public static func jaw(_ mouth: AliveMouth, open: Double) -> Double {
        switch mouth {
        case .closed, .smile, .frown: 0
        default: min(1, max(0, open))
        }
    }

    /// Her head nods once, now (she has heard you). Ignored while she is a calm still.
    public mutating func nod(at t: TimeInterval) {
        head.nod(at: t, depth: 1)
    }

    /// A touch on her at (x, y), each -1...1 across her frame (x right, y down): her eyes and head turn to it for a
    /// moment (BodyLife.attentionTime). It never speaks for her and never starts a turn. Ignored while she is a calm still.
    public mutating func attend(x: Double, y: Double, at t: TimeInterval) {
        body.attend(x: x, y: y, at: t)
    }

    /// Something a gesture can answer (BodyCue: a greeting, thanks, shyness...): she plays a whole-figure clip for it
    /// if the pack draws one (`clipLengths`), at most one every 20–40 s, never in a care turn or as a calm still.
    public mutating func cue(_ cue: BodyCue, at t: TimeInterval) {
        body.cue(cue, at: t)
    }

    /// The clips the pack draws and how long each plays (AliveManifest.clipLengths); empty: she plays none.
    public var clipLengths: [BodyClipName: TimeInterval] {
        get { body.clipLengths }
        set { body.clipLengths = newValue }
    }

    /// Late at night her lids are heavier while she is idle: the most her eyes open (1 = no limit).
    public static func sleepyLids(hour: Double?, state: PetState) -> Double {
        guard DayEnergy.isLate(hour: hour), BodyLife.fidgets(in: state) else { return 1 }
        return 0.72
    }

    /// The breath's length: 4 s, slower when she is sleepy.
    public static func breathLength(hour: Double?) -> TimeInterval {
        breathPeriod / DayEnergy.of(hour: hour).squareRoot()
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
            head.rest()
            body.rest(state)
            mouthBlend = MouthBlend()
            var still = Self.still(state)
            if let speech, state == .talking, !conditions.luminanceReduced {
                // Low Power and Reduce Motion keep her mouth following her voice (it is what tells you she is
                // speaking; docs/briefs/mouth-everywhere.md) but nothing else: no nod, no sway, no breath.
                still.mouth = speech.mouth
                still.mouthOpen = speech.open
                still.jaw = Self.jaw(speech.mouth, open: speech.open)
                still.still = false
            }
            return still
        }

        let progress = min(1, max(0, (t - changedAt) / Self.transitionTime))
        var frame = Self.still(state)
        frame.still = false
        frame.fromState = progress < 1 ? previous : nil
        frame.transition = progress

        // Breath: eased rise and fall, 4 s (slower late at night).
        let breath = (1 - cos(2 * .pi * t / Self.breathLength(hour: conditions.hour))) / 2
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
            if !conditions.care, let look = body.lookAroundGaze(at: t) {
                frame.gazeX = look.x
                frame.gazeY = look.y
            }
        }
        // A touch draws her eyes to it, whatever she is doing (her head follows her eyes below).
        if !conditions.care, let touch = body.attentionGaze(at: t) {
            frame.gazeX = touch.x
            frame.gazeY = touch.y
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

        frame.eyeOpenness = min(frame.eyeOpenness, Self.sleepyLids(hour: conditions.hour, state: state))

        // Mouth: her voice when it plays; otherwise a soft generated flap while talking, else the emotion's mouth.
        if let speech {
            frame.mouth = speech.mouth
            frame.mouthOpen = speech.open
        } else if state == .talking {
            let flap = (1 - cos(2 * .pi * t / 0.3)) / 2
            frame.mouth = flap > 0.5 ? .a : .closed
            frame.mouthOpen = 0.15 + 0.6 * flap
        }
        frame.jaw = Self.jaw(frame.mouth, open: frame.mouthOpen)
        let blended = mouthBlend.apply(frame.mouth, at: t)
        frame.mouth = blended.mouth
        frame.mouthFrom = blended.from
        frame.mouthMix = blended.mix

        // Her head on her shoulders (grouped art, the drawn face): idle drift, the state's lean, her gaze, her voice.
        let pose = head.pose(at: t, state: state, gazeX: frame.gazeX, gazeY: frame.gazeY,
                             speech: speech.map(\.open) ?? (state == .talking ? frame.mouthOpen : nil))
        frame.headRoll = pose.roll
        frame.headX = pose.x
        frame.headY = pose.y
        if DayEnergy.isLate(hour: conditions.hour), BodyLife.fidgets(in: state) {   // a sleepy droop
            frame.headY = min(HeadMotion.yLimit, frame.headY + 0.8)
        }
        frame.body = body.pose(at: t, state: state, breath: breath, headX: frame.headX, headRoll: frame.headRoll,
                               hour: conditions.hour, care: conditions.care)
        return frame
    }

    /// How often the player should redraw. Paused when still; 30 fps when lip-syncing or blinking matters, else 20.
    public static func frameInterval(state: PetState, speaking: Bool, conditions: AliveConditions) -> TimeInterval? {
        if conditions.luminanceReduced { return nil }
        if conditions.reduceMotion || conditions.lowPower { return speaking ? 1.0 / 15 : nil }
        if state == .sleeping { return nil }
        return speaking || state == .talking ? 1.0 / 30 : 1.0 / 20
    }

    /// How often her full body redraws (the iPhone and the Mac: 60 fps, so her springs and hands move smoothly). The
    /// same pauses as the face: still in Always On and asleep, and Reduce Motion or Low Power only redraw her mouth.
    public static func bodyFrameInterval(state: PetState, speaking: Bool, conditions: AliveConditions) -> TimeInterval? {
        if conditions.luminanceReduced || conditions.reduceMotion || conditions.lowPower || state == .sleeping {
            return frameInterval(state: state, speaking: speaking, conditions: conditions)
        }
        return 1.0 / 60
    }
}

/// The mouth's shape changes as the players draw them: a new open shape fades in over the old one (no pop) and is held
/// at least `hold` before the next open shape replaces it (no flicker); opening from closed and closing never wait.
/// Closing is at once, as lips snap shut: a fade would draw the open shape whole on the first closed frame at 30 fps
/// (measured: m/b/p drawn closed fell from 86 % to 49 % with a 40 ms fade). The jaw still eases.
public struct MouthBlend: Sendable, Equatable {
    public static let hold: TimeInterval = 0.07
    public static let fade: TimeInterval = 0.08

    private var shown: AliveMouth?
    private var from: AliveMouth?
    private var changedAt: TimeInterval = -.infinity

    public init() {}

    public mutating func apply(_ wanted: AliveMouth, at t: TimeInterval) -> (mouth: AliveMouth, from: AliveMouth?, mix: Double) {
        guard let current = shown, t >= changedAt else {
            shown = wanted
            from = nil
            changedAt = t
            return (wanted, nil, 1)
        }
        if wanted != current, wanted == .closed || current == .closed || t - changedAt >= Self.hold {
            from = wanted == .closed ? nil : current
            shown = wanted
            changedAt = t
        }
        guard from != nil else { return (shown ?? wanted, nil, 1) }
        let mix = min(1, max(0, (t - changedAt) / Self.fade))
        return (shown ?? wanted, mix < 1 ? from : nil, mix)
    }
}

/// Her head on her shoulders: where it is turned and shifted at each instant (AliveFrame.headRoll, headX, headY).
/// - idle: a slow drift from seeded value noise (random at every lattice point, so it never repeats exactly);
/// - listening: a tilt to her side and a little lean in; thinking: chin up, turned the other way; waiting: a tilt;
/// - the head turns after her eyes (a spring, so it lags a glance and settles);
/// - speaking: the head dips with her voice's emphasis and sways with its loudness, and gives a small settling nod
///   at the end of a sentence;
/// - `nod`: one nod (she has heard you).
/// Every target is reached through a critically damped spring: she settles, never snaps. Calm stills: all zero.
public struct HeadMotion: Sendable, Equatable {
    /// Limits: degrees, and hundredths of the face's width.
    public static let rollLimit = 8.0
    public static let xLimit = 3.0
    public static let yLimit = 2.5
    /// A nod: the head dips this far (hundredths of the face's width) and is back in `nodTime`.
    public static let nodDepth = 1.6
    public static let nodTime: TimeInterval = 0.75
    /// A sentence end: at least this much voice, then this much quiet.
    public static let sentenceVoiced: TimeInterval = 0.8
    public static let sentenceQuiet: TimeInterval = 0.25

    /// A critically damped spring toward a moving target.
    struct Spring: Sendable, Equatable {
        var value = 0.0
        var velocity = 0.0
        let omega: Double

        mutating func step(toward target: Double, dt: TimeInterval) {
            let steps = max(1, Int((dt * 60).rounded(.up)))
            let h = dt / Double(steps)
            for _ in 0..<steps {
                velocity += (omega * omega * (target - value) - 2 * omega * velocity) * h
                value += velocity * h
            }
        }

        mutating func snap(_ target: Double) {
            value = target
            velocity = 0
        }
    }

    private let seed: UInt64
    /// -1 or 1: the side she tilts to while listening.
    private let side: Double
    private var roll = Spring(omega: 5)
    private var x = Spring(omega: 4.5)
    private var y = Spring(omega: 7)
    private var last: TimeInterval?
    /// Just out of a calm still: ease from rest instead of snapping to the target.
    private var fromRest = false
    private var nodAt: TimeInterval = -.infinity
    private var nodDepth = 0.0
    private var slowVoice = 0.0
    private var fastVoice = 0.0
    private var voiced: TimeInterval = 0
    private var quiet: TimeInterval = 0
    /// The most her head turns, degrees (the art's head.max_turn_deg): the whole turn (listening tilt, sway, speech
    /// and nod together) is scaled by turnLimit / rollLimit, so it keeps its character and never passes this.
    public var turnLimit: Double = HeadMotion.rollLimit {
        didSet { turnLimit = min(Self.rollLimit, max(0, turnLimit.isFinite ? turnLimit : Self.rollLimit)) }
    }

    public init(seed: UInt64) {
        self.seed = seed
        var r = AliveRandom(seed: seed ^ 0x4EAD)
        side = r.unit() < 0.5 ? -1 : 1
    }

    /// Smooth value noise in [-1, 1]: a seeded random value at every integer, eased between them.
    static func noise(_ u: Double, seed: UInt64) -> Double {
        let i = floor(u)
        let f = u - i
        func at(_ k: Double) -> Double {
            var r = AliveRandom(seed: seed &+ UInt64(bitPattern: Int64(k)) &* 0x9E37_79B9_7F4A_7C15)
            return r.unit() * 2 - 1
        }
        let e = f * f * f * (f * (f * 6 - 15) + 10)
        return at(i) + (at(i + 1) - at(i)) * e
    }

    /// Two octaves of noise: a slow wander and a quicker small one.
    func drift(_ t: TimeInterval, _ channel: UInt64) -> Double {
        0.7 * Self.noise(t / 3.7, seed: seed ^ (channel &* 0x51)) + 0.3 * Self.noise(t / 1.3, seed: seed ^ (channel &* 0x1F3))
    }

    /// Back to rest at once (a calm still); the next pose eases from there.
    public mutating func rest() {
        roll.snap(0)
        x.snap(0)
        y.snap(0)
        last = nil
        fromRest = true
        nodAt = -.infinity
        slowVoice = 0
        fastVoice = 0
        voiced = 0
        quiet = 0
    }

    public mutating func nod(at t: TimeInterval, depth: Double) {
        nodAt = t
        nodDepth = depth
    }

    /// The dip of a nod `p` (0...1) of the way through: down and up, then a smaller second dip.
    static func nodShape(_ p: Double) -> Double {
        guard p >= 0, p < 1 else { return 0 }
        if p < 0.55 { return pow(sin(.pi * p / 0.55), 2) }
        return 0.3 * pow(sin(.pi * (p - 0.55) / 0.45), 2)
    }

    /// The head at `t`. `speech` is her voice's openness now (nil when she is not speaking).
    public mutating func pose(at t: TimeInterval, state: PetState, gazeX: Double, gazeY: Double,
                              speech: Double?) -> (roll: Double, x: Double, y: Double) {
        let dt = last.map { t - $0 } ?? -1
        last = t

        // Her voice: a slow and a quick envelope; their difference is emphasis (a stressed syllable).
        let open = speech ?? 0
        if dt > 0, dt < 1 {
            slowVoice += (open - slowVoice) * (1 - exp(-dt / 0.35))
            fastVoice += (open - fastVoice) * (1 - exp(-dt / 0.06))
            if open > 0.05 {
                voiced += dt
                quiet = 0
            } else {
                quiet += dt
                if voiced >= Self.sentenceVoiced, quiet >= Self.sentenceQuiet {
                    nod(at: t, depth: 0.45)   // the sentence has ended: a small settling nod
                    voiced = 0
                }
                if quiet > 1.5 { voiced = 0 }
            }
        }
        let emphasis = max(0, fastVoice - slowVoice)

        // Where the state wants the head.
        var calmness = 1.0
        var tR = 0.0, tX = 0.0, tY = 0.0
        switch state {
        case .listening, .listeningForWakeWord:
            tR = side * 5.5
            tY = 0.6
            calmness = 0.6
        case .thinking:
            tR = -side * 3
            tY = -0.9
        case .waitingForYou:
            tR = side * 3.5
        case .sad:
            tY = 0.9
            calmness = 0.6
        case .happy:
            calmness = 1.3
        default:
            break
        }
        tR += calmness * 2.2 * drift(t, 1) + 1.6 * slowVoice * drift(t, 4)
        tX += calmness * 0.7 * drift(t, 2) + 1.1 * gazeX
        tY += calmness * 0.45 * drift(t, 3) + 0.35 * gazeY + 0.6 * slowVoice + 2.2 * emphasis

        if fromRest {
            fromRest = false   // from rest: the springs start at zero and ease toward the target from the next frame
        } else if dt > 0, dt < 1 {
            roll.step(toward: tR, dt: dt)
            x.step(toward: tX, dt: dt)
            y.step(toward: tY, dt: dt)
        } else {
            // First frame, a long gap or the clock going back: nobody saw the way there.
            roll.snap(tR)
            x.snap(tX)
            y.snap(tY)
        }
        let dip = Self.nodDepth * nodDepth * Self.nodShape((t - nodAt) / Self.nodTime)
        func clamp(_ v: Double, _ limit: Double) -> Double { min(limit, max(-limit, v)) }
        let turn = clamp((roll.value + 0.8 * dip * side) * turnLimit / Self.rollLimit, turnLimit)
        return (turn, clamp(x.value, Self.xLimit), clamp(y.value + dip, Self.yLimit))
    }
}

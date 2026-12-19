import Foundation

// MotionDirector's additive layers (docs/research/MOTION_SPEC.md "Body at rest", "Eyes and head"). Each runs on its
// own random stream and its own timing, so none repeats with another (the spec's rule 1: no fixed loop), and a cue
// to one layer never shifts another's schedule (the tests compare a run with a cue to the same run without it).

/// A seeded random stream for one layer: the director's seed mixed with the layer's own number.
func motionStream(_ seed: UInt64, _ layer: UInt64) -> AliveRandom {
    var mix = AliveRandom(seed: seed ^ (layer &* 0x9E37_79B9_7F4A_7C15))
    _ = mix.next()
    return AliveRandom(seed: mix.next())
}

/// Smooth one-dimensional gradient noise (Perlin 1995), about -1...1, with its energy near `frequency` (Hz) and
/// little below it: sway that never settles into a sine. Stateless, so any time can be read.
public struct MotionNoise: Sendable, Equatable {
    public let frequency: Double
    private let seed: UInt64
    private let offset: Double

    public init(seed: UInt64, frequency: Double) {
        self.seed = seed
        self.frequency = frequency
        var r = AliveRandom(seed: seed)
        offset = r.uniform(0...1000)
    }

    public func value(_ t: Double) -> Double {
        let x = t * frequency + offset
        let cell = x.rounded(.down)
        let f = x - cell
        let k = Int64(cell)
        let fade = f * f * f * (f * (f * 6 - 15) + 10)
        let v = gradient(k) * f * (1 - fade) + gradient(k + 1) * (f - 1) * fade
        return max(-1, min(1, v * 2))
    }

    private func gradient(_ k: Int64) -> Double {
        var z = seed ^ UInt64(bitPattern: k) &* 0xD6E8_FEB8_6659_FD93
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / 0x1p53 * 2 - 1
    }
}

/// Breathing: 12-20 breaths a minute, each cycle's rate drawn anew; the inhale is shorter than the exhale.
struct BreathLayer: Sendable, Equatable {
    static let rate: ClosedRange<Double> = 13...18.5  // breaths a minute, inside the spec's 12-20
    static let inhaleShare: ClosedRange<Double> = 0.36...0.44
    private var random: AliveRandom
    private(set) var cycleStart: TimeInterval
    private var period: TimeInterval = 4
    private var inhale: Double = 0.4

    init(seed: UInt64, start: TimeInterval) {
        random = motionStream(seed, 1)
        cycleStart = start
        draw()
    }

    private mutating func draw() {
        period = 60 / random.uniform(Self.rate)
        inhale = random.uniform(Self.inhaleShare)
    }

    mutating func resync(at t: TimeInterval) {
        cycleStart = t
        draw()
    }

    /// 0 (breathed out) ... 1 (breathed in).
    mutating func value(at t: TimeInterval) -> Double {
        while t >= cycleStart + period {
            cycleStart += period
            draw()
        }
        let u = (t - cycleStart) / period
        return u < inhale ? motionEase(u / inhale) : 1 - motionEase((u - inhale) / (1 - inhale))
    }

    /// The chest and shoulders rise, visibly at full-body size (the chest pitches about 2°, the shoulders lift about
    /// 2.4°); the neck and head take the chest's pitch back, so her eyes stay level, and the upper arms take the
    /// shoulders' lift back, so the arms hang where they did.
    static func pose(_ b: Double) -> MotionPose {
        var p = MotionPose()
        p[.spine] = BoneAngles(pitch: -0.5 * b)
        p[.chest] = BoneAngles(pitch: -2.0 * b)
        p[.upperChest] = BoneAngles(pitch: -1.4 * b)
        p[.neck] = BoneAngles(pitch: 2.3 * b)
        p[.head] = BoneAngles(pitch: 1.6 * b)
        p[.leftShoulder] = BoneAngles(roll: 2.4 * b)
        p[.rightShoulder] = BoneAngles(roll: -2.4 * b)
        p[.leftUpperArm] = BoneAngles(roll: -2.4 * b)
        p[.rightUpperArm] = BoneAngles(roll: 2.4 * b)
        return p
    }
}

/// A sway wave: a sine whose phase wanders slowly (a 0.01 Hz noise, up to 2.5 rad either way) and whose size swells,
/// so it never repeats, yet its power stays near `frequency` instead of leaking into slow lean or fast jitter the way
/// plain gradient noise does.
public struct MotionWave: Sendable, Equatable {
    public let frequency: Double
    private let phase: Double
    private let drift: MotionNoise
    private let swell: MotionNoise

    public init(seed: UInt64, frequency: Double) {
        self.frequency = frequency
        var r = AliveRandom(seed: seed)
        phase = r.uniform(0...(2 * Double.pi))
        drift = MotionNoise(seed: r.next(), frequency: 0.01)
        swell = MotionNoise(seed: r.next(), frequency: 0.015)
    }

    public func value(_ t: Double) -> Double {
        let v = sin(2 * Double.pi * frequency * t + phase + 2.5 * drift.value(t)) * (0.75 + 0.25 * swell.value(t))
        return max(-1, min(1, v))
    }
}

/// Postural sway: three wandering waves at 0.05-0.5 Hz on the hips and torso (Duarte & Zatsiorsky 1999).
struct SwayLayer: Sendable, Equatable {
    let hips: MotionWave
    let spine: MotionWave
    let chest: MotionWave

    init(seed: UInt64) {
        var r = motionStream(seed, 2)
        hips = MotionWave(seed: r.next(), frequency: r.uniform(0.09...0.14))
        spine = MotionWave(seed: r.next(), frequency: r.uniform(0.16...0.24))
        chest = MotionWave(seed: r.next(), frequency: r.uniform(0.27...0.36))
    }

    func pose(at t: TimeInterval) -> MotionPose {
        let a = hips.value(t), b = spine.value(t), c = chest.value(t)
        var p = MotionPose()
        p.hipsOffset = MotionOffset(x: 0.012 * a, z: 0.004 * b)
        p[.hips] = BoneAngles(yaw: 1.2 * b, roll: 0.8 * a)
        p[.spine] = BoneAngles(pitch: 0.5 * c, yaw: -0.6 * b, roll: -0.5 * a)
        p[.chest] = BoneAngles(roll: 0.7 * c)
        p[.neck] = BoneAngles(roll: -0.4 * c)
        p[.head] = BoneAngles(pitch: 0.5 * b, roll: 0.6 * c)
        // The legs keep the feet under her as the pelvis tilts.
        p[.leftUpperLeg] = BoneAngles(roll: -0.8 * a)
        p[.rightUpperLeg] = BoneAngles(roll: -0.8 * a)
        return p
    }
}

/// A full weight shift every 20-60 s: anticipation first (a small move the other way, unweighting the foot she moves
/// onto), then an eased move; the hips lead and the shoulders counter.
struct WeightShiftLayer: Sendable, Equatable {
    static let interval: ClosedRange<Double> = 20...60
    static let first: ClosedRange<Double> = 2...6
    static let anticipation: TimeInterval = 0.4
    static let move: TimeInterval = 1.5
    /// How far the hips travel from the middle, metres, at full weight on one foot.
    static let reach = 0.024
    private var random: AliveRandom
    private var from: Double = 0.4
    private var to: Double = 0.4
    private(set) var start: TimeInterval
    private(set) var next: TimeInterval

    init(seed: UInt64, start: TimeInterval) {
        random = motionStream(seed, 3)
        self.start = start - 10
        // The first shift comes early (2-6 s after she appears, done by 8 s): standing still is what reads as a statue.
        next = start + random.uniform(Self.first)
        if random.unit() < 0.5 { from = -from; to = -to }
    }

    mutating func resync(at t: TimeInterval) {
        from = to
        start = t - 10
        next = t + random.uniform(Self.interval)
    }

    /// Where her weight is, -1 (right foot) ... 1 (left foot). A shift due while `allowed` is false waits.
    mutating func value(at t: TimeInterval, allowed: Bool) -> Double {
        if t >= next {
            if allowed {
                from = current(at: next)
                to = (from > 0 ? -1 : 1) * random.uniform(0.55...1)
                start = next
                next = start + random.uniform(Self.interval)
            } else {
                next = t + random.uniform(4...12)
            }
        }
        return current(at: t)
    }

    private func current(at t: TimeInterval) -> Double {
        let d = t - start
        if d < 0 { return from }
        if d < Self.anticipation {
            return from - (to - from) * 0.12 * motionBump(d / Self.anticipation)
        }
        return from + (to - from) * motionEase2((d - Self.anticipation) / Self.move)
    }

    static func pose(_ s: Double) -> MotionPose {
        var p = MotionPose()
        p.hipsOffset = MotionOffset(x: reach * s, y: -0.006 * abs(s))
        p[.hips] = BoneAngles(roll: 2.6 * s)
        p[.spine] = BoneAngles(roll: -1.4 * s)
        p[.chest] = BoneAngles(roll: -1.0 * s)
        p[.neck] = BoneAngles(roll: -0.3 * s)
        // The leg she stands on is straight; the other one's knee bends a little.
        let leftEasy = max(0, -s), rightEasy = max(0, s)
        p[.leftUpperLeg] = BoneAngles(pitch: -3 * leftEasy, roll: -2.6 * s)
        p[.leftLowerLeg] = BoneAngles(pitch: 7 * leftEasy)
        p[.leftFoot] = BoneAngles(pitch: -4 * leftEasy)
        p[.rightUpperLeg] = BoneAngles(pitch: -3 * rightEasy, roll: -2.6 * s)
        p[.rightLowerLeg] = BoneAngles(pitch: 7 * rightEasy)
        p[.rightFoot] = BoneAngles(pitch: -4 * rightEasy)
        return p
    }
}

/// Small out-and-back movements between weight shifts (every 10-40 s): a shoulder, a hand, a tilt of the head.
struct FidgetLayer: Sendable, Equatable {
    static let interval: ClosedRange<Double> = 10...40
    static let length: TimeInterval = 1.6
    private var random: AliveRandom
    private(set) var start: TimeInterval
    private var kind = 0
    private var size = 1.0
    private var next: TimeInterval

    init(seed: UInt64, start: TimeInterval) {
        random = motionStream(seed, 4)
        self.start = start - 10
        next = start + random.uniform(4...20)
    }

    mutating func resync(at t: TimeInterval) {
        start = t - 10
        next = t + random.uniform(Self.interval)
    }

    mutating func pose(at t: TimeInterval, allowed: Bool) -> MotionPose {
        if t >= next {
            if allowed {
                start = next
                kind = Int(random.next() % 4)
                size = random.uniform(0.6...1) * (random.unit() < 0.5 ? -1 : 1)
            }
            next = max(t, next) + random.uniform(Self.interval)
        }
        let w = motionBump((t - start) / Self.length) * size
        guard w != 0 else { return MotionPose() }
        var p = MotionPose()
        switch kind {
        case 0:
            p[.leftShoulder] = BoneAngles(roll: 4 * abs(w))
            p[.leftUpperArm] = BoneAngles(roll: -4 * abs(w))
        case 1:
            p[.rightShoulder] = BoneAngles(roll: -4 * abs(w))
            p[.rightUpperArm] = BoneAngles(roll: 4 * abs(w))
        case 2:
            p[.leftHand] = BoneAngles(yaw: 14 * w, roll: 8 * w)
            p[.rightHand] = BoneAngles(yaw: -10 * w)
        default:
            p[.neck] = BoneAngles(roll: 3 * w)
            p[.head] = BoneAngles(roll: 4 * w)
        }
        return p
    }
}

/// Where she looks, as eye and head angles. The eyes jump (saccades of 25 ms + 2.35 ms per degree, Lee, Badler &
/// Badler 2002), then hold; the head follows shifts past about 10 degrees, starting just after the eyes and moving
/// slower, while the eyes counter-turn so the gaze stays where it landed.
struct GazeLayer: Sendable, Equatable {
    /// Saccade length for an amplitude in degrees.
    static func saccade(_ degrees: Double) -> TimeInterval { 0.025 + 0.00235 * degrees }
    /// Within this many degrees of straight ahead she is looking at the person.
    static let atPerson = 3.0
    static let eyeYawLimit = 32.0
    static let eyePitchLimit = 24.0

    struct Shift: Sendable, Equatable {
        var start: TimeInterval
        var amplitude: Double
    }

    private var random: AliveRandom
    private var fromYaw = 0.0, fromPitch = 0.0
    private(set) var toYaw = 0.0, toPitch = 0.0
    private var shiftStart: TimeInterval
    private var shiftLength: TimeInterval = 0.05
    private var headFromYaw = 0.0, headFromPitch = 0.0
    private var headToYaw = 0.0, headToPitch = 0.0
    private var headStart: TimeInterval
    private var headLength: TimeInterval = 0.3
    private(set) var nextDecision: TimeInterval
    private var phase: MotionPhase = .idle
    private var speechEnd: TimeInterval?

    init(seed: UInt64, start: TimeInterval) {
        random = motionStream(seed, 5)
        shiftStart = start - 10
        headStart = start - 10
        nextDecision = start + random.uniform(0.8...2.5)
    }

    var lookingAtPerson: Bool { hypot(toYaw, toPitch) <= Self.atPerson }

    mutating func resync(at t: TimeInterval) {
        nextDecision = t + random.uniform(0.3...1.5)
    }

    /// Plans a glance now (the person finished: she looks away to think), unless one starts sooner.
    mutating func glanceAway(at t: TimeInterval) {
        nextDecision = min(nextDecision, t)
        forceAway = true
    }

    private var forceAway = false

    /// Advances to `t`; the gaze shifts that started on the way (for the blink layer).
    mutating func update(at t: TimeInterval, phase newPhase: MotionPhase, speechEnd end: TimeInterval?,
                         calm: Bool) -> [Shift] {
        var shifts: [Shift] = []
        if newPhase != phase {
            phase = newPhase
            // A new way of being is seen at once: a glance within a tenth of a second.
            nextDecision = min(nextDecision, t + random.uniform(0.02...0.1))
        }
        speechEnd = end
        // The end of her turn is near: whatever she is holding, she looks back to the person now.
        if phase == .talking, let end, t >= end - 2.4, !lookingAtPerson { nextDecision = min(nextDecision, max(t, end - 2.4)) }
        if calm {
            // Reduce Motion: she looks at the person and holds.
            if !lookingAtPerson { shifts.append(begin(at: t, yaw: 0, pitch: 0)) }
            nextDecision = t + 3600
        }
        while t >= nextDecision {
            let at = nextDecision
            let (yaw, pitch, hold) = decide(at: at)
            shifts.append(begin(at: at, yaw: yaw, pitch: pitch))
            nextDecision = at + shiftLength + hold
        }
        return shifts.filter { $0.amplitude > 0.01 }
    }

    private mutating func begin(at s: TimeInterval, yaw: Double, pitch: Double) -> Shift {
        let (nowYaw, nowPitch) = world(at: s)
        fromYaw = nowYaw
        fromPitch = nowPitch
        toYaw = yaw
        toPitch = pitch
        let amplitude = hypot(yaw - nowYaw, pitch - nowPitch)
        shiftStart = s
        shiftLength = Self.saccade(amplitude)
        // The head takes the part of the gaze past 10 degrees (yaw) or 8 (pitch), starting 30 ms after the eyes.
        let (hy, hp) = head(at: s)
        headFromYaw = hy
        headFromPitch = hp
        headToYaw = (yaw < 0 ? -1 : 1) * max(0, abs(yaw) - 10) * 0.75
        headToPitch = (pitch < 0 ? -1 : 1) * max(0, abs(pitch) - 8) * 0.6
        headStart = s + 0.03
        headLength = 0.22 + 0.007 * hypot(headToYaw - hy, headToPitch - hp)
        return Shift(start: s, amplitude: amplitude)
    }

    /// Where she looks next and for how long (MOTION_SPEC "Conversation").
    private mutating func decide(at s: TimeInterval) -> (yaw: Double, pitch: Double, hold: Double) {
        let side: Double = random.unit() < 0.5 ? -1 : 1
        let person = (random.uniform(-1...1), random.uniform(-1...1))
        if forceAway {
            forceAway = false
            return (side * random.uniform(10...22), -random.uniform(5...12), random.uniform(1.2...2.4))
        }
        let at = lookingAtPerson
        switch phase {
        case .idle:
            if !at && random.unit() < 0.5 { return (person.0, person.1, random.uniform(2.0...4.6)) }
            return (side * random.uniform(4...24), random.uniform(-9...7), random.uniform(2.0...4.6))
        case .listening:
            // On the person 70-80% of the time (Argyle 1975): long holds on them, short glances away.
            if !at { return (person.0, person.1, random.uniform(2.6...5.4)) }
            return (side * random.uniform(4...16), random.uniform(-6...6), random.uniform(0.6...1.6))
        case .thinking:
            // Looking away more while she thinks (Glenberg 1998): up and to the side.
            if !at && random.unit() < 0.3 { return (person.0, person.1, random.uniform(0.5...1.2)) }
            return (side * random.uniform(8...24), -random.uniform(5...14), random.uniform(1.4...3.2))
        case .talking:
            // Back on the person for the last 2.4 s of her turn (Kendon 1967).
            if let end = speechEnd, s >= end - 2.4 {
                return at ? (toYaw, toPitch, max(0.5, end - s)) : (person.0, person.1, max(0.5, end - s))
            }
            if !at { return (person.0, person.1, random.uniform(1.4...3.2)) }
            return (side * random.uniform(6...22), random.uniform(-8...6), random.uniform(0.7...1.8))
        }
    }

    /// The gaze relative to her body (eyes plus head): yaw + left, pitch + down.
    func world(at t: TimeInterval) -> (Double, Double) {
        let u = motionEase((t - shiftStart) / shiftLength)
        return (fromYaw + (toYaw - fromYaw) * u, fromPitch + (toPitch - fromPitch) * u)
    }

    func head(at t: TimeInterval) -> (Double, Double) {
        let u = motionEase2((t - headStart) / headLength)
        return (headFromYaw + (headToYaw - headFromYaw) * u, headFromPitch + (headToPitch - headFromPitch) * u)
    }

    /// Eyes (each eye's yaw and pitch) and head-follow (split 40/60 between neck and head).
    func pose(at t: TimeInterval, extraHeadYaw: Double, extraHeadPitch: Double) -> MotionPose {
        let (gy, gp) = world(at: t)
        let (hy, hp) = head(at: t)
        let eyeYaw = max(-Self.eyeYawLimit, min(Self.eyeYawLimit, gy - hy - extraHeadYaw))
        let eyePitch = max(-Self.eyePitchLimit, min(Self.eyePitchLimit, gp - hp - extraHeadPitch))
        var p = MotionPose()
        p[.neck] = BoneAngles(pitch: 0.4 * hp, yaw: 0.4 * hy)
        p[.head] = BoneAngles(pitch: 0.6 * hp, yaw: 0.6 * hy)
        p[.leftEye] = BoneAngles(pitch: eyePitch, yaw: eyeYaw)
        p[.rightEye] = BoneAngles(pitch: eyePitch, yaw: eyeYaw)
        return p
    }
}

/// Blinks: spontaneous ones at about 17 a minute idle and 26 talking (Bentivoglio 1997), with random gaps (0-2 times
/// the mean, so never periodic), plus one with every gaze shift over 15 degrees (Evinger 1994). A blink takes 160-320
/// ms; a listener's long blink 450 ms.
struct BlinkLayer: Sendable, Equatable {
    /// Spontaneous blinks a minute by phase; gaze-linked blinks come on top.
    static func spontaneousRate(_ phase: MotionPhase) -> Double {
        switch phase {
        case .talking: 14
        case .idle, .listening, .thinking: 13
        }
    }
    static let gazeBlinkOver = 15.0
    static let longBlink: TimeInterval = 0.45

    struct Blink: Sendable, Equatable {
        var start: TimeInterval
        var length: TimeInterval
    }

    private var random: AliveRandom
    private var next: TimeInterval
    private(set) var blinks: [Blink] = []
    private var phase: MotionPhase = .idle

    init(seed: UInt64, start: TimeInterval) {
        random = motionStream(seed, 6)
        next = start
        next = start + gap()
    }

    private mutating func gap() -> TimeInterval {
        let mean = 60 / Self.spontaneousRate(phase)
        // One gap in eight is a quick follow-up (people often blink twice); the rest spread over 0.1-1.9 means.
        if random.unit() < 0.125 { return random.uniform(0.45...0.8) }
        return mean * random.uniform(0.1...1.9)
    }

    mutating func resync(at t: TimeInterval) {
        blinks.removeAll()
        next = t + gap()
    }

    /// Asks for a blink at `s` (a big gaze shift, a nod's long blink); skipped when the eyes are still closing or
    /// opening from the last one.
    mutating func request(at s: TimeInterval, length: TimeInterval? = nil) {
        if let last = blinks.last, s < last.start + last.length + 0.25 { return }
        blinks.append(Blink(start: s, length: length ?? random.uniform(0.16...0.32)))
        next = s + gap()
    }

    /// 0 (open) ... 1 (closed).
    mutating func value(at t: TimeInterval, phase newPhase: MotionPhase) -> Double {
        if newPhase != phase {
            phase = newPhase
            next = min(next, t + gap())
        }
        while t >= next {
            let due = next
            let planned = blinks.count
            request(at: due)  // moves `next` on when it is taken
            if blinks.count == planned { next = due + gap() }
        }
        if let keep = blinks.firstIndex(where: { $0.start + $0.length >= t - 1 }), keep > 0 { blinks.removeFirst(keep) }
        for b in blinks where t >= b.start && t < b.start + b.length {
            let u = (t - b.start) / b.length
            if u < 0.3 { let x = u / 0.3; return x * x }                     // closing, accelerating
            if u < 0.42 { return 1 }                                           // shut
            let x = (u - 0.42) / 0.58
            return 1 - x * (2 - x)                                             // opening, slowing
        }
        return 0
    }
}

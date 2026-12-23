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
    /// Where this cycle started from (0: all the way out), and the pauses of her line she can breathe in at.
    private var from = 0.0
    private var pauses: [TimeInterval] = []
    /// A breath in while she speaks is quick; one before she speaks is taken in this long at least.
    static let quickInhale: ClosedRange<Double> = 0.45...0.7
    static let readyInhale: ClosedRange<Double> = 0.35...0.8
    /// No cycle is shorter or longer than the spec's 20 and 12 a minute, whatever the line's pauses.
    static let cycle: ClosedRange<Double> = 3.05...4.95

    init(seed: UInt64, start: TimeInterval) {
        random = motionStream(seed, 1)
        cycleStart = start
        draw()
    }

    private mutating func draw() {
        period = 60 / random.uniform(Self.rate)
        inhale = random.uniform(Self.inhaleShare)
        from = 0
        // Speaking, the cycle ends at the pause nearest its drawn length, and the next breath in is a quick one.
        pauses.removeAll { $0 <= cycleStart }
        guard !pauses.isEmpty else { return }
        let drawn = cycleStart + period
        if let at = pauses.filter({ Self.cycle.contains($0 - cycleStart) }).min(by: { abs($0 - drawn) < abs($1 - drawn) }) {
            period = at - cycleStart
        }
        inhale = random.uniform(Self.quickInhale) / period
    }

    /// She is about to speak: a breath in now, over by `start` if there is time, unless she has just taken one; then
    /// the breaths come at the line's pauses. The value never jumps: the breath goes on from where it is.
    mutating func speak(at t: TimeInterval, start: TimeInterval, pauses: [TimeInterval]) {
        let now = value(at: t)
        self.pauses = pauses
        guard t - cycleStart >= Self.cycle.lowerBound - 0.4, start > t - 0.1 else { return }
        cycleStart = t
        draw()
        from = now
        inhale = min(Self.readyInhale.upperBound, max(Self.readyInhale.lowerBound, start - t)) / period
    }

    /// Back to breathing on her own time (she was interrupted, or care arrived).
    mutating func rest() { pauses = [] }

    mutating func resync(at t: TimeInterval) {
        cycleStart = t
        pauses = []
        draw()
    }

    /// 0 (breathed out) ... 1 (breathed in).
    mutating func value(at t: TimeInterval) -> Double {
        while t >= cycleStart + period {
            cycleStart += period
            draw()
        }
        let u = (t - cycleStart) / period
        return u < inhale ? from + (1 - from) * motionEase(u / inhale) : 1 - motionEase((u - inhale) / (1 - inhale))
    }

    /// The chest and shoulders rise, visibly at full-body size (the chest pitches about 2°, the shoulders lift about
    /// 2.4°); the neck and head take the chest's pitch back, so her eyes stay level, and the upper arms take the
    /// shoulders' lift back, so the arms hang where they did.
    static func add(_ b: Double, to p: inout MotionPose, weight k: Double = 1) {
        p[.spine] = p[.spine] + BoneAngles(pitch: -0.5 * b) * k
        p[.chest] = p[.chest] + BoneAngles(pitch: -2.0 * b) * k
        p[.upperChest] = p[.upperChest] + BoneAngles(pitch: -1.4 * b) * k
        p[.neck] = p[.neck] + BoneAngles(pitch: 2.3 * b) * k
        p[.head] = p[.head] + BoneAngles(pitch: 1.6 * b) * k
        p[.leftShoulder] = p[.leftShoulder] + BoneAngles(roll: 2.4 * b) * k
        p[.rightShoulder] = p[.rightShoulder] + BoneAngles(roll: -2.4 * b) * k
        p[.leftUpperArm] = p[.leftUpperArm] + BoneAngles(roll: -2.4 * b) * k
        p[.rightUpperArm] = p[.rightUpperArm] + BoneAngles(roll: 2.4 * b) * k
    }

    static func pose(_ b: Double) -> MotionPose {
        var p = MotionPose()
        add(b, to: &p)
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

/// Postural sway: three wandering waves at 0.05-0.5 Hz on the hips and torso (Duarte & Zatsiorsky 1999). She leans
/// from the ankles: her hips move over feet that stay where they are (MotionLegs), and going forward she tips with them.
struct SwayLayer: Sendable, Equatable {
    /// How far forward or back the hips go, metres, and how far she tips for it, degrees, her hips 0.76 m over her ankles.
    static let forward = 0.004
    static let tip = forward / 0.76 * 180 / Double.pi

    let hips: MotionWave
    let spine: MotionWave
    let chest: MotionWave

    init(seed: UInt64) {
        var r = motionStream(seed, 2)
        hips = MotionWave(seed: r.next(), frequency: r.uniform(0.09...0.14))
        spine = MotionWave(seed: r.next(), frequency: r.uniform(0.16...0.24))
        chest = MotionWave(seed: r.next(), frequency: r.uniform(0.27...0.36))
    }

    func add(at t: TimeInterval, to p: inout MotionPose, weight k: Double = 1) {
        let a = hips.value(t), b = spine.value(t), c = chest.value(t)
        p.hipsOffset = p.hipsOffset + MotionOffset(x: 0.012 * a, z: Self.forward * b) * k
        p[.hips] = p[.hips] + BoneAngles(pitch: Self.tip * b, yaw: 1.2 * b, roll: 0.8 * a) * k
        p[.spine] = p[.spine] + BoneAngles(pitch: 0.5 * c, yaw: -0.6 * b, roll: -0.5 * a) * k
        p[.chest] = p[.chest] + BoneAngles(roll: 0.7 * c) * k
        p[.neck] = p[.neck] + BoneAngles(roll: -0.4 * c) * k
        p[.head] = p[.head] + BoneAngles(pitch: 0.5 * b, roll: 0.6 * c) * k
    }
}

/// Slow idle drift of the head and body (the Live2D framework's idea, numbers only; docs/research/REPO_SWEEP_2026-12.md
/// section 3): sines whose periods never line up (6.5345, 3.5345, 5.5345 and 15.5345 s) on the head's turn, nod and
/// tilt and the body's turn, each at half weight. Live2D's ±15/±8/±10/±4 are 2D parameter units; scaled to a 3D head
/// they become about ±1.5°, ±0.8°, ±1.0° and ±0.4°. Each sine wanders in phase (MotionWave), so the sum never loops.
/// Breath has its own layer (BreathLayer), so Live2D's breath sine is not used here.
struct IdleSineLayer: Sendable, Equatable {
    /// Period, seconds, and amplitude, degrees, after the half weight and the 3D scale.
    static let headYaw = (period: 6.5345, degrees: 1.5)
    static let headPitch = (period: 3.5345, degrees: 0.8)
    static let headRoll = (period: 5.5345, degrees: 1.0)
    static let bodyYaw = (period: 15.5345, degrees: 0.4)
    let yaw: MotionWave
    let pitch: MotionWave
    let roll: MotionWave
    let body: MotionWave

    init(seed: UInt64) {
        var r = motionStream(seed, 10)
        yaw = MotionWave(seed: r.next(), frequency: 1 / Self.headYaw.period)
        pitch = MotionWave(seed: r.next(), frequency: 1 / Self.headPitch.period)
        roll = MotionWave(seed: r.next(), frequency: 1 / Self.headRoll.period)
        body = MotionWave(seed: r.next(), frequency: 1 / Self.bodyYaw.period)
    }

    /// The head's share goes 40/60 to neck and head; the body's 40/60 to spine and chest.
    func add(at t: TimeInterval, to p: inout MotionPose, weight k: Double = 1) {
        let y = Self.headYaw.degrees * yaw.value(t), x = Self.headPitch.degrees * pitch.value(t)
        let z = Self.headRoll.degrees * roll.value(t), b = Self.bodyYaw.degrees * body.value(t)
        p[.spine] = p[.spine] + BoneAngles(yaw: 0.4 * b) * k
        p[.chest] = p[.chest] + BoneAngles(yaw: 0.6 * b) * k
        p[.neck] = p[.neck] + BoneAngles(pitch: 0.4 * x, yaw: 0.4 * y, roll: 0.4 * z) * k
        p[.head] = p[.head] + BoneAngles(pitch: 0.6 * x, yaw: 0.6 * y, roll: 0.6 * z) * k
    }
}

/// A draw from `range` skewed towards its low end (more short waits than long, a long tail): the skewed timers of
/// TalkingHead (idea only).
func motionSkewed(_ random: inout AliveRandom, _ range: ClosedRange<Double>, power: Double = 2) -> Double {
    range.lowerBound + pow(random.unit(), power) * (range.upperBound - range.lowerBound)
}

/// Where one foot stands and how: metres and degrees from where it rests under her hip.
struct FootPlace: Sendable, Equatable {
    /// Away from the other foot, and ahead.
    var out = 0.0, ahead = 0.0
    /// How far the toes turn out.
    var toes = 0.0
    /// Off the ground, and how far the heel is up, turning on the toes.
    var lift = 0.0, heel = 0.0
    /// How far this knee turns out from where the toes point.
    var knee = 0.0

    /// The two ends of a step mixed; what is off the ground is the step's own.
    static func between(_ a: FootPlace, _ b: FootPlace, _ w: Double) -> FootPlace {
        FootPlace(out: a.out + (b.out - a.out) * w, ahead: a.ahead + (b.ahead - a.ahead) * w, toes: a.toes + (b.toes - a.toes) * w)
    }
}

/// How she stands this instant: her weight -1 (right foot) ... 1 (left foot), how far that hip is pushed out, her feet.
struct Standing: Sendable, Equatable {
    var weight = 0.0
    var pop = 0.0
    var left = FootPlace()
    var right = FootPlace()
}

/// Her stance changes (TalkingHead's idea, rebuilt to MOTION_SPEC): every 20-30 s on a skewed timer (more short waits than
/// long; measured where the hips cross the middle, two in a row stay inside the spec's minute), she moves between three
/// stances: side (her weight on one leg, the other knee soft), hip (the same with the hip pushed out and that knee bent
/// more) and straight (weight nearly even, still a little on the same foot). Side and hip go to the other foot each time;
/// straight never comes twice running. Each change starts with anticipation (a small move the other way, unweighting the
/// foot she moves onto), then takes three seconds; the hips lead and the shoulders counter. Once its weight is off, the
/// freed foot often takes a small step, and travels only while it is off the floor. All of it is on this layer's own
/// stream and clock: nothing she says moves it.
struct WeightShiftLayer: Sendable, Equatable {
    static let interval: ClosedRange<Double> = 20...30
    static let first: ClosedRange<Double> = 2...6
    static let anticipation: TimeInterval = 0.55
    static let move: TimeInterval = 3.0
    /// How far the hips travel from the middle, metres, at full weight on one foot.
    static let reach = 0.040
    /// When in the move the freed foot steps, how long that takes, how often it does, and how far it clears the floor.
    static let stepAt = 0.62
    static let step: TimeInterval = 0.7
    static let stepChance = 0.7
    static let clearance = 0.008

    enum Stance: Sendable, Equatable { case straight, side, hip }

    private var random: AliveRandom
    private var from: Double = 0.7
    private var to: Double = 0.7
    private var popFrom = 0.0
    private var popTo = 0.0
    private(set) var stance: Stance = .side
    private(set) var start: TimeInterval
    private(set) var next: TimeInterval
    /// Where her feet stood before the last step and stand after it, left then right.
    private var feetFrom: [FootPlace]
    private var feetTo: [FootPlace]
    /// The free knee is never quite still.
    private let knee: MotionNoise

    init(seed: UInt64, start: TimeInterval) {
        random = motionStream(seed, 3)
        self.start = start - 10
        // The first shift comes early (2-6 s after she appears): standing still reads as a statue.
        next = start + random.uniform(Self.first)
        feetTo = [FootPlace(out: -0.012, ahead: 0.004, toes: 9), FootPlace(out: -0.012, toes: 8)]
        feetFrom = feetTo
        knee = MotionNoise(seed: seed ^ 0x4B4E_4545, frequency: 0.11)
        if random.unit() < 0.5 { from = -from; to = -to }
    }

    mutating func resync(at t: TimeInterval) {
        from = to
        popFrom = popTo
        feetFrom = feetTo
        start = t - 10
        next = t + motionSkewed(&random, Self.interval, power: 1.5)
    }

    /// Where her weight is, -1 (right foot) ... 1 (left foot). A shift due while `allowed` is false waits.
    mutating func value(at t: TimeInterval, allowed: Bool) -> Double {
        stance(at: t, allowed: allowed).weight
    }

    /// Her weight, how far her hip is pushed out, -1 (to her right) ... 1 (to her left), 0 in the other stances, and her
    /// feet. The hip has its own side, so moving off a pushed-out one passes the middle instead of jumping across it.
    mutating func stance(at t: TimeInterval, allowed: Bool) -> Standing {
        if t >= next {
            if allowed {
                let now = current(at: next)
                from = now.weight
                popFrom = now.pop
                let side: Double = from > 0 ? 1 : -1
                let roll = random.unit()
                stance = stance == .straight || roll >= 0.25 ? (roll < 0.625 ? .side : .hip) : .straight
                switch stance {
                case .straight:
                    to = side * random.uniform(0.2...0.35)
                    popTo = 0
                case .side:
                    to = -side * random.uniform(0.75...1)
                    popTo = 0
                case .hip:
                    to = -side * random.uniform(0.85...1)
                    popTo = -side * random.uniform(0.6...1)
                }
                feetFrom = feetTo
                let u = (random.unit(), random.unit(), random.unit(), random.unit())
                if u.0 < Self.stepChance {
                    // The foot she leaves: a little out or ahead, back under her when she stands straight.
                    feetTo[to > 0 ? 1 : 0] = stance == .straight
                        ? FootPlace(out: -0.018 + 0.012 * u.1, ahead: -0.008 + 0.016 * u.2, toes: 6 + 5 * u.3)
                        : FootPlace(out: -0.028 + 0.038 * u.1, ahead: 0.004 + 0.042 * u.2, toes: 9 + 11 * u.3)
                }
                start = next
                next = start + motionSkewed(&random, Self.interval, power: 1.5)
            } else {
                next = t + random.uniform(4...12)
            }
        }
        return current(at: t)
    }

    private func current(at t: TimeInterval) -> Standing {
        let d = t - start
        var s = Standing(weight: from, pop: popFrom, left: feetFrom[0], right: feetFrom[1])
        if d < 0 { return s }
        if d < Self.anticipation {
            s.weight = from - (to - from) * 0.12 * motionBump(d / Self.anticipation)
        } else {
            let u = motionEase2((d - Self.anticipation) / Self.move)
            s.weight = from + (to - from) * u
            s.pop = popFrom + (popTo - popFrom) * u
        }
        let stepped = (d - Self.anticipation - Self.stepAt * Self.move) / Self.step
        s.left = Self.foot(feetFrom[0], feetTo[0], stepped)
        s.right = Self.foot(feetFrom[1], feetTo[1], stepped)
        let turn = 5 * knee.value(t)
        s.left.knee = turn * max(0, -s.weight)
        s.right.knee = turn * max(0, s.weight)
        return s
    }

    /// One foot `u` of the way through a step: the heel up, the foot over, the sole down.
    private static func foot(_ a: FootPlace, _ b: FootPlace, _ u: Double) -> FootPlace {
        guard a != b, u > 0 else { return a }
        guard u < 1 else { return b }
        var f = FootPlace.between(a, b, motionEase2((u - 0.25) / 0.5))
        let up = motionBump(u)
        f.heel = 9 * up
        f.lift = clearance * motionBump((u - 0.12) / 0.76)
        return f
    }

    /// The legs follow from where this puts the hips (MotionLegs): the side she stands on is high and its leg straight,
    /// the other hip drops and its knee bends, more with the hip out.
    static func add(_ s: Double, pop: Double = 0, to p: inout MotionPose, weight k: Double = 1) {
        p.hipsOffset = p.hipsOffset + MotionOffset(x: reach * s + 0.008 * pop, y: -0.004 * abs(s)) * k
        p[.hips] = p[.hips] + BoneAngles(yaw: -2 * s, roll: 4.4 * s + 2.4 * pop) * k
        p[.spine] = p[.spine] + BoneAngles(yaw: 0.8 * s, roll: -2.4 * s - 1.4 * pop) * k
        p[.chest] = p[.chest] + BoneAngles(yaw: 1.2 * s, roll: -2.0 * s - 1.0 * pop) * k
        p[.neck] = p[.neck] + BoneAngles(roll: -0.3 * s) * k
    }

    static func pose(_ s: Double, pop: Double = 0) -> MotionPose {
        var p = MotionPose()
        add(s, pop: pop, to: &p)
        return p
    }
}

/// What her hands do while she thinks: after a moment one goes up to her chin or her cheek, or takes hold of her other
/// arm, stays a while and comes down again; the next time it is another. Not in a care turn, and gone when she speaks.
struct ThinkLayer: Sendable, Equatable {
    static let shapes: [ArmShape] = [.chin, .cheek, .elbow]
    static let settle: ClosedRange<Double> = 0.6...1.1
    static let hold: ClosedRange<Double> = 7...13
    static let pause: ClosedRange<Double> = 4...9
    static let comes: TimeInterval = 1.1
    static let goes: TimeInterval = 0.9
    /// The arm that takes the weight goes first.
    static let late: TimeInterval = 0.15

    private var random: AliveRandom
    private(set) var shape = -1
    private(set) var mirrored = false
    private var next: TimeInterval?
    private var until: TimeInterval = 0
    /// 0 down ... 1 up, going one way or the other at its own pace, so a phase that flips never makes her jump.
    private var up = 0.0
    private var last: TimeInterval

    init(seed: UInt64, start: TimeInterval) {
        random = motionStream(seed, 13)
        last = start
    }

    /// How much of her arms it has now.
    var weight: Double { motionEase2(up) }

    mutating func advance(to t: TimeInterval, thinking: Bool) {
        let dt = min(0.1, max(0, t - last))
        last = max(last, t)
        if !thinking { next = nil } else if next == nil { next = t + random.uniform(Self.settle) }
        if let due = next, t >= due, up == 0 {
            // Any but the last one, on either side.
            let count = Self.shapes.count
            shape = shape < 0 ? Int(random.next() % UInt64(count)) : (shape + 1 + Int(random.next() % UInt64(count - 1))) % count
            mirrored = random.unit() < 0.4
            until = t + Self.comes + random.uniform(Self.hold)
            next = until + Self.goes + random.uniform(Self.pause)
        }
        let holding = thinking && shape >= 0 && t < until
        up = holding ? min(1, up + dt / Self.comes) : max(0, up - dt / Self.goes)
    }

    func over(_ base: MotionPose) -> MotionPose {
        guard up > 0, shape >= 0 else { return base }
        let first = motionEase2(min(1, up * (1 + Self.late))), second = motionEase2(max(0, up * (1 + Self.late) - Self.late))
        // Her right hand is the one that goes to her face, as the shapes are written.
        return Self.shapes[shape].over(base, right: mirrored ? first : second, left: mirrored ? second : first,
                                       body: weight, mirrored: mirrored)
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

    /// `hands`: how free her hands are to turn over, 0 while they hold each other or lie on her.
    mutating func pose(at t: TimeInterval, allowed: Bool, hands: Double = 1) -> MotionPose {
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
            p[.leftHand] = BoneAngles(yaw: 14 * w, roll: 8 * w) * hands
            p[.rightHand] = BoneAngles(yaw: -10 * w) * hands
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
    /// The chance that a gaze decision lands on the person (TalkingHead: 0.2 idle, 0.5 speaking). Listening and
    /// thinking keep MOTION_SPEC's own rules (Argyle 1975, Glenberg 1998).
    static func eyeContact(_ phase: MotionPhase) -> Double {
        switch phase {
        case .idle: 0.2
        case .talking: 0.5
        case .listening, .thinking: 0
        }
    }
    /// How far an away target moves either way, as a share of itself (AIRI's ±0.25).
    static let targetOffset = 0.25
    /// Idle waits between eye jumps: ten 0.4 s bands from 0.8 to 4.8 s, and how often each comes. Our own weights,
    /// skewed to 1.6-3.2 s with a long tail (AIRI's idea; its table sums to 1.715 and is not used); they sum to 1.
    static let idleGapBands: [Double] = [0.04, 0.08, 0.14, 0.18, 0.16, 0.13, 0.10, 0.07, 0.06, 0.04]
    static let idleGapStart = 0.8
    static let idleGapWidth = 0.4

    static func idleGap(_ random: inout AliveRandom) -> TimeInterval {
        let total = idleGapBands.reduce(0, +)
        var u = random.unit() * total
        for (i, w) in idleGapBands.enumerated() {
            if u < w || i == idleGapBands.count - 1 {
                return idleGapStart + idleGapWidth * (Double(i) + random.unit())
            }
            u -= w
        }
        return idleGapStart
    }
    /// The part of a head turn the body takes (Live2D spreads one gaze target over body 10, head 30, eyes 1: the
    /// body a quarter of what body and head turn together).
    static let bodyShare = 0.25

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
            // Eye contact one time in five (TalkingHead's idle chance); the wait from the band table; an away
            // target moved up to a quarter of its size either way (AIRI's offset), so no two land the same.
            let hold = Self.idleGap(&random)
            if random.unit() < Self.eyeContact(.idle) { return (person.0, person.1, hold) }
            let jitter = 1 + random.uniform(-Self.targetOffset...Self.targetOffset)
            return (side * random.uniform(4...24) * jitter, random.uniform(-9...7) * jitter, hold)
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
            // Speaking, an even chance of looking at the person at each decision (TalkingHead's 0.5); long looks
            // at them, short ones away.
            if random.unit() < Self.eyeContact(.talking) { return (person.0, person.1, motionSkewed(&random, 1.4...3.2, power: 1.5)) }
            return (side * random.uniform(6...22), random.uniform(-8...6), motionSkewed(&random, 0.7...1.8, power: 1.5))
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
    /// `follow`: how much of its share the head takes, less with a hand against her face; the eyes do the rest.
    func add(at t: TimeInterval, extraHeadYaw: Double, extraHeadPitch: Double, follow: Double = 1, to p: inout MotionPose) {
        let (gy, gp) = world(at: t)
        let turn = head(at: t), (hy, hp) = (turn.0 * follow, turn.1 * follow)
        let eyeYaw = max(-Self.eyeYawLimit, min(Self.eyeYawLimit, gy - hy - extraHeadYaw))
        let eyePitch = max(-Self.eyePitchLimit, min(Self.eyePitchLimit, gp - hp - extraHeadPitch))
        // The turn spread down the chain, so body, head and eyes go together: the body a quarter of the yaw, the
        // neck and head the rest, 40/60. The sum is the same, so the eyes' counter-turn above still lands the gaze.
        let body = Self.bodyShare * hy, upper = hy - body
        p[.spine] = p[.spine] + BoneAngles(yaw: 0.4 * body)
        p[.chest] = p[.chest] + BoneAngles(yaw: 0.6 * body)
        p[.neck] = p[.neck] + BoneAngles(pitch: 0.4 * hp, yaw: 0.4 * upper)
        p[.head] = p[.head] + BoneAngles(pitch: 0.6 * hp, yaw: 0.6 * upper)
        p[.leftEye] = p[.leftEye] + BoneAngles(pitch: eyePitch, yaw: eyeYaw)
        p[.rightEye] = p[.rightEye] + BoneAngles(pitch: eyePitch, yaw: eyeYaw)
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
    static let pullWithin: TimeInterval = 1.8
    /// An uneven blink (Live2D's 0.10 s closing, 0.05 s shut, 0.15 s opening): shares of its length.
    static let closing = 1.0 / 3
    static let shut = 1.0 / 6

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

    /// A pause in her words at `s`: the blink she would soon make comes there instead. It is moved, not added, so her
    /// rate stays the same.
    mutating func pull(to s: TimeInterval) {
        if next > s, next - s < Self.pullWithin { request(at: s) }
    }

    /// Asks for a blink at `s` (a big gaze shift, a nod's long blink); skipped when the eyes are still closing or
    /// opening from the last one.
    mutating func request(at s: TimeInterval, length: TimeInterval? = nil) {
        if let last = blinks.last, s < last.start + last.length + 0.25 { return }
        blinks.append(Blink(start: s, length: length ?? random.uniform(0.16...0.32)))
        next = s + gap()
    }

    /// 0 (open) ... 1 (closed).
    mutating func value(at t: TimeInterval, phase newPhase: MotionPhase, paused: Bool = false) -> Double {
        if newPhase != phase {
            phase = newPhase
            next = min(next, t + gap())
        }
        // While paused (her expression blending), a spontaneous blink that falls due waits a little.
        if paused, t >= next { next = t + 0.1 }
        while t >= next {
            let due = next
            let planned = blinks.count
            request(at: due)  // moves `next` on when it is taken
            if blinks.count == planned { next = due + gap() }
        }
        if let keep = blinks.firstIndex(where: { $0.start + $0.length >= t - 1 }), keep > 0 { blinks.removeFirst(keep) }
        for b in blinks where t >= b.start && t < b.start + b.length {
            let u = (t - b.start) / b.length
            if u < Self.closing { let x = u / Self.closing; return x * x }     // closing, accelerating
            if u < Self.closing + Self.shut { return 1 }                       // shut
            let x = (u - Self.closing - Self.shut) / (1 - Self.closing - Self.shut)
            return 1 - x * (2 - x)                                             // opening, slowing
        }
        return 0
    }
}

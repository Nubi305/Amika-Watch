import Foundation

// Amika is fully alive (D-27, notes D-016): she blinks at natural intervals, breathes, sways a little, looks up while
// thinking and at you while listening, changes emotion smoothly, and lip-syncs to her own voice (LipSync.swift).
// Plain values and an injected clock and seed, so every behaviour is tested on Linux. The SwiftUI players (the
// art pack's sprite player in Shared/, the iPhone's 3D stage) only read `AliveFrame`.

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
    /// 0 = closed, 1 = fully open.
    public var eyeOpenness: Double
    /// Where she looks, -1...1 each way (x right, y down). (0, 0) = at you.
    public var gazeX: Double
    public var gazeY: Double
    public var mouth: AliveMouth
    /// 0 = closed, 1 = wide open.
    public var mouthOpen: Double
    public var brows: AliveBrows
    /// How solid the brows are drawn, 0...1: raised brows come and go with her voice (DrawnSpeech); else 1.
    public var browMix: Double = 1
    public var blush: Bool
    /// Breathing scale, 1.0 ... 1.03 (spec 19.1).
    public var scale: Double
    /// Idle micro-sway, degrees, about the neck.
    public var swayDegrees: Double
    /// Vertical offset in points per 100 pt of face (breath lift plus the happy/waiting bounce).
    public var bobY: Double
    /// The breath's part of `bobY`.
    public var breathBob: Double = 0
    /// True when nothing moves: the player can stop its timeline.
    public var still: Bool
    /// Her head on her shoulders (grouped art): a turn in degrees, clockwise on screen, about the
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
    /// Her body this instant (BodyLife; her art's rig follows it when the full body shows). At rest in a calm still.
    public var body: BodyPose = .rest
    /// Where she turns her head, and why (HeadLook): only for a drawing that can turn (AliveDirector.turnsHead). The
    /// numbers above stay her small living movement; BodyBend.Driver adds the two.
    public var look: HeadTurn = .front
    public var lookReason: MoveReason?
    /// How her whole drawn figure is bent this instant (BodyBend.Driver, set by the player that can draw it); nil:
    /// drawn as it always was, her head turned on her neck and the whole figure leaned about her feet.
    public var bend: BodyBend.Pose?
    /// What she feels as she says this (FeltFaces), and the feeling it takes over from while that one goes.
    public var felt: FeltShow?
    public var feltBefore: FeltShow?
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
        old.breathBob = breathBob
        old.gazeX = gazeX
        old.gazeY = gazeY
        old.headRoll = headRoll
        old.headX = headX
        old.headY = headY
        old.look = look
        old.lookReason = lookReason
        old.bend = bend
        old.body = body
        (old.felt, old.feltBefore) = (felt, feltBefore)
        if !AliveDirector.eyesClosedFor(fromState) {
            old.eyes = eyes
            old.eyeOpenness = eyeOpenness
        }
        return old
    }

    /// This frame as its picture is drawn under a bend: the bend moves her head, breathes and sways, so the picture is
    /// drawn with none of it (else each would be made twice). Her face, her gesture and its cross-fade stay.
    public var flat: AliveFrame {
        var f = self
        (f.scale, f.swayDegrees, f.bobY, f.breathBob) = (1, 0, 0, 0)
        (f.headRoll, f.headX, f.headY) = (0, 0, 0)
        f.body.skirtSwing = 0
        return f
    }

    /// Her bounce (glad, or waiting for them) without her breath's small lift, which the bend makes itself: the whole
    /// bent figure is drawn this far down, points per 100 of her width.
    public var bounce: Double { bobY - breathBob }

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

    /// The mean of `n` uniform draws over `range` (a Bates distribution): inside the range, bunched at its middle.
    public mutating func bates(_ range: ClosedRange<Double>, n: Int = 5) -> Double {
        var sum = 0.0
        for _ in 0..<max(1, n) { sum += unit() }
        return range.lowerBound + sum / Double(max(1, n)) * (range.upperBound - range.lowerBound)
    }
}

/// When she blinks (MOTION_SPEC "Eyes and head"): about 17 a minute at rest and 26 while she talks (Bentivoglio 1997),
/// never periodic: each wait is a floor plus a gamma(2) draw, so the gaps vary (coefficient of variation about 0.6).
/// About 1 in 8 blinks is a double blink. Each blink lasts 150-320 ms (the natural range is 100-400 ms): 30 % closing,
/// 20 % closed, 50 % opening. A big gaze shift brings a blink with it (`blink(at:)`, Evinger 1994).
public struct BlinkSchedule: Sendable, Equatable {
    public static let perMinuteIdle = 17.0
    public static let perMinuteTalking = 26.0
    /// The shortest wait between one blink (or double blink) and the next, start to start.
    public static let minimumGap: TimeInterval = 0.45
    public static let doubleChance = 1.0 / 8
    public static let doubleGap: TimeInterval = 0.12
    public static let length: ClosedRange<Double> = 0.15...0.32
    /// The longest blink (tests and the forced-blink spacing).
    public static var duration: TimeInterval { length.upperBound }

    public struct Blink: Sendable, Equatable {
        public let start: TimeInterval
        public let length: TimeInterval
    }

    private var random: AliveRandom
    /// Planned and recent blinks, ascending; the oldest are dropped as time passes.
    public private(set) var planned: [Blink] = []
    /// When the next blink (or double blink) starts; planned only once time reaches it, at the rate of that moment.
    private var next: TimeInterval

    public init(seed: UInt64, start: TimeInterval) {
        random = AliveRandom(seed: seed)
        next = start + random.uniform(0.5...2.5)
    }

    /// Start times of the planned and recent blinks.
    public var starts: [TimeInterval] { planned.map(\.start) }

    /// The wait until the next blink event at this rate: a floor plus a gamma(2) draw; the mean counts double blinks,
    /// so blinks a minute come out at `perMinute`.
    private mutating func gap(talking: Bool) -> TimeInterval {
        let perMinute = talking ? Self.perMinuteTalking : Self.perMinuteIdle
        let mean = 60 * (1 + Self.doubleChance) / perMinute
        let theta = (mean - Self.minimumGap) / 2
        let draw = -theta * (log(max(1e-12, random.unit())) + log(max(1e-12, random.unit())))
        return Self.minimumGap + min(draw, 6 * mean)
    }

    private mutating func plan(until t: TimeInterval, talking: Bool) {
        while next <= t {
            let first = Blink(start: next, length: random.uniform(Self.length))
            planned.append(first)
            var end = first.start + first.length
            if random.unit() < Self.doubleChance {
                let second = Blink(start: end + Self.doubleGap, length: random.uniform(Self.length.lowerBound...0.22))
                planned.append(second)
                end = second.start + second.length
            }
            next = max(first.start + gap(talking: talking), end + 0.2)
        }
    }

    /// Beyond this many seconds past the plan, the schedule jumps forward instead of planning every missed blink.
    public static let catchUp: TimeInterval = 30

    /// A blink now, with a big gaze shift; skipped when one has just happened or is about to. The next planned blink
    /// is then drawn from here, so the rate stays near the spec's.
    public mutating func blink(at t: TimeInterval, talking: Bool = false) {
        plan(until: t, talking: talking)
        if let last = planned.last, t - last.start < 0.6 { return }
        if next - t < 0.3 { return }
        planned.append(Blink(start: t, length: random.uniform(Self.length)))
        next = t + gap(talking: talking)
    }

    /// The next planned blink comes at `t` instead, when it was due within `soon` (a pause in her line): as many
    /// blinks as before, at better moments.
    public mutating func pull(to t: TimeInterval, within soon: TimeInterval = 1.2) {
        plan(until: t, talking: true)
        let early = next - t
        guard early < soon, early > 0 else { return }
        let before = planned.count
        blink(at: t, talking: true)
        // The time it came early is added to the wait after it: else every pull makes her blink more often.
        if planned.count > before { next += early }
    }

    /// Eye openness 0...1 from blinking alone at time `t` (1 = not blinking). Time only moves forward here: an earlier
    /// `t` than the last call is not replanned, and blinks up to 10 s before the latest call still count.
    public mutating func openness(at t: TimeInterval, talking: Bool = false) -> Double {
        if t - next > Self.catchUp {
            // Long unseen (an app suspended for hours): no one saw the missed blinks, so plan from now.
            planned.removeAll()
            next = t + gap(talking: talking)
        }
        plan(until: t, talking: talking)
        if let keep = planned.firstIndex(where: { $0.start + $0.length >= t - 10 }), keep > 0 {
            planned.removeFirst(keep)
        }
        for b in planned where t >= b.start && t < b.start + b.length {
            let d = (t - b.start) / b.length
            if d < 0.3 { return 1 - d / 0.3 }
            if d < 0.5 { return 0 }
            return (d - 0.5) / 0.5
        }
        return 1
    }

    /// The blinks that start in [from, to), planned at one rate: for tests and the Lab.
    public mutating func blinks(from: TimeInterval, to: TimeInterval, talking: Bool = false) -> [Blink] {
        plan(until: to, talking: talking)
        return planned.filter { $0.start >= from && $0.start < to }
    }
}

/// Where her eyes go (MOTION_SPEC "Eyes and head", "Conversation"). Eyes jump and hold, never glide: a saccade takes
/// 25 ms + 2.4 ms a degree (Lee, Badler & Badler 2002), then the eyes hold still. Idle: a new point every 2-5 s, half
/// the time back at you. Listening: on the person 70-80 % of the time (Argyle 1975), each hold 2.5-5 s (never a stare
/// past 5 s), glancing away for 0.6-1.6 s.
public struct GazeSchedule: Sendable, Equatable {
    /// Gaze units (-1...1 across the eye's range) to degrees, for the saccade's length and the blink rule.
    public static let degreesPerUnit = 30.0
    /// A gaze shift this large or larger brings a blink (Evinger 1994: over about 15-17 degrees).
    public static let blinkDegrees = 15.0
    public static let idleEvery: ClosedRange<Double> = 2...5
    public static let listenHold: ClosedRange<Double> = 2.5...5
    public static let listenAway: ClosedRange<Double> = 0.6...1.6

    public static func saccade(degrees: Double) -> TimeInterval { 0.025 + 0.0024 * degrees }

    /// A signed draw away from the middle: -range or +range.
    static func side(_ random: inout AliveRandom, _ range: ClosedRange<Double>) -> Double {
        (random.unit() < 0.5 ? -1 : 1) * random.uniform(range)
    }

    private var random: AliveRandom
    private var nextAt: TimeInterval
    private var target: (x: Double, y: Double) = (0, 0)
    private var previous: (x: Double, y: Double) = (0, 0)
    private var movedAt: TimeInterval
    private var moveTime: TimeInterval = 0.05
    private var listening = false
    /// The latest jump: when it started and how many degrees (the director blinks with big ones).
    public private(set) var lastJump: (at: TimeInterval, degrees: Double) = (-.infinity, 0)

    public init(seed: UInt64, start: TimeInterval) {
        random = AliveRandom(seed: seed ^ 0xA11CE)
        nextAt = start + 1.5
        movedAt = start - 1
    }

    public static func == (a: GazeSchedule, b: GazeSchedule) -> Bool {
        a.random == b.random && a.nextAt == b.nextAt && a.target == b.target && a.movedAt == b.movedAt
            && a.listening == b.listening
    }

    private mutating func jump(to point: (x: Double, y: Double), at t: TimeInterval) {
        previous = target
        target = point
        movedAt = t
        let degrees = Self.degreesPerUnit * ((point.x - previous.x) * (point.x - previous.x)
                                             + (point.y - previous.y) * (point.y - previous.y)).squareRoot()
        moveTime = Self.saccade(degrees: degrees)
        lastJump = (t, degrees)
    }

    private func at(_ t: TimeInterval) -> (x: Double, y: Double) {
        let k = min(1, max(0, (t - movedAt) / moveTime))
        let e = k * k * (3 - 2 * k)
        return (previous.x + (target.x - previous.x) * e, previous.y + (target.y - previous.y) * e)
    }

    /// Idle gaze at `t`.
    public mutating func idle(at t: TimeInterval) -> (x: Double, y: Double) {
        if listening { listening = false; nextAt = t }
        if t - nextAt > BlinkSchedule.catchUp { nextAt = t }  // long unseen: glance from now, not every missed one
        while t >= nextAt {
            // About half the time at you: from you always a little to the side, from the side back to you or elsewhere.
            let atYou = target.x == 0 && target.y == 0
            let back = !atYou && random.unit() < 0.6
            let x = atYou ? Self.side(&random, 0.12...0.45) : -(target.x < 0 ? -1 : 1) * random.uniform(0.12...0.45)
            let point = back ? (x: 0.0, y: 0.0) : (x: x, y: random.uniform(-0.2...0.25))
            jump(to: point, at: nextAt)
            nextAt += random.uniform(Self.idleEvery)
        }
        return at(t)
    }

    /// While the person speaks: mostly on them, glancing away now and then.
    public mutating func listen(at t: TimeInterval) -> (x: Double, y: Double) {
        if !listening {
            listening = true
            if target.x != 0 || target.y != 0 { jump(to: (0, 0), at: t) }
            nextAt = t + random.uniform(Self.listenHold)
        }
        if t - nextAt > BlinkSchedule.catchUp { nextAt = t }
        while t >= nextAt {
            if target.x == 0, target.y == 0 {
                let side = random.unit() < 0.5 ? -1.0 : 1.0
                jump(to: (side * random.uniform(0.25...0.55), random.uniform(-0.25...0.12)), at: nextAt)
                nextAt += random.uniform(Self.listenAway)
            } else {
                jump(to: (0, 0), at: nextAt)
                nextAt += random.uniform(Self.listenHold)
            }
        }
        return at(t)
    }

    /// She readies to answer (the person stopped): a glance away (up and to the side, as people do before they speak),
    /// or from a glance already away, to the other side; held until `listen` or `idle` moves on.
    public mutating func glanceAway(at t: TimeInterval) {
        let side: Double = target.x == 0 ? (random.unit() < 0.5 ? -1 : 1) : (target.x < 0 ? 1 : -1)
        jump(to: (side * 0.4, -0.2), at: t)
        nextAt = max(nextAt, t + 0.8)
    }

    /// Back on them from a look somewhere else (HeadLook): there now, and for a moment.
    public mutating func toFront(at t: TimeInterval) {
        (previous, target, movedAt) = ((0, 0), (0, 0), t - 1)
        nextAt = max(nextAt, t + random.uniform(1.2...2.5))
    }
}

/// Her eyes on the way to where a look of hers has them, and back to where they would be: a saccade each way, never a
/// jump in one frame. A target that moves a little (a finger) is followed as it goes.
struct LookGaze: Sendable, Equatable {
    static let same = 0.12
    private var to: VPoint?
    private var from = VPoint(0, 0)
    private var at: TimeInterval = -.infinity
    private var length: TimeInterval = 0.05
    private var shown = VPoint(0, 0)

    mutating func value(_ target: VPoint?, own: VPoint, at t: TimeInterval) -> VPoint {
        let goal = target ?? own
        let turned = switch (to, target) {
        case (nil, nil): false
        case (let a?, let b?): (a - b).length > Self.same
        default: true
        }
        if turned {
            (from, at) = (shown, t)
            length = GazeSchedule.saccade(degrees: GazeSchedule.degreesPerUnit * (goal - shown).length)
        }
        to = target
        let k = t < at ? 1 : min(1, (t - at) / length)
        shown = from + (goal - from) * (k * k * (3 - 2 * k))
        return shown
    }
}

/// Her breath (MOTION_SPEC "Body at rest"): 12-20 breaths a minute, each a little different in length (3.2-4.8 s, up
/// to 5 s when she is sleepy), the inhale shorter than the exhale (40 / 60), eased.
public struct BreathCycle: Sendable, Equatable {
    public static let length: ClosedRange<Double> = 3.2...4.8
    public static let longest: TimeInterval = 5
    public static let inhale = 0.4

    private var random: AliveRandom
    private var start: TimeInterval
    private var cycle: TimeInterval
    /// How full she was when this breath began: a breath caught early goes on from there.
    private var from = 0.0

    public init(seed: UInt64, start: TimeInterval) {
        random = AliveRandom(seed: seed ^ 0xB4EA7)
        cycle = random.uniform(Self.length)
        self.start = start - random.uniform(0...cycle)
    }

    /// The length of the next breath at this energy (DayEnergy: lower is sleepier, slower).
    private mutating func draw(energy: Double) -> TimeInterval {
        min(Self.longest, random.uniform(Self.length) / max(0.3, energy).squareRoot())
    }

    /// Breath 0...1 at `t` (0: breathed out, 1: full).
    public mutating func value(at t: TimeInterval, energy: Double = 1) -> Double {
        if t - start > BlinkSchedule.catchUp { start = t; from = 0 }
        if t < start { start = t; from = 0 }
        while t >= start + cycle {
            start += cycle
            cycle = draw(energy: energy)
            from = 0
        }
        let p = (t - start) / cycle
        if p < Self.inhale { return from + (1 - from) * (1 - cos(.pi * p / Self.inhale)) / 2 }
        return (1 + cos(.pi * (p - Self.inhale) / (1 - Self.inhale))) / 2
    }

    /// A breath in, now (she readies to answer): a new breath starts at `t`, unless she is already breathing in.
    /// `after`: only once this breath has lasted that long (her pauses while she talks, so she never pants).
    public mutating func catchBreath(at t: TimeInterval, after least: TimeInterval = 0) {
        guard t >= start, (t - start) / cycle >= Self.inhale, t - start >= least else { return }
        from = value(at: t)
        start = t
        cycle = random.uniform(Self.length)
    }

    /// Breath starts in [from, to): for tests.
    public mutating func starts(from: TimeInterval, to: TimeInterval, step: TimeInterval = 0.05, energy: Double = 1) -> [TimeInterval] {
        var out: [TimeInterval] = []
        var last = start
        var t = from
        while t < to {
            _ = value(at: t, energy: energy)
            if start != last { out.append(start); last = start }
            t += step
        }
        return out
    }
}

/// What she reads from the person's voice while listening (MOTION_SPEC "Conversation"). The listen path gives a
/// loudness level only (VoiceActivity's meter, the peak of each buffer), no pitch, so a drop in loudness stands in for
/// the spec's low-pitch stretch: quiet for 110 ms or more after at least 0.6 s of speech brings a nod 700 ms after the
/// quiet began (Ward & Tsukahara 2000), at most one every 4 s. Quiet for 120 ms after speech, she readies to answer
/// (a glance away and a breath in) within the spec's 250 ms of them stopping.
public struct ListenCues: Sendable, Equatable {
    /// VoiceActivity's level at its speech threshold (voicePeak / fullScalePeak).
    public static let voiced = Double(VoiceActivity.voicePeak) / Double(VoiceActivity.fullScalePeak)
    public static let pause: TimeInterval = 0.11
    public static let nodDelay: TimeInterval = 0.7
    public static let nodGap: TimeInterval = 4
    public static let speechBefore: TimeInterval = 0.6
    public static let readyAfter: TimeInterval = 0.12

    private var spoken: TimeInterval = 0
    private var spokenSinceNod: TimeInterval = 0
    private var quietSince: TimeInterval?
    private var last: TimeInterval?
    private var nodAt: TimeInterval?
    private var lastNod: TimeInterval = -.infinity
    private var readyAt: TimeInterval?

    public init() {}

    /// One reading of their loudness (0...1) at `t`.
    public mutating func hear(level: Double, at t: TimeInterval) {
        let dt = last.map { min(0.25, max(0, t - $0)) } ?? 0
        last = t
        if level >= Self.voiced {
            spoken += dt
            spokenSinceNod += dt
            quietSince = nil
            readyAt = nil
            return
        }
        let since = quietSince ?? t
        quietSince = since
        if t - since > 3 { spoken = 0 }   // a long silence: what comes next is a new stretch of speech
        if spoken >= Self.speechBefore, readyAt == nil, t - since >= Self.readyAfter { readyAt = since + Self.readyAfter }
        if spokenSinceNod >= Self.speechBefore, t - since >= Self.pause, nodAt == nil,
           since + Self.nodDelay - lastNod >= Self.nodGap {
            nodAt = since + Self.nodDelay
            spokenSinceNod = 0
        }
    }

    /// A nod due by `t` (once).
    public mutating func takeNod(at t: TimeInterval) -> TimeInterval? {
        guard let at = nodAt, t >= at else { return nil }
        nodAt = nil
        lastNod = at
        return at
    }

    /// When she began readying to answer (they have gone quiet after speaking), else nil.
    public var readying: TimeInterval? { readyAt }

    /// They spoke again, or the turn is over: forget the pause.
    public mutating func reset() { self = ListenCues() }
}

/// Drives one Amika on one screen. Hold one per visible face (the players keep it in a reference box).
public struct AliveDirector: Sendable, Equatable {
    /// Emotion cross-fade length.
    public static let transitionTime: TimeInterval = 0.25
    /// Breathing: 1.0 -> 1.03 and back, one breath every 3.2-4.8 s (BreathCycle; MOTION_SPEC: 12-20 a minute).
    public static let breathPeriod: TimeInterval = 4
    public static let breathAmplitude = 0.03
    /// Idle sway, degrees: noise, never a sine (`swayNoise`).
    public static let swayAmplitude = 1.2

    /// Sway noise in -1...1 (MOTION_SPEC: 0.05-0.5 Hz, never a sine): three channels of gradient noise, which has no
    /// power at rest (unlike value noise), on lattices of 0.2, 0.35 and 0.6 a second; measured, about 94 % of its
    /// power falls in 0.05-0.5 Hz (AliveMotionSpecTests).
    public static func swayNoise(_ t: TimeInterval, seed: UInt64) -> Double {
        let n = 0.55 * gradientNoise(t * 0.2, seed: seed) + 0.3 * gradientNoise(t * 0.35, seed: seed ^ 0x51)
            + 0.15 * gradientNoise(t * 0.6, seed: seed ^ 0x1F3)
        return min(1, max(-1, 1.6 * n))
    }

    /// 1-D gradient (Perlin) noise in about -1...1: 0 at every integer, a seeded slope there, eased between.
    static func gradientNoise(_ u: Double, seed: UInt64) -> Double {
        let i = floor(u)
        let f = u - i
        func slope(_ k: Double) -> Double {
            var r = AliveRandom(seed: seed &+ UInt64(bitPattern: Int64(k)) &* 0x9E37_79B9_7F4A_7C15)
            return r.unit() * 2 - 1
        }
        let e = f * f * f * (f * (f * 6 - 15) + 10)
        return 2 * ((1 - e) * slope(i) * f + e * slope(i + 1) * (f - 1))
    }

    private var blinks: BlinkSchedule
    private var gaze: GazeSchedule
    private var current: PetState?
    private var previous: PetState?
    private var changedAt: TimeInterval = -.infinity
    private let swaySeed: UInt64
    private var breath: BreathCycle
    private var listen = ListenCues()
    private var readySeen: TimeInterval = -.infinity
    private var jumpSeen: TimeInterval = -.infinity
    private var head: HeadMotion
    private var mouthBlend = MouthBlend()
    private var body: BodyLife
    private var speech: DrawnSpeech
    private var headLook: HeadLook
    private var lookGaze = LookGaze()
    private var blinkedFor: TimeInterval = -.infinity
    private var cameBackFrom: TimeInterval = -.infinity
    /// Her drawing can turn its head (BodyBend, on a screen that has its shader): she looks at things with it, each
    /// for its reason (HeadLook). Off (the Watch, widgets, her head and shoulders in a square): all as it was.
    public var turnsHead = false
    /// What moved her head lately, oldest first: when, why and how far.
    public var moves: [ReasonedMove] { headLook.log }
    /// The last frame was a care turn's.
    private var careNow = false

    /// When each clip the pack draws has its stroke (AliveManifest.clipTimings); empty: no clip lands on her words.
    public var clipTimings: [BodyClipName: ClipTiming] = [:]
    /// What the pack's face can show as she speaks (AliveManifest.speechFace).
    public var speechFace = SpeechFace()

    /// The most her head turns, degrees: the art's (AliveManifest.headTurnLimit), else HeadMotion's.
    public var headTurnLimit: Double {
        get { head.turnLimit }
        set { head.turnLimit = newValue }
    }

    public init(seed: UInt64 = UInt64.random(in: 0...UInt64.max), start: TimeInterval) {
        blinks = BlinkSchedule(seed: seed, start: start)
        gaze = GazeSchedule(seed: seed, start: start)
        head = HeadMotion(seed: seed)
        body = BodyLife(seed: seed, start: start)
        breath = BreathCycle(seed: seed, start: start)
        speech = DrawnSpeech(seed: seed)
        headLook = HeadLook(seed: seed)
        swaySeed = seed ^ 0x5A5A
    }

    /// One reading of the person's loudness while she listens (VoiceActivity's level, 0...1): she nods after their
    /// pauses and readies to answer when they stop (ListenCues). Ignored outside listening and as a calm still.
    public mutating func hear(level: Double, at t: TimeInterval) {
        listen.hear(level: level, at: t)
    }

    /// How long her eyes smile shut at a time while she is happy, and how often.
    public static let smileLength: TimeInterval = 1.4
    public static let smileEvery: TimeInterval = 4.5

    /// Eyes an emotion holds closed (a blink would make no sense there).
    public static func eyesClosedFor(_ state: PetState) -> Bool {
        let eyes = PetLook.of(state).eyes
        return eyes == .closed || eyes == .happyArcs
    }

    /// The resting look of a state, in alive terms.
    public static func baseEyes(_ state: PetState) -> AliveEyes {
        switch PetLook.of(state).eyes {
        case .open, .focused: .open
        // Sad is in her brows and mouth. Half shut over a small mouth she looked smug, not sad (seen on a person's own
        // art, 2026-12-22).
        case .droopy: .open
        case .closed: .closed
        case .happyArcs: .happyClosed
        case .lookUp: .lookUp
        // Listening she is with them, not startled: on real art wide eyes are a stare.
        case .wide: state == .listening ? .open : .surprised
        }
    }

    public static func baseMouth(_ state: PetState) -> AliveMouth {
        switch PetLook.of(state).mouth {
        case .smile, .bigSmile: .smile
        case .frown: .frown
        case .flat: .closed
        case .small: state == .listening ? .closed : .o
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
    /// `care`: a crisis episode, any state: eyes open, mouth closed, no smile, no raised hand.
    public static func still(_ state: PetState, care: Bool = false) -> AliveFrame {
        if care {
            var calm = still(.idle)
            (calm.mouth, calm.mouthOpen, calm.jaw, calm.blush) = (.closed, 0, 0, false)
            return calm
        }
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
        if turnsHead, !careNow { headLook.pauseNod(at: t) }
    }

    /// They asked her something: her head tilts a little while she takes it in.
    public mutating func asked(at t: TimeInterval) {
        guard turnsHead, !careNow else { return }
        headLook.asked(at: t, side: head.side)
    }

    /// Something new shows on the screen at (x, y), each -1...1 across it from where she stands: she looks there, and
    /// back at them.
    public mutating func show(x: Double, y: Double, at t: TimeInterval) {
        guard turnsHead, !careNow else { return }
        headLook.seen(x: x, y: y, at: t)
    }

    /// A touch on her at (x, y), each -1...1 across her frame (x right, y down): her eyes and head turn to it for a
    /// moment (BodyLife.attentionTime). It never speaks for her and never starts a turn. Ignored while she is a calm still.
    public mutating func attend(x: Double, y: Double, at t: TimeInterval) {
        body.attend(x: x, y: y, at: t)
    }

    /// Something a gesture can answer (BodyCue: a greeting, thanks, shyness...): she plays a whole-figure clip for it
    /// if the pack draws one (`clipLengths`), at most one every 20–40 s, never in a care turn or as a calm still.
    public mutating func cue(_ cue: BodyCue, at t: TimeInterval) {
        if turnsHead, !careNow, cue == .greeting { headLook.back(at: t, side: head.side) }
        // Her line has the same gesture coming, on its own word: that one plays, once.
        if speech.clips.contains(where: { cue.clips.contains($0.name) }) { return }
        body.cue(cue, at: t)
    }

    /// She says `plan` (SpokenLine.starting(at:)), told at `t`: her head, brows, blinks, breath, lean and clips follow it
    /// (DrawnSpeech). Best told `SpokenLine.headStart` before the audio starts. Each sentence of a reply that plays in
    /// parts is a line of its own; they are taken as one reply when they follow each other closely.
    public mutating func speak(_ plan: SpeechPlan, at t: TimeInterval) {
        guard !careNow else { return }
        let playing = body.lastClip
        speech.set(plan, now: t, timings: clipTimings, face: speechFace, last: playing?.name,
                   free: (playing?.end ?? -.infinity) + DrawnSpeech.rest.lowerBound)
    }

    /// The line's audio started at `t`, not when `speak` was told: what is still to come moves with it.
    public mutating func voiceStarted(at t: TimeInterval) {
        guard let start = speech.plan?.start, abs(t - start) > 0.01 else { return }
        speech.move(by: t - start)
    }

    /// Her voice is over (perhaps before the line's planned end): nothing more of it starts; a clip that plays ends by itself.
    public mutating func voiceEnded(at t: TimeInterval) {
        speech.stop(at: t)
    }

    /// Her voice was stopped (the person cut in, or she was silenced): from this frame on nothing of the line starts,
    /// what she was doing eases away, and a clip she is in is taken back.
    public mutating func hush(at t: TimeInterval) {
        speech.stop(at: t)
        body.hush(at: t, timing: body.clipNow(at: t).flatMap { clipTimings[$0.name] })
    }

    /// Whether she moves with a line at `t`: her head and lean ease out of it for a moment after its end.
    public func follows(at t: TimeInterval) -> Bool { speech.plan.map { t < $0.end } ?? false }

    /// How much of her pose at `t` is her line's: its share of her head's turn, shift and dip, and of her lean. 0: none.
    public func lineMove(at t: TimeInterval) -> Double {
        let head = speech.plays(at: t) ? speech.head(at: t) : (roll: 0, x: 0, y: 0), lean = speech.leaning(at: t)
        return abs(head.roll) + abs(head.x) + abs(head.y) + abs(lean.leanIn) + abs(lean.roll)
    }

    /// The talking clips still to come in her line: which, when each starts, and the stressed word its stroke falls on.
    public var clipsAhead: [(name: BodyClipName, start: TimeInterval, stroke: TimeInterval)] {
        speech.clips.map { ($0.name, $0.start, $0.stroke) }
    }

    /// The cursor at (x, y), each -1...1 across her frame (desk life): her eyes and head follow it, within the head's
    /// turn limit, with no gesture. Ignored while she is a calm still.
    public mutating func look(x: Double, y: Double, at t: TimeInterval) {
        body.look(x: x, y: y, at: t)
    }

    /// She is walking (HomeWander), so the pack's `walk` clip loops (BodyLife.walking).
    public var walking: Bool {
        get { body.walking }
        set { body.walking = newValue }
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

    /// The mean breath's length: 4 s, slower when she is sleepy, never past BreathCycle.longest (12 a minute).
    public static func breathLength(hour: Double?) -> TimeInterval {
        min(BreathCycle.longest, breathPeriod / DayEnergy.of(hour: hour).squareRoot())
    }

    /// The frame at time `t` (seconds, any monotonic clock). `speech` is LipSync's mouth for her voice right now, nil
    /// when no audio is playing (a talking state without audio, e.g. the system voice, gets a gentle generated flap).
    public mutating func frame(at t: TimeInterval, state: PetState, speech voice: MouthShape? = nil,
                               conditions: AliveConditions = AliveConditions()) -> AliveFrame {
        careNow = conditions.care
        if conditions.care { speech.drop(at: t) }
        if state != current {
            previous = current
            current = state
            changedAt = t
        }
        let listeningNow = state == .listening || state == .listeningForWakeWord
        if !listeningNow { listen.reset() }
        // V15_DESIGN 8: asleep in quiet hours she does not move; Always On / Low Power: calm stills. Reduce Motion
        // keeps only her breath and blinks (MOTION_SPEC): no sway, no glances, no head or body motion.
        if conditions.calm || state == .sleeping {
            head.rest()
            headLook.rest()
            body.rest(state)
            mouthBlend = MouthBlend()
            var still = Self.still(state)
            if let voice, state == .talking, !conditions.luminanceReduced {
                // Low Power and Reduce Motion keep her mouth following her voice (it is what tells you she is
                // speaking; docs/briefs/mouth-everywhere.md) but nothing else: no nod, no sway.
                still.mouth = voice.mouth
                still.mouthOpen = voice.open
                still.jaw = Self.jaw(voice.mouth, open: voice.open)
                still.still = false
            }
            // Low Power too (2026-12-22): with neither breath nor blink she was a picture for as long as it was on.
            if !conditions.luminanceReduced, state != .sleeping {
                let b = breath.value(at: t, energy: DayEnergy.of(hour: conditions.hour))
                still.scale = 1 + Self.breathAmplitude * b
                still.body.breath = b
                if !Self.eyesClosedFor(state) {
                    still.eyeOpenness = blinks.openness(at: t, talking: state == .talking)
                    if still.eyeOpenness <= 0.05 { still.eyes = .closed } else if still.eyeOpenness < 0.7 { still.eyes = .half }
                }
            }
            return still
        }

        let progress = min(1, max(0, (t - changedAt) / Self.transitionTime))
        var frame = Self.still(state)
        frame.still = false
        frame.fromState = progress < 1 ? previous : nil
        frame.transition = progress

        // Listening: a nod after their pauses, and readying to answer once they stop (ListenCues).
        if listeningNow {
            if let at = listen.takeNod(at: t) {
                head.nod(at: at, depth: 0.7)
                if turnsHead, !conditions.care { headLook.pauseNod(at: at) }
                body.cue(.listening, at: t)   // the pack's drawn nod, where it has one; her live head nods on it
            }
            if let ready = listen.readying, !conditions.care {
                if ready > readySeen {
                    readySeen = ready
                    gaze.glanceAway(at: t)
                    breath.catchBreath(at: t)
                }
            }
        }

        // Her line: a breath in before it and at her pauses, a blink at some of them.
        // Her head and lean ease out of a line past its end, whatever state follows; her face is her state's at once.
        let inLine = speech.plays(at: t) && !listeningNow
        let speaking = inLine && state == .talking
        if speech.breathDue(at: t) { breath.catchBreath(at: t, after: t < (speech.plan?.start ?? t) ? 0 : BreathCycle.length.lowerBound) }
        for at in speech.blinksDue(at: t) where speaking { blinks.pull(to: at) }

        // Breath: 12-20 a minute, each a little different, slower when she is sleepy.
        let breathNow = breath.value(at: t, energy: DayEnergy.of(hour: conditions.hour))
        frame.scale = 1 + Self.breathAmplitude * breathNow
        frame.breathBob = -0.6 * breathNow
        frame.bobY = frame.breathBob
        if state == .waitingForYou || state == .happy {
            frame.bobY += -abs(sin(t * .pi * (state == .happy ? 2 : 1))) * 4
        }
        // Sway: three noise channels at about 0.07, 0.19 and 0.43 Hz, never a sine (Duarte & Zatsiorsky 1999).
        // Not in care: there she only breathes.
        frame.swayDegrees = conditions.care ? 0 : Self.swayAmplitude * Self.swayNoise(t, seed: swaySeed)

        // Gaze: up while thinking (with a slow drift), on the person most of the time while listening, at you while
        // talking, glances while idle.
        switch state {
        case .thinking:
            frame.gazeX = 0.35 * sin(2 * .pi * t / 5)
            frame.gazeY = -0.7
        case .listening, .listeningForWakeWord:
            let g = conditions.care ? (x: 0.0, y: 0.0) : gaze.listen(at: t)
            frame.gazeX = g.x
            frame.gazeY = g.y
        case .talking, .waitingForYou:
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
        // Her head turns for a reason (HeadLook), her eyes there first.
        if turnsHead {
            let free = (BodyLife.fidgets(in: state) || state == .listeningForWakeWord) && !inLine && !body.walking
                && body.clipNow(at: t) == nil
            let touch = conditions.care ? nil : body.attentionGaze(at: t).map { VPoint($0.x, $0.y) }
            let now = headLook.step(at: t, state: state == .listeningForWakeWord ? .idle : state, side: head.side, touch: touch,
                                    words: speech.plays(at: t) ? speech.plan?.start : nil, free: free, care: conditions.care)
            frame.look = now.head
            frame.lookReason = headLook.reason
            let eyes = lookGaze.value(now.eyes, own: VPoint(frame.gazeX, frame.gazeY), at: t)
            (frame.gazeX, frame.gazeY) = (eyes.x, eyes.y)
            if headLook.backAt > cameBackFrom {
                cameBackFrom = headLook.backAt
                gaze.toFront(at: t)
            }
            if headLook.blinkAt > blinkedFor {
                blinkedFor = headLook.blinkAt
                blinks.blink(at: t, talking: state == .talking)
            }
        }
        // Before the first words of a reply she looks up, and comes back to you as she starts.
        // (Where her head turns she has looked up already, thinking: HeadLook brings her back.)
        let lookUp = conditions.care || listeningNow || headLook.reason == .answering ? 0 : speech.lookUp(at: t)
        if lookUp > 0 { frame.gazeY += (min(frame.gazeY, -0.7) - frame.gazeY) * lookUp }
        // A big gaze jump brings a blink with it.
        let jump = gaze.lastJump
        if jump.at > jumpSeen {
            jumpSeen = jump.at
            if jump.degrees >= GazeSchedule.blinkDegrees { blinks.blink(at: jump.at, talking: state == .talking) }
        }

        // Blinks, never while an emotion holds the eyes closed, and not in the first half of an emotion change.
        let blink = blinks.openness(at: t, talking: state == .talking)
        // Happy, her eyes smile shut for a moment at a time (nobody holds it for ten seconds); then they are open.
        let sinceChange = t - changedAt
        let smiling = state == .happy && sinceChange.truncatingRemainder(dividingBy: Self.smileEvery) < Self.smileLength
        if state == .happy, !smiling { (frame.eyes, frame.eyeOpenness) = (.open, 1) }
        if state == .happy ? !smiling : !Self.eyesClosedFor(state), progress >= 0.5 {
            frame.eyeOpenness = blink
            if blink <= 0.05 {
                frame.eyes = .closed
            } else if blink < 0.7 {
                frame.eyes = .half
            }
        }

        frame.eyeOpenness = min(frame.eyeOpenness, Self.sleepyLids(hour: conditions.hour, state: state))
        if speaking {
            if frame.eyes == .open, speech.wideEyes(at: t) { frame.eyes = .surprised }
            let lift = speechFace.raisedBrows && frame.brows == .none ? speech.brow(at: t) : 0
            if lift > 0 { (frame.brows, frame.browMix) = (.focused, lift) }
        }

        // Mouth: her voice when it plays; otherwise a soft generated flap while talking, else the emotion's mouth.
        if let voice {
            frame.mouth = voice.mouth
            frame.mouthOpen = voice.open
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

        // Her head on her shoulders (grouped art): idle drift, the state's lean, her gaze, her voice.
        let pose = head.pose(at: t, state: state, gazeX: frame.gazeX, gazeY: frame.gazeY,
                             speech: voice.map(\.open) ?? (state == .talking ? frame.mouthOpen : nil),
                             line: inLine ? speech.head(at: t) : nil, care: conditions.care)
        frame.headRoll = pose.roll
        frame.headX = pose.x
        frame.headY = pose.y
        // Her head turns first with a move of her line, her shoulders follow; in a weight shift it comes last and stays level.
        let ahead = body.headWithBody, turns = min(HeadMotion.rollLimit, headTurnLimit)
        frame.headRoll = HeadMotion.soft(frame.headRoll + ahead.roll * turns / HeadMotion.rollLimit, turns)
        frame.headX = min(HeadMotion.xLimit, max(-HeadMotion.xLimit, frame.headX + ahead.x))
        if DayEnergy.isLate(hour: conditions.hour), BodyLife.fidgets(in: state) {   // a sleepy droop
            frame.headY = min(HeadMotion.yLimit, frame.headY + 0.8)
        }
        if let clip = speech.clipDue(at: t, ahead: BodyLife.settleTime), inLine { body.play(clip.name, length: clip.length, start: clip.start, at: t) }
        // Her own words: a nod on her yes, a small shake on her no (HeadWords). Her voice may lag its state by a frame.
        if inLine, let word = speech.headWordDue(at: t), turnsHead, !conditions.care { headLook.said(word, at: t) }
        if inLine, let move = speech.moveDue(at: t) {
            body.step(move, at: t)
            if turnsHead, speaking, !conditions.care {
                headLook.stress(side: move.roll < 0 ? -1 : 1, size: abs(move.roll), at: t)
            }
        }
        if t >= speech.plan?.end ?? -.infinity { body.endLine(at: t) }
        body.inLine = inLine && t < (speech.plan?.end ?? t)
        if let end = speech.plan?.end { body.lineEnd = end }
        frame.body = body.pose(at: t, state: state, breath: breathNow, headX: frame.headX, headRoll: frame.headRoll,
                               hour: conditions.hour, care: conditions.care)
        let lean = speech.leaning(at: t), own = 1 - (body.walking ? body.standing : 0)
        frame.body.leanIn += own * lean.leanIn
        frame.body.torsoRoll += own * lean.roll
        return frame
    }

    /// How often the player should redraw. Paused when still; 30 fps when lip-syncing or blinking matters, else 20.
    public static func frameInterval(state: PetState, speaking: Bool, conditions: AliveConditions) -> TimeInterval? {
        if conditions.luminanceReduced { return nil }
        // Reduce Motion and Low Power: her breath and blinks only, at 15 fps (a blink spans at least two frames).
        if conditions.reduceMotion || conditions.lowPower { return state == .sleeping && !speaking ? nil : 1.0 / 15 }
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
    public static let yLimit = 4.5
    /// How far her head comes up above rest: its moves with her voice go down.
    public static let upLimit = 1.0
    /// A nod: the head dips this far (hundredths of the face's width) and is back in `nodTime`.
    public static let nodDepth = 3.5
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
    let side: Double
    private var roll = Spring(omega: 5)
    private var x = Spring(omega: 4.5)
    private var y = Spring(omega: 7)
    private var last: TimeInterval?
    /// Just out of a calm still: ease from rest instead of snapping to the target.
    private var fromRest = false
    private var nodAt: TimeInterval = -.infinity
    private var nodDepth = 0.0
    /// Where her line had her head in the last frame: cut off, the springs take her back from there.
    private var said: (roll: Double, x: Double, y: Double) = (0, 0, 0)
    /// How fast it was moving, a second: the springs take that over too, so nothing stops dead.
    private var saidSpeed: (roll: Double, x: Double, y: Double) = (0, 0, 0)
    /// Where the roll spring is pulled: on its way to what the state wants, at most `fastestRoll` degrees a second.
    private var rollPull: Double?
    static let fastestRoll = 17.0
    private var slowVoice = 0.0
    private var fastVoice = 0.0
    private var voiced: TimeInterval = 0
    private var quiet: TimeInterval = 0
    /// The most her head turns, degrees (the art's head.max_turn_deg): the whole turn (listening tilt, sway, speech
    /// and nod together) is scaled by turnLimit / rollLimit, so it keeps its character and never passes this.
    public var turnLimit: Double = HeadMotion.rollLimit {
        didSet { turnLimit = min(Self.rollLimit, max(0, turnLimit.isFinite ? turnLimit : Self.rollLimit)) }
    }

    public static func == (a: HeadMotion, b: HeadMotion) -> Bool {
        a.seed == b.seed && a.roll == b.roll && a.x == b.x && a.y == b.y && a.last == b.last && a.said == b.said && a.rollPull == b.rollPull
            && a.fromRest == b.fromRest && a.nodAt == b.nodAt && a.nodDepth == b.nodDepth && a.slowVoice == b.slowVoice
            && a.fastVoice == b.fastVoice && a.voiced == b.voiced && a.quiet == b.quiet && a.turnLimit == b.turnLimit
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
        said = (0, 0, 0)
        saidSpeed = (0, 0, 0)
        rollPull = nil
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

    /// Never past `limit`, and slowing down on the way there: she does not run into it.
    static func soft(_ v: Double, _ limit: Double) -> Double {
        let free = 0.75 * limit, rest = limit - free
        guard abs(v) > free, rest > 0 else { return v }
        return (v < 0 ? -1 : 1) * (free + rest * tanh((abs(v) - free) / rest))
    }

    /// The head at `t`. `speech` is her voice's openness now (nil when she is not speaking). `line`: where her line has her
    /// head (DrawnSpeech), exactly on its words; then her voice's loudness, always a little behind it, moves nothing.
    /// `care`: a flagged turn: her voice moves nothing either, she only drifts.
    public mutating func pose(at t: TimeInterval, state: PetState, gazeX: Double, gazeY: Double,
                              speech: Double?, line: (roll: Double, x: Double, y: Double)? = nil, care: Bool = false) -> (roll: Double, x: Double, y: Double) {
        let dt = last.map { t - $0 } ?? -1
        last = t

        // Her voice: a slow and a quick envelope; their difference is emphasis (a stressed syllable).
        let open = care ? 0 : speech ?? 0
        if care { (slowVoice, fastVoice, voiced) = (0, 0, 0) }
        if dt > 0, dt < 1 {
            slowVoice += (open - slowVoice) * (1 - exp(-dt / 0.35))
            fastVoice += (open - fastVoice) * (1 - exp(-dt / 0.06))
            if open > 0.05 {
                voiced += dt
                quiet = 0
            } else {
                quiet += dt
                if voiced >= Self.sentenceVoiced, quiet >= Self.sentenceQuiet {
                    if line == nil { nod(at: t, depth: 0.45) }   // the sentence has ended: a small settling nod
                    voiced = 0
                }
                if quiet > 1.5 { voiced = 0 }
            }
        }
        let emphasis = line == nil ? max(0, fastVoice - slowVoice) : 0
        let loudness = line == nil ? slowVoice : 0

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
        tR += calmness * 2.2 * drift(t, 1) + 3.0 * loudness * drift(t, 4)
        tX += calmness * 0.7 * drift(t, 2) + 1.1 * gazeX
        tY += calmness * 0.45 * drift(t, 3) + 0.35 * gazeY + 1.8 * loudness + 4.0 * emphasis   // MOTION_SPEC: her head follows her voice

        if line == nil {
            roll.value += said.roll
            x.value += said.x
            y.value += said.y
            roll.velocity += saidSpeed.roll
            x.velocity += saidSpeed.x
            y.velocity += saidSpeed.y
            if said.roll != 0 { rollPull = roll.value }
        }
        if let line, dt > 0, dt < 1 {
            saidSpeed = ((line.roll - said.roll) / dt, (line.x - said.x) / dt, (line.y - said.y) / dt)
        } else {
            saidSpeed = (0, 0, 0)
        }
        said = line ?? (0, 0, 0)
        if fromRest {
            fromRest = false   // from rest: the springs start at zero and ease toward the target from the next frame
        } else if dt > 0, dt < 1 {
            let from = rollPull ?? roll.value, far = Self.fastestRoll * dt
            let pull = from + min(far, max(-far, tR - from))
            rollPull = pull
            roll.step(toward: pull, dt: dt)
            x.step(toward: tX, dt: dt)
            y.step(toward: tY, dt: dt)
        } else {
            // First frame, a long gap or the clock going back: nobody saw the way there.
            roll.snap(tR)
            rollPull = tR
            x.snap(tX)
            y.snap(tY)
        }
        let dip = Self.nodDepth * nodDepth * Self.nodShape((t - nodAt) / Self.nodTime)
        func clamp(_ v: Double, _ limit: Double) -> Double { min(limit, max(-limit, v)) }
        let turn = Self.soft((roll.value + 0.8 * dip * side + said.roll) * turnLimit / Self.rollLimit, turnLimit)
        return (turn, clamp(x.value + said.x, Self.xLimit), max(-Self.upLimit, clamp(y.value + dip + said.y, Self.yLimit)))
    }
}

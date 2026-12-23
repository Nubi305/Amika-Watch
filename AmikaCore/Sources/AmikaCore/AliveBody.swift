import Foundation

// Her full body, alive (docs/briefs/alive-body.md, step 1): a small skeleton, two-bone reach for the arms and legs,
// springs for the parts that lag and settle (twin tails, sleeves, skirt), and the life layer that moves it: breath,
// weight shifts, idle fidgets, a morning stretch, a sleepy late night, and turning to a touch. Plain values, an
// injected clock, seed and hour, so all of it is tested on Linux (AliveBodyTests). AliveDirector holds one
// BodyLife and puts its pose in each AliveFrame (`body`); her art's rig follows it (BodyRig.swift).
//
// Ideas taken (docs/research/ALIVE_BODY_2026-12.md, no code): Live2D Cubism's breath and physics pendulums for hair
// and cloth, motion groups for idles; VRM's look-at; Rive's state machines with blended transitions.

/// The skeleton's rest positions, in the body's design space (240 x 480, y down; her head's 100 x 100 space sits with
/// its neck pivot, (50, 86), on `neck`).
public enum BodySkeleton {
    public static let width = 240.0
    public static let height = 480.0
    /// Where her head's neck pivot sits (head space (50, 86)).
    public static let neck = VPoint(120, 126)
    /// The head's 100-unit space is placed at this offset (head point p is drawn at p + headOrigin).
    public static let headOrigin = VPoint(70, 40)
    public static let shoulderLeft = VPoint(86, 142)
    public static let shoulderRight = VPoint(154, 142)
    public static let waist = VPoint(120, 214)
    public static let hipLeft = VPoint(108, 252)
    public static let hipRight = VPoint(132, 252)
    public static let ankleLeft = VPoint(107, 438)
    public static let ankleRight = VPoint(133, 438)
    public static let upperArm = 54.0
    public static let forearm = 50.0
    public static let thigh = 94.0
    public static let shin = 94.0
}

/// How much of her a screen shows (the brief: the Watch head and shoulders, the iPhone three-quarter, the Mac all
/// of her). Her head is inside every one, whatever she does (AliveBodyTests).
public enum BodyFraming: String, Sendable, CaseIterable, Codable {
    case headAndShoulders, threeQuarter, full

    /// The part of the body's design space shown.
    public var view: VRect {
        switch self {
        case .headAndShoulders: VRect(x: 36, y: 20, width: 168, height: 168)
        case .threeQuarter: VRect(x: 6, y: 6, width: 228, height: 342)
        case .full: VRect(x: 0, y: 6, width: 240, height: 462)
        }
    }

    /// Width over height.
    public var aspect: Double { view.width / view.height }

    /// Whether her hands must be inside it (the bust does not show them).
    public var showsHands: Bool { self != .headAndShoulders }
}

/// Two-bone reach (an arm, a leg): where the middle joint goes so the end touches `target`, the first bone `a` long
/// and the second `b`. `bendSign` picks the side the joint bends to (+1: to the right of root -> target, on screen).
/// A target out of reach is met at full stretch along the line to it; one closer than |a - b| at full fold.
public enum TwoBone {
    public static func solve(root: VPoint, target: VPoint, a: Double, b: Double, bendSign: Double) -> (joint: VPoint, end: VPoint) {
        let toTarget = target - root
        var dist = toTarget.length
        let dir = dist > 1e-9 ? toTarget * (1 / dist) : VPoint(0, 1)
        dist = min(max(dist, abs(a - b) + 1e-6), a + b - 1e-6)
        // Law of cosines: the angle at the root between the line to the target and the first bone.
        let cosA = min(1, max(-1, (a * a + dist * dist - b * b) / (2 * a * dist)))
        let angle = acos(cosA) * (bendSign >= 0 ? 1 : -1)
        let (cs, sn) = (cos(angle), sin(angle))
        // Turn `dir` by `angle` (y down: a positive angle turns clockwise on screen, toward the right of the line).
        let boneDir = VPoint(dir.x * cs - dir.y * sn, dir.x * sn + dir.y * cs)
        let joint = root + boneDir * a
        let end = root + dir * dist
        return (joint, end)
    }
}

/// A damped spring on one number, stepped in fixed slices so it is the same at 15, 30 or 60 fps. `zeta` < 1 overshoots
/// and settles (cloth and hair); 1 settles without overshoot (her hands moving to a pose).
public struct BodySpring: Sendable, Equatable {
    public var value: Double
    public var velocity = 0.0
    public let omega: Double
    public let zeta: Double

    public init(_ value: Double = 0, omega: Double, zeta: Double) {
        self.value = value
        self.omega = omega
        self.zeta = zeta
    }

    public mutating func step(toward target: Double, dt: TimeInterval) {
        guard dt > 0 else { return }
        let steps = max(1, Int((dt * 120).rounded(.up)))
        let h = dt / Double(steps)
        for _ in 0..<steps {
            velocity += (omega * omega * (target - value) - 2 * zeta * omega * velocity) * h
            value += velocity * h
        }
    }

    public mutating func snap(_ v: Double) {
        value = v
        velocity = 0
    }
}

/// Her hand shapes (step 1 draws them; step 2's gestures choose them).
public enum HandShape: String, Sendable, CaseIterable, Codable {
    case relaxed, open, wave, point, heart, fist
}

/// What her arms are doing: each names where the hands go, relative to her body.
public enum ArmPose: String, Sendable, CaseIterable, Codable {
    /// Hanging at her sides.
    case rest
    /// Hands held together in front, at the sash.
    case clasp
    /// Her right hand (screen right) tucks at her twin tail.
    case hairTuck
    /// Both arms up over her head (the morning stretch).
    case stretch
    /// Her right hand raised beside her head (the state that shows a raised hand: she needs you).
    case raise

    /// The hand targets, in body space: (screen-left hand, screen-right hand).
    public var targets: (left: VPoint, right: VPoint) {
        switch self {
        case .rest: (VPoint(76, 248), VPoint(164, 248))
        case .clasp: (VPoint(113, 226), VPoint(127, 226))
        case .hairTuck: (VPoint(76, 248), VPoint(167, 110))
        case .stretch: (VPoint(106, 52), VPoint(134, 52))
        case .raise: (VPoint(76, 248), VPoint(178, 94))
        }
    }

    public var hands: (left: HandShape, right: HandShape) {
        switch self {
        case .rest, .clasp: (.relaxed, .relaxed)
        case .hairTuck: (.relaxed, .relaxed)
        case .stretch: (.open, .open)
        case .raise: (.relaxed, .open)
        }
    }
}

/// The idle moves she makes now and then (Live2D's idle motion group, in our words).
public enum BodyFidget: String, Sendable, CaseIterable, Codable {
    case hairTuck, clasp, lookAround, stretch, handRub

    /// The occasional variants (MOTION_SPEC: quirks, never the base idle): one every 1-4 minutes, none twice in 5.
    public static let variants: [BodyFidget] = [.hairTuck, .lookAround, .handRub]

    /// How long it lasts, seconds (the arms ease there and back inside it).
    public var duration: TimeInterval {
        switch self {
        case .hairTuck: 2.6
        case .clasp: 5
        case .lookAround: 2.8
        case .stretch: 3.4
        case .handRub: 3.2
        }
    }

    public var arms: ArmPose {
        switch self {
        case .hairTuck: .hairTuck
        case .clasp: .clasp
        case .lookAround: .rest
        case .stretch: .stretch
        case .handRub: .clasp
        }
    }
}

/// How awake she is at an hour of the day (0...24, local time, injected: tests never read the clock).
public enum DayEnergy {
    /// 1 = fully awake; lower late at night.
    public static func of(hour: Double?) -> Double {
        guard let h = hour.map({ $0.truncatingRemainder(dividingBy: 24) }) else { return 1 }
        switch h {
        case ..<5: return 0.55
        case 5..<6: return 0.7
        case 20..<23: return 0.82
        case 23...: return 0.6
        default: return 1
        }
    }

    /// Morning: she stretches once soon after she appears.
    public static func isMorning(hour: Double?) -> Bool {
        guard let h = hour else { return false }
        return h >= 6 && h < 10
    }

    /// Late night: sleepy (heavier lids, a slower breath).
    public static func isLate(hour: Double?) -> Bool { of(hour: hour) < 0.7 }
}

/// One instant of her body, for her art's rig (BodyRig.swift).
public struct BodyPose: Sendable, Equatable {
    /// Hip shift sideways (body units, x right): where her weight is.
    public var hipX: Double
    /// The relaxed leg's hip drops this much (body units); its knee bends.
    public var hipDrop: Double
    /// -1: weight on the screen-left leg, 1: on the right, 0: both.
    public var weight: Double
    /// Her upper body's lean about the waist, degrees, clockwise on screen.
    public var torsoRoll: Double
    /// Breath, 0...1 (chest and shoulders rise with it).
    public var breath: Double
    /// Leaning in toward the person (0...1): while they speak.
    public var leanIn: Double
    /// Hand targets in body space, and their shapes.
    public var handLeft: VPoint
    public var handRight: VPoint
    public var handShapeLeft: HandShape
    public var handShapeRight: HandShape
    /// Secondary motion, degrees: the twin tails, each sleeve, the skirt. 0 = hanging straight.
    public var hairSwing: Double
    public var sleeveSwingLeft: Double
    public var sleeveSwingRight: Double
    public var skirtSwing: Double
    /// What she is doing now (tests and VoiceOver; nil: nothing in particular).
    public var fidget: BodyFidget?
    /// The whole-figure clip she is playing (BodyClip.swift), if any.
    public var clip: ClipNow? = nil

    public init(hipX: Double = 0, hipDrop: Double = 0, weight: Double = 0, torsoRoll: Double = 0, breath: Double = 0,
                leanIn: Double = 0, arms: ArmPose = .rest, hairSwing: Double = 0, sleeveSwingLeft: Double = 0,
                sleeveSwingRight: Double = 0, skirtSwing: Double = 0, fidget: BodyFidget? = nil) {
        self.hipX = hipX
        self.hipDrop = hipDrop
        self.weight = weight
        self.torsoRoll = torsoRoll
        self.breath = breath
        self.leanIn = leanIn
        let t = arms.targets
        handLeft = t.left
        handRight = t.right
        handShapeLeft = arms.hands.left
        handShapeRight = arms.hands.right
        self.hairSwing = hairSwing
        self.sleeveSwingLeft = sleeveSwingLeft
        self.sleeveSwingRight = sleeveSwingRight
        self.skirtSwing = skirtSwing
        self.fidget = fidget
    }

    /// Standing at rest, arms down: the calm still.
    public static let rest = BodyPose()

    /// The calm still of a state: at rest, with the raised hand where the state shows one.
    public static func still(_ state: PetState) -> BodyPose {
        PetLook.of(state).extra == .raisedHand ? BodyPose(arms: .raise) : .rest
    }
}

/// The body's life layer: one per face (AliveDirector holds it). Everything is seeded and driven by `t`.
public struct BodyLife: Sendable, Equatable {
    /// Contrapposto (docs/research/POSE_RULES.md) at MOTION_SPEC's pace: her weight moves to the other leg every
    /// 20-60 s (never longer, even sleepy, and never twice within `weightGapMin`), easing over about two seconds after
    /// an anticipation (`anticipation`: she first presses onto the leg she is leaving, to unweight the other foot),
    /// never in perfect symmetry: never back to both feet, each time a different share (`weightShare`). The hip rises
    /// on the weight leg (the relaxed hip drops and its knee bends) and her shoulders tilt the other way. Between
    /// shifts her hips and torso sway on noise (`swayNoise`), so she is never fully still.
    public static let weightEvery: ClosedRange<Double> = 20...60
    public static let weightGapMin: TimeInterval = 15
    public static let weightShare: ClosedRange<Double> = 0.55...1
    /// The anticipation: this long, this much further onto the leg she leaves.
    public static let anticipation: TimeInterval = 0.5
    public static let anticipationShare = 0.3
    /// A variant (hair tuck, look around, hand rub) every 1-4 minutes; the same one never twice within `variantRepeat`.
    public static let fidgetEvery: ClosedRange<Double> = 60...240
    public static let variantRepeat: TimeInterval = 300
    /// Hip sway (body units) and torso sway (degrees) from noise between weight shifts.
    public static let hipSway = 0.9
    public static let torsoSway = 0.45
    /// The morning stretch starts this long after she first appears.
    public static let stretchDelay: TimeInterval = 1.5
    /// A touch holds her attention this long.
    public static let attentionTime: TimeInterval = 2.5
    /// The most her hips shift and the relaxed hip drops (body units), and her shoulders tilt the other way (degrees:
    /// the shoulder over the weight leg drops).
    public static let hipShift = 4.0
    public static let hipDropMax = 3.0
    public static let torsoLean = 1.6

    private var random: AliveRandom
    private var nextWeightAt: TimeInterval
    private var weightTarget = 0.0
    private var lastShiftAt: TimeInterval = -.infinity
    private var anticipating: (until: TimeInterval, target: Double)?
    private var variantAt: [BodyFidget: TimeInterval] = [:]
    private let swaySeed: UInt64
    private var nextFidgetAt: TimeInterval
    private var fidget: BodyFidget?
    private var fidgetAt: TimeInterval = -.infinity
    private var stretched = false
    // Clips (BodyClip.swift): their own random stream, so adding them left the weight and fidget draws alone.
    private var clipRandom: AliveRandom
    private var clip: BodyClipName?
    private var clipAt: TimeInterval = -.infinity
    private var clipLength: TimeInterval = 0
    private var nextClipAllowed: TimeInterval
    private var cued: (cue: BodyCue, at: TimeInterval)?
    /// She says a line now (DrawnSpeech): only a clip that suits talking may start.
    var inLine = false
    /// When her last line ended, or will.
    var lineEnd: TimeInterval = -.infinity
    private var lastPlayed: (name: BodyClipName, end: TimeInterval)?
    private var idleRandom: AliveRandom
    private var nextIdleClipAt: TimeInterval?
    private var idleClipAt: [BodyClipName: TimeInterval] = [:]
    private var lastState: PetState?
    private var thinkingSince: TimeInterval?
    /// The clips the pack draws and how long each plays (AliveManifest.clipLengths); empty: none.
    public var clipLengths: [BodyClipName: TimeInterval] = [:]
    /// She is walking (Home's wander on the iPhone, HomeWander): the pack's `walk` clip loops while she does. Without
    /// one the pack's idle body steps, or her picture glides.
    public var walking = false
    private var started: TimeInterval?
    private var last: TimeInterval?
    private var attention: (x: Double, y: Double, at: TimeInterval)?

    private var weight = BodySpring(omega: 3.0, zeta: 1)
    private var handLX = BodySpring(ArmPose.rest.targets.left.x, omega: 6, zeta: 1)
    private var handLY = BodySpring(ArmPose.rest.targets.left.y, omega: 6, zeta: 1)
    private var handRX = BodySpring(ArmPose.rest.targets.right.x, omega: 6, zeta: 1)
    private var handRY = BodySpring(ArmPose.rest.targets.right.y, omega: 6, zeta: 1)
    private var lean = BodySpring(omega: 4, zeta: 1)
    // Secondary motion: underdamped pendulums driven by how fast their anchor moves (they trail it, then settle).
    private var hair = BodySpring(omega: 7, zeta: 0.28)
    private var sleeveL = BodySpring(omega: 6, zeta: 0.3)
    private var sleeveR = BodySpring(omega: 6, zeta: 0.3)
    private var skirt = BodySpring(omega: 5.5, zeta: 0.32)
    private var lastHeadX: Double?
    private var lastHipX: Double?
    private var lastHandLX: Double?
    private var lastHandRX: Double?

    public init(seed: UInt64, start: TimeInterval) {
        random = AliveRandom(seed: seed ^ 0xB0D7)
        clipRandom = AliveRandom(seed: seed ^ 0x6E57)
        idleRandom = AliveRandom(seed: seed ^ 0x1D1E)
        swaySeed = seed ^ 0x51A7
        nextWeightAt = start + 2
        nextFidgetAt = start + random.uniform(30...90)
        nextClipAllowed = start
    }

    public static func == (a: BodyLife, b: BodyLife) -> Bool {
        a.random == b.random && a.nextWeightAt == b.nextWeightAt && a.nextFidgetAt == b.nextFidgetAt
            && a.fidget == b.fidget && a.fidgetAt == b.fidgetAt && a.last == b.last && a.weight == b.weight
            && a.hair == b.hair && a.skirt == b.skirt && a.attention?.at == b.attention?.at
            && a.clipRandom == b.clipRandom && a.clip == b.clip && a.clipAt == b.clipAt && a.cued?.at == b.cued?.at
            && a.clipLengths == b.clipLengths && a.idleRandom == b.idleRandom && a.nextIdleClipAt == b.nextIdleClipAt
    }

    /// Back to rest at once (a calm still); the next frame eases from there.
    public mutating func rest(_ state: PetState) {
        let still = BodyPose.still(state)
        weight.snap(0)
        weightTarget = 0
        anticipating = nil
        handLX.snap(still.handLeft.x); handLY.snap(still.handLeft.y)
        handRX.snap(still.handRight.x); handRY.snap(still.handRight.y)
        lean.snap(0)
        for k in [\BodyLife.hair, \BodyLife.sleeveL, \BodyLife.sleeveR, \BodyLife.skirt] { self[keyPath: k].snap(0) }
        fidget = nil
        clip = nil
        cued = nil
        nextIdleClipAt = nil
        thinkingSince = nil
        last = nil
        lastHeadX = nil; lastHipX = nil; lastHandLX = nil; lastHandRX = nil
    }

    /// A touch at (x, y), each -1...1 across her frame (x right, y down): she looks there for a moment.
    public mutating func attend(x: Double, y: Double, at t: TimeInterval) {
        attention = (min(1, max(-1, x)), min(1, max(-1, y)), t)
        cue(.touched, at: t)
    }

    /// The cursor at (x, y), each -1...1 across her frame (desk life's look): her eyes and head go there for a moment,
    /// like a touch, but no gesture answers it.
    public mutating func look(x: Double, y: Double, at t: TimeInterval) {
        attention = (min(1, max(-1, x)), min(1, max(-1, y)), t)
    }

    /// Something a gesture can answer (BodyCue): she plays a clip for it soon, if the pack has one, none is playing
    /// and the last started 9–16 s ago or more. A cue not taken within `cueWait` is dropped.
    public mutating func cue(_ cue: BodyCue, at t: TimeInterval) {
        cued = (cue, t)
    }

    /// A clip of her talking (DrawnSpeech), begun at `start` so its stroke lands on a word. Not while another plays or she
    /// walks. A cue's own clip keeps its pace (`clipEvery`) and leaves her a rest after this one.
    mutating func play(_ name: BodyClipName, length: TimeInterval, start: TimeInterval, at t: TimeInterval) {
        guard !walking, clipNow(at: t) == nil, length > 0 else { return }
        // A cue's clip came in between: she has her rest after it too, and not the same move again.
        if let l = lastPlayed, l.name == name || start < l.end + DrawnSpeech.rest.lowerBound - 1e-6 { return }
        clip = name
        clipAt = start
        clipLength = length
        nextClipAllowed = max(nextClipAllowed, start + length + DrawnSpeech.rest.lowerBound)
        nextWeightAt = max(nextWeightAt, start + length)
        fidget = nil
    }

    /// The clip she played last, and when it was over (nil: none yet).
    var lastClip: (name: BodyClipName, end: TimeInterval)? { lastPlayed }

    /// Where a recent touch draws her gaze, or nil (no touch, or it is over).
    public func attentionGaze(at t: TimeInterval) -> (x: Double, y: Double)? {
        guard let a = attention, t >= a.at, t - a.at < Self.attentionTime else { return nil }
        return (a.x, a.y)
    }

    /// The fidget she is in at `t` and how far through it (0...1), else nil.
    public func fidgetNow(at t: TimeInterval) -> (fidget: BodyFidget, progress: Double)? {
        guard let f = fidget, t >= fidgetAt, t < fidgetAt + f.duration else { return nil }
        return (f, (t - fidgetAt) / f.duration)
    }

    /// The clip she is playing at `t`, else nil.
    public func clipNow(at t: TimeInterval) -> ClipNow? {
        guard let c = clip, t >= clipAt, t < clipAt + clipLength else { return nil }
        return ClipNow(name: c, elapsed: t - clipAt)
    }

    /// At most one clip in this many seconds (start to start), and a cue waits this long for one. It was 20–40: after
    /// a wave she had no hand for the next three things she felt (2026-12-22).
    public static let clipEvery: ClosedRange<Double> = 9...16
    public static let cueWait: TimeInterval = 3
    /// A cue whose clips are all for when she is quiet waits this long for her line to end.
    static let quietCueWait: TimeInterval = 12
    /// In a talk with her, the move she made last is not cued again this soon after it ended. (Your touch always may.)
    static let sameClipAfter: TimeInterval = 60
    /// With nobody asking anything of her she settles as someone waiting does (D-27826: the reason of these moves):
    /// tucks her hair, joins her hands, rests one on her hip. The first soon after she is alone with herself, then
    /// one every 25–50 s (rarer when sleepy), the same one never twice within `idleClipRepeat`. A pack in one
    /// picture shows none of the rig's fidgets, so without these its idle was a breath and a blink.
    public static let idleClips: [BodyClipName] = [.hair, .clasped, .hips]
    public static let idleClipFirst: ClosedRange<Double> = 10...18
    public static let idleClipEvery: ClosedRange<Double> = 25...50
    public static let idleClipRepeat: TimeInterval = 80
    /// A cue may follow a settling gesture this soon after it ends: she still answers a greeting or a touch.
    public static let idleClipRest: TimeInterval = 2

    /// Thinking brings her hand to her chin only once she has thought this long (a turn's crisis verdict is in by
    /// then; a care turn plays nothing).
    public static let thinkingCueAfter: TimeInterval = 1.5

    /// A weight shift that a move rides on (POSE_RULES.md: every gesture rides a weight shift): to `side` (else the
    /// other leg), held until the move ends. A clip holds the weight where it is instead (it starts and ends on the
    /// idle body as it was).
    private mutating func ride(side: Double?, at start: TimeInterval, until end: TimeInterval) {
        guard start - lastShiftAt >= Self.weightGapMin else { return }   // a shift just happened: the move rides it
        let s = side ?? (weightTarget == 0 ? (random.unit() < 0.5 ? -1 : 1) : -(weightTarget < 0 ? -1.0 : 1.0))
        shift(to: s * random.uniform(Self.weightShare), at: start)
        nextWeightAt = max(nextWeightAt, end + Self.weightGapMin)
    }

    /// A weight shift to `target` starting at `t`: from one leg to the other it first presses onto the leg it leaves.
    private mutating func shift(to target: Double, at t: TimeInterval) {
        if weightTarget != 0, (weightTarget < 0) != (target < 0) {
            let old = weightTarget < 0 ? -1.0 : 1.0
            anticipating = (t + Self.anticipation, weightTarget + old * Self.anticipationShare)
        }
        weightTarget = target
        lastShiftAt = t
    }

    /// When the last weight shift started (tests).
    public var lastWeightShift: TimeInterval { lastShiftAt }

    /// Fidgets suit only the quiet states: she does not tuck her hair while you speak or while she answers.
    static func fidgets(in state: PetState) -> Bool {
        switch state {
        case .idle, .happy, .waitingForYou: true
        default: false
        }
    }

    /// The pose at `t`. `breath` is the face's breath (0...1); `headX` her head's shift (hundredths of the face's
    /// width), which swings her twin tails; `hour` the local hour (nil: no time-of-day behaviour).
    /// `care`: a flagged turn, where she is still and soft (no fidget, stretch or weight shift; she only breathes).
    public mutating func pose(at t: TimeInterval, state: PetState, breath: Double, headX: Double, headRoll: Double,
                              hour: Double?, care: Bool = false) -> BodyPose {
        if started == nil { started = t }
        let dt = last.map { t - $0 } ?? -1
        last = t
        let energy = DayEnergy.of(hour: hour)
        let quiet = Self.fidgets(in: state) && !care

        // Long unseen (an app suspended for hours): plan from now rather than replaying every missed move.
        if t - nextWeightAt > BlinkSchedule.catchUp { nextWeightAt = t }
        if t - nextFidgetAt > BlinkSchedule.catchUp { nextFidgetAt = t + 2 }

        // Weight shifts (contrapposto): to the other leg every 20-60 s, a little rarer when sleepy (never past 60 s).
        while t >= nextWeightAt {
            let side: Double = weightTarget == 0 ? (random.unit() < 0.5 ? -1 : 1) : -(weightTarget < 0 ? -1.0 : 1.0)
            if lastShiftAt.isFinite, nextWeightAt - lastShiftAt < Self.weightGapMin {
                nextWeightAt = lastShiftAt + Self.weightGapMin
                continue
            }
            let first = weightTarget == 0
            shift(to: side * random.uniform(Self.weightShare), at: nextWeightAt)
            if first { anticipating = nil }
            nextWeightAt += min(Self.weightEvery.upperBound, random.uniform(Self.weightEvery) / energy)
        }

        // The morning stretch, once, soon after she appears; then the idle fidgets.
        if quiet, !stretched, DayEnergy.isMorning(hour: hour), let s = started, t - s >= Self.stretchDelay,
           fidgetNow(at: t) == nil {
            stretched = true
            fidget = .stretch
            fidgetAt = t
            nextFidgetAt = t + BodyFidget.stretch.duration + random.uniform(Self.fidgetEvery)
        }
        while t >= nextFidgetAt {
            let at = nextFidgetAt
            let pool = DayPose.fidgets(hour: hour).filter {  // her day (DayPose)
                at - (variantAt[$0] ?? -.infinity) >= Self.variantRepeat }
            if quiet, clipNow(at: at) == nil, !pool.isEmpty {
                let f = pool[min(pool.count - 1, Int(random.unit() * Double(pool.count)))]
                fidget = f
                fidgetAt = at
                variantAt[f] = at
                if f.arms != .rest { ride(side: nil, at: fidgetAt, until: fidgetAt + f.duration) }
            }
            nextFidgetAt += random.uniform(Self.fidgetEvery)
        }
        var current = fidgetNow(at: t)
        if !quiet, current != nil { current = nil; fidget = nil }   // a turn starts: the fidget gives way

        // Clips (BodyClip.swift): a cue (a greeting, a touch, thanks, thinking...) plays one the pack draws, at most
        // one every 20–40 s, none in a care turn. Thinking is a cue of its own as she starts it.
        if state == .thinking {
            if thinkingSince == nil { thinkingSince = lastState == nil ? -.infinity : t }
            if let since = thinkingSince, since.isFinite, t - since >= Self.thinkingCueAfter {
                cue(.thinking, at: t)
                thinkingSince = .infinity   // once a thought
            }
        } else {
            thinkingSince = nil
        }
        lastState = state
        if clipNow(at: t) == nil { clip = nil }
        // Walking: the walk clip loops, whole lengths at a time, and no cue cuts in while she walks.
        if walking, !care, let length = clipLengths[.walk], length > 0 {
            if clip != .walk {
                clip = .walk
                clipAt = t
                fidget = nil
                current = nil
            }
            if t - clipAt >= length { clipAt += ((t - clipAt) / length).rounded(.down) * length }
            clipLength = length
            nextWeightAt = max(nextWeightAt, t + 0.5)
        } else if clip == .walk {
            clip = nil
        }
        if let c = cued {
            let drawn = c.cue.clips.filter { clipLengths[$0] != nil }
            let quietOnly = !drawn.isEmpty && !drawn.contains(where: \.playsWhileTalking)
            if care || t - c.at > (quietOnly ? Self.quietCueWait : Self.cueWait) || t < c.at { cued = nil }
        }
        if let c = cued, clip == nil, t >= nextClipAllowed,
           !inLine || c.cue.clips.contains(where: { clipLengths[$0] != nil && $0.playsWhileTalking }) {
            let again = lastPlayed.flatMap { c.cue != .touched && t - lineEnd < Self.sameClipAfter && t - $0.end < Self.sameClipAfter ? $0.name : nil }
            let choices = c.cue.clips.filter { clipLengths[$0] != nil && $0 != again && (!inLine || $0.playsWhileTalking) }
            if !choices.isEmpty {
                let name = choices[min(choices.count - 1, Int(clipRandom.unit() * Double(choices.count)))]
                clip = name
                clipAt = t
                clipLength = clipLengths[name] ?? 0
                nextClipAllowed = t + clipRandom.uniform(Self.clipEvery)
                nextWeightAt = max(nextWeightAt, t + clipLength)
                fidget = nil
                current = nil
            }
            cued = nil
        }
        // Nothing asked of her: she settles (idleClips).
        if quiet, !walking {
            // Long unseen: the first moments back are the greeting's, not a settling gesture left over from before.
            if let at = nextIdleClipAt, t - at > BlinkSchedule.catchUp { nextIdleClipAt = nil }
            if nextIdleClipAt == nil { nextIdleClipAt = t + idleRandom.uniform(Self.idleClipFirst) / energy }
            if let at = nextIdleClipAt, t >= at, clip == nil {
                let pool = Self.idleClips.filter {
                    clipLengths[$0] != nil && t - (idleClipAt[$0] ?? -.infinity) >= Self.idleClipRepeat }
                if !pool.isEmpty, t >= nextClipAllowed {
                    let name = pool[min(pool.count - 1, Int(idleRandom.unit() * Double(pool.count)))]
                    clip = name
                    clipAt = t
                    clipLength = clipLengths[name] ?? 0
                    idleClipAt[name] = t
                    nextClipAllowed = t + clipLength + Self.idleClipRest
                    nextWeightAt = max(nextWeightAt, t + clipLength)
                    fidget = nil
                    current = nil
                }
                nextIdleClipAt = t + idleRandom.uniform(Self.idleClipEvery) / energy
            }
        } else {
            nextIdleClipAt = nil
        }
        if care { clip = nil }
        let playing = clipNow(at: t)
        if playing != nil, let c = clip { lastPlayed = (c, clipAt + clipLength) }

        // Where the hands go: the state's pose (a raised hand), else the fidget's, eased in and out at its ends.
        let base = BodyPose.still(state)
        var targetL = base.handLeft, targetR = base.handRight
        var shapeL = base.handShapeLeft, shapeR = base.handShapeRight
        if let now = current, now.fidget.arms != .rest, PetLook.of(state).extra != .raisedHand {
            let (f, p) = (now.fidget, now.progress)
            let k = min(1, min(p / 0.2, (1 - p) / 0.2))   // there in the first fifth, back in the last
            let pose = f.arms.targets
            targetL = base.handLeft.mix(pose.left, k)
            targetR = base.handRight.mix(pose.right, k)
            if k > 0.5 { (shapeL, shapeR) = f.arms.hands }
            if f == .handRub {   // her hands rub together, about three times a second, in the middle of it
                let rub = 3 * k * sin(2 * .pi * 3 * (t - fidgetAt))
                targetL.x += rub
                targetR.x -= rub
            }
        }
        if care {
            weightTarget = 0
            attention = nil
        }

        // Leaning in while the person speaks.
        let leanTarget = (state == .listening || state == .listeningForWakeWord) ? 1.0 : 0
        if let a = anticipating, t >= a.until { anticipating = nil }
        let weightGoal = anticipating?.target ?? weightTarget
        if dt > 0, dt < 1 {
            weight.step(toward: weightGoal, dt: dt)
            handLX.step(toward: targetL.x, dt: dt); handLY.step(toward: targetL.y, dt: dt)
            handRX.step(toward: targetR.x, dt: dt); handRY.step(toward: targetR.y, dt: dt)
            lean.step(toward: leanTarget, dt: dt)
        } else {
            weight.snap(weightTarget)
            anticipating = nil
            handLX.snap(targetL.x); handLY.snap(targetL.y)
            handRX.snap(targetR.x); handRY.snap(targetR.y)
            lean.snap(leanTarget)
        }

        let w = weight.value
        let swayOn = care ? 0.0 : 1.0   // a care turn: still and soft, she only breathes
        let hipX = Self.hipShift * w + swayOn * Self.hipSway * AliveDirector.swayNoise(t, seed: swaySeed)
        // Secondary motion: each pendulum is pushed by its anchor's speed (it trails), gravity pulls it back to 0.
        let headAnchor = headX * 1.0 + headRoll * 0.9 + hipX * 0.7
        swing(&hair, anchor: headAnchor, last: &lastHeadX, dt: dt, gain: 2.2, limit: 14)
        swing(&skirt, anchor: hipX, last: &lastHipX, dt: dt, gain: 2.6, limit: 10)
        swing(&sleeveL, anchor: handLX.value, last: &lastHandLX, dt: dt, gain: 0.55, limit: 18)
        swing(&sleeveR, anchor: handRX.value, last: &lastHandRX, dt: dt, gain: 0.55, limit: 18)

        let torso = Self.torsoLean * w + swayOn * Self.torsoSway * AliveDirector.swayNoise(t, seed: swaySeed ^ 0x7070)
        var pose = BodyPose(hipX: hipX, hipDrop: Self.hipDropMax * abs(w), weight: w, torsoRoll: torso,
                            breath: breath, leanIn: lean.value, hairSwing: hair.value, sleeveSwingLeft: sleeveL.value,
                            sleeveSwingRight: sleeveR.value, skirtSwing: skirt.value, fidget: current?.fidget)
        pose.handLeft = VPoint(handLX.value, handLY.value)
        pose.handRight = VPoint(handRX.value, handRY.value)
        pose.handShapeLeft = shapeL
        pose.handShapeRight = shapeR
        pose.clip = playing
        return pose
    }

    /// Where a look-around fidget turns her eyes at `t` (to one side, then the other), else nil.
    public func lookAroundGaze(at t: TimeInterval) -> (x: Double, y: Double)? {
        guard let now = fidgetNow(at: t), now.fidget == .lookAround else { return nil }
        let p = now.progress
        let side = (fidgetAt * 7).truncatingRemainder(dividingBy: 2) < 1 ? -1.0 : 1
        return (side * 0.75 * sin(2 * .pi * p), -0.1 * sin(.pi * p))
    }

    private func swing(_ spring: inout BodySpring, anchor: Double, last: inout Double?, dt: TimeInterval, gain: Double,
                       limit: Double) {
        defer { last = anchor }
        guard let prev = last, dt > 0, dt < 1 else { spring.snap(0); return }
        let speed = (anchor - prev) / dt
        // The pendulum leans against the motion (it trails), so a step one way swings it the other, then it settles.
        spring.step(toward: min(limit, max(-limit, -gain * speed)), dt: dt)
        spring.value = min(limit, max(-limit, spring.value))
    }
}

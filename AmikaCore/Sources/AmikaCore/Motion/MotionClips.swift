import Foundation

// Her base idles, rare variants and gestures (docs/briefs/live-3d.md step 2). Until the retargeted motion-capture
// clips exist (step 5, art/MOTION_SOURCES.md), each is a pose written here as a function of time; a clip read from
// a .vrma file will take the same place behind the same names.

/// A whole-body pose over time. Base idles set every arm and leg bone; the layers add on top.
public struct MotionClip: Sendable, Equatable {
    public let name: String
    /// How long one play lasts, seconds (a variant or a gesture); base idles loop until the schedule moves on.
    public let length: TimeInterval
    /// For a gesture: when, from its start, its stroke lands (the word it goes with).
    public let stroke: TimeInterval
    let kind: Kind

    enum Kind: Sendable, Equatable {
        case rest, handsFront, handOnHip, lookAround, hairTouch, stretch, handRub, shoulderRoll
        case wave, shrug, openPalms, nod, handUp, index, side, giggle, laugh
    }

    /// The pose `t` seconds into the clip (bones the clip leaves alone stay zero).
    public func pose(at t: TimeInterval) -> MotionPose {
        MotionClip.poseFor(kind, t)
    }

    /// The bones a variant or a gesture takes over from the base idle while it plays (the rest are added).
    var owns: Set<MotionBone> {
        switch kind {
        case .rest, .handsFront, .handOnHip: Set(MotionBone.allCases)
        case .lookAround, .shoulderRoll, .nod: []
        case .hairTouch: [.rightShoulder, .rightUpperArm, .rightLowerArm, .rightHand]
        case .stretch, .handRub, .shrug, .openPalms, .giggle, .laugh:
            [.leftShoulder, .leftUpperArm, .leftLowerArm, .leftHand, .rightShoulder, .rightUpperArm, .rightLowerArm, .rightHand]
        case .wave, .handUp, .index, .side: [.rightShoulder, .rightUpperArm, .rightLowerArm, .rightHand]
        }
    }
}

extension MotionClip {
    // Base idles: she stands in one, crossfading to another, never the same one twice in a row.
    public static let rest = MotionClip(name: "rest", length: 0, stroke: 0, kind: .rest)
    public static let handsFront = MotionClip(name: "handsFront", length: 0, stroke: 0, kind: .handsFront)
    public static let handOnHip = MotionClip(name: "handOnHip", length: 0, stroke: 0, kind: .handOnHip)
    public static let baseIdles: [MotionClip] = [rest, handsFront, handOnHip]

    // Rare variants (MOTION_SPEC "Variants"): every 1-4 minutes, never the same one within 5 minutes.
    public static let lookAround = MotionClip(name: "lookAround", length: 4.5, stroke: 0, kind: .lookAround)
    public static let hairTouch = MotionClip(name: "hairTouch", length: 3.6, stroke: 1.1, kind: .hairTouch)
    public static let stretch = MotionClip(name: "stretch", length: 4.2, stroke: 0, kind: .stretch)
    public static let handRub = MotionClip(name: "handRub", length: 3.4, stroke: 0, kind: .handRub)
    public static let shoulderRoll = MotionClip(name: "shoulderRoll", length: 2.6, stroke: 0, kind: .shoulderRoll)
    public static let variants: [MotionClip] = [lookAround, hairTouch, stretch, handRub, shoulderRoll]

    // Gestures, chosen by rule from her reply's intent (MotionGesture); the stroke is the moment that meets the word.
    public static let wave = MotionClip(name: "wave", length: 2.6, stroke: 0.75, kind: .wave)
    public static let shrug = MotionClip(name: "shrug", length: 1.9, stroke: 0.75, kind: .shrug)
    public static let openPalms = MotionClip(name: "openPalms", length: 2.2, stroke: 0.75, kind: .openPalms)
    public static let nod = MotionClip(name: "nod", length: 1.4, stroke: 0.75, kind: .nod)
    // From her mind's tags (GestureTags).
    public static let handUp = MotionClip(name: "handUp", length: 2.2, stroke: 0.75, kind: .handUp)
    public static let index = MotionClip(name: "index", length: 2.0, stroke: 0.75, kind: .index)
    public static let side = MotionClip(name: "side", length: 2.2, stroke: 0.75, kind: .side)

    /// A small laugh: her shoulders, and her fingers before her mouth, the nose free. And the big one, a hand to her
    /// chest and the other across her belly.
    public static let giggle = MotionClip(name: "giggle", length: 2.5, stroke: 0.6, kind: .giggle)
    public static let laugh = MotionClip(name: "laugh", length: 3.0, stroke: 0.6, kind: .laugh)

    static let armBones: Set<MotionBone> = [.leftShoulder, .leftUpperArm, .leftLowerArm, .leftHand,
                                            .rightShoulder, .rightUpperArm, .rightLowerArm, .rightHand]

    /// Arms at her sides, relaxed: the pose every base idle is built from. The upper arms hang about 12° out from
    /// straight down and turned so the palms face the thighs, the elbows bent about 15°, the shoulders down. The arm
    /// angles in this file were solved on the VRoid sample for where the elbow and wrist land (springcheck's motion
    /// tests): here the wrist hangs beside the thigh, 4 cm in front of the hip line.
    static let armsDown: MotionPose = {
        var p = MotionPose()
        p[.leftShoulder] = BoneAngles(roll: -3)
        p[.rightShoulder] = BoneAngles(roll: 3)
        p[.leftUpperArm] = BoneAngles(pitch: 3, yaw: -22, roll: -78)
        p[.rightUpperArm] = BoneAngles(pitch: 3, yaw: 22, roll: 78)
        p[.leftLowerArm] = BoneAngles(yaw: -15)
        p[.rightLowerArm] = BoneAngles(yaw: 15)
        p[.leftHand] = BoneAngles(roll: -6)
        p[.rightHand] = BoneAngles(roll: 6)
        p.leftFingers = .relaxed
        p.rightFingers = .relaxed
        return p
    }()

    private static let clasped = ArmShape.clasp.over(armsDown, right: 1, left: 1, body: 0)
    private static let rubbed = ArmShape.rub.over(armsDown, right: 1, left: 1, body: 0)

    /// Laughing shakes her in a few bursts, each smaller than the one before.
    private static func chuckle(_ t: TimeInterval, from: TimeInterval, to: TimeInterval) -> Double {
        guard t > from, t < to else { return 0 }
        let u = (t - from) / (to - from)
        return sin(2 * Double.pi * 4.6 * (t - from)) * motionBump(0.5 * u + 0.25) * (1 - 0.6 * u) * min(1, u * 6) * min(1, (1 - u) * 5)
    }

    static func poseFor(_ kind: Kind, _ t: TimeInterval) -> MotionPose {
        var p = armsDown
        switch kind {
        case .rest:
            break
        case .handsFront:
            // One hand over the back of the other in front of her belly.
            p = clasped
            p[.spine] = BoneAngles(pitch: 1)
        case .handOnHip:
            // Her left hand at her hip, the elbow out to the side and back (the wrist at the hip's side, level with
            // the top of the pelvis).
            p[.leftUpperArm] = BoneAngles(pitch: 41, yaw: -41.5, roll: -80)
            p[.leftLowerArm] = BoneAngles(yaw: -74.5)
            p[.leftHand] = BoneAngles(pitch: 10, roll: -20)
            p[.spine] = BoneAngles(roll: -1)
            p.leftFingers = FingerPose(curl: 32, together: 0.8)
        case .lookAround:
            // Head and neck turn one way, then the other, then back (her eyes go with the gaze layer).
            let u = t / 4.5
            let yaw = 18 * sin(2 * Double.pi * u) * motionBump(u)
            p = MotionPose()
            p[.neck] = BoneAngles(pitch: -2 * motionBump(u), yaw: 0.4 * yaw)
            p[.head] = BoneAngles(pitch: -3 * motionBump(u), yaw: 0.6 * yaw)
        case .hairTouch:
            // Her right hand up to tuck her hair, her head tilting into it.
            p[.rightShoulder] = BoneAngles(roll: -4)
            p[.rightUpperArm] = BoneAngles(pitch: -38, yaw: 10, roll: 18)
            p[.rightLowerArm] = BoneAngles(yaw: 128)
            p[.rightHand] = BoneAngles(pitch: -10, roll: 20)
            p[.head] = BoneAngles(roll: 6 * motionBump(t / 3.6))
            p.rightFingers = FingerPose(curl: 26, together: 0.6)
        case .stretch:
            p[.leftUpperArm] = BoneAngles(pitch: -30, roll: -36)
            p[.rightUpperArm] = BoneAngles(pitch: -30, roll: 36)
            p[.leftLowerArm] = BoneAngles(yaw: -20)
            p[.rightLowerArm] = BoneAngles(yaw: 20)
            p[.chest] = BoneAngles(pitch: -5 * motionBump(t / 4.2))
            p[.head] = BoneAngles(pitch: -4 * motionBump(t / 4.2))
        case .handRub:
            // The upper hand drawn up and down along the back of the lower one.
            p = MotionPose.mix(clasped, rubbed, 0.5 - 0.5 * cos(2 * Double.pi * 1.2 * t))
        case .shoulderRoll:
            let u = t / 2.6
            p = MotionPose()
            p[.leftShoulder] = BoneAngles(pitch: 4 * sin(2 * Double.pi * u), roll: 5 * motionBump(u))
            p[.rightShoulder] = BoneAngles(pitch: 4 * sin(2 * Double.pi * u), roll: -5 * motionBump(u))
        case .wave:
            // Her right arm up beside her, the hand waving from the elbow (two and a half waves a second).
            let swing = 16 * sin(2 * Double.pi * 2.5 * max(0, t - 0.5))
            p[.rightShoulder] = BoneAngles(roll: -6)
            p[.rightUpperArm] = BoneAngles(pitch: -14, roll: -18)
            p[.rightLowerArm] = BoneAngles(roll: -78 + swing)
            p[.rightHand] = BoneAngles(roll: -6)
            p.rightFingers = FingerPose(curl: 8, together: 0.4)
        case .shrug:
            p = ArmShape.shrug.over(p, right: 1, left: 1, body: motionBump(t / 1.9))
        case .openPalms:
            p = ArmShape.open.over(p, right: 1, left: 1, body: 0)
        case .handUp:
            // Her right hand raised high beside her head, the elbow bent, the palm forward.
            p[.rightShoulder] = BoneAngles(roll: -8)
            p[.rightUpperArm] = BoneAngles(pitch: -10, yaw: 12, roll: -55)
            p[.rightLowerArm] = BoneAngles(roll: -35)
            p[.rightHand] = BoneAngles(pitch: -10)
            p[.head] = BoneAngles(roll: -2 * motionBump(t / 2.2))
            p.rightFingers = FingerPose(curl: 8, together: 0.6)
        case .index:
            // Her forefinger up before her.
            p = ArmShape.count.over(p, right: 1, left: 0, body: 0)
        case .side:
            // Her right arm sweeps out to the side, open, as if showing something over there; the head turns with it.
            p[.rightShoulder] = BoneAngles(roll: -3)
            p[.rightUpperArm] = BoneAngles(pitch: -12, yaw: 22, roll: 38)
            p[.rightLowerArm] = BoneAngles(yaw: 18)
            p[.rightHand] = BoneAngles(pitch: 20, roll: 18)
            p[.head] = BoneAngles(yaw: -5 * motionBump(t / 2.2))
            p.rightFingers = FingerPose(curl: 10, together: 0.6)
        case .giggle:
            let shake = chuckle(t, from: 0.45, to: 1.9), held = motionEnvelope(t, length: 2.5, attack: 0.6, release: 0.7)
            p = ArmShape.giggle.over(p, right: 1, left: 1, body: 0)
            p[.leftShoulder] = p[.leftShoulder] + BoneAngles(roll: 2 * held + 2.2 * shake)
            p[.rightShoulder] = p[.rightShoulder] + BoneAngles(roll: -2 * held - 2.2 * shake)
            p[.spine] = BoneAngles(pitch: 1.5 * held)
            p[.chest] = BoneAngles(pitch: 1.6 * held + 0.7 * shake)
            p[.head] = BoneAngles(pitch: 2.5 * held - 0.5 * shake, yaw: -2 * held, roll: -4 * held)
        case .laugh:
            let shake = chuckle(t, from: 0.4, to: 2.4), held = motionEnvelope(t, length: 3, attack: 0.6, release: 0.9)
            p = ArmShape.laugh.over(p, right: 1, left: 1, body: 0)
            p[.leftShoulder] = p[.leftShoulder] + BoneAngles(roll: 2 * held + 2.6 * shake)
            p[.rightShoulder] = p[.rightShoulder] + BoneAngles(roll: -2 * held - 2.6 * shake)
            p[.spine] = BoneAngles(pitch: -1.5 * held)
            p[.chest] = BoneAngles(pitch: -2.5 * held + 1.4 * shake)
            p[.neck] = BoneAngles(pitch: -2 * held)
            p[.head] = BoneAngles(pitch: -5 * held + 0.8 * shake, roll: 3.5 * held)
        case .nod:
            // Two dips of the head, the first and deeper on the word.
            p = MotionPose()
            let a = 7 * motionBump((t - 0.45) / 0.6) + 4 * motionBump((t - 1.0) / 0.4)
            p[.neck] = BoneAngles(pitch: 0.4 * a)
            p[.head] = BoneAngles(pitch: 0.6 * a)
        }
        return p
    }
}

/// How far each hand is on her hip, and how far it lies under the other one, 0...1. One on her hip stays there while she
/// talks; one under the other cannot leave alone. The other hand makes its strokes for it.
struct HandHold: Sendable, Equatable {
    var leftOnHip = 0.0, rightOnHip = 0.0, leftUnder = 0.0, rightUnder = 0.0

    static func + (a: HandHold, b: HandHold) -> HandHold {
        HandHold(leftOnHip: a.leftOnHip + b.leftOnHip, rightOnHip: a.rightOnHip + b.rightOnHip,
                 leftUnder: a.leftUnder + b.leftUnder, rightUnder: a.rightUnder + b.rightUnder)
    }
}

/// Which base idle she stands in, and when a rare variant plays (MOTION_SPEC rule 9).
struct IdleSchedule: Sendable, Equatable {
    /// How long she stays in one base idle before crossfading to another: the mean of five draws (Bates-5, take 5),
    /// so most holds sit near the middle (15.5 s) and few at the ends.
    static let hold: ClosedRange<Double> = 9...22
    static let crossfade: TimeInterval = 1.4
    /// Into and out of her clasped hands takes longer: her arms have far to go, one after the other.
    static let claspFade: TimeInterval = 2.2
    /// Which base idles look the same mirrored (within 0.01°).
    /// Her clasped hands count as one: changing which hand is on top would take one through the other.
    static let symmetric: [Bool] = MotionClip.baseIdles.map { clip in
        if clip.kind == .handsFront { return true }
        let p = clip.pose(at: 0), m = p.mirrored()
        return MotionBone.allCases.allSatisfy { b in
            abs(p[b].pitch - m[b].pitch) < 0.01 && abs(p[b].yaw - m[b].yaw) < 0.01 && abs(p[b].roll - m[b].roll) < 0.01
        }
    }
    /// Between two variants.
    static let variantGap: ClosedRange<Double> = 60...240
    /// No variant plays again within this long.
    static let variantRepeat: TimeInterval = 300

    private var random: AliveRandom
    private(set) var current: Int
    private(set) var previous: Int?
    /// Which foot her weight is on: +1 as the idles are made (her left), −1 mirrored (take sheet live-3d take 5,
    /// TalkingHead's rule, idea only). The same idle again moves the weight to the other foot and mirrors the idle;
    /// a different idle keeps the foot. So the hand on her hip is on the side her weight is.
    private(set) var side: Double = 1
    private(set) var previousSide: Double = 1
    private(set) var since: TimeInterval
    private var until: TimeInterval
    private(set) var variant: Int?
    private(set) var variantStart: TimeInterval
    private(set) var nextVariant: TimeInterval
    /// When each variant last started.
    private var played: [TimeInterval?]

    init(seed: UInt64, start: TimeInterval) {
        random = motionStream(seed, 7)
        current = Int(random.next() % UInt64(MotionClip.baseIdles.count))
        since = start - Self.crossfade
        until = start + random.bates(Self.hold)
        variantStart = start - 3600
        played = Array(repeating: nil, count: MotionClip.variants.count)
        nextVariant = start + random.uniform(Self.variantGap)
    }

    mutating func resync(at t: TimeInterval) {
        since = t - Self.crossfade
        until = t + random.bates(Self.hold)
        previous = nil
        previousSide = side
        if variant != nil, t > variantStart + MotionClip.variants[variant!].length { variant = nil }
        nextVariant = max(nextVariant, t + random.uniform(10...60))
    }

    /// Advances to `t`. Variants play only while `variantsAllowed` (idle or thinking, not in a care turn); one that
    /// falls due otherwise waits.
    mutating func advance(to t: TimeInterval, variantsAllowed: Bool) {
        while t >= until {
            previous = current
            previousSide = side
            // Any idle: the same one again is mirrored, on the other foot, so she never stands the same way twice
            // running.
            // A symmetric idle (rest) mirrored is itself, so it is never picked again straight away.
            let count = MotionClip.baseIdles.count
            let next = Self.symmetric[current]
                ? (current + 1 + Int(random.next() % UInt64(count - 1))) % count
                : Int(random.next() % UInt64(count))
            if next == current { side = -side }
            current = next
            since = until
            until = since + Self.crossfade + random.bates(Self.hold)
        }
        if let v = variant, t >= variantStart + MotionClip.variants[v].length { variant = nil }
        if t >= nextVariant {
            let due = nextVariant
            let fresh = MotionClip.variants.indices.filter { i in
                guard let last = played[i] else { return true }
                return due - last >= Self.variantRepeat
            }
            if variantsAllowed, variant == nil, let pick = fresh.isEmpty ? nil : fresh[Int(random.next() % UInt64(fresh.count))] {
                variant = pick
                variantStart = due
                played[pick] = due
                nextVariant = due + random.uniform(Self.variantGap)
            } else {
                // Not now (talking, listening, a care turn, or every variant played in the last 5 minutes).
                nextVariant = max(t, due) + random.uniform(4...12)
            }
        }
    }

    /// How long the crossfade into the current idle takes.
    private var fade: TimeInterval {
        let clasps = MotionClip.baseIdles[current].kind == .handsFront || MotionClip.baseIdles[previous ?? current].kind == .handsFront
        return clasps ? Self.claspFade : Self.crossfade
    }

    /// The base pose at `t`: the current idle, crossfading in from the previous one.
    func basePose(at t: TimeInterval) -> MotionPose {
        func sided(_ p: MotionPose, _ side: Double) -> MotionPose { side < 0 ? p.mirrored() : p }
        let now = sided(MotionClip.baseIdles[current].pose(at: t - since), side)
        guard let previous, t < since + fade else { return now }
        let before = sided(MotionClip.baseIdles[previous].pose(at: t - since), previousSide)
        let u = (t - since) / fade
        var out = MotionPose.mix(before, now, motionEase2(u))
        // Into her clasped hands the lower one goes first and the upper is laid on it; out of them the upper leaves first.
        for (clasp, sign, last) in [(current, side, true), (previous, previousSide, false)] where MotionClip.baseIdles[clasp].kind == .handsFront {
            for (arm, upper) in [(MotionSide.right, sign > 0), (.left, sign < 0)] {
                let late = upper == last
                let w = motionEase2(late ? (u - 0.2) / 0.8 : u / 0.8)
                for bone in arm.arm { out[bone] = BoneAngles.mix(before[bone], now[bone], w) }
                out[arm] = FingerPose.mix(before[arm], now[arm], w)
            }
        }
        return out
    }

    /// What each hand is doing in this stance that her words' strokes leave alone.
    func holding(at t: TimeInterval) -> HandHold {
        func hold(_ clip: Int, _ side: Double, _ w: Double) -> HandHold {
            switch MotionClip.baseIdles[clip].kind {
            case .handOnHip: side > 0 ? HandHold(leftOnHip: w) : HandHold(rightOnHip: w)
            case .handsFront: side > 0 ? HandHold(leftUnder: w) : HandHold(rightUnder: w)
            default: HandHold()
            }
        }
        guard let previous, t < since + fade else { return hold(current, side, 1) }
        let u = motionEase2((t - since) / fade)
        return hold(current, side, u) + hold(previous, previousSide, 1 - u)
    }

    var baseName: String { MotionClip.baseIdles[current].name }
    var variantName: String? { variant.map { MotionClip.variants[$0].name } }

    /// The playing variant's clip and how far into it `t` is.
    func playingVariant(at t: TimeInterval) -> (clip: MotionClip, at: TimeInterval)? {
        guard let variant else { return nil }
        let into = t - variantStart
        let clip = MotionClip.variants[variant]
        return into >= 0 && into < clip.length ? (clip, into) : nil
    }
}

/// Lays a variant or a gesture over the base pose: the bones it owns crossfade to its pose by its envelope; the rest
/// are added, scaled by the same envelope.
func motionOverlay(_ base: MotionPose, clip: MotionClip, at t: TimeInterval, weight: Double) -> MotionPose {
    guard weight > 0 else { return base }
    var out = base
    let pose = clip.pose(at: t)
    let owns = clip.owns
    for bone in MotionBone.allCases {
        if owns.contains(bone) {
            out[bone] = BoneAngles.mix(base[bone], pose[bone], weight)
        } else if owns.isEmpty || !MotionClip.armBones.contains(bone) {
            // A clip built on `armsDown` holds the resting arms in the bones it doesn't own: those are not added.
            out[bone] = base[bone] + pose[bone] * weight
        }
    }
    for (side, hand) in [(MotionSide.left, MotionBone.leftHand), (.right, .rightHand)] where owns.contains(hand) {
        out[side] = FingerPose.mix(base[side], pose[side], weight)
    }
    return out
}

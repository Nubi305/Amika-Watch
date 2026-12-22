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
        case wave, shrug, openPalms, nod, handUp, index, side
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
        case .stretch, .handRub, .shrug, .openPalms:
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

    static let armBones: Set<MotionBone> = [.leftShoulder, .leftUpperArm, .leftLowerArm, .leftHand,
                                            .rightShoulder, .rightUpperArm, .rightLowerArm, .rightHand]

    /// Arms at her sides, relaxed: the pose every base idle is built from. The upper arms hang about 12° out from
    /// straight down and turned so the palms face the thighs, the elbows bent about 15°, the shoulders down. The arm
    /// angles in this file were solved on the VRoid sample for where the elbow and wrist land (springcheck's motion
    /// tests): here the wrist hangs beside the thigh, 4 cm in front of the hip line.
    static var armsDown: MotionPose {
        var p = MotionPose()
        p[.leftShoulder] = BoneAngles(roll: -3)
        p[.rightShoulder] = BoneAngles(roll: 3)
        p[.leftUpperArm] = BoneAngles(pitch: 3, yaw: -22, roll: -78)
        p[.rightUpperArm] = BoneAngles(pitch: 3, yaw: 22, roll: 78)
        p[.leftLowerArm] = BoneAngles(yaw: -15)
        p[.rightLowerArm] = BoneAngles(yaw: 15)
        p[.leftHand] = BoneAngles(roll: -6)
        p[.rightHand] = BoneAngles(roll: 6)
        return p
    }

    static func poseFor(_ kind: Kind, _ t: TimeInterval) -> MotionPose {
        var p = armsDown
        switch kind {
        case .rest:
            break
        case .handsFront:
            // Hands loosely together in front of her belly (wrists 12 cm apart, 13 cm in front of the hip line).
            p[.spine] = BoneAngles(pitch: 1)
            p[.leftUpperArm] = BoneAngles(pitch: 8.5, yaw: -49, roll: -74.5)
            p[.rightUpperArm] = BoneAngles(pitch: 8.5, yaw: 49, roll: 74.5)
            p[.leftLowerArm] = BoneAngles(yaw: -61.5)
            p[.rightLowerArm] = BoneAngles(yaw: 61.5)
            p[.leftHand] = BoneAngles(yaw: -10, roll: -10)
            p[.rightHand] = BoneAngles(yaw: 10, roll: 10)
        case .handOnHip:
            // Her left hand at her hip, the elbow out to the side and back (the wrist at the hip's side, level with
            // the top of the pelvis).
            p[.leftUpperArm] = BoneAngles(pitch: 41, yaw: -41.5, roll: -80)
            p[.leftLowerArm] = BoneAngles(yaw: -74.5)
            p[.leftHand] = BoneAngles(pitch: 10, roll: -20)
            p[.spine] = BoneAngles(roll: -1)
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
        case .stretch:
            p[.leftUpperArm] = BoneAngles(pitch: -30, roll: -36)
            p[.rightUpperArm] = BoneAngles(pitch: -30, roll: 36)
            p[.leftLowerArm] = BoneAngles(yaw: -20)
            p[.rightLowerArm] = BoneAngles(yaw: 20)
            p[.chest] = BoneAngles(pitch: -5 * motionBump(t / 4.2))
            p[.head] = BoneAngles(pitch: -4 * motionBump(t / 4.2))
        case .handRub:
            let rub = sin(2 * Double.pi * 1.6 * t)
            p[.leftUpperArm] = BoneAngles(pitch: 7, yaw: -48.5, roll: -72)
            p[.rightUpperArm] = BoneAngles(pitch: 7, yaw: 48.5, roll: 72)
            p[.leftLowerArm] = BoneAngles(yaw: -69 + 6 * rub)
            p[.rightLowerArm] = BoneAngles(yaw: 69 + 6 * rub)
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
        case .shrug:
            p[.leftShoulder] = BoneAngles(roll: 9)
            p[.rightShoulder] = BoneAngles(roll: -9)
            p[.leftUpperArm] = BoneAngles(pitch: -8, roll: -56)
            p[.rightUpperArm] = BoneAngles(pitch: -8, roll: 56)
            p[.leftLowerArm] = BoneAngles(yaw: -70)
            p[.rightLowerArm] = BoneAngles(yaw: 70)
            p[.leftHand] = BoneAngles(pitch: 30, roll: -30)
            p[.rightHand] = BoneAngles(pitch: 30, roll: 30)
            p[.head] = BoneAngles(roll: 5 * motionBump(t / 1.9))
        case .openPalms:
            p[.leftUpperArm] = BoneAngles(pitch: -24, yaw: 6, roll: -60)
            p[.rightUpperArm] = BoneAngles(pitch: -24, yaw: -6, roll: 60)
            p[.leftLowerArm] = BoneAngles(yaw: -58)
            p[.rightLowerArm] = BoneAngles(yaw: 58)
            p[.leftHand] = BoneAngles(pitch: 25, roll: -35)
            p[.rightHand] = BoneAngles(pitch: 25, roll: 35)
        case .handUp:
            // Her right hand raised high beside her head, the elbow bent, the palm forward.
            p[.rightShoulder] = BoneAngles(roll: -8)
            p[.rightUpperArm] = BoneAngles(pitch: -10, yaw: 12, roll: -55)
            p[.rightLowerArm] = BoneAngles(roll: -35)
            p[.rightHand] = BoneAngles(pitch: -10)
            p[.head] = BoneAngles(roll: -2 * motionBump(t / 2.2))
        case .index:
            // Her right forearm points forward and a little up, the upper arm forward from her side (no fingers yet:
            // the whole hand points).
            p[.rightShoulder] = BoneAngles(roll: -2)
            p[.rightUpperArm] = BoneAngles(pitch: 0, yaw: 58, roll: 48)
            p[.rightLowerArm] = BoneAngles(yaw: 30, roll: -14)
            p[.rightHand] = BoneAngles(roll: 4)
        case .side:
            // Her right arm sweeps out to the side, open, as if showing something over there; the head turns with it.
            p[.rightShoulder] = BoneAngles(roll: -3)
            p[.rightUpperArm] = BoneAngles(pitch: -12, yaw: 22, roll: 38)
            p[.rightLowerArm] = BoneAngles(yaw: 18)
            p[.rightHand] = BoneAngles(pitch: 20, roll: 18)
            p[.head] = BoneAngles(yaw: -5 * motionBump(t / 2.2))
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

/// Which base idle she stands in, and when a rare variant plays (MOTION_SPEC rule 9).
struct IdleSchedule: Sendable, Equatable {
    /// How long she stays in one base idle before crossfading to another: the mean of five draws (Bates-5, take 5),
    /// so most holds sit near the middle (15.5 s) and few at the ends.
    static let hold: ClosedRange<Double> = 9...22
    static let crossfade: TimeInterval = 1.4
    /// Which base idles look the same mirrored (within 0.01°).
    static let symmetric: [Bool] = MotionClip.baseIdles.map { clip in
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

    /// The base pose at `t`: the current idle, crossfading in from the previous one.
    func basePose(at t: TimeInterval) -> MotionPose {
        func sided(_ p: MotionPose, _ side: Double) -> MotionPose { side < 0 ? p.mirrored() : p }
        let now = sided(MotionClip.baseIdles[current].pose(at: t - since), side)
        guard let previous, t < since + Self.crossfade else { return now }
        let before = sided(MotionClip.baseIdles[previous].pose(at: t - since), previousSide)
        return MotionPose.mix(before, now, motionEase2((t - since) / Self.crossfade))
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
    var i = 0
    while i < MotionBone.count {  // counted (ci-green): allCases builds an array on every call
        let bone = MotionBone(rawValue: i)!
        i += 1
        if owns.contains(bone) {
            out[bone] = BoneAngles.mix(base[bone], pose[bone], weight)
        } else if owns.isEmpty || !MotionClip.armBones.contains(bone) {
            // A clip built on `armsDown` holds the resting arms in the bones it doesn't own: those are not added.
            out[bone] = base[bone] + pose[bone] * weight
        }
    }
    return out
}

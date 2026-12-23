import Foundation

// Her live 3D look's motion (docs/briefs/live-3d.md step 2): MotionDirector turns her state into bone rotations and
// expression weights each frame, to docs/research/MOTION_SPEC.md. These are its plain values: no RealityKit here, so
// everything is tested on Linux; the iPhone's 3D stage only applies a MotionFrame to the model.
//
// Angles are degrees, in the VRM 1.0 humanoid's normalized space: rest is the T-pose with every bone's local rotation
// the identity, she faces +Z, her left is +X, up is +Y. Each bone's rotation is local (in its parent's frame), built
// as yaw (about Y), then pitch (about X), then roll (about Z): q = qYaw * qPitch * qRoll.
//   pitch +: the front of the bone turns down (a nod, a bow);
//   yaw   +: it turns towards her left (+X);
//   roll  +: its top turns towards her right (-X). Her left upper arm hangs at roll -72, her right at +72.

/// The humanoid bones MotionDirector drives, by their VRM 1.0 names.
public enum MotionBone: Int, CaseIterable, Sendable {
    case hips, spine, chest, upperChest, neck, head, leftEye, rightEye
    case leftShoulder, leftUpperArm, leftLowerArm, leftHand
    case rightShoulder, rightUpperArm, rightLowerArm, rightHand
    case leftUpperLeg, leftLowerLeg, leftFoot, rightUpperLeg, rightLowerLeg, rightFoot

    /// The bone on the other side (itself for the bones down the middle).
    public var mirror: MotionBone { MotionBone.mirrors[rawValue] }

    /// The VRM humanoid bone name (VRMC_vrm humanBones).
    public var vrmName: String { MotionBone.names[rawValue] }

    // Both are tables built once (ci-green): each was reflection on every call, `String(describing: self)` and a
    // search of every bone by that name, and MotionPose.mirrored() asks each bone's mirror every frame. On GitHub's
    // 3-core Mac the motion acceptance tests then held the test pool's threads for minutes (Compiles 50966845757 and
    // 50956552280); on the phone it ran 30-60 times a second. lint_reflection_names.py keeps it out.
    private static let names: [String] = allCases.map { String(describing: $0) }  // reflection-lint: once: built once
    private static let mirrors: [MotionBone] = allCases.map { bone in
        let name = names[bone.rawValue]
        let twin = name.hasPrefix("left") ? "right" + name.dropFirst(4)
            : name.hasPrefix("right") ? "left" + name.dropFirst(5) : name
        return allCases.first { names[$0.rawValue] == twin }!
    }
}

/// One bone's local rotation: degrees, applied yaw, then pitch, then roll.
public struct BoneAngles: Sendable, Equatable {
    public var pitch: Double
    public var yaw: Double
    public var roll: Double

    public init(pitch: Double = 0, yaw: Double = 0, roll: Double = 0) {
        self.pitch = pitch
        self.yaw = yaw
        self.roll = roll
    }

    public static let zero = BoneAngles()

    public static func + (a: BoneAngles, b: BoneAngles) -> BoneAngles {
        BoneAngles(pitch: a.pitch + b.pitch, yaw: a.yaw + b.yaw, roll: a.roll + b.roll)
    }

    public static func * (a: BoneAngles, k: Double) -> BoneAngles {
        BoneAngles(pitch: a.pitch * k, yaw: a.yaw * k, roll: a.roll * k)
    }

    /// `a` at w = 0, `b` at w = 1.
    public static func mix(_ a: BoneAngles, _ b: BoneAngles, _ w: Double) -> BoneAngles {
        a + (b + a * -1) * w
    }

    /// The rotation as a unit quaternion (x, y, z, w), built as yaw * pitch * roll.
    public var quaternion: (x: Double, y: Double, z: Double, w: Double) {
        let toRad = Double.pi / 360  // half angle, in radians
        // Most bones turn about one or two axes only.
        func turn(_ degrees: Double) -> (Double, Double) { degrees == 0 ? (0, 1) : (sin(degrees * toRad), cos(degrees * toRad)) }
        let (sy, cy) = turn(yaw), (sp, cp) = turn(pitch), (sr, cr) = turn(roll)
        // qYaw = (0, sy, 0, cy), qPitch = (sp, 0, 0, cp), qRoll = (0, 0, sr, cr)
        // qYaw * qPitch = (cy*sp, sy*cp, -sy*sp, cy*cp)
        let (ax, ay, az, aw) = (cy * sp, sy * cp, -sy * sp, cy * cp)
        // (a) * qRoll
        return (x: ax * cr + ay * sr, y: ay * cr - ax * sr, z: az * cr + aw * sr, w: aw * cr - az * sr)
    }
}

/// A place, in metres (the hips' offset from rest).
public struct MotionOffset: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var z: Double

    public init(x: Double = 0, y: Double = 0, z: Double = 0) {
        self.x = x
        self.y = y
        self.z = z
    }

    public static let zero = MotionOffset()

    public static func + (a: MotionOffset, b: MotionOffset) -> MotionOffset {
        MotionOffset(x: a.x + b.x, y: a.y + b.y, z: a.z + b.z)
    }

    public static func * (a: MotionOffset, k: Double) -> MotionOffset {
        MotionOffset(x: a.x * k, y: a.y * k, z: a.z * k)
    }
}

/// How one hand holds its fingers. The bones are the model's own (Live3DPoseDriver turns them); a model without fingers
/// leaves them out.
public struct FingerPose: Sendable, Equatable {
    /// How far each joint bends, degrees at the middle finger: 0 straight, about 18 at rest, 70 a loose fist.
    public var curl: Double
    /// 0 as the model was made (a little fanned out) ... 1 side by side.
    public var together: Double
    /// 0...1: the forefinger straight while the others bend.
    public var point: Double

    public init(curl: Double = 0, together: Double = 0, point: Double = 0) {
        self.curl = curl
        self.together = together
        self.point = point
    }

    public static let zero = FingerPose()
    /// Hanging, or doing nothing in particular.
    public static let relaxed = FingerPose(curl: 18, together: 0.7)

    public static func + (a: FingerPose, b: FingerPose) -> FingerPose {
        FingerPose(curl: a.curl + b.curl, together: a.together + b.together, point: a.point + b.point)
    }

    public static func * (a: FingerPose, k: Double) -> FingerPose {
        FingerPose(curl: a.curl * k, together: a.together * k, point: a.point * k)
    }

    public static func mix(_ a: FingerPose, _ b: FingerPose, _ w: Double) -> FingerPose { a + (b + a * -1) * w }
}

/// Every driven bone's rotation, the hips' offset, and how each hand holds its fingers.
public struct MotionPose: Sendable, Equatable {
    public var angles: [BoneAngles]
    public var hipsOffset: MotionOffset
    public var leftFingers = FingerPose.zero
    public var rightFingers = FingerPose.zero

    /// Every new pose shares this until something is written to it: a frame makes a dozen.
    public static let restAngles = [BoneAngles](repeating: .zero, count: MotionBone.allCases.count)

    /// Where they lie, kept for good by `restAngles`: a pose whose angles are still there has nothing to add.
    private static let restAddress = Int(bitPattern: restAngles.withUnsafeBufferPointer { $0.baseAddress })

    public init(angles: [BoneAngles] = MotionPose.restAngles,
                hipsOffset: MotionOffset = .zero) {
        self.angles = angles
        self.hipsOffset = hipsOffset
    }

    public static let zero = MotionPose()

    public subscript(bone: MotionBone) -> BoneAngles {
        get { angles[bone.rawValue] }
        set { angles[bone.rawValue] = newValue }
    }

    /// Adds `other` times `weight`, bone by bone (the additive layers).
    public mutating func add(_ other: MotionPose, weight: Double = 1) {
        guard weight != 0 else { return }
        // Read and written without a check at every bone: this runs a dozen times a frame.
        other.angles.withUnsafeBufferPointer { theirs in
            guard Int(bitPattern: theirs.baseAddress) != Self.restAddress else { return }
            angles.withUnsafeMutableBufferPointer { own in
                for i in 0..<min(own.count, theirs.count) { own[i] = own[i] + theirs[i] * weight }
            }
        }
        hipsOffset = hipsOffset + other.hipsOffset * weight
        leftFingers = leftFingers + other.leftFingers * weight
        rightFingers = rightFingers + other.rightFingers * weight
    }

    /// The same pose with left and right swapped (take sheet live-3d take 5): each left bone takes its right twin's
    /// rotation and the other way round, every rotation has its yaw and roll negated (pitch is its own mirror image),
    /// and the hips move the other way sideways. Mirroring twice gives the pose back.
    public func mirrored() -> MotionPose {
        var out = self
        for bone in MotionBone.allCases {
            let a = self[bone.mirror]
            out[bone] = BoneAngles(pitch: a.pitch, yaw: -a.yaw, roll: -a.roll)
        }
        out.hipsOffset.x = -hipsOffset.x
        out.leftFingers = rightFingers
        out.rightFingers = leftFingers
        return out
    }

    /// `a` at w = 0, `b` at w = 1, bone by bone (the crossfades).
    public static func mix(_ a: MotionPose, _ b: MotionPose, _ w: Double) -> MotionPose {
        var out = a
        for i in out.angles.indices { out.angles[i] = BoneAngles.mix(a.angles[i], b.angles[i], w) }
        out.hipsOffset = a.hipsOffset + (b.hipsOffset + a.hipsOffset * -1) * w
        out.leftFingers = FingerPose.mix(a.leftFingers, b.leftFingers, w)
        out.rightFingers = FingerPose.mix(a.rightFingers, b.rightFingers, w)
        return out
    }
}

/// The VRM 1.0 expression presets MotionDirector sets.
public enum MotionExpression: Int, CaseIterable, Sendable {
    case blink, aa, ih, ou, ee, oh, happy, sad, surprised, relaxed, angry

    /// A weight of 0 for each.
    static let none = [Double](repeating: 0, count: allCases.count)

    /// The VRMC_vrm expression preset name.
    public var vrmPreset: String { MotionExpression.presets[rawValue] }

    /// Built once: reflection on every call was MotionBone.vrmName's cost (ci-green, lint_reflection_names.py).
    private static let presets: [String] = allCases.map { String(describing: $0) }  // reflection-lint: once: built once

    /// The five mouth shapes (visemes), in VRM's order.
    public static let mouth: [MotionExpression] = [.aa, .ih, .ou, .ee, .oh]
}

/// Which of her ways of being drives the layers this instant.
public enum MotionPhase: String, Sendable, CaseIterable {
    case idle, listening, thinking, talking

    /// From her state (Pet.swift). Waiting for her name, she is idle; working, she is thinking.
    public init(_ state: PetState) {
        switch state {
        case .listening: self = .listening
        case .thinking, .working: self = .thinking
        case .talking: self = .talking
        case .idle, .waitingForYou, .happy, .sad, .sleeping, .listeningForWakeWord: self = .idle
        }
    }
}

/// When she must move less (Settings and the system): with Reduce Motion only breath and blinks run (step 6); in a
/// care turn (her crisis screen flagged the person's words) she is still and soft, with no fidget, no variant, no
/// weight shift and no gesture. Low Power changes the frame rate only, which is the player's.
public struct MotionConditions: Sendable, Equatable {
    public var reduceMotion: Bool
    public var care: Bool

    public init(reduceMotion: Bool = false, care: Bool = false) {
        self.reduceMotion = reduceMotion
        self.care = care
    }
}

/// Her own voice this instant, while she talks: loudness 0...1, and pitch relative to her usual, -1 (low) ... 1 (high).
public struct MotionVoice: Sendable, Equatable {
    public var loudness: Double
    /// Nil when only the loudness is known (the phone's players): her head then follows the loudness's peaks (take 6).
    public var pitch: Double?

    public init(loudness: Double, pitch: Double? = nil) {
        self.loudness = loudness
        self.pitch = pitch
    }
}

/// What the person's voice did (from the listening pipeline), at the time given with it.
public enum MotionCue: Sendable, Equatable {
    /// A stretch of low pitch (at least 110 ms) in their speech: a backchannel cue, answered by a nod about 700 ms
    /// later (Ward & Tsukahara 2000).
    case lowPitchStretch
    /// They stopped speaking: within 250 ms she shows she is about to answer.
    case personFinished
}

/// What a frame was built from, for the stage, the Lab and the tests.
public struct MotionTrace: Sendable, Equatable {
    public var phase: MotionPhase
    /// The base idle clip she stands in (or is crossfading into).
    public var baseClip: String
    /// The rare variant playing now, if any.
    public var variant: String?
    /// The gesture playing now, if any.
    public var gesture: String?
    /// Where she looks, relative to her body's forward (eyes plus head), degrees: yaw + left, pitch + down.
    public var gazeYaw: Double
    public var gazePitch: Double
    /// How far her lids sit closed because her eyes look down (take 4), under any blink.
    public var lid: Double = 0
    /// Her head's pitch from her voice's loudness peaks (take 6), radians, + down; 0 when not talking.
    public var voiceHead: Double = 0
    /// How far her brows are up with her words, and her cheeks, 0...1 (VoicePerformance). They show through small
    /// `surprised` and `happy` weights; a model with brow or cheek shapes of its own can read these instead.
    public var brow: Double = 0
    public var cheek: Double = 0
}

/// One frame for the 3D stage.
public struct MotionFrame: Sendable, Equatable {
    public var pose: MotionPose
    /// Weights 0...1, indexed by MotionExpression.rawValue.
    public var expressions: [Double]
    public var trace: MotionTrace

    public subscript(expression: MotionExpression) -> Double { expressions[expression.rawValue] }
}

/// Easing: smoothstep (3u² - 2u³), u clamped to 0...1.
@inline(__always) func motionEase(_ u: Double) -> Double {
    let x = min(1, max(0, u))
    return x * x * (3 - 2 * x)
}

/// Easing: smootherstep (6u⁵ - 15u⁴ + 10u³), u clamped to 0...1.
@inline(__always) func motionEase2(_ u: Double) -> Double {
    let x = min(1, max(0, u))
    return x * x * x * (x * (x * 6 - 15) + 10)
}

/// What is left of a speed: 0 at u = 0 and 1, leaves 0 at slope 1 and comes back to it at rest.
@inline(__always) func motionCarry(_ u: Double) -> Double {
    guard u > 0, u < 1 else { return 0 }
    return u * (1 - u) * (1 - u) * (1 - u) * (1 + 3 * u)
}

/// Two readings this far apart give a speed.
let motionInstant: TimeInterval = 1e-3

/// Out and back: 0 at u = 0 and 1, 1 at u = 0.5, eased both ways.
@inline(__always) func motionBump(_ u: Double) -> Double {
    guard u > 0, u < 1 else { return 0 }
    return 0.5 - 0.5 * cos(2 * Double.pi * u)
}

/// A rising and falling envelope over [0, length]: eases in over `attack`, holds at 1, eases out over `release`.
@inline(__always) func motionEnvelope(_ t: Double, length: Double, attack: Double, release: Double) -> Double {
    guard t > 0, t < length else { return 0 }
    return min(motionEase(t / attack), motionEase((length - t) / release))
}

/// Velocity-ramped smoothing for a face channel (take sheet live-3d take 4; TalkingHead's idea, MIT, no code): the
/// speed of approach ramps up by `acceleration` each millisecond to at most `maxSpeed`, and each step covers
/// diff · (1 − e^(−speed·dt)). So a change starts gently (the first 30 fps step is about 1% of the way, where a plain
/// exponential with τ 0.15 s jumps 20%), and never overshoots. Within `snap` it lands and stops. A target that turns
/// round starts the ramp again, so the channel never jumps the other way.
public struct MotionSmoother: Sendable, Equatable {
    /// Per ms², TalkingHead's 0.01/1000; eyes and lids 0.1/1000.
    public static let standardAcceleration = 0.01 / 1000
    public static let eyeAcceleration = 0.1 / 1000
    /// Per ms: TalkingHead's 5/1000.
    public static let standardMaxSpeed = 5.0 / 1000
    public static let snap = 0.005

    public let acceleration: Double
    public let maxSpeed: Double
    public private(set) var value: Double
    public private(set) var speed = 0.0
    private var heading = 0.0

    public init(value: Double = 0, acceleration: Double = standardAcceleration, maxSpeed: Double = standardMaxSpeed) {
        self.value = value
        self.acceleration = acceleration
        self.maxSpeed = maxSpeed
    }

    /// One step of `dt` seconds toward `target`; the new value.
    public mutating func step(toward target: Double, dt: TimeInterval) -> Double {
        let diff = target - value
        if abs(diff) < Self.snap { value = target; speed = 0; heading = 0; return value }
        let ms = max(0, dt) * 1000
        let way: Double = diff > 0 ? 1 : -1
        if way != heading { speed = 0; heading = way }
        speed = min(maxSpeed, speed + acceleration * ms)
        value += diff * (1 - exp(-speed * ms))
        return value
    }
}

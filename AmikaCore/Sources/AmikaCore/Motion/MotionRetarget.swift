import Foundation

// From MotionDirector's angles to a model's bones (live-3d step 3).
//
// MotionDirector turns each bone about the model's own axes (VRM 1.0: she faces +Z, her left is +X, up is +Y).
// A normalized VRM rests with every bone's local rotation at identity, so its local axes are those axes and the
// turn can be the bone's local rotation as it is. Models straight out of VRoid are not normalized: a bone's rest
// rotation can be anything (the VRoid sample's head rests at about (0.47, 0.53, 0.47, 0.53)), and a turn applied in
// that bone's own axes comes out as some other motion.
//
// The fix turns the bone about the model's axes instead: local = rest · R⁻¹ · turn · R, where R is the bone's rest
// rotation in model space. Down a chain the model-space rotation of each bone is then turn_hips ··· turn_bone · R,
// exactly what a normalized model gets (where R is identity and the formula is just rest · turn).

/// A unit quaternion (x, y, z, w) in doubles, for the retarget below; the app converts to and from simd_quatf.
public struct MotionQuaternion: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var z: Double
    public var w: Double

    public init(x: Double, y: Double, z: Double, w: Double) {
        self.x = x
        self.y = y
        self.z = z
        self.w = w
    }

    public static let identity = MotionQuaternion(x: 0, y: 0, z: 0, w: 1)

    /// MotionDirector's angles as a rotation (yaw · pitch · roll), as `BoneAngles.quaternion` builds it.
    public init(_ angles: BoneAngles) {
        let q = angles.quaternion
        self.init(x: q.x, y: q.y, z: q.z, w: q.w)
    }

    /// The Hamilton product: `a * b` turns by `b`, then by `a`.
    public static func * (a: MotionQuaternion, b: MotionQuaternion) -> MotionQuaternion {
        MotionQuaternion(x: a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
                         y: a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x,
                         z: a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w,
                         w: a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z)
    }

    /// The inverse of a unit quaternion (its conjugate).
    public var inverse: MotionQuaternion { MotionQuaternion(x: -x, y: -y, z: -z, w: w) }

    /// Scaled back to length 1 (a model file's quaternions are stored as floats).
    public var normalized: MotionQuaternion {
        let n = (x * x + y * y + z * z + w * w).squareRoot()
        guard n > 0 else { return .identity }
        return MotionQuaternion(x: x / n, y: y / n, z: z / n, w: w / n)
    }

    /// `v` turned by this rotation.
    public func act(_ v: (x: Double, y: Double, z: Double)) -> (x: Double, y: Double, z: Double) {
        let p = self * MotionQuaternion(x: v.x, y: v.y, z: v.z, w: 0) * inverse
        return (p.x, p.y, p.z)
    }
}

public enum MotionRetarget {
    /// A bone's local rotation for MotionDirector's `turn`, given its rest local rotation and its rest rotation in
    /// model space. `facing` is +1 for a model that faces +Z (VRM 1.0) and -1 for one that faces -Z (VRM 0.x): the
    /// turn is mirrored through the Y axis, so the same motion turns the same way on her.
    public static func local(rest: MotionQuaternion, restInModel: MotionQuaternion, turn: BoneAngles,
                             facing: Double = 1) -> MotionQuaternion {
        var t = MotionQuaternion(turn)
        if facing < 0 { t = MotionQuaternion(x: -t.x, y: t.y, z: -t.z, w: t.w) }
        let r = restInModel.normalized
        return (rest.normalized * r.inverse * t * r).normalized
    }

    /// The hips' offset (metres, her axes) in the hips' parent space, whose rest rotation in model space is
    /// `parentInModel`.
    public static func offset(_ offset: MotionOffset, parentInModel: MotionQuaternion,
                              facing: Double = 1) -> (x: Double, y: Double, z: Double) {
        parentInModel.normalized.inverse.act((offset.x * facing, offset.y, offset.z * facing))
    }
}

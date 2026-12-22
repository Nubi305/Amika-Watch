import Foundation

/// Where her arms go for a gesture or a way of holding herself: each arm's own turns, not something added to a stance, so
/// a hand that belongs on her chest or in the other one gets there from wherever it was. The shapes themselves are in
/// MotionShapes.swift, solved by tools/live3d/beats.py.
struct ArmShape: Sendable, Equatable {
    struct Arm: Sendable, Equatable {
        var shoulder: BoneAngles
        var upper: BoneAngles
        var lower: BoneAngles
        var hand: BoneAngles
        var fingers: FingerPose

        init(shoulder: BoneAngles, upper: BoneAngles, lower: BoneAngles, hand: BoneAngles, curl: Double,
             together: Double = 0.7, points: Bool = false) {
            self.shoulder = shoulder
            self.upper = upper
            self.lower = lower
            self.hand = hand
            fingers = FingerPose(curl: curl, together: together, point: points ? 1 : 0)
        }
    }

    /// The arms as whole-body angles; one it leaves alone is zero.
    let pose: MotionPose
    let hasRight: Bool
    let hasLeft: Bool

    init(right: Arm? = nil, left: Arm? = nil, body: [MotionBone: BoneAngles] = [:]) {
        var p = MotionPose()
        for (bone, turn) in body { p[bone] = turn }
        for (arm, side) in [(right, MotionSide.right), (left, .left)] {
            guard let arm else { continue }
            for (bone, turn) in zip(side.arm, [arm.shoulder, arm.upper, arm.lower, arm.hand]) { p[bone] = turn }
            p[side] = arm.fingers
        }
        pose = p
        hasRight = right != nil
        hasLeft = left != nil
    }

    /// `base` with the arms this has moved to where it has them, `right` and `left` of the way there (0...1), and its
    /// other turns added by `body`.
    func over(_ base: MotionPose, right: Double, left: Double, body: Double, mirrored: Bool = false) -> MotionPose {
        var out = base
        let to = mirrored ? pose.mirrored() : pose
        for (side, has, w) in [(MotionSide.right, mirrored ? hasLeft : hasRight, right), (.left, mirrored ? hasRight : hasLeft, left)] where has && w > 0 {
            for bone in side.arm { out[bone] = BoneAngles.mix(base[bone], to[bone], w) }
            out[side] = FingerPose.mix(base[side], to[side], w)
        }
        if body != 0 { for bone in Self.trunk { out[bone] = out[bone] + to[bone] * body } }
        return out
    }

    static let trunk: [MotionBone] = [.spine, .chest, .upperChest, .neck, .head]
}

extension HandHold {
    /// Lifts the hand on `side` off the one it lies on, `by` 0...1: how it leaves a clasp and is laid back on it.
    static func lift(_ p: inout MotionPose, _ side: MotionSide, by off: Double) {
        guard off > 0 else { return }
        let lift = side == .right ? liftRight : liftLeft
        for bone in side.arm { p[bone] = p[bone] + lift[bone] * (1.3 * off) }
    }

    private static let liftRight: MotionPose = {
        var p = ArmShape.claspBefore.pose
        p.add(ArmShape.clasp.pose, weight: -1)
        return p
    }()
    private static let liftLeft = liftRight.mirrored()
}

/// One of her sides.
enum MotionSide: Sendable {
    case left, right

    /// Shoulder to hand.
    var arm: [MotionBone] { self == .left ? Self.leftArm : Self.rightArm }
    private static let leftArm: [MotionBone] = [.leftShoulder, .leftUpperArm, .leftLowerArm, .leftHand]
    private static let rightArm: [MotionBone] = [.rightShoulder, .rightUpperArm, .rightLowerArm, .rightHand]
}

extension MotionPose {
    subscript(side: MotionSide) -> FingerPose {
        get { side == .left ? leftFingers : rightFingers }
        set { if side == .left { leftFingers = newValue } else { rightFingers = newValue } }
    }
}

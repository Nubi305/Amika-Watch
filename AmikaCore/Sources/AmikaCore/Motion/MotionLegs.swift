import Foundation

// Her feet on the ground (motion-clips item 3). The layers move her hips; turning the legs back by the pelvis's roll, as
// they once did, only keeps the soles level: the feet still slid with the hips, up to 5 cm over a weight shift. Here
// both legs are solved from the hips to where the feet stand, last, whatever the layers did above them.
//
// The solve needs her joints' places, which a pose does not hold (its angles fit any model), so it takes a MotionBody.
// On a model whose legs are not that body's, the feet move by the difference in length only.

/// Where her leg joints are at rest: each from the one before it, metres, her axes (+X her left, +Y up, +Z ahead).
public struct MotionBody: Sendable, Equatable {
    public struct Leg: Sendable, Equatable {
        /// From the hips to the thigh's joint, from there to the knee, from there to the ankle.
        public let thigh: MotionOffset
        public let knee: MotionOffset
        public let ankle: MotionOffset

        public init(thigh: MotionOffset, knee: MotionOffset, ankle: MotionOffset) {
            self.thigh = thigh
            self.knee = knee
            self.ankle = ankle
        }
    }

    public let left: Leg
    public let right: Leg

    /// Nil when these are not legs she could stand on (a joint missing at the origin, a broken file's numbers): the
    /// caller keeps the standard body.
    public init?(left: Leg, right: Leg) {
        for leg in [left, right] {
            for part in [leg.thigh, leg.knee, leg.ankle] {
                guard part.x.isFinite, part.y.isFinite, part.z.isFinite else { return nil }
            }
            for bone in [leg.knee, leg.ankle] {
                // Each bone 10 cm to 1 m long and pointing mostly down.
                let long = (bone.x * bone.x + bone.y * bone.y + bone.z * bone.z).squareRoot()
                guard (0.1...1).contains(long), bone.y < -0.8 * long else { return nil }
            }
            guard abs(leg.thigh.x) < 0.5, abs(leg.thigh.y) < 0.5, abs(leg.thigh.z) < 0.5 else { return nil }
        }
        self.init(checked: left, right)
    }

    private init(checked left: Leg, _ right: Leg) {
        self.left = left
        self.right = right
    }

    /// A made-up adult about 1.6 m tall, for when no model has been measured.
    public static let standard = MotionBody(
        checked: Leg(thigh: MotionOffset(x: 0.088, y: -0.012), knee: MotionOffset(y: -0.353), ankle: MotionOffset(y: -0.399)),
        Leg(thigh: MotionOffset(x: -0.088, y: -0.012), knee: MotionOffset(y: -0.353), ankle: MotionOffset(y: -0.399)))
}

enum MotionLegs {
    /// The most of a leg's length she stands on: her knees are never locked (a last few degrees of bend stay), so a
    /// small move of the hips makes a small move of the knee.
    static let reach = 0.998
    /// How gently the hips' height goes from one leg's limit to the other's, metres.
    static let soft = 0.001
    /// Where the balls of her feet are from the ankle, metres.
    static let toes = SIMD3(0, -0.05, 0.12)

    /// `pose` with both feet where they stand, flat unless she is stepping: the hips let down until both legs reach the
    /// ground, then each leg solved to its foot, the knee bending the way the toes point.
    static func planted(_ pose: MotionPose, on body: MotionBody, left: FootPlace = FootPlace(), right: FootPlace = FootPlace()) -> MotionPose {
        var out = pose
        plant(&out, on: body, left: left, right: right)
        return out
    }

    static func plant(_ pose: inout MotionPose, on body: MotionBody, left: FootPlace, right: FootPlace) {
        let hips = Turn(pose[.hips])
        let one = Leg(body.left, hips, left, out: 1), other = Leg(body.right, hips, right, out: -1)
        // The hips can be no higher than either leg reaches, nor than the pose has them; a soft lowest of the three.
        let at = SIMD3(pose.hipsOffset.x, 0, pose.hipsOffset.z)
        let a = pose.hipsOffset.y, b = one.highest(hips: at), c = other.highest(hips: at)
        let low = min(a, b, c)
        let y = low - soft * log(exp((low - a) / soft) + exp((low - b) / soft) + exp((low - c) / soft))
        pose.hipsOffset.y = y
        let place = SIMD3(at.x, y, at.z)
        (pose[.leftUpperLeg], pose[.leftLowerLeg], pose[.leftFoot]) = one.solved(hips: place, turn: hips)
        (pose[.rightUpperLeg], pose[.rightLowerLeg], pose[.rightFoot]) = other.solved(hips: place, turn: hips)
    }

    /// One leg this frame, all from the hips' rest place.
    private struct Leg {
        let joint: SIMD3<Double>  // the thigh's joint as the pelvis turns it
        let foot: SIMD3<Double>   // where the ankle stands
        let thigh: SIMD3<Double>, shin: SIMD3<Double>
        let a: Double, b: Double
        let sole: Turn            // how the foot is held
        let front: SIMD3<Double>  // where the knee points

        init(_ leg: MotionBody.Leg, _ hips: Turn, _ place: FootPlace, out side: Double) {
            let out = SIMD3(leg.thigh)
            thigh = SIMD3(leg.knee)
            shin = SIMD3(leg.ankle)
            joint = hips.act(out)
            sole = Turn(BoneAngles(pitch: place.heel, yaw: side * place.toes))
            // The heel comes up about the toes, and the ankle with it.
            let onToes = Turn(BoneAngles(yaw: side * place.toes)).act(MotionLegs.toes) - sole.act(MotionLegs.toes)
            foot = out + thigh + shin + SIMD3(side * place.out, place.lift, place.ahead) + onToes
            front = Turn(BoneAngles(yaw: side * (place.toes + place.knee))).z
            a = length(thigh)
            b = length(shin)
        }

        func highest(hips at: SIMD3<Double>) -> Double {
            let line = foot - at - joint
            let long = (a + b) * MotionLegs.reach
            return line.y + max(0, long * long - line.x * line.x - line.z * line.z).squareRoot()
        }

        func solved(hips at: SIMD3<Double>, turn hips: Turn) -> (BoneAngles, BoneAngles, BoneAngles) {
            let line = foot - at - joint
            let far = max(1e-6, length(line))
            let d = min(max(far, abs(a - b) + 1e-6), a + b)
            let aim = line / far
            let ahead = SIMD3(0.0, 0, 1)
            let bends = unit(front - aim * dot(aim, front))
            let along = min(1, max(-1, (a * a + d * d - b * b) / (2 * a * d)))
            let knee = aim * (a * along) + bends * (a * (1 - along * along).squareRoot())
            let upper = Turn(down: knee, front: front) * Turn(down: thigh, front: ahead).inverse
            let lower = Turn(down: aim * d - knee, front: front) * Turn(down: shin, front: ahead).inverse
            return ((hips.inverse * upper).angles, (upper.inverse * lower).angles, (lower.inverse * sole).angles)
        }
    }

    /// A rotation as its three columns.
    private struct Turn {
        var x: SIMD3<Double>, y: SIMD3<Double>, z: SIMD3<Double>

        init(x: SIMD3<Double>, y: SIMD3<Double>, z: SIMD3<Double>) {
            self.x = x
            self.y = y
            self.z = z
        }

        init(_ angles: BoneAngles) {
            let q = angles.quaternion
            x = SIMD3(1 - 2 * (q.y * q.y + q.z * q.z), 2 * (q.x * q.y + q.w * q.z), 2 * (q.x * q.z - q.w * q.y))
            y = SIMD3(2 * (q.x * q.y - q.w * q.z), 1 - 2 * (q.x * q.x + q.z * q.z), 2 * (q.y * q.z + q.w * q.x))
            z = SIMD3(2 * (q.x * q.z + q.w * q.y), 2 * (q.y * q.z - q.w * q.x), 1 - 2 * (q.x * q.x + q.y * q.y))
        }

        /// A bone running along `down` with its front towards `front`.
        init(down: SIMD3<Double>, front: SIMD3<Double>) {
            y = unit(-down)
            x = unit(cross(y, front))
            z = cross(x, y)
        }

        var inverse: Turn { Turn(x: SIMD3(x.x, y.x, z.x), y: SIMD3(x.y, y.y, z.y), z: SIMD3(x.z, y.z, z.z)) }

        func act(_ v: SIMD3<Double>) -> SIMD3<Double> { x * v.x + y * v.y + z * v.z }

        static func * (a: Turn, b: Turn) -> Turn { Turn(x: a.act(b.x), y: a.act(b.y), z: a.act(b.z)) }

        /// As yaw, then pitch, then roll (BoneAngles' order).
        var angles: BoneAngles {
            let deg = 180 / Double.pi
            return BoneAngles(pitch: asin(min(1, max(-1, -z.y))) * deg, yaw: atan2(z.x, z.z) * deg, roll: atan2(x.y, y.y) * deg)
        }
    }
}

private func dot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
private func length(_ a: SIMD3<Double>) -> Double { dot(a, a).squareRoot() }
private func unit(_ a: SIMD3<Double>) -> SIMD3<Double> { a / max(1e-12, length(a)) }
private func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> {
    SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

private extension SIMD3 where Scalar == Double {
    init(_ o: MotionOffset) { self.init(o.x, o.y, o.z) }
}

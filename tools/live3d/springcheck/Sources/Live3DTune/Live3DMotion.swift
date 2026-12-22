import Foundation
import VRMKit
import VRMKitRuntime
import AmikaCore
import SIMDCompat

// Her body, measured (docs/briefs/live-3d.md round 4, item 1): MotionDirector's frames put on a VRM model's pose as the
// app puts them (Live3DPoseDriver: MotionRetarget, then the hips' offset, then the expressions), and the pose stream
// measured over the recorded clip's 8 s: how far her upper arms hang from the model's bind pose and from an A-pose,
// how far her chest pitches with her breath, how far her hips travel sideways, how far a wrist moves while she talks,
// and the largest single mouth weight. The same code runs on Linux (springcheck's tests, on the test rig) and in
// the app's clip recorder (Live3DClip.swift), whose numbers Compile prints.

/// MotionDirector's frames onto a VRM model: each humanoid bone turned from its rest about the model's axes, the hips
/// moved, the expressions set.
public final class Live3DPoseDriver {
    public let instance: VRMInstance
    /// +1 for a model that faces +Z (VRM 1.0), -1 for one that faces -Z (VRM 0.x).
    public let facing: Double
    private var bones: [(MotionBone, Int, MotionQuaternion, MotionQuaternion)] = []
    private var hips: (node: Int, rest: SIMD3<Float>, parent: MotionQuaternion)?
    /// Each finger joint: whose hand, how much of the hand's curl it bends, how much of that is left when it points, and how
    /// far it turns to lie beside the others.
    private struct Finger {
        let left: Bool
        let node: Int
        let rest: MotionQuaternion, model: MotionQuaternion
        let bends: Double, points: Double, closes: Double
    }
    private var fingers: [Finger] = []
    private var presets: [(MotionExpression, ExpressionKey)] = []
    /// The model's own legs, for MotionDirector.body; the standard ones when it has none she could stand on.
    public let body: MotionBody

    public init(_ instance: VRMInstance, facing: Double) {
        self.instance = instance
        self.facing = facing
        let pose = instance.pose
        body = Self.legs(instance, facing: facing) ?? .standard
        for bone in MotionBone.allCases {
            guard let name = HumanoidBone(rawValue: bone.vrmName), let node = instance.node(for: name) else { continue }
            bones.append((bone, node, Self.quat(pose.localTransform(ofNode: node).rotation),
                          Self.quat(pose.modelRotation(ofNode: node))))
        }
        fingers = Self.fingers(instance, facing: facing)
        if let node = instance.node(for: .hips) {
            let parent = pose.parent(ofNode: node).map { Self.quat(pose.modelRotation(ofNode: $0)) } ?? .identity
            hips = (node, pose.localTransform(ofNode: node).translation, parent)
        }
        let available = Set(instance.availableExpressions.map(\.key))
        for e in MotionExpression.allCases {
            guard let preset = ExpressionPreset(rawValue: e.vrmPreset), available.contains(.preset(preset)) else { continue }
            presets.append((e, .preset(preset)))
        }
    }

    private static func fingers(_ instance: VRMInstance, facing: Double) -> [Finger] {
        var out: [Finger] = []
        func place(_ name: String) -> SIMD3<Double>? {
            HumanoidBone(rawValue: name).flatMap { instance.node(for: $0) }.map {
                let p = instance.pose.worldPosition(ofNode: $0)
                return SIMD3(Double(p.x) * facing, Double(p.y), Double(p.z) * facing)
            }
        }
        for (side, sign) in [("left", 1.0), ("right", -1.0)] {
            /// Which way it is from one joint to another, degrees ahead of straight out along the arm.
            func way(_ a: String, _ b: String) -> Double? {
                guard let a = place(side + a), let b = place(side + b) else { return nil }
                return atan2(b.z - a.z, sign * (b.x - a.x)) * 180 / .pi
            }
            let middle = way("Hand", "MiddleProximal") ?? 0
            for (finger, bends) in [("Thumb", 0.15), ("Index", 0.75), ("Middle", 0.95), ("Ring", 1.1), ("Little", 1.25)] {
                let fan = finger == "Thumb" ? 0 : way(finger + "Proximal", finger + "Intermediate").map { $0 - middle } ?? 0
                for joint in finger == "Thumb" ? ["Metacarpal", "Proximal", "Distal"] : ["Proximal", "Intermediate", "Distal"] {
                    guard let bone = HumanoidBone(rawValue: side + finger + joint), let node = instance.node(for: bone) else { continue }
                    out.append(Finger(left: sign > 0, node: node, rest: quat(instance.pose.localTransform(ofNode: node).rotation),
                                      model: quat(instance.pose.modelRotation(ofNode: node)), bends: -sign * bends,
                                      points: finger == "Index" ? 0.1 : 1,
                                      // A fan that wide is no hand at rest: leave such fingers as they are.
                                      closes: joint == "Proximal" && abs(fan) < 40 ? sign * 0.85 * fan : 0))
                }
            }
        }
        return out
    }

    /// The legs of a VRM 1.0 file.
    public static func body(of glb: Data) async throws -> MotionBody {
        Live3DPoseDriver(try await SpringTuner.Model(glb).instance, facing: 1).body
    }

    /// Her leg joints as the model rests, in her axes, metres.
    static func legs(_ instance: VRMInstance, facing: Double) -> MotionBody? {
        func place(_ bone: HumanoidBone) -> SIMD3<Double>? {
            instance.node(for: bone).map {
                let p = instance.pose.worldPosition(ofNode: $0)
                return SIMD3(Double(p.x) * facing, Double(p.y), Double(p.z) * facing)
            }
        }
        func step(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> MotionOffset { MotionOffset(x: b.x - a.x, y: b.y - a.y, z: b.z - a.z) }
        guard let hips = place(.hips) else { return nil }
        func leg(_ upper: HumanoidBone, _ lower: HumanoidBone, _ foot: HumanoidBone) -> MotionBody.Leg? {
            guard let u = place(upper), let l = place(lower), let f = place(foot) else { return nil }
            return MotionBody.Leg(thigh: step(hips, u), knee: step(u, l), ankle: step(l, f))
        }
        guard let left = leg(.leftUpperLeg, .leftLowerLeg, .leftFoot),
              let right = leg(.rightUpperLeg, .rightLowerLeg, .rightFoot) else { return nil }
        return MotionBody(left: left, right: right)
    }

    /// One frame onto the pose; the five mouth weights from `mouth` when given (audio without a line). Returns the
    /// largest mouth weight set.
    @discardableResult
    public func apply(_ frame: MotionFrame, mouth: [Double]? = nil) -> Double {
        apply(frame.pose)
        var weights: [ExpressionKey: Float] = [:]
        var open: Float = 0
        for (e, key) in presets {
            let w: Float
            if let mouth, let k = MotionExpression.mouth.firstIndex(of: e) { w = Float(mouth[k]) } else { w = Float(frame[e]) }
            weights[key] = w
            if MotionExpression.mouth.contains(e) { open = max(open, w) }
        }
        instance.setExpressions(weights)
        return Double(open)
    }

    /// Every driven bone back at its rest, the hips where they were: the model's bind pose (Live3DMotionMeasure reads
    /// it there).
    public func rest() {
        let pose = instance.pose
        for (_, node, rest, _) in bones {
            pose.setLocalRotation(simd_quatf(ix: Float(rest.x), iy: Float(rest.y), iz: Float(rest.z), r: Float(rest.w)), ofNode: node)
        }
        for f in fingers {
            pose.setLocalRotation(simd_quatf(ix: Float(f.rest.x), iy: Float(f.rest.y), iz: Float(f.rest.z), r: Float(f.rest.w)), ofNode: f.node)
        }
        if let hips { pose.setLocalTranslation(hips.rest, ofNode: hips.node) }
    }

    /// The bones, the fingers and the hips' offset alone.
    public func apply(_ motion: MotionPose) {
        let pose = instance.pose
        for (bone, node, rest, model) in bones {
            let q = MotionRetarget.local(rest: rest, restInModel: model, turn: motion[bone], facing: facing)
            pose.setLocalRotation(simd_quatf(ix: Float(q.x), iy: Float(q.y), iz: Float(q.z), r: Float(q.w)), ofNode: node)
        }
        for f in fingers {
            let hand = f.left ? motion.leftFingers : motion.rightFingers
            let turn = BoneAngles(yaw: f.closes * hand.together, roll: f.bends * hand.curl * (1 + (f.points - 1) * hand.point))
            let q = MotionRetarget.local(rest: f.rest, restInModel: f.model, turn: turn, facing: facing)
            pose.setLocalRotation(simd_quatf(ix: Float(q.x), iy: Float(q.y), iz: Float(q.z), r: Float(q.w)), ofNode: f.node)
        }
        if let hips {
            let o = MotionRetarget.offset(motion.hipsOffset, parentInModel: hips.parent, facing: facing)
            pose.setLocalTranslation(hips.rest + SIMD3<Float>(Float(o.x), Float(o.y), Float(o.z)), ofNode: hips.node)
        }
    }

    public static func quat(_ q: simd_quatf) -> MotionQuaternion {
        MotionQuaternion(x: Double(q.imag.x), y: Double(q.imag.y), z: Double(q.imag.z), w: Double(q.real))
    }
}

/// The pose stream measured, one frame at a time, after the model's update (springs, constraints) has run.
public struct Live3DMotionMeasure {
    /// The round 4 bars (the lead's, 2026-12-19): measured over the clip's 8 s.
    public enum Bar {
        /// Each upper arm, at every frame where no gesture or variant has the arms (her idle), at least this far from
        /// the bind pose and from an A-pose (45° down). A wave raises the arm on purpose.
        public static let upperArmFromPose = 15.0
        /// The chest's pitch, highest minus lowest, degrees.
        public static let chestPitchRange = 1.5
        /// The hips' sideways travel, highest minus lowest, metres.
        public static let hipTravel = 0.01
        /// At least one wrist moves this far from where it was when she started talking, metres.
        public static let wristWhileTalking = 0.05
        /// No single mouth weight above this, ever.
        public static let viseme = 0.8
    }

    public struct Numbers: Sendable, Equatable {
        public var frames = 0
        public var talkingFrames = 0
        /// Frames with her arms in her idle (no gesture or variant): the arm angles below are over these.
        public var idleArmFrames = 0
        /// The smallest angle, over both arms and every idle-arm frame, between the upper arm and its bind-pose
        /// direction.
        public var upperArmFromBind = Double.infinity
        /// The smallest angle, over both arms and every idle-arm frame, between the upper arm and an A-pose (45° down,
        /// out to its side).
        public var upperArmFromAPose = Double.infinity
        /// The upper arms' mean angle below the horizontal over the idle-arm frames (an A-pose is 45, arms hanging
        /// straight 90).
        public var upperArmDrop = 0.0
        public var chestPitchRange = 0.0
        public var hipTravel = 0.0
        public var wristWhileTalking = 0.0
        public var maxViseme = 0.0

        public var failures: [String] {
            var out: [String] = []
            if upperArmFromBind < Bar.upperArmFromPose { out.append("upper arm \(Self.f1(upperArmFromBind))° from bind") }
            if upperArmFromAPose < Bar.upperArmFromPose { out.append("upper arm \(Self.f1(upperArmFromAPose))° from an A-pose") }
            if chestPitchRange < Bar.chestPitchRange { out.append("chest pitch range \(Self.f1(chestPitchRange))°") }
            if hipTravel < Bar.hipTravel { out.append("hip travel \(Self.f1(hipTravel * 100)) cm") }
            if wristWhileTalking < Bar.wristWhileTalking { out.append("wrist \(Self.f1(wristWhileTalking * 100)) cm while talking") }
            if maxViseme > Bar.viseme { out.append("a viseme at \(String(format: "%.2f", maxViseme))") }
            return out
        }

        /// One line for the UI test's status and Compile's log.
        public var summary: String {
            String(format: "frames %d, talking %d, idle arms %d; arms from bind %.1f deg, from A-pose %.1f deg, drop %.1f deg; chest pitch %.2f deg; hips %.1f cm; wrist talking %.1f cm; max viseme %.2f",
                   frames, talkingFrames, idleArmFrames, upperArmFromBind, upperArmFromAPose, upperArmDrop, chestPitchRange, hipTravel * 100,
                   wristWhileTalking * 100, maxViseme)
        }

        static func f1(_ x: Double) -> String { String(format: "%.1f", x) }
    }

    private let instance: VRMInstance
    private let arms: [(upper: Int, lower: Int, side: Double)]
    private let hands: [Int]
    private let hips: Int?
    private let chest: Int?
    /// The model's own axes in the world: left (her left), up, forward.
    private let left: SIMD3<Float>, up: SIMD3<Float>, forward: SIMD3<Float>
    private var bindArm: [SIMD3<Float>] = []
    private var drops: [Double] = []
    private var chestPitch: (lo: Double, hi: Double) = (.infinity, -.infinity)
    private var hipSide: (lo: Double, hi: Double) = (.infinity, -.infinity)
    private var wristStart: [SIMD3<Float>]?
    private var chestAtStart: simd_quatf?
    public private(set) var numbers = Numbers()

    /// Call with the model in its bind pose (before the first frame is applied, or after Live3DPoseDriver.rest()):
    /// the bind pose is read now.
    public init(_ instance: VRMInstance, facing: Double) {
        self.instance = instance
        let f = Float(facing)
        forward = SIMD3<Float>(0, 0, f)
        up = SIMD3<Float>(0, 1, 0)
        left = SIMD3<Float>(f, 0, 0)
        var arms: [(Int, Int, Double)] = []
        for (u, l, s) in [(HumanoidBone.leftUpperArm, HumanoidBone.leftLowerArm, 1.0), (.rightUpperArm, .rightLowerArm, -1)] {
            if let a = instance.node(for: u), let b = instance.node(for: l) { arms.append((a, b, s)) }
        }
        self.arms = arms
        hands = [HumanoidBone.leftHand, .rightHand].compactMap { instance.node(for: $0) }
        hips = instance.node(for: .hips)
        chest = instance.node(for: .upperChest) ?? instance.node(for: .chest)
        let pose = instance.pose
        bindArm = arms.map { simd_normalize(pose.worldPosition(ofNode: $0.1) - pose.worldPosition(ofNode: $0.0)) }
    }

    /// One frame. `armsIdle`: no gesture or variant has her arms (MotionTrace's gesture and variant are nil).
    public mutating func record(talking: Bool, armsIdle: Bool, mouth: Double) {
        let pose = instance.pose
        numbers.frames += 1
        numbers.maxViseme = max(numbers.maxViseme, mouth)
        if armsIdle { numbers.idleArmFrames += 1 }
        for (k, arm) in arms.enumerated() where armsIdle {
            let d = simd_normalize(pose.worldPosition(ofNode: arm.lower) - pose.worldPosition(ofNode: arm.upper))
            numbers.upperArmFromBind = min(numbers.upperArmFromBind, Self.angle(d, bindArm[k]))
            let out = left * Float(arm.side)
            let aPose = simd_normalize(out - up)
            numbers.upperArmFromAPose = min(numbers.upperArmFromAPose, Self.angle(d, aPose))
            drops.append(asin(Double(max(-1, min(1, -simd_dot(d, up))))) * 180 / .pi)
        }
        numbers.upperArmDrop = drops.reduce(0, +) / Double(max(1, drops.count))
        if let chest {
            // Her chest's turn since the first frame, applied to her forward: pitched up (+) or down (-) from level.
            // (The bone's own axes need not be the model's, so the turn is measured, not the bone's angles.)
            let q = pose.worldRotation(ofNode: chest)
            if chestAtStart == nil { chestAtStart = q }
            let fwd = (q * (chestAtStart ?? q).inverse).act(forward)
            let pitch = asin(Double(max(-1, min(1, simd_dot(fwd, up))))) * 180 / .pi
            chestPitch = (min(chestPitch.lo, pitch), max(chestPitch.hi, pitch))
            numbers.chestPitchRange = chestPitch.hi - chestPitch.lo
        }
        if let hips {
            let x = Double(simd_dot(pose.worldPosition(ofNode: hips), left))
            hipSide = (min(hipSide.lo, x), max(hipSide.hi, x))
            numbers.hipTravel = hipSide.hi - hipSide.lo
        }
        if talking {
            numbers.talkingFrames += 1
            let now = hands.map { pose.worldPosition(ofNode: $0) }
            if wristStart == nil { wristStart = now }
            for (a, b) in zip(now, wristStart ?? now) {
                numbers.wristWhileTalking = max(numbers.wristWhileTalking, Double(simd_distance(a, b)))
            }
        }
    }

    static func angle(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Double {
        acos(Double(max(-1, min(1, simd_dot(simd_normalize(a), simd_normalize(b)))))) * 180 / .pi
    }
}

/// The clip the app records (Live3DClip.swift), as a script: MotionDirector at seed 7, idle for 4 s, then her line on
/// the system voice's plan, 30 frames a second for 8 s.
public enum Live3DClipScript {
    public static let seed: UInt64 = 7
    public static let fps = 30.0
    public static let seconds = 8.0
    public static let talkAt = 4.0
    public static let line = "Hi! I'm right here, and I'm listening to you. Tell me about your day."

    /// The clip's frames played on `instance` with no renderer: the pose stream the recorder measures.
    public static func measure(_ instance: VRMInstance, facing: Double = 1) -> Live3DMotionMeasure.Numbers {
        let driver = Live3DPoseDriver(instance, facing: facing)
        var measure = Live3DMotionMeasure(instance, facing: facing)
        var director = MotionDirector(seed: seed, start: 0)
        director.body = driver.body
        driver.apply(director.frame(at: 0, input: MotionInput(state: .idle)))
        let dt = 1 / fps
        var clock = 0.0
        var planEnd = -1.0
        var said = false
        for k in 0..<Int(seconds * fps) {
            let t = Double(k) * dt
            clock += dt
            if !said, t >= talkAt {
                said = true
                let plan = SpeechPlanner.systemVoice(text: line, start: clock)
                director.speak(plan, now: clock)
                planEnd = plan.end
            }
            let talking = planEnd >= clock
            let frame = director.frame(at: clock, input: MotionInput(state: talking ? .talking : .idle))
            let open = driver.apply(frame)
            instance.update(deltaTime: dt)
            measure.record(talking: talking, armsIdle: frame.trace.gesture == nil && frame.trace.variant == nil, mouth: max(open, MotionExpression.mouth.map { frame[$0] }.max() ?? 0))
        }
        return measure.numbers
    }
}

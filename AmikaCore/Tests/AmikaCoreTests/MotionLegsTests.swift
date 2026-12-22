import Foundation
import Testing
@testable import AmikaCore

// Her feet on the ground (motion-clips item 3): MotionDirector's own output followed down each leg to the ankle and the
// toes, with a plain walk down the chain that shares no code with the solve. Times are made up (R-024).

private let seeds: [UInt64] = [1, 7, 42, 1234, 98765]
private typealias Place = (x: Double, y: Double, z: Double)

private func + (a: Place, b: Place) -> Place { (a.x + b.x, a.y + b.y, a.z + b.z) }
private func far(_ a: Place, _ b: Place) -> Double {
    ((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y) + (a.z - b.z) * (a.z - b.z)).squareRoot()
}
private func place(_ o: MotionOffset) -> Place { (o.x, o.y, o.z) }

/// Where each ankle and a point 12 cm ahead of it are, from the hips' rest place: left ankle, left toes, right ankle,
/// right toes.
private func feet(_ pose: MotionPose, _ body: MotionBody) -> [Place] {
    let hips = MotionQuaternion(pose[.hips])
    return [(body.left, MotionBone.leftUpperLeg, MotionBone.leftLowerLeg, MotionBone.leftFoot),
            (body.right, .rightUpperLeg, .rightLowerLeg, .rightFoot)].flatMap { leg, upper, lower, foot in
        let thigh = hips * MotionQuaternion(pose[upper])
        let shin = thigh * MotionQuaternion(pose[lower])
        let sole = shin * MotionQuaternion(pose[foot])
        let ankle = place(pose.hipsOffset) + hips.act(place(leg.thigh)) + thigh.act(place(leg.knee)) + shin.act(place(leg.ankle))
        return [ankle, ankle + sole.act((0, -0.05, 0.12))]
    }
}

private func run(_ seed: UInt64, _ state: PetState, seconds: Double = 120, body: MotionBody = .standard,
                 conditions: MotionConditions = MotionConditions(), each: (MotionPose) -> Void) {
    var director = MotionDirector(seed: seed, start: 0)
    director.body = body
    if state == .talking {
        director.speak(SpeechPlan(start: 0, end: seconds, stresses: stride(from: 0.5, to: seconds, by: 0.7).map { $0 },
                                  gestures: [GestureCue(gesture: .wave, wordTime: 10), GestureCue(gesture: .shrug, wordTime: 30)]), now: 0)
    }
    for i in 0...Int(seconds * 30) {
        let t = Double(i) / 30
        let voice = state == .talking ? MotionVoice(loudness: 0.5 + 0.4 * sin(t * 24), pitch: sin(t * 2)) : nil
        each(director.frame(at: t, input: MotionInput(state: state, voice: voice, conditions: conditions)).pose)
    }
}

/// The fastest any foot point goes, cm/s, and the farthest it gets from where it stood first, cm.
private func slide(_ poses: [MotionPose], _ body: MotionBody) -> (speed: Double, drift: Double) {
    let points = poses.map { feet($0, body) }
    var speed = 0.0, drift = 0.0
    for (i, now) in points.enumerated() {
        for k in now.indices {
            if i > 0 { speed = max(speed, far(now[k], points[i - 1][k]) * 30 * 100) }
            drift = max(drift, far(now[k], points[0][k]) * 100)
        }
    }
    return (speed, drift)
}

/// Legs of another build: long, the thighs leaning in, the shins back, the left a little longer.
private let other = MotionBody(
    left: .init(thigh: MotionOffset(x: 0.1, y: -0.05, z: 0.01), knee: MotionOffset(x: -0.02, y: -0.45, z: 0.01), ankle: MotionOffset(y: -0.44, z: -0.03)),
    right: .init(thigh: MotionOffset(x: -0.1, y: -0.05, z: 0.01), knee: MotionOffset(x: 0.02, y: -0.44, z: 0.01), ankle: MotionOffset(y: -0.44, z: -0.03)))!

@Suite("MotionLegs: her feet stay where they stand")
struct MotionLegsTests {
    @Test(arguments: seeds, [PetState.idle, .thinking, .talking, .listening])
    func herFeetDoNotSlide(seed: UInt64, state: PetState) {
        for body in [MotionBody.standard, other] {
            var poses: [MotionPose] = []
            run(seed, state, body: body) { poses.append($0) }
            let moved = slide(poses, body)
            // The brief's bar is 1 cm/s; solved, they do not move at all.
            #expect(moved.speed < 0.001 && moved.drift < 0.001, "feet at \(moved.speed) cm/s, \(moved.drift) cm away")
        }
    }

    /// The same frames with the legs only turned back by the pelvis's roll, as the layers did it: the check sees that.
    @Test(arguments: seeds) func theCheckSeesFeetThatOnlyStayLevel(seed: UInt64) {
        var poses: [MotionPose] = []
        run(seed, .idle) {
            var p = $0
            let back = BoneAngles(roll: -p[.hips].roll)
            for bone in [MotionBone.leftUpperLeg, .rightUpperLeg] { p[bone] = back }
            for bone in [MotionBone.leftLowerLeg, .leftFoot, .rightLowerLeg, .rightFoot] { p[bone] = .zero }
            poses.append(p)
        }
        let moved = slide(poses, .standard)
        #expect(moved.speed > 1 && moved.drift > 3, "feet at \(moved.speed) cm/s, \(moved.drift) cm away")
    }

    @Test(arguments: seeds) func herFeetStandInACareTurnToo(seed: UInt64) {
        var poses: [MotionPose] = []
        run(seed, .talking, conditions: MotionConditions(care: true)) { poses.append($0) }
        #expect(slide(poses, .standard).speed < 0.001)
    }

    @Test(arguments: seeds) func herKneesOnlyBendForwardAndHerHipsStayUp(seed: UInt64) {
        var most = 0.0
        run(seed, .idle, seconds: 600) { p in
            for bone in [MotionBone.leftLowerLeg, .rightLowerLeg] {
                #expect(p[bone].pitch > 2 && p[bone].pitch < 30, "\(bone) at \(p[bone].pitch)°")
                #expect(abs(p[bone].yaw) < 1 && abs(p[bone].roll) < 1, "\(bone) bends sideways")
                most = max(most, p[bone].pitch)
            }
            #expect(p.hipsOffset.y > -0.025 && p.hipsOffset.y <= 0, "hips \(p.hipsOffset.y * 100) cm up")
        }
        #expect(most > 12, "her free knee bends \(most)° at most: she stands like a post")
    }

    /// Moving off a pushed-out hip used to jump it across the middle, 6 mm in one frame.
    @Test(arguments: seeds) func herHipsNeverJump(seed: UInt64) {
        var last: MotionPose?
        run(seed, .idle, seconds: 600) { p in
            if let last {
                let step = far(place(p.hipsOffset), place(last.hipsOffset)) * 1000
                #expect(step < 3, "her hips went \(step) mm in one frame")
                #expect(abs(p[.hips].roll - last[.hips].roll) < 0.5)
            }
            last = p
        }
    }

    @Test func aBodyThatCannotStandIsRefused() {
        let leg = MotionBody.standard.left
        func body(_ l: MotionBody.Leg) -> MotionBody? { MotionBody(left: l, right: MotionBody.standard.right) }
        #expect(body(leg) == .standard)
        #expect(body(.init(thigh: leg.thigh, knee: .zero, ankle: leg.ankle)) == nil)
        #expect(body(.init(thigh: leg.thigh, knee: leg.knee, ankle: MotionOffset(y: .nan))) == nil)
        #expect(body(.init(thigh: leg.thigh, knee: leg.knee, ankle: MotionOffset(y: 0.4))) == nil)
        #expect(body(.init(thigh: leg.thigh, knee: MotionOffset(y: -35.3), ankle: leg.ankle)) == nil)
        #expect(body(.init(thigh: MotionOffset(x: .infinity), knee: leg.knee, ankle: leg.ankle)) == nil)
    }

    /// Hips far past what her legs can do: the numbers stay finite.
    @Test func hipsOutOfReachStayFinite() {
        for x in [-5.0, -0.8, 0, 0.8, 5] {
            var p = MotionPose()
            p.hipsOffset = MotionOffset(x: x, y: -x, z: x)
            p[.hips] = BoneAngles(pitch: 40 * x, yaw: 90 * x, roll: 30)
            let out = MotionLegs.planted(p, on: .standard)
            #expect(out.angles.allSatisfy { $0.pitch.isFinite && $0.yaw.isFinite && $0.roll.isFinite } && out.hipsOffset.y.isFinite)
        }
    }

    @Test func everyBoneHasItsTwin() {
        #expect(MotionBone.leftHand.mirror == .rightHand && MotionBone.rightFoot.mirror == .leftFoot && MotionBone.head.mirror == .head)
        #expect(MotionBone.allCases.allSatisfy { $0.mirror.mirror == $0 })
        #expect(MotionBone.allCases.filter { $0.mirror == $0 } == [.hips, .spine, .chest, .upperChest, .neck, .head])
    }
}

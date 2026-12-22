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

/// What her feet do over a run: the fastest a heel or the toes go over the floor while they are on it, cm/s; the farthest one
/// gets from where it stood first, cm; how high an ankle is lifted, cm; how many steps she takes; the lowest her toes get
/// under the floor, cm.
private struct Tread {
    var slide = 0.0, drift = 0.0, lift = 0.0, steps = 0, sunk = 0.0

    init(_ poses: [MotionPose], _ body: MotionBody) {
        let points = poses.map { feet($0, body) }
        guard let first = points.first else { return }
        for foot in [0, 2] {
            var up = false
            for (i, now) in points.enumerated() {
                let high = (now[foot].y - first[foot].y) * 100
                lift = max(lift, high)
                sunk = max(sunk, (first[foot + 1].y - now[foot + 1].y) * 100)
                if high > 0.05, !up { steps += 1 }
                up = high > 0.05
                for k in [foot, foot + 1] {
                    if i > 0, max(now[k].y, points[i - 1][k].y) < first[k].y + 5e-5 {
                        let last = points[i - 1][k]
                        slide = max(slide, hypot(now[k].x - last.x, now[k].z - last.z) * 30 * 100)
                    }
                    drift = max(drift, far(now[k], first[k]) * 100)
                }
            }
        }
    }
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
            let tread = Tread(poses, body)
            // The brief's bar is 1 cm/s; solved, a foot on the floor does not move at all.
            #expect(tread.slide < 0.3, "a foot on the floor at \(tread.slide) cm/s")
            // A step is a small one: the foot comes up a little, never goes through the floor, never wanders off.
            #expect(tread.lift < 4 && tread.sunk < 0.1 && tread.drift < 7, "\(tread)")
            // Two minutes hold four to six shifts of her weight; not every one is a step.
            #expect(tread.steps <= 6, "\(tread.steps) steps")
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
        #expect(Tread(poses, .standard).slide > 1)
    }

    @Test(arguments: seeds) func sheStepsNowAndThen(seed: UInt64) {
        var poses: [MotionPose] = []
        run(seed, .idle, seconds: 600) { poses.append($0) }
        let tread = Tread(poses, .standard)
        #expect((8...26).contains(tread.steps) && tread.lift > 1, "\(tread.steps) steps in ten minutes, \(tread.lift) cm up")
    }

    /// Her weight goes over on its own time, never with her words: the same seed steps at the same moments whether she
    /// talks through it or not.
    @Test(arguments: seeds) func herWeightAndStepsDoNotFollowHerWords(seed: UInt64) {
        var said: [MotionPose] = [], still: [MotionPose] = []
        run(seed, .talking) { said.append($0) }
        run(seed, .idle) { still.append($0) }
        for (a, b) in zip(said, still) {
            for (p, q) in zip(feet(a, .standard), feet(b, .standard)) { #expect(far(p, q) < 1e-6) }
        }
    }

    @Test(arguments: seeds) func herFeetStandInACareTurnToo(seed: UInt64) {
        var poses: [MotionPose] = []
        run(seed, .talking, conditions: MotionConditions(care: true)) { poses.append($0) }
        let tread = Tread(poses, .standard)
        #expect(tread.slide < 0.001 && tread.steps == 0)
    }

    @Test(arguments: seeds) func herKneesOnlyBendForwardAndHerHipsStayUp(seed: UInt64) {
        var most = 0.0
        run(seed, .idle, seconds: 600) { p in
            for bone in [MotionBone.leftLowerLeg, .rightLowerLeg] {
                #expect(p[bone].pitch > 2 && p[bone].pitch < 48, "\(bone) at \(p[bone].pitch)°")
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

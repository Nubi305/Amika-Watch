import Foundation
import Testing
@testable import AmikaCore

@Suite("MotionRetarget: MotionDirector's turns on normalized and VRoid-style bones")
struct MotionRetargetTests {
    private func close(_ a: MotionQuaternion, _ b: MotionQuaternion, _ tol: Double = 1e-9) -> Bool {
        // q and -q are the same rotation.
        let d = a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w
        return abs(abs(d) - 1) < tol
    }

    /// A made-up rest rotation: angle `deg` about a normalized axis.
    private func rot(_ deg: Double, _ ax: Double, _ ay: Double, _ az: Double) -> MotionQuaternion {
        let n = (ax * ax + ay * ay + az * az).squareRoot(), h = deg * .pi / 360
        return MotionQuaternion(x: ax / n * sin(h), y: ay / n * sin(h), z: az / n * sin(h), w: cos(h))
    }

    @Test func aNormalizedBoneTakesTheTurnAsItsLocalRotation() {
        let turn = BoneAngles(pitch: 12, yaw: -30, roll: 7)
        let local = MotionRetarget.local(rest: .identity, restInModel: .identity, turn: turn)
        #expect(close(local, MotionQuaternion(turn)))
    }

    @Test func noTurnLeavesAnyBoneAtItsRest() {
        let rest = rot(73, 0.3, -1, 0.6), model = rot(-41, 1, 0.2, 0.1)
        #expect(close(MotionRetarget.local(rest: rest, restInModel: model, turn: .zero), rest))
    }

    @Test func downAChainEachBoneEndsTurnedAboutTheModelsAxes() {
        // Three bones with skewed rests, like the VRoid sample's spine, neck and head.
        let rests = [rot(25, 1, 0, 0), rot(-80, 0.2, 1, 0.4), rot(120, 0.5, 0.5, 0.7)]
        var restModel: [MotionQuaternion] = []
        var acc = MotionQuaternion.identity
        for r in rests { acc = acc * r; restModel.append(acc) }
        let turns = [BoneAngles(pitch: 5, yaw: 3), BoneAngles(yaw: -20, roll: 4), BoneAngles(pitch: -9, yaw: 15, roll: -6)]
        var model = MotionQuaternion.identity, expected = MotionQuaternion.identity
        for i in 0..<3 {
            model = model * MotionRetarget.local(rest: rests[i], restInModel: restModel[i], turn: turns[i])
            expected = expected * MotionQuaternion(turns[i])
            // What a normalized model gets: the turns so far, then the bone's own rest.
            #expect(close(model, expected * restModel[i], 1e-9))
        }
    }

    @Test func aYawTurnsTheHeadsFrontTowardHerLeft() {
        // Her head's front is +Z in the model; a +30 yaw must send it toward +X, whatever the head's rest.
        let rest = rot(97, 0.4, 0.5, 0.4)
        let local = MotionRetarget.local(rest: rest, restInModel: rest, turn: BoneAngles(yaw: 30))
        // The head's front in its own axes at rest, then in the model after the turn.
        let frontLocal = rest.inverse.act((0, 0, 1))
        let front = local.act(frontLocal)
        #expect(abs(front.x - sin(30 * Double.pi / 180)) < 1e-9 && abs(front.z - cos(30 * Double.pi / 180)) < 1e-9)
    }

    @Test func aModelFacingMinusZTurnsTheSameWayOnHer() {
        // Facing -Z her left is -X: a +30 yaw sends her front (-Z) toward -X.
        let local = MotionRetarget.local(rest: .identity, restInModel: .identity, turn: BoneAngles(yaw: 30), facing: -1)
        let front = local.act((0, 0, -1))
        #expect(front.x < -0.49 && front.z < -0.86)
    }

    @Test func theHipsOffsetLandsInTheParentsSpace() {
        let parent = rot(90, 0, 1, 0)
        let o = MotionRetarget.offset(MotionOffset(x: 0.02, y: 0.01), parentInModel: parent)
        // Turned back by the parent's rest, then turned forward again, it is the offset in her axes.
        let back = parent.act(o)
        #expect(abs(back.x - 0.02) < 1e-12 && abs(back.y - 0.01) < 1e-12 && abs(back.z) < 1e-12)
    }

    @Test func storedFloatsAreNormalizedFirst() {
        let rest = MotionQuaternion(x: 0, y: 0, z: 0, w: 0.9999)
        let local = MotionRetarget.local(rest: rest, restInModel: rest, turn: BoneAngles(roll: 10))
        #expect(abs(local.x * local.x + local.y * local.y + local.z * local.z + local.w * local.w - 1) < 1e-12)
    }
}

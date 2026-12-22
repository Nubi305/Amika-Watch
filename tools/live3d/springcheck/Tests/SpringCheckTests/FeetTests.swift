import Foundation
import Testing
import VRMKit
import VRMKitRuntime
import AmikaCore
import Live3DTune
import SIMDCompat

/// Her feet on the made-up models themselves: MotionDirector's frames put on as the app puts them, the foot and toe
/// joints read back from the model.
@Suite("Her feet stand still on a model")
struct FeetTests {
    /// The fastest a foot or toe joint goes over a minute while it is on the floor (no more than
    /// 0.3 mm up; a small step lifts it), cm/s, and the farthest it gets from where it stood, cm.
    func slide(_ instance: VRMInstance, _ body: MotionBody, state: PetState) -> (speed: Double, drift: Double) {
        let driver = Live3DPoseDriver(instance, facing: 1)
        let nodes = [HumanoidBone.leftFoot, .leftToes, .rightFoot, .rightToes].compactMap { instance.node(for: $0) }
        var director = MotionDirector(seed: 7, start: 0)
        director.body = body
        var first: [SIMD3<Float>] = [], last: [SIMD3<Float>] = [], speed: Float = 0, drift: Float = 0
        for i in 0..<1800 {
            driver.apply(director.frame(at: Double(i) / 30, input: MotionInput(state: state)).pose)
            let now = nodes.map { instance.pose.worldPosition(ofNode: $0) }
            if first.isEmpty { first = now }
            for k in now.indices {
                if !last.isEmpty, max(now[k].y, last[k].y) < first[k].y + 0.0003 {
                    speed = max(speed, hypot(now[k].x - last[k].x, now[k].z - last[k].z) * 30 * 100)
                }
                drift = max(drift, simd_distance(now[k], first[k]) * 100)
            }
            last = now
        }
        driver.rest()
        return (nodes.count == 4 ? Double(speed) : .infinity, Double(drift))
    }

    @Test(arguments: [testHumanoid, testRig]) func feetStandOnTheModelsOwnLegs(path: String) async throws {
        let (instance, _) = try await load(path)
        let body = Live3DPoseDriver(instance, facing: 1).body
        #expect(body != .standard)
        for state in [PetState.idle, .thinking, .listening] {
            let own = slide(instance, body, state: state)
            #expect(own.speed < 0.3 && own.drift < 7, "\(state): \(own.speed) cm/s, \(own.drift) cm")
            // Before the app hands the model's legs over, the standard ones: still inside the brief's 1 cm/s.
            let standard = slide(instance, .standard, state: state)
            print("feet", URL(fileURLWithPath: path).lastPathComponent, state, "own legs", own, "standard legs", standard)
            #expect(standard.speed < 1, "\(state) on standard legs: \(standard.speed) cm/s, \(standard.drift) cm")
        }
    }
}

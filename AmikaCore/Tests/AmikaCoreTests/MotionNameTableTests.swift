import Foundation
import Testing
@testable import AmikaCore

// MotionBone's names and mirrors, and MotionExpression's presets, are tables built once (ci-green: reflection on every
// call held the macOS test pool, Compiles 50966845757 and 50956552280). They must say exactly what the old reflection
// rule said, and be cheap enough for a frame.
@Suite("Motion names: tables built once, the same as the reflection rule")
struct MotionNameTableTests {
    @Test func everyBoneKeepsItsVRMNameAndItsMirror() {
        for (index, bone) in MotionBone.allCases.enumerated() {
            #expect(bone.rawValue == index)  // the tables are indexed by rawValue
            let name = String(describing: bone)
            #expect(bone.vrmName == name)
            let twin = name.hasPrefix("left") ? "right" + name.dropFirst(4)
                : name.hasPrefix("right") ? "left" + name.dropFirst(5) : name
            #expect(bone.mirror.vrmName == twin, "\(name)'s mirror")
            #expect(bone.mirror.mirror == bone)
        }
        #expect(MotionBone.leftUpperArm.mirror == .rightUpperArm && MotionBone.rightFoot.mirror == .leftFoot)
        #expect(MotionBone.head.mirror == .head && MotionBone.hips.vrmName == "hips")
    }

    @Test func everyExpressionKeepsItsPresetName() {
        for (index, expression) in MotionExpression.allCases.enumerated() {
            #expect(expression.rawValue == index)
            #expect(expression.vrmPreset == String(describing: expression))
        }
        #expect(MotionExpression.surprised.vrmPreset == "surprised")
    }

    /// A frame mirrors poses more than once; 100,000 mirrored poses (2.2 million mirror lookups) took minutes with
    /// reflection on a debug build and take well under the bound now. Generous: a bound, not a benchmark.
    @Test func mirroringIsCheapEnoughForAFrame() {
        var pose = MotionPose()
        pose[.leftUpperArm] = BoneAngles(pitch: 10, yaw: 20, roll: -72)
        let start = Date()
        for _ in 0..<100_000 { pose = pose.mirrored() }
        let seconds = Date().timeIntervalSince(start)
        #expect(pose[.leftUpperArm] == BoneAngles(pitch: 10, yaw: 20, roll: -72))  // an even number of mirrors
        #expect(seconds < 60, "100,000 mirrored poses took \(seconds) s")
    }
}

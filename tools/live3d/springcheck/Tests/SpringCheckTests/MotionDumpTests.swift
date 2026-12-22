import Foundation
import Testing
import AmikaCore
@testable import springcheck

@Suite("The motion dump tools/live3d/motion_judge.py reads")
struct MotionDumpTests {
    @Test func aRunIsTheDirectorsOwnPosesAndTheSameEveryTime() {
        let a = MotionDump.run("idle/7", state: .idle, seconds: 3, seed: 7)
        #expect(a.frames.count == 91 && a.playing.count == 91)
        #expect(a.frames.allSatisfy { $0.count == MotionBone.allCases.count * 3 + 3 })
        #expect(a.frames == MotionDump.run("idle/7", state: .idle, seconds: 3, seed: 7).frames)
        #expect(a.frames != MotionDump.run("idle/8", state: .idle, seconds: 3, seed: 8).frames)
        var director = MotionDirector(seed: 7, start: 0)
        director.body = MotionDump.body
        #expect(a.frames[0] == MotionDump.row(director.frame(at: 0, input: MotionInput(state: .idle, voice: nil)).pose))
    }

    @Test func theBonesAreInTheOrderTheJudgeReads() {
        // motion_import.BONES, written out there: a bone added or moved in Swift must be added or moved in both.
        #expect(MotionBone.allCases.map { "\($0)" } == [
            "hips", "spine", "chest", "upperChest", "neck", "head", "leftEye", "rightEye",
            "leftShoulder", "leftUpperArm", "leftLowerArm", "leftHand",
            "rightShoulder", "rightUpperArm", "rightLowerArm", "rightHand",
            "leftUpperLeg", "leftLowerLeg", "leftFoot", "rightUpperLeg", "rightLowerLeg", "rightFoot"])
    }
}

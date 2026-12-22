import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/alive-body.md step 1: her full body: its skeleton and springs (AliveBody.swift) and the
// life layer AliveDirector now drives (BodyLife). Every hour here is made up and passed in (R-024).
@Suite("Alive body")
struct AliveBodyTests {
    static func run(_ director: inout AliveDirector, from: Double = 0, seconds: Double, fps: Double = 30,
                    state: PetState, conditions: AliveConditions = AliveConditions()) -> [AliveFrame] {
        (0..<Int(seconds * fps)).map { director.frame(at: from + Double($0) / fps, state: state, conditions: conditions) }
    }

    // MARK: skeleton

    @Test func twoBoneReachesATargetInReachWithBothBonesTheirLength() {
        let root = VPoint(0, 0)
        for target in [VPoint(30, 60), VPoint(-40, 20), VPoint(10, -70), VPoint(0, 95)] {
            for sign in [1.0, -1] {
                let r = TwoBone.solve(root: root, target: target, a: 54, b: 50, bendSign: sign)
                #expect(abs((r.end - target).length) < 1e-6)
                #expect(abs((r.joint - root).length - 54) < 1e-6)
                #expect(abs((r.end - r.joint).length - 50) < 1e-6)
            }
        }
    }

    @Test func twoBoneMeetsATargetOutOfReachAtFullStretch() {
        let r = TwoBone.solve(root: VPoint(0, 0), target: VPoint(0, 500), a: 54, b: 50, bendSign: 1)
        #expect(abs(r.end.y - 104) < 1e-3 && abs(r.end.x) < 1e-3)
        #expect(abs(r.joint.x) < 0.05)   // straight
    }

    @Test func twoBoneBendSignPicksTheSide() {
        // Root -> target straight down: +1 bends to the screen left of the line (clockwise from "down" in y-down).
        let plus = TwoBone.solve(root: VPoint(0, 0), target: VPoint(0, 80), a: 54, b: 50, bendSign: 1)
        let minus = TwoBone.solve(root: VPoint(0, 0), target: VPoint(0, 80), a: 54, b: 50, bendSign: -1)
        #expect(plus.joint.x < 0 && minus.joint.x > 0)
    }

    @Test func clothSpringTrailsOvershootsAndSettles() {
        var spring = BodySpring(omega: 6, zeta: 0.3)
        var peak = 0.0
        for _ in 0..<60 { spring.step(toward: 10, dt: 1.0 / 60); peak = max(peak, spring.value) }
        #expect(peak > 10.5)   // it overshoots (underdamped), like a skirt
        for _ in 0..<600 { spring.step(toward: 10, dt: 1.0 / 60) }
        #expect(abs(spring.value - 10) < 0.05)   // and settles
    }

    @Test func springIsTheSameAtAnyFrameRate() {
        var a = BodySpring(omega: 6, zeta: 0.3), b = BodySpring(omega: 6, zeta: 0.3)
        for _ in 0..<60 { a.step(toward: 5, dt: 1.0 / 60) }
        for _ in 0..<15 { b.step(toward: 5, dt: 1.0 / 15) }
        #expect(abs(a.value - b.value) < 0.01)
    }

    // MARK: the life layer

    @Test func sheShiftsHerWeightWithinFifteenSecondsAndTheSkirtFollowsThenSettles() {
        var director = AliveDirector(seed: 7, start: 0)
        let frames = Self.run(&director, seconds: 30, state: .idle)
        let weights = frames.map(\.body.weight)
        #expect(weights.contains { abs($0) > 0.5 })
        #expect(frames.prefix(15 * 30).contains { abs($0.body.weight) > 0.5 })
        #expect(frames.contains { abs($0.body.skirtSwing) > 0.05 })   // the hips moved: the skirt swung
        #expect(frames.allSatisfy { abs($0.body.skirtSwing) <= 10 && abs($0.body.hairSwing) <= 14 })
    }

    @Test func theSameSeedGivesTheSameBody() {
        var a = AliveDirector(seed: 42, start: 0), b = AliveDirector(seed: 42, start: 0)
        #expect(Self.run(&a, seconds: 20, state: .idle).map(\.body) == Self.run(&b, seconds: 20, state: .idle).map(\.body))
    }

    @Test func sheFidgetsWhenIdleButNotWhileTheyAreTalkingToHer() {
        var idle = AliveDirector(seed: 3, start: 0)
        let idleFrames = Self.run(&idle, seconds: 300, state: .idle)
        #expect(idleFrames.contains { $0.body.fidget != nil })
        var listening = AliveDirector(seed: 3, start: 0)
        let heard = Self.run(&listening, seconds: 60, state: .listening)
        #expect(heard.allSatisfy { $0.body.fidget == nil })
        #expect(heard.last.map { $0.body.leanIn > 0.9 } == true)   // she leans in while they speak
    }

    @Test func aMorningBringsOneStretchSoonAfterSheAppears() {
        var director = AliveDirector(seed: 11, start: 0)
        let frames = Self.run(&director, seconds: 6, state: .idle, conditions: AliveConditions(hour: 7.5))
        let stretching = frames.filter { $0.body.fidget == .stretch }
        #expect(!stretching.isEmpty)
        // Both hands go up over her head (above her shoulders) during it.
        #expect(stretching.contains { $0.body.handLeft.y < 100 && $0.body.handRight.y < 100 })
        var afternoon = AliveDirector(seed: 11, start: 0)
        #expect(Self.run(&afternoon, seconds: 6, state: .idle, conditions: AliveConditions(hour: 15)).allSatisfy {
            $0.body.fidget != .stretch
        })
    }

    @Test func lateAtNightSheIsSleepyHeavyLidsAndASlowerBreath() {
        #expect(AliveDirector.breathLength(hour: 2) > AliveDirector.breathLength(hour: 14))
        var night = AliveDirector(seed: 5, start: 0)
        let frames = Self.run(&night, seconds: 10, state: .idle, conditions: AliveConditions(hour: 1.5))
        #expect(frames.allSatisfy { $0.eyeOpenness <= 0.72 + 1e-9 })
        var day = AliveDirector(seed: 5, start: 0)
        #expect(Self.run(&day, seconds: 10, state: .idle, conditions: AliveConditions(hour: 13)).contains { $0.eyeOpenness == 1 })
        // Not while she talks: then she is awake for them.
        var talkingAtNight = AliveDirector(seed: 5, start: 0)
        #expect(Self.run(&talkingAtNight, seconds: 4, state: .talking, conditions: AliveConditions(hour: 1.5))
            .contains { $0.eyeOpenness == 1 })
    }

    @Test func aTouchDrawsHerEyesThenLetsGo() {
        var director = AliveDirector(seed: 9, start: 0)
        _ = Self.run(&director, seconds: 1, state: .idle)
        director.attend(x: 0.9, y: -0.4, at: 1)
        let during = director.frame(at: 1.5, state: .idle)
        #expect(during.gazeX == 0.9 && during.gazeY == -0.4)
        let after = director.frame(at: 1 + BodyLife.attentionTime + 0.5, state: .idle)
        #expect(after.gazeX != 0.9)
    }

    @Test func calmConditionsAndSleepGiveTheBodyAtRest() {
        for conditions in [AliveConditions(reduceMotion: true), AliveConditions(lowPower: true),
                           AliveConditions(luminanceReduced: true)] {
            var director = AliveDirector(seed: 1, start: 0)
            let frames = Self.run(&director, seconds: 20, state: .idle, conditions: conditions)
            // Reduce Motion and Low Power keep her breath (MOTION_SPEC), nothing else; Always On is a still.
            #expect(frames.allSatisfy { var b = $0.body; if !conditions.luminanceReduced { b.breath = 0 }; return b == .rest }, "\(conditions)")
        }
        var asleep = AliveDirector(seed: 1, start: 0)
        #expect(Self.run(&asleep, seconds: 20, state: .sleeping, conditions: AliveConditions(hour: 2)).allSatisfy { $0.body == .rest })
    }

    @Test func theRaisedHandStateRaisesHerOwnHand() {
        let raised = PetState.allCases.filter { PetLook.of($0).extra == .raisedHand }
        for state in raised {
            #expect(AliveDirector.still(state).body.handRight.y < 120, "\(state)")
        }
    }

    @Test func theBodyRedrawsAtSixtyAndPausesLikeTheFace() {
        #expect(AliveDirector.bodyFrameInterval(state: .idle, speaking: false, conditions: AliveConditions()) == 1.0 / 60)
        #expect(AliveDirector.bodyFrameInterval(state: .idle, speaking: false, conditions: AliveConditions(reduceMotion: true)) == 1.0 / 15)
        #expect(AliveDirector.bodyFrameInterval(state: .talking, speaking: true, conditions: AliveConditions(lowPower: true)) == 1.0 / 15)
        #expect(AliveDirector.bodyFrameInterval(state: .idle, speaking: false, conditions: AliveConditions(luminanceReduced: true)) == nil)
    }

    // MARK: the framings

    /// Frames worth checking: every state over 40 s (fidgets, a stretch, weight shifts), at a morning hour.
    static func sampleFrames() -> [AliveFrame] {
        var out: [AliveFrame] = []
        for state in PetState.allCases {
            for seed in [1, 2] as [UInt64] {
                var director = AliveDirector(seed: seed, start: 0)
                out += Self.run(&director, seconds: 40, fps: 10, state: state, conditions: AliveConditions(hour: 7))
            }
            out.append(AliveDirector.still(state))
        }
        return out
    }

    /// Her joints, not a drawing: her head's 100-unit box (hair included, 8 to 92) and her wrists.
    @Test func herHeadIsNeverCutOffAndHerHandsStayInFrame() {
        for framing in BodyFraming.allCases {
            for f in Self.sampleFrames() {
                let joints = BodyJoints.posed(f)
                for corner in [VPoint(12, 8), VPoint(88, 8), VPoint(12, 88), VPoint(88, 88)] {
                    let p = joints.head.apply(corner)
                    #expect(framing.view.contains(VRect(x: p.x, y: p.y, width: 0, height: 0)), "\(framing) \(f.state) head \(p)")
                }
                guard framing.showsHands else { continue }
                for p in [joints.wristLeft, joints.wristRight] {
                    #expect(framing.view.contains(VRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)), "\(framing) \(f.state) hand \(p)")
                }
            }
        }
    }

    @Test func herFeetAreInTheFullFrame() {
        for f in Self.sampleFrames().prefix(400) {
            let joints = BodyJoints.posed(f)
            for p in [joints.ankleLeft, joints.ankleRight] {
                #expect(BodyFraming.full.view.contains(VRect(x: p.x - 10, y: p.y, width: 20, height: 24)), "\(f.state) \(p)")
            }
        }
    }
}

// docs/briefs/alive-body.md, "care turns stay calm": on a flagged turn her body makes no playful move.
@Suite("Alive body care turn")
struct AliveBodyCareTests {
    @Test func aCareTurnShowsNoFidgetStretchWeightShiftOrTouchGlance() {
        for state in [PetState.idle, .happy, .talking, .waitingForYou] {
            var director = AliveDirector(seed: 3, start: 0)
            // A morning hour, so a stretch would come at 1.5 s without care.
            let care = AliveConditions(hour: 7.5, care: true)
            director.attend(x: 1, y: -1, at: 0.5)
            let frames = AliveBodyTests.run(&director, seconds: 60, state: state, conditions: care)
            #expect(frames.allSatisfy { $0.body.fidget == nil }, "\(state)")
            #expect(frames.allSatisfy { $0.body.weight == 0 && $0.body.hipX == 0 }, "\(state)")
            // Her hands stay where the state's still has them (the waiting state's raised hand is its look, not play).
            let still = BodyPose.still(state)
            #expect(frames.allSatisfy { $0.body.handLeft == still.handLeft && $0.body.handRight == still.handRight }, "\(state)")
            #expect(frames.allSatisfy { !($0.gazeX == 1 && $0.gazeY == -1) }, "\(state)")
            // Still alive: she breathes.
            #expect(frames.contains { $0.body.breath > 0.5 }, "\(state)")
        }
    }
}

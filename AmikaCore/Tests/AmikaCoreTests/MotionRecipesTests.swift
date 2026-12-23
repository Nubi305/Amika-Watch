import Foundation
import Testing
@testable import AmikaCore

// The lead's research recipes for her 3D motion (docs/research/REPO_SWEEP_2026-12.md section 3; ideas and numbers
// only, no code copied): Live2D's idle sines, uneven blinks and gaze spread; TalkingHead's stances, eye-contact
// chances, skewed timers and smoothing; HeadTTS's mouth timing from Kokoro; AIRI's emotion blends, mouth nudge,
// blink pause and idle eye-jump bands; ChatdollKit's gesture tags. Times are made up (R-024).

private let seeds: [UInt64] = [1, 7, 42, 1234, 98765]

@Suite("Motion recipes: idle drift, blinks, gaze")
struct MotionIdleRecipeTests {
    @Test(arguments: seeds)
    func theIdleSinesKeepTheirPeriodsAndStaySmall(seed: UInt64) {
        let layer = IdleSineLayer(seed: seed)
        #expect(abs(layer.yaw.frequency - 1 / 6.5345) < 1e-12)
        #expect(abs(layer.pitch.frequency - 1 / 3.5345) < 1e-12)
        #expect(abs(layer.roll.frequency - 1 / 5.5345) < 1e-12)
        #expect(abs(layer.body.frequency - 1 / 15.5345) < 1e-12)
        var most = (yaw: 0.0, pitch: 0.0, roll: 0.0, body: 0.0)
        for i in 0..<6000 {
            var p = MotionPose()
            layer.add(at: Double(i) / 10, to: &p)
            most.yaw = max(most.yaw, abs(p[.neck].yaw + p[.head].yaw))
            most.pitch = max(most.pitch, abs(p[.neck].pitch + p[.head].pitch))
            most.roll = max(most.roll, abs(p[.neck].roll + p[.head].roll))
            most.body = max(most.body, abs(p[.spine].yaw + p[.chest].yaw))
        }
        // Visible but small: each reaches most of its size and never passes it.
        #expect(most.yaw > 1.0 && most.yaw <= 1.5 + 1e-9)
        #expect(most.pitch > 0.5 && most.pitch <= 0.8 + 1e-9)
        #expect(most.roll > 0.6 && most.roll <= 1.0 + 1e-9)
        #expect(most.body > 0.25 && most.body <= 0.4 + 1e-9)
    }

    @Test func aBlinkClosesForATenthIsShutForAHalfTenthAndOpensOverOneAndAHalf() {
        var layer = BlinkLayer(seed: 3, start: 0)
        layer.request(at: 100, length: 0.3)
        func at(_ t: Double) -> Double { var l = layer; return l.value(at: t, phase: .idle) }
        #expect(at(100.05) > 0 && at(100.05) < 0.5)
        #expect(at(100.099) < 1)
        #expect(at(100.101) == 1 && at(100.149) == 1)
        #expect(at(100.151) < 1 && at(100.151) > 0.95)
        #expect(at(100.225) > 0.2 && at(100.225) < 0.5)
        #expect(at(100.301) == 0)
    }

    @Test(arguments: seeds)
    func whileItsExpressionBlendsNoBlinkStarts(seed: UInt64) {
        var layer = BlinkLayer(seed: seed, start: 0)
        var started = false
        for i in 0..<1000 {
            let t = Double(i) / 100
            if layer.value(at: t, phase: .idle, paused: true) > 0 { started = true }
        }
        #expect(!started)
        // Unpaused, the one that waited comes at once.
        #expect((0..<30).contains { i in layer.value(at: 10 + Double(i) / 100, phase: .idle) > 0 })
    }

    @Test func theIdleEyeJumpBandsSumToOneAndSpanPointEightToFourPointEightSeconds() {
        #expect(abs(GazeLayer.idleGapBands.reduce(0, +) - 1) < 1e-12)
        #expect(GazeLayer.idleGapBands.count == 10)
        var random = AliveRandom(seed: 5)
        let gaps = (0..<5000).map { _ in GazeLayer.idleGap(&random) }
        #expect(gaps.allSatisfy { (0.8...4.8).contains($0) })
        let mean = gaps.reduce(0, +) / Double(gaps.count)
        #expect((2.4...2.9).contains(mean), "mean idle gap \(mean) s")
        // Skewed: more short waits than long.
        #expect(gaps.filter { $0 < 2.8 }.count > gaps.filter { $0 >= 2.8 }.count)
    }

    /// The share of gaze decisions that land on the person, by phase.
    private func eyeContact(seed: UInt64, phase: MotionPhase) -> Double {
        var gaze = GazeLayer(seed: seed, start: 0)
        var on = 0, all = 0
        for i in 0..<(1800 * 20) {
            let shifts = gaze.update(at: Double(i) / 20, phase: phase, speechEnd: nil, calm: false)
            if !shifts.isEmpty { all += 1; if gaze.lookingAtPerson { on += 1 } }
        }
        return Double(on) / Double(max(1, all))
    }

    @Test(arguments: seeds)
    func idleOneGlanceInFiveIsAtThePersonSpeakingOneInTwo(seed: UInt64) {
        let idle = eyeContact(seed: seed, phase: .idle), talking = eyeContact(seed: seed, phase: .talking)
        #expect((0.13...0.27).contains(idle), "idle eye contact \(idle)")
        #expect((0.42...0.58).contains(talking), "talking eye contact \(talking)")
    }

    @Test(arguments: seeds)
    func theBodyTakesAQuarterOfABigHeadTurn(seed: UInt64) {
        var gaze = GazeLayer(seed: seed, start: 0)
        var checked = 0
        for i in 0..<(300 * 20) {
            let t = Double(i) / 20
            _ = gaze.update(at: t, phase: .thinking, speechEnd: nil, calm: false)
            var p = MotionPose()
            gaze.add(at: t, extraHeadYaw: 0, extraHeadPitch: 0, to: &p)
            let total = MotionDirector.headTurn(p).yaw, body = p[.spine].yaw + p[.chest].yaw
            if abs(total) > 4 {
                #expect(abs(body - GazeLayer.bodyShare * total) < 1e-9)
                checked += 1
            }
        }
        #expect(checked > 100)
    }
}

@Suite("Motion recipes: stances and emotion")
struct MotionStanceEmotionTests {
    @Test(arguments: seeds)
    func sheMovesBetweenSideHipAndStraightStancesOnASkewedTimer(seed: UInt64) {
        var layer = WeightShiftLayer(seed: seed, start: 0)
        var stances: [WeightShiftLayer.Stance] = [], gaps: [Double] = []
        var lastStart = layer.start
        for i in 0..<(3600 * 10) {
            _ = layer.stance(at: Double(i) / 10, allowed: true)
            if layer.start != lastStart {
                if lastStart > 0 { gaps.append(layer.start - lastStart) }
                lastStart = layer.start
                stances.append(layer.stance)
            }
        }
        #expect(Set(stances.map { "\($0)" }) == ["side", "hip", "straight"])
        for (a, b) in zip(stances, stances.dropFirst()) { #expect(!(a == .straight && b == .straight)) }
        #expect(gaps.allSatisfy { WeightShiftLayer.interval.contains($0) })
        let sorted = gaps.sorted(), median = sorted[sorted.count / 2]
        #expect(median < 25, "median wait \(median) s: the timer should favour short waits")
    }

    @Test func theHipStancePushesTheHipFurtherThanTheSideStance() {
        let side = WeightShiftLayer.pose(0.8), hip = WeightShiftLayer.pose(0.8, pop: 1)
        #expect(hip.hipsOffset.x > side.hipsOffset.x && hip[.hips].roll > side[.hips].roll)
        // Standing on her feet, the free leg (her right, weight on her left) bends more at the knee, the other does not.
        let sideLegs = MotionLegs.planted(side, on: .standard), hipLegs = MotionLegs.planted(hip, on: .standard)
        #expect(hipLegs[.rightLowerLeg].pitch > sideLegs[.rightLowerLeg].pitch + 2)
        #expect(sideLegs[.rightLowerLeg].pitch > sideLegs[.leftLowerLeg].pitch + 2)
        #expect(abs(hipLegs[.leftLowerLeg].pitch - sideLegs[.leftLowerLeg].pitch) < 2)
    }

    /// How long `state`'s emotion takes to reach 90% of its weight from neutral.
    private func rise(_ state: PetState, _ e: MotionExpression) -> Double {
        var director = MotionDirector(seed: 4, start: 0)
        _ = director.frame(at: 0, input: MotionInput(state: .idle))
        let goal = MotionDirector.emotion(for: state)[e.rawValue]
        for i in 1...3000 {
            let t = Double(i) / 1000
            if director.frame(at: t, input: MotionInput(state: state))[e] >= 0.9 * goal { return t }
        }
        return .infinity
    }

    @Test func surprisedBlendsFasterThanHappyAndNeutralSlowest() {
        let surprised = rise(.waitingForYou, .surprised), happy = rise(.happy, .happy)
        #expect(surprised < happy, "surprised \(surprised) s, happy \(happy) s")
        #expect(happy < 0.4, "happy took \(happy) s")
        // Back to neutral at neutral's 0.6 s pace, and it snaps to exactly zero.
        var director = MotionDirector(seed: 4, start: 0)
        var t = 0.0
        while t < 3 { t += 0.01; _ = director.frame(at: t, input: MotionInput(state: .happy)) }
        var back = 0.0
        while t < 6 {
            t += 0.01
            let w = director.frame(at: t, input: MotionInput(state: .idle))[.happy]
            if back == 0, w <= 0.1 * 0.7 { back = t - 3 }
            if t > 5.5 { #expect(w == 0) }
        }
        #expect(back > happy, "neutral took \(back) s, happy \(happy) s")
    }

    @Test func herEmotionNudgesHerMouthAndStaysUnderTheCap() {
        var director = MotionDirector(seed: 4, start: 0)
        var frame = director.frame(at: 0, input: MotionInput(state: .happy))
        for i in 1...300 { frame = director.frame(at: Double(i) / 100, input: MotionInput(state: .happy)) }
        #expect(abs(frame[.aa] - 0.2) < 0.01, "happy's aa \(frame[.aa])")
        #expect(frame[.happy] <= MotionDirector.emotionCap)
        let nudge = MotionDirector.mouthNudge([0, 0, 0, 0, 0, 0, 1, 0, 1, 0])
        #expect(nudge.allSatisfy { $0 <= MotionMouth.cap })
        #expect(nudge[4] > 0 && nudge[1] == 0)
    }
}

@Suite("Motion recipes: Kokoro mouth timing and gesture tags")
struct MotionSpeechRecipeTests {
    @Test func lengthStretchesTheShapeBeforeItAndAStressMarkTakesNoTime() {
        // "a" then length, "ˈ" with time of its own, then "o"; 4-frame units.
        let plan = SpeechPlanner.kokoro(text: "ah oh", tokens: ["ɑ", "ː", "ˈ", "O"], durations: [2, 2, 2, 4],
                                        audioSeconds: nil, start: 0)
        let f = SpeechPlanner.kokoroFrame, o = SpeechPlanner.overlap
        #expect(plan.visemes.count == 2)
        // ɑ lasts its own 2 frames and the length mark's 2.
        #expect(abs(plan.visemes[0].start - 0) < 1e-9 && abs(plan.visemes[0].end - (4 * f + o)) < 1e-9)
        // O starts where the stress mark did, and its stress there too.
        #expect(abs(plan.visemes[1].start - (4 * f - o)) < 1e-9)
        #expect(abs(plan.stresses[0] - 4 * f) < 1e-9)
    }

    @Test func aGlottalStopHoldsTheShapeForAtMostTwoHundredMilliseconds() {
        let plan = SpeechPlanner.kokoro(text: "uh oh", tokens: ["ʌ", "ʔ", "O"], durations: [3, 3, 12],
                                        audioSeconds: nil, start: 1)
        let f = SpeechPlanner.kokoroFrame, o = SpeechPlanner.overlap
        #expect(plan.visemes.count == 2)
        #expect(abs(plan.visemes[0].end - (1 + 6 * f + o)) < 1e-9)
        // A hold stretches ʌ to 150 ms, under the 200 ms a hold may reach; O keeps its own 300 ms (take 2: a long
        // vowel stays open while it sounds), overlap included.
        #expect(plan.visemes[0].end - plan.visemes[0].start <= SpeechPlanner.longestShape + 2 * o + 1e-9)
        #expect(abs(plan.visemes[1].end - (1 + 18 * f)) < 1e-9)
        // Neighbours overlap.
        #expect(plan.visemes[1].start < plan.visemes[0].end)
    }

    @Test func lipShapesPeakAtPointNineAndTheRestAtPointSix() {
        #expect(SpeechPlanner.shape(of: "O")!.weight == 0.9)
        #expect(abs(SpeechPlanner.shape(of: "ɑ")!.weight - 0.6 / 0.9) < 1e-12)
        #expect(SpeechPlanner.shape(of: "u")!.weight == 0.8)
    }

    @Test func tagsComeOutBeforeSpeechAndUnknownNamesAreDropped() {
        let p = GestureTags.parse("[anim:handup] Hi there! [face:Happy] I [anim:dance] missed [anim:thumbup] you [b]")
        #expect(p.spoken == "Hi there! I missed you [b]")
        #expect(p.gestures.map(\.gesture) == [.handUp])
        #expect(p.gestures.first?.word == 0)
        #expect(p.face == .some(.happy))
        #expect(GestureTags.parse("[face:neutral] okay").face == .some(nil))
        #expect(GestureTags.parse("no tags here").face == nil)
        #expect(GestureTags.parse("broken [anim:index").spoken == "broken [anim:index")
        // Every name on the fixed list parses; three of them are hand shapes with no clip yet.
        #expect(Set(GestureTags.anims.keys) == ["handup", "index", "ok", "thumbup", "thumbdown", "side", "shrug"])
        #expect(GestureTags.anims.values.compactMap { $0 }.count == 4)
    }

    @Test func aTaggedGestureMeetsItsWordAndTheTaggedFaceHoldsWhileSheSpeaks() {
        let plan = SpeechPlanner.systemVoice(text: "So [anim:side] over there is the park. [face:happy]", start: 10)
        #expect(plan.gestures.map(\.gesture) == [.side])
        #expect(plan.face == .happy)
        // "over" is the second word: one letter-time per letter of "So" and the space.
        #expect(plan.gestures[0].wordTime > 10)
        var director = MotionDirector(seed: 2, start: 0)
        var sawSide = false, happy = 0.0
        for i in 0...1500 {
            let t = Double(i) / 100
            if i == 900 { director.speak(plan, now: t) }
            let frame = director.frame(at: t, input: MotionInput(state: .talking))
            if frame.trace.gesture == "side" { sawSide = true }
            if t > 10.5 && t < plan.end { happy = max(happy, frame[.happy]) }
        }
        #expect(sawSide)
        #expect(happy > 0.6 && happy <= MotionDirector.emotionCap)
    }

    @Test(arguments: [MotionGesture.handUp, .index, .side])
    func theTagGesturesMoveOnlyTheRightArmAndStayInReach(gesture: MotionGesture) {
        let clip = gesture.clip
        #expect(clip.owns == [.rightShoulder, .rightUpperArm, .rightLowerArm, .rightHand])
        for i in 0...20 {
            let p = clip.pose(at: clip.length * Double(i) / 20)
            for a in p.angles { #expect(abs(a.pitch) < 180 && abs(a.yaw) < 180 && abs(a.roll) < 180) }
        }
    }
}

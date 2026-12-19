import Foundation
import Testing
@testable import AmikaCore

// The take sheet's live-3d takes (docs/research/TAKE_SHEETS_2026-12.md section 4): ideas and numbers from MIT projects,
// no code (R-017). Fixed seeds and made-up times only (R-024).

@Suite("Take 4: lids follow the eyes down; velocity-ramped smoothing")
struct LidsAndSmootherTests {
    @Test func theLidFloorIsHalfTheLookDown() {
        #expect(MotionDirector.lidFloor(eyePitch: 24) == 0.5)
        #expect(MotionDirector.lidFloor(eyePitch: 12) == 0.25)
        #expect(MotionDirector.lidFloor(eyePitch: -10) == 0)
        #expect(MotionDirector.lidFloor(eyePitch: 40) == 0.5)
    }

    @Test func theSmootherStartsGentlyAndSettlesIn39Frames() {
        var s = MotionSmoother()
        let dt = 1.0 / 30
        var steps: [Double] = []
        var frames = 0
        var previous = 0.0
        while s.value != 1, frames < 200 {
            let v = s.step(toward: 1, dt: dt)
            #expect(v <= 1)
            steps.append(v - previous)
            previous = v
            frames += 1
        }
        #expect(abs(steps[0] - 0.011) < 0.0005, "first step \(steps[0])")
        // At full speed each step covers 1 − e^(−5/1000 · 33.3) of what remains.
        var t = MotionSmoother()
        var remaining: [Double] = []
        for _ in 0..<39 { remaining.append(1 - t.step(toward: 1, dt: dt)) }
        let factor = 1 - remaining[37] / remaining[36]
        #expect(abs(factor - 0.1535) < 0.0005, "steady factor \(factor)")
        // 39 frames of movement to within the snap; the 40th lands it exactly.
        #expect(frames == 40, "settled in \(frames) frames")
        #expect(remaining.firstIndex { $0 < MotionSmoother.snap } == nil || remaining.firstIndex { $0 < MotionSmoother.snap }! + 1 == 39)
        #expect(s.speed == 0)
    }

    @Test func aTargetThatTurnsRoundNeverJumps() {
        var s = MotionSmoother()
        let dt = 1.0 / 30
        var last = 0.0, lastStep = 0.0
        for i in 0..<60 {
            let v = s.step(toward: i < 20 ? 1 : 0, dt: dt)
            let step = abs(v - last)
            if i == 20 { #expect(step <= lastStep, "turning round: \(step) after \(lastStep)") }
            lastStep = step
            last = v
        }
    }

    @Test func herLidsSitOnTheFloorAndBlinksStillClose() {
        var director = MotionDirector(seed: 7, start: 0)
        var lid = MotionSmoother(acceleration: MotionSmoother.eyeAcceleration)
        var closed = false, sawFloor = false
        for i in 0...1800 {
            let t = Double(i) / 30
            let frame = director.frame(at: t, input: MotionInput(state: i < 1500 ? .idle : .sleeping))
            let floor = lid.step(toward: MotionDirector.lidFloor(eyePitch: frame.pose[.leftEye].pitch), dt: i == 0 ? 0 : 1.0 / 30)
            #expect(frame[.blink] >= floor - 1e-12, "t \(t)")
            if floor > 0.05 { sawFloor = true }
            if frame[.blink] >= 1 { closed = true }
            if i > 1500 { #expect(frame[.blink] == 1) }  // asleep, the lids stay shut
        }
        #expect(closed)
        // Her idle gaze looks down now and then (seed 7 over 50 s): the lid floor is used, not just defined.
        #expect(sawFloor)
    }
}

@Suite("Take 7: a gesture holds to its phrase's end; the newest wins")
struct GestureHoldTests {
    func layer(_ cues: [GestureCue], now: TimeInterval = 3) -> SpeechLayer {
        var layer = SpeechLayer(seed: 11)
        layer.set(SpeechPlan(start: now, end: 10, gestures: cues), now: now)
        return layer
    }

    @Test func theStrokeMeetsItsWordAndHoldsToThePhrasesEnd() {
        let l = layer([GestureCue(gesture: .openPalms, wordTime: 5.0, holdUntil: 7.5)])
        let atWord = l.gesture(at: 5.0)
        #expect(atWord.map { abs($0.at - MotionClip.openPalms.stroke) < 1e-9 } == true)
        var t = 5.0
        while t <= 7.5 {
            let w = l.gesture(at: t)?.weight ?? 0
            #expect(w >= 0.95, "t \(t): \(w)")
            t += 1.0 / 30
        }
        #expect((l.gesture(at: 7.8)?.weight ?? 0) < 0.95)
        #expect(l.gesture(at: 8.05) == nil)
    }

    @Test func aShorterPhraseSqueezesTheClipEvenly() {
        let l = layer([GestureCue(gesture: .openPalms, wordTime: 5.0, holdUntil: 5.4)])
        #expect(l.gesture(at: 5.0).map { abs($0.at - MotionClip.openPalms.stroke) < 1e-9 } == true)
        // 0.95 s after the stroke instead of the clip's 1.45 s, every part of it played: ends together.
        #expect(l.gesture(at: 5.94) != nil)
        #expect(l.gesture(at: 5.96) == nil)
        let mid = l.gesture(at: 5.475)!.at
        #expect(abs(mid - (MotionClip.openPalms.stroke + 0.475 * 1.45 / 0.95)) < 1e-9)
    }

    @Test func aNewerGestureFadesTheOlderOut() {
        let l = layer([GestureCue(gesture: .openPalms, wordTime: 5.0, holdUntil: 7.5),
                       GestureCue(gesture: .shrug, wordTime: 6.5, holdUntil: 7.5)])
        let layers = { (t: Double) in l.gestureLayers(at: t) }
        // Find when the shrug starts: the first time it shows.
        var t = 5.0, newerStart: Double?
        while t < 6.5 {
            if layers(t).contains(where: { $0.clip.name == "shrug" }) { newerStart = t; break }
            t += 0.001
        }
        let s = try! #require(newerStart)
        #expect(s >= 5.5 - 1e-9 && s <= 6.0 + 1e-9)  // 0.5-1 s ahead of its word
        let attack = (6.5 - s) * 0.8
        // While it rises, both show; once it has risen, only the shrug.
        #expect(layers(s + attack / 2).count == 2)
        let after = layers(s + attack + 0.01)
        #expect(after.count == 1 && after[0].clip.name == "shrug")
        #expect(l.gesture(at: 6.5)?.clip.name == "shrug")
    }

    @Test func thePlannerHoldsToTheCommaOrTheEnd() {
        let plan = SpeechPlanner.systemVoice(text: "Basically, it works this way.", start: 0)
        let cue = try! #require(plan.gestures.first)
        #expect(cue.gesture == .openPalms)
        // "Basically" ends at its comma; the hold runs to it.
        #expect(cue.holdUntil.map { $0 > cue.wordTime && $0 < plan.end } == true)
        let stretched = plan.stretched(to: (plan.end - plan.start) * 2)
        #expect(abs(stretched.gestures[0].holdUntil! - cue.holdUntil! * 2) < 1e-9)
    }
}

@Suite("Take 5: idles mirrored with the weight foot; Bates holds")
struct MirroredStanceTests {
    func randomPose(_ r: inout AliveRandom) -> MotionPose {
        var p = MotionPose()
        for b in MotionBone.allCases { p[b] = BoneAngles(pitch: r.uniform(-40...40), yaw: r.uniform(-40...40), roll: r.uniform(-40...40)) }
        p.hipsOffset = MotionOffset(x: r.uniform(-0.05...0.05), y: r.uniform(-0.05...0.05), z: r.uniform(-0.05...0.05))
        return p
    }

    @Test func mirroringTwiceGivesThePoseBack() {
        var r = AliveRandom(seed: 21)
        for _ in 0..<50 {
            let p = randomPose(&r)
            #expect(p.mirrored().mirrored() == p)
            let m = p.mirrored()
            #expect(m[.leftUpperArm] == BoneAngles(pitch: p[.rightUpperArm].pitch, yaw: -p[.rightUpperArm].yaw, roll: -p[.rightUpperArm].roll))
            #expect(m[.head] == BoneAngles(pitch: p[.head].pitch, yaw: -p[.head].yaw, roll: -p[.head].roll))
            #expect(m.hipsOffset.x == -p.hipsOffset.x && m.hipsOffset.y == p.hipsOffset.y && m.hipsOffset.z == p.hipsOffset.z)
        }
    }

    @Test func aMirroredRotationIsTheReflectedQuaternion() {
        // Reflecting through the body's midplane (x → −x) maps a rotation q = (x, y, z, w) to (x, −y, −z, w).
        let a = BoneAngles(pitch: 17, yaw: -33, roll: 51)
        let q = a.quaternion, m = BoneAngles(pitch: a.pitch, yaw: -a.yaw, roll: -a.roll).quaternion
        let same = abs(m.x - q.x) < 1e-12 && abs(m.y + q.y) < 1e-12 && abs(m.z + q.z) < 1e-12 && abs(m.w - q.w) < 1e-12
        let negated = abs(m.x + q.x) < 1e-12 && abs(m.y - q.y) < 1e-12 && abs(m.z - q.z) < 1e-12 && abs(m.w + q.w) < 1e-12
        #expect(same || negated, "\(q) → \(m)")
    }

    @Test func theSameIdleAgainMovesToTheOtherFoot() {
        var s = IdleSchedule(seed: 3, start: 0)
        var last = (s.current, s.side, s.since), repeats = 0, changes = 0
        var t = 0.0
        while t < 600 {
            s.advance(to: t, variantsAllowed: false)
            if s.since != last.2 {
                if s.current == last.0 { repeats += 1; #expect(s.side == -last.1) } else { changes += 1; #expect(s.side == last.1) }
                last = (s.current, s.side, s.since)
            }
            // The hand on her hip is on the side her weight is: her left as made, her right mirrored.
            if MotionClip.baseIdles[s.current].name == "handOnHip", t > s.since + IdleSchedule.crossfade {
                let p = s.basePose(at: t)
                let left = abs(p[.leftLowerArm].yaw), right = abs(p[.rightLowerArm].yaw)
                #expect(s.side > 0 ? left > right : right > left)
            }
            t += 0.5
        }
        #expect(repeats > 0 && changes > 0, "repeats \(repeats), changes \(changes)")
    }

    @Test func holdsAreBatesFiveBetweenNineAndTwentyTwo() {
        var r = AliveRandom(seed: 9)
        let draws = (0..<1000).map { _ in r.bates(IdleSchedule.hold) }
        #expect(draws.allSatisfy { (9...22).contains($0) })
        let mean = draws.reduce(0, +) / 1000
        #expect(abs(mean - 15.5) <= 0.5, "mean \(mean)")
    }
}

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

@Suite("Take 3: her reply's tone on her face")
struct ToneFaceTests {
    @Test("A tagged face is a tone; mouth shapes and blink are not")
    func taggedFacesAreTones() {
        #expect(MotionTone.of(face: .happy) == .happy)
        #expect(MotionTone.of(face: .angry) == .angry)
        #expect(MotionTone.of(face: .relaxed) == .relaxed)
        for e in [MotionExpression.blink, .aa, .ih, .ou, .ee, .oh] { #expect(MotionTone.of(face: e) == nil) }
    }

    /// Frames at 30 fps from 9 s, plus the exact times asked for, with a happy tone at 10.
    func run(_ cue: MotionToneCue?, care: Bool = false, plan: SpeechPlan? = nil, until end: Double = 14.5,
             extra: [Double] = []) -> [(t: Double, frame: MotionFrame)] {
        var director = MotionDirector(seed: 5, start: 9)
        let times = (Array(stride(from: 9.0, through: end, by: 1.0 / 30)) + extra).sorted()
        var out: [(Double, MotionFrame)] = []
        var spoke = false
        for t in times {
            if let plan, !spoke, t >= 9.5 { director.speak(plan, now: t); spoke = true }
            var input = MotionInput(state: .idle, conditions: MotionConditions(care: care))
            if let cue, t >= cue.at { input.tone = cue }
            out.append((t, director.frame(at: t, input: input)))
        }
        return out
    }

    @Test func happyBlendsInHoldsThreeSecondsAndGoesBack() {
        let frames = run(MotionToneCue(tone: .happy, at: 10), extra: [10.2, 10.4, 13.0, 13.6])
        func at(_ t: Double) -> MotionFrame { frames.first { abs($0.t - t) < 1e-9 }!.frame }
        #expect(abs(at(10.2)[.happy] - 0.35) < 1e-9, "\(at(10.2)[.happy])")
        #expect(abs(at(10.4)[.happy] - 0.7) < 1e-9)
        for (t, f) in frames where t >= 10.4 && t <= 13.0 { #expect(abs(f[.happy] - 0.7) < 1e-9, "t \(t)") }
        #expect(at(13.6)[.happy] == 0)
        for (t, f) in frames where t > 13.6 { #expect(f[.happy] == 0, "t \(t)") }
    }

    @Test func blinksWaitWhileATonesFaceShows() {
        let frames = run(MotionToneCue(tone: .happy, at: 10))
        for (t, f) in frames where f[.happy] > EmoteLayer.threshold {
            #expect(f[.blink] == f.trace.lid, "a blink at \(t) under happy \(f[.happy])")
        }
        // No half-closed lid pops back after the tone: from 10 on, until the blink in progress ends, it shows 0.
        var sawOpen = false
        for (t, f) in frames where t >= 10 {
            let b = f[.blink] - f.trace.lid
            if b == 0 { sawOpen = true }
            if !sawOpen { #expect(b == 0 || b >= 1, "a half-closed lid at \(t)") }
        }
    }

    @Test func theMouthIsSpeechsWhileSheTalksThenTheTonesComesBack() {
        // A plan with no mouth shapes: anything on aa while she talks would be the tone's.
        let plan = SpeechPlan(start: 10, end: 12)
        let frames = run(MotionToneCue(tone: .happy, at: 10), plan: plan, extra: [12.0, 12.2, 12.4])
        for (t, f) in frames where t >= 10 && t < 12 { #expect(f[.aa] == 0, "aa \(f[.aa]) at \(t)") }
        func at(_ t: Double) -> MotionFrame { frames.first { abs($0.t - t) < 1e-9 }!.frame }
        // After speech, aa eases from the mouth's last value (0) to happy's 0.2 over happy's 0.4 s; the blend is
        // measured from the first silent frame.
        let first = frames.first { $0.t >= 12 }!
        #expect(first.frame[.aa] < 0.01)
        #expect(at(12.4)[.aa] > 0.15 && at(12.4)[.aa] <= 0.2 + 1e-9)
        let later = frames.first { $0.t >= 12.5 }!
        #expect(abs(later.frame[.aa] - 0.2) < 1e-9)
    }

    @Test func aCareTurnShowsNoToneAtAll() {
        // review-52 (2026-12-20): in care her face stays neutral, so no tone cue shows, sad included (take 3 let sad
        // show; the lead's rule replaces that).
        for tone in [MotionTone.happy, .surprised, .sad, .angry, .relaxed] {
            let frames = run(MotionToneCue(tone: tone, at: 10), care: true)
            for (_, f) in frames {
                for e in [MotionExpression.happy, .sad, .angry, .surprised, .relaxed] { #expect(f[e] == 0, "\(tone) \(e)") }
            }
        }
    }

    @Test func zeroIntensityChangesNothing() {
        let none = run(nil), zero = run(MotionToneCue(tone: .happy, intensity: 0, at: 10))
        #expect(none.map(\.frame) == zero.map(\.frame))
    }

    @Test func toneKeysMapToFaces() {
        #expect(MotionTone.of("very_happy")! == (.happy, 1))
        #expect(MotionTone.of("casual_neutral")?.tone == .neutral)
        #expect(MotionTone.of("furious")?.tone == .angry)
        #expect(MotionTone.of("whisper") == nil)
        #expect(MotionTone.of("caring")?.tone == .relaxed)
        // The angry face is a VRM 1.0 preset the stage sets by name.
        #expect(MotionExpression.angry.vrmPreset == "angry")
    }
}

@Suite("Take 6: the 3D stage's inputs; her head with her voice's loudness")
struct StageFeedTests {
    @Test func theInputCarriesVoiceCareAndTone() {
        let tone = MotionToneCue(tone: .sad, at: 3)
        let talking = MotionStageFeed.input(state: .idle, reduceMotion: false, talking: true, voiceLevel: 0.6, care: true,
                                            tone: tone)
        #expect(talking.state == .talking && talking.voice == MotionVoice(loudness: 0.6) && talking.voice?.pitch == nil)
        #expect(talking.conditions.care && !talking.conditions.reduceMotion && talking.tone == tone)
        let quiet = MotionStageFeed.input(state: .listening, reduceMotion: true, talking: false, voiceLevel: 0.6, care: false)
        #expect(quiet.state == .listening && quiet.voice == nil && quiet.conditions.reduceMotion && !quiet.conditions.care)
    }

    @Test func theirPausesBringANodAndTheirStopAReaction() {
        var feed = MotionStageFeed()
        var cues: [(MotionCue, TimeInterval)] = []
        // They speak for 1.5 s, pause 0.3 s, speak 1 s more, then stop. Readings every 50 ms.
        var t = 0.0
        while t < 4.5 {
            let speaking = t < 1.5 || (t >= 1.8 && t < 2.8)
            cues += feed.hear(level: speaking ? 0.5 : 0, at: t).map { ($0.cue, $0.at) }
            t += 0.05
        }
        let nods = cues.filter { $0.0 == .lowPitchStretch }, done = cues.filter { $0.0 == .personFinished }
        #expect(nods.count >= 1)
        #expect(nods.first.map { abs($0.1 - 1.5) < 0.06 } == true, "\(nods)")
        #expect(done.count == 2, "\(done)")  // after each stretch of speech: once at their pause, once at the end
        #expect(done.last.map { abs($0.1 - 2.8) < 0.06 } == true)
    }

    @Test func herHeadFollowsLoudnessPeaksAndRestsWhenQuiet() {
        var director = MotionDirector(seed: 5, start: 0)
        director.speak(SpeechPlan(start: 0.1, end: 10), now: 0)
        // TalkingHead's test shape at 30 fps: 0.2, a peak 0.6, steady 0.5, a new peak 0.8, steady 0.5.
        let levels = [0.2, 0.6] + Array(repeating: 0.5, count: 60) + [0.8] + Array(repeating: 0.5, count: 120)
        let peaks: Set<Int> = [0, 1, 62]
        var heads: [Double] = []
        _ = director.frame(at: 0.1 - 1.0 / 30, input: MotionInput(state: .talking, voice: MotionVoice(loudness: 0)))
        var last = 0.0
        for (i, level) in levels.enumerated() {
            let t = 0.1 + Double(i) / 30
            let input = MotionStageFeed.input(state: .idle, reduceMotion: false, talking: true, voiceLevel: level, care: false)
            let head = director.frame(at: t, input: input).trace.voiceHead
            // Never faster than 0.15 rad/s.
            #expect(abs(head - last) <= 0.15 / 30 + 1e-9, "frame \(i): \(head - last)")
            heads.append(head)
            last = head
        }
        // Between peaks no new kick: once her head starts back down (+) it never turns up (−) again until a peak.
        var goingDown = false
        for i in 1..<heads.count {
            if peaks.contains(i) { goingDown = false; continue }
            let move = heads[i] - heads[i - 1]
            if move > 1e-12 { goingDown = true }
            if move < -1e-12 { #expect(!goingDown, "turned up without a new peak at frame \(i): \(heads[max(0, i - 3)...i])") }
        }
        // After long steady loudness she rests a little down.
        #expect(abs(last - VoiceKick.rest) < 0.01, "rests at \(last)")
        // Not talking: back to 0.
        var after = 1.0
        for i in 0..<60 { after = director.frame(at: 10.5 + Double(i) / 30, input: MotionInput(state: .idle)).trace.voiceHead }
        #expect(after == 0)
    }

    @Test func aKnownPitchKeepsTheOldFollow() {
        var director = MotionDirector(seed: 5, start: 0)
        director.speak(SpeechPlan(start: 0.1, end: 3), now: 0)
        for i in 0..<60 {
            let f = director.frame(at: 0.1 + Double(i) / 30,
                                   input: MotionInput(state: .talking, voice: MotionVoice(loudness: 0.7, pitch: 0.3)))
            #expect(f.trace.voiceHead == 0)
        }
    }
}

/// Crisis audit 2026-12-20 hole 13 and review-52: a care turn keeps her calm, so no tagged smile and no word-driven
/// beats, nods or reaction.
@Suite("Care keeps her 3D face and body calm")
struct CareCalmTests {
    /// `careAt`: care arrives at this time (mid-reply); before it the turn is open.
    func run(care: Bool, plan: SpeechPlan?, cues: [(MotionCue, Double)] = [], careAt: Double? = nil)
        -> [(t: Double, frame: MotionFrame)] {
        var director = MotionDirector(seed: 11, start: 9)
        var out: [(Double, MotionFrame)] = []
        var spoke = false
        var pending = cues
        for t in stride(from: 9.0, through: 14.0, by: 1.0 / 30) {
            if let plan, !spoke, t >= 9.5 { director.speak(plan, now: t); spoke = true }
            while let c = pending.first, t >= c.1 { director.cue(c.0, at: c.1); pending.removeFirst() }
            let now = careAt.map { t >= $0 } ?? care
            out.append((t, director.frame(at: t, input: MotionInput(state: .idle, conditions: MotionConditions(care: now)))))
        }
        return out
    }

    func plan(face: MotionExpression?, stresses: [Double]) -> SpeechPlan {
        SpeechPlan(start: 10, end: 12.5, stresses: stresses,
                   visemes: [VisemeSpan(start: 10.2, end: 10.4, shape: .aa, weight: 0.6)], face: face)
    }

    @Test(arguments: [MotionExpression.happy, .surprised])
    func aTaggedHappyOrSurprisedFaceDoesNotShowInCare(face: MotionExpression) {
        let open = run(care: false, plan: plan(face: face, stresses: []))
        #expect(open.contains { $0.frame[face] > 0.3 }, "without care the tag shows")
        for (t, f) in run(care: true, plan: plan(face: face, stresses: [])) { #expect(f[face] == 0, "\(face) \(f[face]) at \(t)") }
    }

    @Test func herWordsBeatNothingInCare() {
        let beats = run(care: true, plan: plan(face: nil, stresses: [10.5, 11.2, 11.9]))
        let none = run(care: true, plan: plan(face: nil, stresses: []))
        for ((t, a), (_, b)) in zip(beats, none) {
            for bone in [MotionBone.rightUpperArm, .rightLowerArm, .rightHand, .leftLowerArm] {
                #expect(a.pose[bone] == b.pose[bone], "\(bone) at \(t)")
            }
        }
    }

    // The Fable re-check of hole 13: care arriving mid-reply left a tagged face at 0.59, 0.97 s to fade.
    @Test(arguments: [MotionExpression.happy, .surprised])
    func careArrivingMidReplyClearsATaggedFaceWithin150ms(face: MotionExpression) {
        let frames = run(care: false, plan: plan(face: face, stresses: []), careAt: 11)
        let before = frames.last { $0.t < 11 }!.frame[face]
        #expect(before > 0.3, "the tag showed before care: \(before)")
        for (t, f) in frames where t >= 11 + MotionDirector.careClear {
            #expect(f[face] == 0, "\(face) \(f[face]) at \(t)")
        }
        #expect(MotionDirector.careClear <= 0.15)
    }

    @Test func careArrivingMidReplyStopsABeatOrNodInProgress() {
        // A beat at 10.95 and a nod due at 11.2 (a low-pitch stretch at 10.5) are both under way or pending at 11.
        let busy = run(care: false, plan: plan(face: nil, stresses: [10.95, 11.4]), cues: [(.lowPitchStretch, 10.5)],
                       careAt: 11)
        let still = run(care: false, plan: plan(face: nil, stresses: []), careAt: 11)
        // Eased out over careClear, as her face is: her hands are not snapped down.
        for ((t, a), (_, b)) in zip(busy, still) where t >= 11 + MotionDirector.careClear {
            for bone in [MotionBone.rightUpperArm, .rightLowerArm, .rightHand, .leftLowerArm, .neck, .head] {
                #expect(a.pose[bone] == b.pose[bone], "\(bone) at \(t)")
            }
        }
    }

    /// Her face's expressions (not blink or mouth), each 0 once care has held careClear: neutral.
    static let faces: [MotionExpression] = [.happy, .sad, .angry, .surprised, .relaxed]

    /// Frames with care arriving at 11 and the input's state and tone cue given per frame.
    func held(state: PetState, tone: (Double) -> MotionToneCue? = { _ in nil }) -> [(t: Double, frame: MotionFrame)] {
        var director = MotionDirector(seed: 11, start: 9)
        return stride(from: 9.0, through: 14.0, by: 1.0 / 30).map { t in
            (t, director.frame(at: t, input: MotionInput(state: state, conditions: MotionConditions(care: t >= 11),
                                                         tone: tone(t))))
        }
    }

    func expectNeutral(_ frames: [(t: Double, frame: MotionFrame)], _ what: String) {
        for (t, f) in frames where t >= 11 + MotionDirector.careClear {
            for e in Self.faces { #expect(f[e] == 0, "\(what): \(e) \(f[e]) at \(t)") }
            for e in MotionExpression.mouth { #expect(f[e] == 0, "\(what): mouth \(e) \(f[e]) at \(t)") }
        }
    }

    // review-52 at 0988c827f: a happy tone cue from before a mid-reply care hold kept her at 0.7 for about 2.4 s.
    @Test(arguments: [MotionTone.happy, .surprised, .sad, .angry, .relaxed])
    func aToneCueFromBeforeCareClearsWithin150ms(tone: MotionTone) {
        let cue = MotionToneCue(tone: tone, intensity: 0.8, at: 10)
        let frames = held(state: .idle) { t in t >= 10 ? cue : nil }
        let before = frames.last { $0.t < 11 }!.frame
        #expect(Self.faces.contains { before[$0] > 0.3 }, "\(tone) showed before care")
        expectNeutral(frames, "\(tone)")
    }

    @Test func noToneCueStartsWhileCareHolds() {
        let frames = held(state: .idle) { t in t >= 11.5 ? MotionToneCue(tone: .happy, intensity: 1, at: 11.5) : nil }
        expectNeutral(frames, "a cue at 11.5")
    }

    // Her state's own face: the happy state's smile (0.7), waiting's surprise, listening's ease.
    @Test(arguments: [PetState.happy, .waitingForYou, .listening, .sad])
    func herStatesOwnFaceClearsWithin150ms(state: PetState) {
        let frames = held(state: state)
        let before = frames.last { $0.t < 11 }!.frame
        #expect(Self.faces.contains { before[$0] > 0.1 }, "\(state)'s face showed before care")
        expectNeutral(frames, "\(state)")
    }

    // A reaction is a pose (a small lift of chest, neck and shoulders: pitch and roll): one under way when care
    // arrives stops, and it moves no expression. The glance away it started before care is a gaze shift (yaw), not
    // compared here.
    @Test func aReactionUnderWayStopsWhenCareArrives() {
        let reacting = run(care: false, plan: nil, cues: [(.personFinished, 10.8)], careAt: 11)
        let still = run(care: false, plan: nil, careAt: 11)
        for ((t, a), (_, b)) in zip(reacting, still) where t >= 11 {
            for bone in [MotionBone.chest, .upperChest, .leftShoulder, .rightShoulder] {
                #expect(a.pose[bone].pitch == b.pose[bone].pitch && a.pose[bone].roll == b.pose[bone].roll,
                        "\(bone) at \(t)")
            }
            for e in Self.faces { #expect(a[e] == 0 && b[e] == 0, "\(e) at \(t)") }
        }
    }

    @Test func listeningNodsAndTheReactionWaitOutCare() {
        let cued = run(care: true, plan: nil, cues: [(.lowPitchStretch, 10), (.personFinished, 11), (.lowPitchStretch, 12)])
        let quiet = run(care: true, plan: nil)
        for ((t, a), (_, b)) in zip(cued, quiet) { #expect(a == b, "a cue moved her at \(t)") }
    }
}

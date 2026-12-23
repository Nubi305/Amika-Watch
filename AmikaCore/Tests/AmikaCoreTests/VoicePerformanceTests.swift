import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/voice-motion.md step 4: her hands, head, face and breath follow her words and her voice, with no model.
// Held to MOTION_SPEC rules 3 and 4 on the committed stock-voice recording and on made-up lines. Times are made up
// (R-024).

private let seeds: [UInt64] = [1, 7, 42, 1234, 98765]

/// The recording's tokens and lengths, and its audio's measure: read once, the whole file uses them.
private let recording: (tokens: [String], durations: [Int], seconds: Double, voice: VoiceProsody?)? = {
    guard let r = try? LipSyncRecording.load() else { return nil }
    var tokens: [String] = [], durations: [Int] = [], at = 0.0
    func add(_ symbol: String, _ seconds: Double) {
        tokens.append(symbol)
        durations.append(Int((seconds / SpeechPlanner.kokoroFrame).rounded()))
    }
    for t in r.tokens {
        if t.s > at + 0.01 { add("", t.s - at) }
        add(t.p, t.e - t.s)
        at = t.e
    }
    if r.seconds > at { add("", r.seconds - at) }
    return (tokens, durations, r.seconds, VoiceProsody.measure(r.samples, rate: 24_000))
}()

/// The recording's plan starting at `start`, with its audio's measure when `heard`.
private func recorded(at start: TimeInterval, heard: Bool) throws -> SpeechPlan {
    let r = try #require(recording)
    let plan = SpeechPlanner.kokoro(text: "", tokens: r.tokens, durations: r.durations, audioSeconds: r.seconds, start: start)
    return heard ? plan.voiced(by: try #require(r.voice)) : plan
}

private func play(_ plan: SpeechPlan?, seed: UInt64, until end: TimeInterval, speakAt: TimeInterval = 5,
                  hz: Double = 200, conditions: MotionConditions = MotionConditions(), careAt: TimeInterval = .infinity,
                  stopAt: TimeInterval = .infinity) -> [(t: Double, frame: MotionFrame)] {
    var director = MotionDirector(seed: seed, start: 0)
    var said = false, stopped = false
    return (0...Int(end * hz)).map { i in
        let t = Double(i) / hz
        if let plan, !said, t >= speakAt { director.speak(plan, now: t); said = true }
        if !stopped, t >= stopAt { director.stopSpeaking(); stopped = true }
        var c = conditions
        if t >= careAt { c.care = true }
        return (t, director.frame(at: t, input: MotionInput(state: .talking, conditions: c)))
    }
}

private let armBones: [MotionBone] = [.leftUpperArm, .leftLowerArm, .leftHand, .rightUpperArm, .rightLowerArm, .rightHand]

/// How far a pose moves the arms, degrees summed over the arm bones.
private func armSize(_ p: MotionPose) -> Double {
    armBones.reduce(0) { $0 + abs(p[$1].pitch) + abs(p[$1].yaw) + abs(p[$1].roll) }
}

/// How far two frames' arms are apart, degrees summed over the arm bones.
private func armGap(_ a: MotionFrame, _ b: MotionFrame) -> Double {
    armBones.reduce(0) { sum, bone in
        let p = a.pose[bone], q = b.pose[bone]
        return sum + abs(p.pitch - q.pitch) + abs(p.yaw - q.yaw) + abs(p.roll - q.roll)
    }
}

@Suite("Her voice, measured")
struct VoiceProsodyTests {
    /// A buzz whose pitch and level follow the functions given.
    private func buzz(seconds: Double, rate: Double = 24_000, hertz: (Double) -> Double, level: (Double) -> Double) -> [Float] {
        var phase = 0.0
        return (0..<Int(seconds * rate)).map { i in
            let t = Double(i) / rate
            phase += hertz(t) / rate
            // Five harmonics, the first not the strongest, as in a voice.
            let x = (1...5).reduce(0.0) { $0 + [0.6, 1, 0.7, 0.4, 0.2][$1 - 1] * sin(2 * .pi * phase * Double($1)) }
            return Float(0.2 * level(t) * x)
        }
    }

    @Test(arguments: [110.0, 210.0, 330.0])
    func aRisingPitchReadsAsRising(base: Double) throws {
        // From four semitones under its middle to four over.
        let v = try #require(VoiceProsody.measure(buzz(seconds: 2, hertz: { base * pow(2, (4 * $0 - 4) / 12) }, level: { _ in 1 }), rate: 24_000))
        #expect(v.voiced > 0.8)
        for t in stride(from: 0.2, through: 1.8, by: 0.1) {
            let want = (4 * t - 4) / 6
            #expect(abs(v.pitch(at: t) - want) < 0.12, "at \(t) s: \(v.pitch(at: t)), expected \(want)")
        }
    }

    @Test func loudnessFollowsTheLevelAndSilenceIsZero() throws {
        let v = try #require(VoiceProsody.measure(buzz(seconds: 2, hertz: { _ in 200 }, level: { $0 < 1 ? 1 : ($0 < 1.5 ? 0.1 : 0) }), rate: 24_000))
        #expect(v.loudness(at: 0.5) > 0.95)
        #expect((0.3...0.6).contains(v.loudness(at: 1.25)))
        #expect(v.loudness(at: 1.8) == 0)
        #expect(v.loudness(at: -5) == 0 && v.loudness(at: 50) == 0)
    }

    @Test func silenceNoiseAndScrapsSayNothingAboutPitch() {
        #expect(VoiceProsody.measure([Float](repeating: 0, count: 24_000), rate: 24_000) == nil)
        #expect(VoiceProsody.measure([Float](repeating: 0.1, count: 100), rate: 24_000) == nil)
        #expect(VoiceProsody.measure([Float](), rate: 0) == nil)
        var r = AliveRandom(seed: 3)
        let noise = VoiceProsody.measure((0..<24_000).map { _ in Float(r.uniform(-0.3...0.3)) }, rate: 24_000)
        #expect((noise?.voiced ?? 1) < 0.05)
    }

    @Test func aRealVoiceIsVoicedAndMoves() throws {
        let r = try LipSyncRecording.load()
        let v = try #require(VoiceProsody.measure(r.samples, rate: 24_000))
        #expect(abs(Double(v.loudness.count) * VoiceProsody.step - r.seconds) < 0.05)
        #expect((0.3...0.9).contains(v.voiced), "\(v.voiced) voiced")
        #expect(v.pitch.max()! - v.pitch.min()! > 0.5)
        #expect(v.loudness.allSatisfy { (0...1).contains($0) } && v.pitch.allSatisfy { (-1...1).contains($0) })
    }
}

@Suite("Her body and face follow her words")
struct VoicePerformanceTests {
    @Test func phrasesComeFromTheMarksAndPauses() {
        let plan = SpeechPlanner.systemVoice(text: "Well, that is new. Did you make it?", start: 2)
        #expect(plan.phrases.count == 3)
        #expect(plan.phrases.map(\.asks) == [false, false, true])
        #expect(plan.phrases[0].start == 2)
        for (a, b) in zip(plan.phrases, plan.phrases.dropFirst()) { #expect(a.start < a.end && b.start - a.end >= 0.2) }
        let slow = plan.stretched(to: (plan.end - plan.start) * 2)
        #expect(slow.phrases.count == 3 && slow.phrases[2].asks)
        #expect(abs((slow.phrases[1].start - 2) - 2 * (plan.phrases[1].start - 2)) < 1e-9)
    }

    @Test(arguments: seeds, [false, true])
    func everyStrokeIsOnAStressedSyllableAndSpaced(seed: UInt64, heard: Bool) throws {
        let plan = try recorded(at: 6, heard: heard)
        var p = VoicePerformance(seed: seed)
        p.set(plan, now: 5, busy: [])
        #expect(!p.strokes.isEmpty)
        #expect(p.strokes.allSatisfy { plan.stresses.contains($0.time) })
        for (a, b) in zip(p.strokes, p.strokes.dropFirst()) {
            #expect(b.time - a.time >= VoicePerformance.strokeGap)
            #expect(a.kind != b.kind, "the same stroke twice running")
        }
        for (a, b) in zip(p.hands, p.hands.dropFirst()) { #expect(b.at > a.at, "keys out of order at \(a.at)") }
        for (a, b) in zip(p.body, p.body.dropFirst()) { #expect(b.at > a.at, "body keys out of order at \(a.at)") }
    }

    @Test(arguments: seeds, [false, true])
    func theHandsArriveOnTheSyllable(seed: UInt64, heard: Bool) throws {
        // Over one stance: a stance changing under a stroke moves the arms too.
        let rest = MotionClip.rest.pose(at: 0)
        var p = VoicePerformance(seed: seed)
        p.set(try recorded(at: 6, heard: heard), now: 5, busy: [])
        for s in p.strokes {
            /// How far her arms go between two times.
            func way(_ a: Double, _ b: Double) -> Double {
                var d = p.handsPose(at: s.time + b, over: rest)
                d.add(p.handsPose(at: s.time + a, over: rest), weight: -1)
                return armSize(d)
            }
            // They come fast and stop on the syllable: nearly there 60 ms before it, still for 60 ms from it.
            let came = way(-VoicePerformance.quickRise, 0)
            #expect(came > 15, "a stroke of \(came)° in all")
            #expect(way(-0.06, 0) < 0.15 * came, "still on the way at \(s.time)")
            #expect(way(0, 0.06) < 0.1 * came, "moving on at \(s.time)")
        }
    }

    @Test(arguments: seeds)
    func theStrokesShowInTheFrames(seed: UInt64) throws {
        let plan = try recorded(at: 6, heard: false)
        var bare = plan
        bare.stresses = []
        let said = play(plan, seed: seed, until: plan.end, hz: 30), still = play(bare, seed: seed, until: plan.end, hz: 30)
        #expect(zip(said, still).map { armGap($0.frame, $1.frame) }.max()! > 40)
    }

    @Test(arguments: seeds)
    func herHeadDipsOnEveryStress(seed: UInt64) {
        var p = VoicePerformance(seed: seed)
        p.set(SpeechPlan(start: 6, end: 9.5, stresses: [6.3, 7.1, 7.9, 8.8]), now: 5, busy: [])
        // Her head against the way she holds herself in the phrase.
        func dip(_ t: Double) -> Double {
            MotionDirector.headTurn(p.bodyPose(at: t)).pitch - MotionDirector.headTurn(VoicePerformance.read(p.body, at: t)).pitch
        }
        for s in [6.3, 7.1, 7.9, 8.8] { #expect(dip(s) > dip(s - 0.2) + 0.4 && dip(s) > dip(s + 0.3) + 0.4, "no dip at \(s)") }
    }

    @Test(arguments: seeds)
    func theSameWordsTwiceAreNotTheSameTwice(seed: UInt64) throws {
        let plan = try recorded(at: 6, heard: true), later = try recorded(at: 36, heard: true)
        var p = VoicePerformance(seed: seed)
        p.set(plan, now: 5, busy: [])
        let first = p.strokes
        p.set(later, now: 35, busy: [])
        #expect(!zip(first, p.strokes).allSatisfy { $0.kind == $1.kind && $0.side == $1.side && abs($0.size - $1.size) < 1e-6 })
        var again = VoicePerformance(seed: seed)
        again.set(plan, now: 5, busy: [])
        #expect(again.strokes == first, "the same seed and line give the same strokes")
    }

    @Test func aLongTalkUsesBothHandsAndEveryKindOfStroke() {
        var p = VoicePerformance(seed: 4)
        var strokes: [VoicePerformance.Stroke] = []
        for k in 0..<40 {
            let start = Double(k) * 12
            let meaning = LineMeaning.allCases[k % LineMeaning.allCases.count]
            p.set(SpeechPlan(start: start + 0.5, end: start + 10, stresses: (0..<18).map { start + 0.9 + 0.5 * Double($0) },
                             sentences: [SpokenSentence(start: start + 0.5, end: start + 10, meaning: meaning)]), now: start, busy: [])
            strokes += p.strokes
        }
        #expect(Set(strokes.map(\.kind)).count == VoicePerformance.Kind.allCases.count)
        for side in VoicePerformance.Side.allCases {
            let share = Double(strokes.filter { $0.side == side }.count) / Double(strokes.count)
            #expect((0.1...0.65).contains(share), "\(side): \(share)")
        }
        // Not one stroke per stress: people gesture on some.
        let perMinute = Double(strokes.count) / (40 * 9.5 / 60)
        #expect((15...50).contains(perMinute), "\(perMinute) strokes a minute")
    }

    @Test(arguments: seeds)
    func herBrowsRiseThroughAQuestion(seed: UInt64) {
        let plan = SpeechPlanner.systemVoice(text: "Did you find the keys?", start: 6)
        let frames = play(plan, seed: seed, until: plan.end + 3, conditions: MotionConditions())
        let at = frames.last { $0.t <= plan.end - 0.02 }!.frame
        #expect(at.trace.brow > 0.8 && at[.surprised] > 0.15, "brows \(at.trace.brow), \(at[.surprised])")
        #expect(frames.last!.frame.trace.brow == 0 && frames.last!.frame[.surprised] == 0)
        #expect(frames.allSatisfy { $0.frame[.surprised] <= 0.3 && $0.frame[.happy] <= 0.2 }, "a raised brow is not a face of its own")
    }

    @Test(arguments: seeds)
    func sheBreathesInBeforeSheSpeaksAndAtItsPauses(seed: UInt64) {
        var b = BreathLayer(seed: seed, start: 0)
        var t = 0.0
        while t < 20 { _ = b.value(at: t); t += 0.05 }
        // Whatever moment it is, the next pause for breath is no sooner than the spec's shortest cycle.
        while t - b.cycleStart < 2.7 { t += 0.05; _ = b.value(at: t) }
        let before = b.value(at: t)
        b.speak(at: t, start: t + 0.5, pauses: [t + 3.5, t + 7.4])
        #expect(abs(b.value(at: t) - before) < 1e-9, "the breath jumped")
        #expect(b.value(at: t + 0.5) > 0.99, "not breathed in when she starts")
        var starts: [Double] = []
        var last = b.cycleStart
        for k in 0..<1000 { _ = b.value(at: t + Double(k) * 0.01); if b.cycleStart != last { last = b.cycleStart; starts.append(last - t) } }
        #expect(abs(starts[0] - 3.5) < 1e-9 && abs(starts[1] - 7.4) < 1e-9, "breaths in at \(starts)")
    }

    @Test(arguments: seeds)
    func talkingSheStillBreathesAndBlinksAtAHumanRate(seed: UInt64) throws {
        var director = MotionDirector(seed: seed, start: 0)
        let line = try recorded(at: 0, heard: true)
        let length = line.end - line.start
        var next = 1.0, blinks = 0, shut = false, breaths = 0, high = false
        let minutes = 6.0
        for i in 0..<Int(minutes * 60 * 60) {
            let t = Double(i) / 60
            if t >= next {
                director.speak(try recorded(at: t + 0.3, heard: i % 2 == 0), now: t)
                next = t + 0.3 + length
            }
            let f = director.frame(at: t, input: MotionInput(state: .talking))
            let closed = f[.blink] - f.trace.lid > 0.1
            if closed, !shut { blinks += 1 }
            shut = closed
            // The breath is what moves her upper chest; her shoulders are her hands' strokes' too.
            let chest = f.pose[.upperChest].pitch
            if !high, chest < -0.9 { high = true; breaths += 1 } else if high, chest > -0.4 { high = false }
        }
        #expect((20...30).contains(Double(blinks) / minutes), "\(Double(blinks) / minutes) blinks a minute")
        #expect((12...20).contains(Double(breaths) / minutes), "\(Double(breaths) / minutes) breaths a minute")
    }

    @Test(arguments: seeds)
    func theHandOnHerHipStaysThere(seed: UInt64) {
        var p = VoicePerformance(seed: seed)
        p.set(SpeechPlan(start: 1, end: 12, stresses: (0..<20).map { 1.5 + 0.5 * Double($0) }), now: 0, busy: [])
        let hip = MotionClip.handOnHip.pose(at: 0)
        for (base, hold, arm, free) in [(hip, HandHold(leftOnHip: 1), MotionBone.leftLowerArm, MotionBone.rightLowerArm),
                                        (hip.mirrored(), HandHold(rightOnHip: 1), .rightLowerArm, .leftLowerArm)] {
            var most = 0.0
            for k in 0..<1300 {
                let added = p.handsPose(at: Double(k) / 100, over: base, holding: hold)
                #expect(abs(added[arm].yaw) < 1e-9)
                most = max(most, abs(added[free].yaw))
            }
            #expect(most > 15, "the free hand moved \(most)°")
        }
    }

    // MARK: When she must be still

    @Test(arguments: seeds)
    func inCareNoneOfItShows(seed: UInt64) throws {
        let plan = try recorded(at: 6, heard: true), end = plan.end + 1
        let care = MotionConditions(care: true)
        let said = play(plan, seed: seed, until: end, hz: 30, conditions: care)
        let still = play(SpeechPlan(start: plan.start, end: plan.end, visemes: plan.visemes, lips: plan.lips), seed: seed, until: end, hz: 30, conditions: care)
        for (a, b) in zip(said, still) {
            for bone in MotionBone.allCases { #expect(a.frame.pose[bone] == b.frame.pose[bone], "\(bone) at \(a.t)") }
            #expect(a.frame.trace.brow == 0 && a.frame.trace.cheek == 0 && a.frame[.surprised] == 0 && a.frame[.happy] == 0)
        }
    }

    /// Her words move nothing below her face: not their strokes, not a gesture they name, not her head on her voice.
    @Test(arguments: seeds)
    func underReduceMotionNoneOfItShows(seed: UInt64) throws {
        let line = try recorded(at: 6, heard: true), end = line.end + 1, calm = MotionConditions(reduceMotion: true)
        let waves = SpeechPlan(start: line.start, end: line.end, gestures: [GestureCue(gesture: .wave, wordTime: line.start + 2)])
        let still = play(nil, seed: seed, until: end, hz: 30, conditions: calm)
        for plan in [line, waves] {
            for (a, b) in zip(play(plan, seed: seed, until: end, hz: 30, conditions: calm), still) {
                for bone in MotionBone.allCases where bone != .leftEye && bone != .rightEye {
                    #expect(a.frame.pose[bone] == b.frame.pose[bone], "\(bone) at \(a.t)")
                }
                #expect(a.frame.pose.hipsOffset == .zero && a.frame.trace.gesture == nil)
            }
        }
    }

    @Test(arguments: seeds)
    func careArrivingMidLineEasesItAwayWithin150ms(seed: UInt64) throws {
        let plan = try recorded(at: 6, heard: true), at = 8.0
        let said = play(plan, seed: seed, until: plan.end + 1, careAt: at)
        for (a, b) in zip(said, said.dropFirst()) where b.t >= at && b.t < at + 0.3 {
            for bone in armBones { #expect(abs(a.frame.pose[bone].yaw - b.frame.pose[bone].yaw) < 6, "\(bone) snapped at \(b.t)") }
        }
        for f in said where f.t >= at + MotionDirector.careClear {
            #expect(f.frame[.surprised] == 0 && f.frame[.happy] == 0 && f.frame.trace.brow == 0)
        }
    }

    @Test(arguments: seeds)
    func reduceMotionLeavesOnlyBreathBlinksAndTheMouth(seed: UInt64) throws {
        let plan = try recorded(at: 6, heard: true), end = plan.end + 1
        let calm = MotionConditions(reduceMotion: true)
        let said = play(plan, seed: seed, until: end, hz: 30, conditions: calm)
        let quiet = play(nil, seed: seed, until: end, hz: 30, conditions: calm)
        for (a, b) in zip(said, quiet) {
            for bone in MotionBone.allCases where bone != .leftEye && bone != .rightEye {
                #expect(a.frame.pose[bone] == b.frame.pose[bone], "\(bone) at \(a.t)")
            }
            #expect(a.frame[.surprised] == 0 && a.frame[.happy] == 0)
        }
    }

    // MARK: Smooth

    @Test(arguments: seeds)
    func aNewLineOrAStopNeverMakesHerJump(seed: UInt64) throws {
        var director = MotionDirector(seed: seed, start: 0)
        var random = AliveRandom(seed: seed), next = 1.0, before: MotionFrame?
        for i in 0..<Int(120 * 60) {
            let t = Double(i) / 60
            if t >= next {
                // Cut off anywhere, by silence or by another line.
                if random.unit() < 0.4 { director.stopSpeaking() } else { director.speak(try recorded(at: t + random.uniform(0...0.4), heard: random.unit() < 0.5), now: t) }
                next = t + random.uniform(0.3...5)
            }
            let f = director.frame(at: t, input: MotionInput(state: .talking, voice: MotionVoice(loudness: 0.6)))
            if let before {
                for bone in MotionBone.allCases where bone != .leftEye && bone != .rightEye {
                    let a = before.pose[bone], b = f.pose[bone]
                    let jump = max(abs(a.pitch - b.pitch), abs(a.yaw - b.yaw), abs(a.roll - b.roll))
                    #expect(jump < 6, "\(bone) jumped \(jump)° at \(t)")
                }
                #expect(abs(before.trace.brow - f.trace.brow) < 0.25)
            }
            before = f
        }
    }
}

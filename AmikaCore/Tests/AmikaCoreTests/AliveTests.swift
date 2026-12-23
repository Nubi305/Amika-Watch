import Foundation
import Testing
@testable import AmikaCore

// D-27: Amika is fully alive. AliveDirector (blink, breath, sway, gaze, emotion, calm stills), LipSync (mouth from her
// voice, measured on synthesized vowels), AliveManifest (the art manifest, art/MANIFEST.md).

@Suite("AliveDirector")
struct AliveDirectorTests {
    /// The emotion change is drawn: the outgoing look fades out over 0.25 s with the same breath, sway and gaze.
    @Test func emotionChangeHasAnOutgoingLayer() {
        var director = AliveDirector(start: 0)
        _ = director.frame(at: 1, state: .idle)
        let mid = director.frame(at: 1.1, state: .happy)
        let out = try? #require(mid.outgoing)
        #expect(out?.state == .idle)
        #expect(out?.mouth == AliveDirector.still(.idle).mouth)
        #expect(out?.brows == AliveDirector.still(.idle).brows)
        #expect(out?.scale == mid.scale && out?.swayDegrees == mid.swayDegrees && out?.gazeX == mid.gazeX)
        #expect(mid.incomingOpacity == mid.transition && mid.transition < 1)
        let settled = director.frame(at: 1.1 + AliveDirector.transitionTime, state: .happy)
        #expect(settled.outgoing == nil)
        #expect(settled.incomingOpacity == 1)
    }

    /// A face that stays in memory for days (a Watch app suspended, then shown) must not replan every missed blink
    /// and glance on the main thread at wake (review v15-alive: 94 ms after 24 h in a debug build).
    @Test func longGapsJumpForward() {
        let start = 1_000.0
        var director = AliveDirector(start: start)
        _ = director.frame(at: start + 1, state: .idle)
        let clock = ContinuousClock()
        let gap = 2 * 86_400.0
        let took = clock.measure {
            _ = director.frame(at: start + gap, state: .idle)
        }
        #expect(took < .milliseconds(20), "\(took)")
        // Still alive after the jump: blinks keep coming every 2-6 s, the gaze keeps moving.
        var blinks = BlinkSchedule(seed: 7, start: start)
        _ = blinks.openness(at: start + 1)
        _ = blinks.openness(at: start + gap)
        let next = blinks.blinks(from: start + gap, to: start + gap + 30)
        #expect(next.count >= 4 && next.count <= 20)
        #expect(blinks.starts.count < 40)
        var gaze = GazeSchedule(seed: 7, start: start)
        let a = gaze.idle(at: start + gap)
        #expect(abs(a.x) <= 0.45 && abs(a.y) <= 0.25)
    }

    @Test func blinksComeAtTheSpecRatesWithRandomGapsSometimesDouble() {
        // MOTION_SPEC: about 17 a minute idle and 26 talking; gaps never periodic (coefficient of variation > 0.5);
        // each blink 100-400 ms. Three simulated hours each.
        for (talking, rate) in [(false, 12.0...25.0), (true, 20.0...30.0)] {
            var schedule = BlinkSchedule(seed: 42, start: 0)
            let blinks = schedule.blinks(from: 0, to: 10_800, talking: talking)
            let perMinute = Double(blinks.count) / 180
            #expect(rate.contains(perMinute), "talking \(talking): \(perMinute) a minute")
            #expect(abs(perMinute - (talking ? 26 : 17)) < 2, "talking \(talking): \(perMinute) a minute")
            let gaps = zip(blinks, blinks.dropFirst()).map { $1.start - $0.start }
            let mean = gaps.reduce(0, +) / Double(gaps.count)
            let sd = (gaps.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(gaps.count)).squareRoot()
            #expect(sd / mean > 0.5, "gap CV \(sd / mean)")
            #expect(blinks.allSatisfy { $0.length >= 0.1 && $0.length <= 0.4 })
            // Blinks never overlap.
            #expect(zip(blinks, blinks.dropFirst()).allSatisfy { $0.start + $0.length < $1.start })
            let doubles = gaps.filter { $0 < 0.5 }.count
            let share = Double(doubles) / Double(blinks.count)
            #expect(share > 0.05 && share < 0.2, "double share \(share)")
        }
    }

    @Test func blinkTimingIsReproducibleFromTheSeed() {
        var a = BlinkSchedule(seed: 7, start: 100)
        var b = BlinkSchedule(seed: 7, start: 100)
        var c = BlinkSchedule(seed: 8, start: 100)
        let first = a.blinks(from: 100, to: 200)
        #expect(first == b.blinks(from: 100, to: 200))
        #expect(first != c.blinks(from: 100, to: 200))
    }

    @Test func oneBlinkClosesFullyAndReopens() {
        var schedule = BlinkSchedule(seed: 3, start: 0)
        let blink = schedule.blinks(from: 0, to: 10)[0]
        let start = blink.start
        #expect(schedule.openness(at: start - 0.01) == 1)
        #expect(schedule.openness(at: start + 0.15 * blink.length) > 0 && schedule.openness(at: start + 0.15 * blink.length) < 1)
        #expect(schedule.openness(at: start + 0.4 * blink.length) == 0)
        #expect(schedule.openness(at: start + blink.length + 0.001) == 1)
    }

    @Test func idleFramesBlinkBreatheAndSway() {
        var director = AliveDirector(seed: 1, start: 0)
        var closed = 0, half = 0
        var scales: [Double] = [], sways: [Double] = []
        for i in 0..<(60 * 30) {
            let f = director.frame(at: Double(i) / 30, state: .idle)
            if f.eyes == .closed { closed += 1 }
            if f.eyes == .half { half += 1 }
            scales.append(f.scale)
            sways.append(f.swayDegrees)
            #expect(!f.still)
        }
        #expect(closed > 0 && half > 0, "she blinked")
        #expect(scales.min()! >= 1 - 1e-9 && scales.max()! <= 1.03 + 1e-9)
        #expect(scales.max()! > 1.029, "full breath reached")
        #expect(sways.map(abs).max()! <= AliveDirector.swayAmplitude + 1e-9)
        #expect(sways.max()! > 0.3 && sways.min()! < -0.3, "she sways both ways")
    }

    /// MOTION_SPEC: 12-20 breaths a minute, each a little different (no fixed loop), even sleepy.
    @Test func sheBreathesTwelveToTwentyTimesAMinuteNeverOnALoop() {
        for energy in [1.0, DayEnergy.of(hour: 2)] {
            var breath = BreathCycle(seed: 1, start: 0)
            let starts = breath.starts(from: 0, to: 600, energy: energy)
            let perMinute = Double(starts.count) / 10
            #expect(perMinute >= 12 && perMinute <= 20, "energy \(energy): \(perMinute) a minute")
            let lengths = Set(zip(starts, starts.dropFirst()).map { (($1 - $0) * 10).rounded() })
            #expect(lengths.count > 5, "breaths of \(lengths.count) lengths")
        }
        // The inhale is shorter than the exhale: the rise from empty to full takes 40 % of a breath.
        var breath = BreathCycle(seed: 2, start: 0)
        let samples = stride(from: 0.0, to: 60, by: 0.01).map { breath.value(at: $0) }
        var rising = 0
        for (a, b) in zip(samples, samples.dropFirst()) where b > a { rising += 1 }
        let share = Double(rising) / Double(samples.count)
        #expect(share > 0.35 && share < 0.45, "rising \(share)")
    }

    @Test func neverBlinksWhileAnEmotionHoldsTheEyesClosed() {
        for state in [PetState.happy, .sleeping] {
            var director = AliveDirector(seed: 5, start: 0)
            // Happy, her eyes smile shut and open again (AliveDirector.smileLength): she blinks only while they are open.
            for i in 0..<(30 * 30) {
                let t = Double(i) / 30
                let f = director.frame(at: t, state: state)
                guard state == .sleeping || t.truncatingRemainder(dividingBy: AliveDirector.smileEvery) < AliveDirector.smileLength else { continue }
                #expect(f.eyes == (state == .happy ? .happyClosed : .closed))
                #expect(f.eyeOpenness == 0)
            }
        }
        #expect(AliveDirector.eyesClosedFor(.happy) && AliveDirector.eyesClosedFor(.sleeping))
        #expect(!AliveDirector.eyesClosedFor(.idle))
    }

    @Test func gazeUpWhileThinkingAtYouWhileListening() {
        var director = AliveDirector(seed: 9, start: 0)
        for i in 0..<300 {
            let t = Double(i) / 30
            let thinking = director.frame(at: t, state: .thinking)
            #expect(thinking.gazeY <= -0.6)
            #expect(thinking.eyes == .lookUp || thinking.eyes == .half || thinking.eyes == .closed)
        }
        // Listening: eyes on the person 70-80 % of the time (MOTION_SPEC accepts 60-85 %), never a stare past 5 s,
        // glancing away in between. Ten simulated minutes.
        var on = 0, listenLooks = 0, held = 0.0, longestHold = 0.0
        for i in 300..<(300 + 600 * 20) {
            let listening = director.frame(at: Double(i) / 20, state: .listening)
            listenLooks += 1
            if listening.gazeX == 0 && listening.gazeY == 0 {
                on += 1
                held += 0.05
                longestHold = max(longestHold, held)
            } else {
                held = 0
            }
        }
        let share = Double(on) / Double(listenLooks)
        print(String(format: "MOTION-SPEC listening gaze: on the person %.2f, longest look %.1f s", share, longestHold))
        #expect(share >= 0.7 && share <= 0.8, "on the person \(share)")
        #expect(longestHold <= 5.05, "longest look \(longestHold) s")
        var idleDirector = AliveDirector(seed: 9, start: 0)
        var looks = Set<String>()
        for i in 0..<(60 * 20) {
            let f = idleDirector.frame(at: Double(i) / 20, state: .idle)
            if f.body.fidget == .lookAround { continue }   // it looks further round
            #expect(abs(f.gazeX) <= 0.45 + 1e-9 && f.gazeY >= -0.2 - 1e-9 && f.gazeY <= 0.25 + 1e-9)
            looks.insert(String(format: "%.2f,%.2f", f.gazeX, f.gazeY))
        }
        #expect(looks.count > 5, "idle glances move")
    }

    @Test func emotionChangesCrossFade() {
        var director = AliveDirector(seed: 2, start: 0)
        _ = director.frame(at: 1, state: .idle)
        let start = director.frame(at: 2, state: .happy)
        #expect(start.fromState == .idle && start.transition == 0)
        let mid = director.frame(at: 2.1, state: .happy)
        #expect(mid.transition > 0.3 && mid.transition < 0.5 && mid.fromState == .idle)
        let done = director.frame(at: 2.3, state: .happy)
        #expect(done.transition == 1 && done.fromState == nil)
        #expect(done.mouth == .smile && done.eyes == .happyClosed)
        // Brows follow the emotion (sad: worried; working: focused).
        #expect(director.frame(at: 5, state: .sad).brows == .worried)
        #expect(director.frame(at: 6, state: .working).brows == .focused)
    }

    @Test func noBlinkInTheFirstHalfOfAnEmotionChange() {
        // Find a blink, then change state exactly then: the eyes stay at rest.
        var probe = AliveDirector(seed: 11, start: 0)
        let times = (30..<600).map { Double($0) / 30 }
        guard let blink = times.first(where: { probe.frame(at: $0, state: .idle).eyeOpenness < 1 }) else {
            Issue.record("no blink in 20 s"); return
        }
        var director = AliveDirector(seed: 11, start: 0)
        for t in times where t < blink { _ = director.frame(at: t, state: .idle) }
        let f = director.frame(at: blink + 0.07, state: .listening)
        #expect(f.eyeOpenness == 1 && f.eyes == .open)
    }

    @Test func calmConditionsGiveStills() {
        for conditions in [AliveConditions(luminanceReduced: true)] {
            var director = AliveDirector(seed: 4, start: 0)
            let frames = (0..<200).map { director.frame(at: Double($0) / 20, state: .idle, conditions: conditions) }
            #expect(Set(frames.map { "\($0)" }).count == 1, "\(conditions) is a still")
            #expect(frames[0].still && frames[0].scale == 1 && frames[0].swayDegrees == 0 && frames[0].eyeOpenness == 1)
        }
        // Reduce Motion and Low Power keep her breath and blinks only (MOTION_SPEC): no sway, no glance, no head or body
        // motion. (Low Power was a still until 2026-12-22: on a phone she looked like a frozen picture.)
        for calm in [AliveConditions(reduceMotion: true), AliveConditions(lowPower: true)] {
            var reduced = AliveDirector(seed: 4, start: 0)
            let frames = (0..<(60 * 15)).map { reduced.frame(at: Double($0) / 15, state: .idle, conditions: calm) }
            #expect(frames.allSatisfy { $0.still && $0.swayDegrees == 0 && $0.gazeX == 0 && $0.gazeY == 0 && $0.headRoll == 0
                && $0.headX == 0 && $0.headY == 0 && $0.bobY == 0 })
            #expect(frames.allSatisfy { var b = $0.body; b.breath = 0; return b == .rest })
            #expect(frames.contains { $0.scale > 1.025 } && frames.contains { $0.scale < 1.005 }, "she breathes")
            #expect(frames.contains { $0.eyes == .closed }, "she blinks")
        }
        // Sleeping never moves (quiet hours), even with full motion allowed.
        var director = AliveDirector(seed: 4, start: 0)
        let sleeping = (0..<100).map { director.frame(at: Double($0) / 10, state: .sleeping) }
        #expect(Set(sleeping.map { "\($0)" }).count == 1)
    }

    /// docs/briefs/mouth-everywhere.md: Reduce Motion keeps the mouth with her voice (as Low Power does); Always On
    /// stays a still.
    @Test func lowPowerAndReduceMotionStillLipSyncAlwaysOnDoesNot() {
        var director = AliveDirector(seed: 4, start: 0)
        let speech = MouthShape(mouth: .o, open: 0.7)
        let low = director.frame(at: 1, state: .talking, speech: speech, conditions: AliveConditions(lowPower: true))
        #expect(low.mouth == .o && low.mouthOpen == 0.7 && low.swayDegrees == 0 && low.headRoll == 0)
        let reduce = director.frame(at: 1, state: .talking, speech: speech, conditions: AliveConditions(reduceMotion: true))
        #expect(reduce.mouth == .o && reduce.mouthOpen == 0.7 && reduce.swayDegrees == 0 && reduce.headRoll == 0)
        let dim = director.frame(at: 1, state: .talking, speech: speech, conditions: AliveConditions(luminanceReduced: true))
        #expect(dim.mouth == .a && dim.mouthOpen == 0.4 && dim.still)
    }

    @Test func talkingFollowsHerVoiceElseAGentleFlap() {
        var director = AliveDirector(seed: 4, start: 0)
        let voiced = director.frame(at: 3, state: .talking, speech: MouthShape(mouth: .i, open: 0.4))
        #expect(voiced.mouth == .i && voiced.mouthOpen == 0.4)
        let opens = (0..<30).map { director.frame(at: 3 + Double($0) / 30, state: .talking).mouthOpen }
        #expect(opens.min()! < 0.3 && opens.max()! > 0.6)
        let silent = director.frame(at: 3, state: .talking, speech: .closed)
        #expect(silent.mouth == .closed && silent.mouthOpen == 0)
    }

    @Test func frameRatePlan() {
        #expect(AliveDirector.frameInterval(state: .idle, speaking: false, conditions: AliveConditions()) == 1.0 / 20)
        #expect(AliveDirector.frameInterval(state: .talking, speaking: true, conditions: AliveConditions()) == 1.0 / 30)
        #expect(AliveDirector.frameInterval(state: .idle, speaking: false, conditions: AliveConditions(reduceMotion: true)) == 1.0 / 15)
        #expect(AliveDirector.frameInterval(state: .sleeping, speaking: false, conditions: AliveConditions(reduceMotion: true)) == nil)
        #expect(AliveDirector.frameInterval(state: .talking, speaking: true, conditions: AliveConditions(reduceMotion: true)) == 1.0 / 15)
        #expect(AliveDirector.frameInterval(state: .talking, speaking: true, conditions: AliveConditions(luminanceReduced: true)) == nil)
        #expect(AliveDirector.frameInterval(state: .idle, speaking: false, conditions: AliveConditions(luminanceReduced: true)) == nil)
        #expect(AliveDirector.frameInterval(state: .idle, speaking: false, conditions: AliveConditions(lowPower: true)) == 1.0 / 15)
        #expect(AliveDirector.frameInterval(state: .talking, speaking: true, conditions: AliveConditions(lowPower: true)) == 1.0 / 15)
        #expect(AliveDirector.frameInterval(state: .sleeping, speaking: false, conditions: AliveConditions()) == nil)
    }

    @Test func everyStateHasAStillThatMatchesItsLook() {
        for state in PetState.allCases {
            let s = AliveDirector.still(state)
            #expect(s.still && s.state == state)
            #expect(s.blush == PetLook.of(state).blush)
        }
        #expect(AliveDirector.still(.thinking).eyes == .lookUp)
        #expect(AliveDirector.still(.sad).mouth == .frown)
        #expect(AliveDirector.still(.listening).mouth == .closed)
    }
}

// MARK: - lip-sync

/// Source-filter vowel synthesis: a glottal pulse train through three formant resonators, 24 kHz PCM16.
enum VowelSynth {
    static let rate = 24_000.0

    static func formants(_ vowel: AliveMouth) -> (Double, Double, Double) {
        switch vowel {
        case .a: (850, 1_400, 2_900)
        case .i: (320, 2_800, 3_400)
        case .u: (380, 1_550, 2_800)
        case .e: (560, 2_350, 3_000)
        case .o: (560, 950, 2_800)
        default: (500, 1_500, 2_500)
        }
    }

    static func vowel(_ vowel: AliveMouth, f0: Double, seconds: Double, rmsDB: Double = -20, formantScale: Double = 1) -> [Double] {
        let n = Int(rate * seconds)
        // Glottal source: a smoothed pulse once per period, with a little jitter-free vibrato.
        var source = [Double](repeating: 0, count: n)
        var phase = 0.0
        for i in 0..<n {
            let f = f0 * (1 + 0.01 * sin(2 * .pi * 5 * Double(i) / rate))
            phase += f / rate
            if phase >= 1 { phase -= 1 }
            // Rosenberg-like pulse: open phase 60%.
            source[i] = phase < 0.6 ? sin(.pi * phase / 0.6) * sin(.pi * phase / 0.6) : 0
        }
        // Differentiate (lip radiation) and filter through the formants.
        var y = [Double](repeating: 0, count: n)
        for i in 1..<n { y[i] = source[i] - source[i - 1] }
        let (f1, f2, f3) = formants(vowel)
        for (f, bw) in [(f1 * formantScale, 90.0), (f2 * formantScale, 110.0), (f3 * formantScale, 150.0)] {
            y = resonate(y, f: f, bw: bw)
        }
        let rms = sqrt(y.map { $0 * $0 }.reduce(0, +) / Double(n))
        let gain = pow(10, rmsDB / 20) / max(rms, 1e-12)
        return y.map { $0 * gain }
    }

    static func resonate(_ x: [Double], f: Double, bw: Double) -> [Double] {
        let r = exp(-.pi * bw / rate)
        let c = 2 * r * cos(2 * .pi * f / rate)
        let d = -r * r
        let g = 1 - c - d
        var y = [Double](repeating: 0, count: x.count)
        for i in 0..<x.count {
            y[i] = g * x[i] + c * (i > 0 ? y[i - 1] : 0) + d * (i > 1 ? y[i - 2] : 0)
        }
        return y
    }

    static func pcm(_ x: [Double]) -> [Int16] {
        x.map { Int16(max(-32_767, min(32_767, ($0 * 32_767).rounded()))) }
    }

    static func silence(_ seconds: Double) -> [Double] { [Double](repeating: 0, count: Int(rate * seconds)) }
}

@Suite("LipSync")
struct LipSyncTests {
    func track(_ samples: [Int16], chunk: Int? = nil) -> MouthTrack {
        var t = MouthTrack()
        if let chunk {
            var i = 0
            while i < samples.count {
                t.append(samples: Array(samples[i..<min(samples.count, i + chunk)]))
                i += chunk
            }
        } else {
            t.append(samples: samples)
        }
        t.finish()
        return t
    }

    @Test(arguments: [180.0, 210.0, 240.0])
    func everyVowelIsRecognised(f0: Double) {
        for vowel in [AliveMouth.a, .i, .u, .e, .o] {
            let t = track(VowelSynth.pcm(VowelSynth.vowel(vowel, f0: f0, seconds: 0.5)))
            // Judge the steady middle, after the vowel hold.
            let middle = t.keyframes.filter { $0.time > 0.1 && $0.time < 0.4 }
            let hits = middle.filter { $0.shape.mouth == vowel }.count
            #expect(Double(hits) / Double(middle.count) > 0.9, "\(vowel) at f0 \(f0): \(hits)/\(middle.count), heard \(Set(middle.map(\.shape.mouth)))")
        }
    }

    /// Accuracy over a grid: 5 vowels x pitch 140...300 Hz x formants scaled 0.9 / 1.0 / 1.1 (other speakers), judged
    /// by the majority shape of the steady part. Measured here: printed, and held at 85% or better.
    @Test func vowelAccuracyOverPitchAndSpeaker() {
        var right = 0, total = 0
        var misses: [String] = []
        for vowel in [AliveMouth.a, .i, .u, .e, .o] {
            for f0 in stride(from: 140.0, through: 300, by: 20) {
                for scale in [0.9, 1.0, 1.1] {
                    let t = track(VowelSynth.pcm(VowelSynth.vowel(vowel, f0: f0, seconds: 0.4, formantScale: scale)))
                    let middle = t.keyframes.filter { $0.time > 0.1 && $0.time < 0.3 }.map(\.shape.mouth)
                    let counts = Dictionary(grouping: middle, by: { $0 }).mapValues(\.count)
                    let heard = counts.max { $0.value < $1.value }?.key
                    total += 1
                    if heard == vowel { right += 1 } else { misses.append("\(vowel)@\(Int(f0))x\(scale)->\(heard?.rawValue ?? "-")") }
                }
            }
        }
        let accuracy = Double(right) / Double(total)
        print("LipSync vowel accuracy: \(right)/\(total) (\(Int((accuracy * 100).rounded()))%); misses: \(misses.joined(separator: " "))")
        #expect(accuracy >= 0.85)
    }

    @Test func silenceKeepsTheMouthClosed() {
        let t = track(VowelSynth.pcm(VowelSynth.silence(0.5)))
        #expect(t.keyframes.allSatisfy { $0.shape == .closed })
        // Quiet noise below the gate too.
        var noise = AliveRandom(seed: 1)
        let quiet = (0..<12_000).map { _ in Int16((noise.unit() - 0.5) * 100) }
        #expect(track(quiet).keyframes.allSatisfy { $0.shape == .closed })
    }

    @Test func louderOpensWider() {
        func steadyOpen(_ db: Double) -> Double {
            let t = track(VowelSynth.pcm(VowelSynth.vowel(.a, f0: 220, seconds: 0.4, rmsDB: db)))
            return t.shape(at: 0.3).open
        }
        let soft = steadyOpen(-36), mid = steadyOpen(-26), loud = steadyOpen(-16)
        #expect(soft < mid && mid < loud, "\(soft) \(mid) \(loud)")
        #expect(loud > 0.85)
        // Narrow vowels open less than "a" at the same level.
        let i = track(VowelSynth.pcm(VowelSynth.vowel(.i, f0: 220, seconds: 0.4, rmsDB: -16))).shape(at: 0.3).open
        #expect(i < loud * 0.6)
    }

    /// The judge: mouth within 50 ms of the audio. Measured on a vowel that starts and stops at known times.
    @Test func mouthFollowsTheAudioWithin50ms() {
        let onset = 0.5, offset = 1.0
        var samples = VowelSynth.silence(onset)
        samples += VowelSynth.vowel(.a, f0: 220, seconds: offset - onset)
        samples += VowelSynth.silence(0.5)
        let t = track(VowelSynth.pcm(samples))
        let steady = t.shape(at: 0.8).open
        // Opening: first time the mouth is at half its steady opening.
        let opened = stride(from: 0.0, to: 1.5, by: 0.001).first { t.shape(at: $0).open >= steady / 2 }!
        // Closing: first time after the offset that it is under half.
        let closed = stride(from: offset - 0.1, to: 1.5, by: 0.001).first { t.shape(at: $0).open < steady / 2 }!
        let openLag = opened - onset, closeLag = closed - offset
        #expect(abs(openLag) <= 0.05, "open lag \(Int(openLag * 1000)) ms")
        #expect(abs(closeLag) <= 0.05, "close lag \(Int(closeLag * 1000)) ms")
        #expect(t.shape(at: onset - 0.05).open == 0, "no mouth before the sound")
        #expect(t.shape(at: offset + 0.15) == .closed)
        print("LipSync alignment: open \(Int((openLag * 1000).rounded())) ms, close \(Int((closeLag * 1000).rounded())) ms")
    }

    @Test func vowelChangesFollowSpeechWithinTheHold() {
        var samples = VowelSynth.vowel(.a, f0: 200, seconds: 0.3)
        samples += VowelSynth.vowel(.i, f0: 200, seconds: 0.3)
        let t = track(VowelSynth.pcm(samples))
        #expect(t.shape(at: 0.2).mouth == .a)
        let switched = t.keyframes.first { $0.time > 0.3 && $0.shape.mouth == .i }!.time
        #expect(switched - 0.3 <= 0.08, "vowel switch after \(Int((switched - 0.3) * 1000)) ms")
    }

    @Test func streamingChunksGiveTheSameTrackAsOneBuffer() {
        let samples = VowelSynth.pcm(VowelSynth.vowel(.o, f0: 180, seconds: 0.4) + VowelSynth.vowel(.e, f0: 180, seconds: 0.4))
        // 4,800 samples = the 9,600-byte WatchConnectivity chunk (D-16); 333 = an odd size that splits sample pairs.
        let whole = track(samples)
        #expect(track(samples, chunk: 4_800) == whole)
        #expect(track(samples, chunk: 333) == whole)
        // And through the PCM16 byte path.
        var bytes = Data()
        for s in samples { withUnsafeBytes(of: s.littleEndian) { bytes.append(contentsOf: $0) } }
        var t = MouthTrack()
        var i = 0
        while i < bytes.count {
            t.append(pcm16: bytes.subdata(in: i..<min(bytes.count, i + 9_600)))
            i += 9_600
        }
        t.finish()
        #expect(t == whole)
    }

    @Test func lookupIsSafeEverywhere() {
        let empty = MouthTrack()
        #expect(empty.shape(at: 0) == .closed && empty.shape(at: -1) == .closed && empty.duration == 0)
        let t = track(VowelSynth.pcm(VowelSynth.vowel(.a, f0: 220, seconds: 0.3)))
        #expect(t.shape(at: -5) == .closed)
        #expect(t.shape(at: 1_000) == .closed)
        #expect(t.duration > 0.3)
        // Every shape is a valid value.
        for ms in stride(from: 0, to: 600, by: 3) {
            let s = t.shape(at: Double(ms) / 1000)
            #expect(s.open >= 0 && s.open <= 1)
            #expect(s.open == 0 ? s.mouth == .closed : s.mouth != .closed)
        }
    }

    /// Cost of the analysis, for the report (the Lab measures it on the device). Generous bound: it must run much
    /// faster than real time even on this container.
    @Test func analysisIsFasterThanRealTime() {
        let samples = VowelSynth.pcm(VowelSynth.vowel(.a, f0: 220, seconds: 5))
        let clock = ContinuousClock()
        let elapsed = clock.measure { _ = track(samples) }
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        print("LipSync analysis: \(String(format: "%.1f", seconds * 1000)) ms for 5 s of audio (\(String(format: "%.1f", seconds / 5 * 100))% of real time)")
        #expect(seconds < 2.5)
    }
}

// MARK: - manifest

@Suite("AliveManifest (art/MANIFEST.md)")
struct AliveManifestTests {
    // The art tooling's own example (schema "amika-alive/1"), with made-up file names and offsets.
    static let sample = """
    {
      "schema": "amika-alive/1", "target": "watch-41", "method": "layers",
      "canvas": {"width": 260, "height": 260}, "base": "base.png", "pivot": {"x": 0.5, "y": 0.9},
      "layers": {
        "eyes": {"default": "open", "states": {
          "open": {"file": null, "x": 92, "y": 101, "width": 76, "height": 30},
          "closed": {"file": "eyes_closed.png", "x": 92, "y": 101, "width": 76, "height": 30},
          "look_up": {"file": "eyes_look_up.png", "x": 92, "y": 99, "width": 76, "height": 32}
        }},
        "mouth": {"default": "closed", "states": {
          "closed": {"file": null, "x": 115, "y": 150, "width": 30, "height": 20},
          "a": {"file": "mouth_a.png", "x": 115, "y": 150, "width": 30, "height": 20},
          "o": {"file": "mouth_o.png", "x": 115, "y": 150, "width": 30, "height": 20},
          "smile": {"file": "mouth_smile.png", "x": 115, "y": 150, "width": 30, "height": 20}
        }},
        "brows": {"default": null, "states": {"sad": {"file": "brows_sad.png", "x": 90, "y": 88, "width": 80, "height": 14}}},
        "blush": {"default": null, "states": {"on": {"file": "blush_on.png", "x": 80, "y": 130, "width": 100, "height": 16}}}
      },
      "emotions": {"happy": {"eyes": "happy_closed", "mouth": "smile", "blush": "on"}},
      "bytes_total": 183211, "budget_bytes": 204800,
      "credits": ["stand-in"],
      "future_key": {"ignored": true}
    }
    """

    func manifest(_ json: String = sample) throws -> AliveManifest { try AliveManifest.decode(Data(json.utf8)) }

    @Test func decodesTheAgreedSchema() throws {
        let m = try manifest()
        #expect(m.target == "watch-41" && m.method == "layers" && m.canvas.width == 260 && m.credits == ["stand-in"])
        #expect(m.bytesTotal == 183_211 && m.budgetBytes == 204_800)
        #expect(m.anchor == AliveManifest.Point(x: 0.5, y: 0.9))
        #expect(m.baseAsset == "amika_alive_watch-41_base")
        #expect(m.emotions?["happy"]?["blush"] == "on")
    }

    @Test func rejectsWhatItCannotDraw() {
        #expect(throws: AliveManifest.Problem.notJSON) { try manifest("nope") }
        #expect(throws: AliveManifest.Problem.unknownSchema("amika-alive/2")) {
            try manifest(Self.sample.replacingOccurrences(of: "amika-alive/1", with: "amika-alive/2"))
        }
        #expect(throws: AliveManifest.Problem.missing("eyes.closed")) {
            try manifest(Self.sample.replacingOccurrences(of: "\"closed\": {\"file\": \"eyes_closed.png\"", with: "\"shut\": {\"file\": \"eyes_closed.png\""))
        }
        #expect(throws: AliveManifest.Problem.missing("mouth.a")) {
            try manifest(Self.sample.replacingOccurrences(of: "\"a\": {", with: "\"aa\": {"))
        }
        #expect(throws: AliveManifest.Problem.badPatch("blush.on")) {
            try manifest(Self.sample.replacingOccurrences(of: "\"x\": 80, \"y\": 130", with: "\"x\": 200, \"y\": 130"))
        }
    }

    @Test func statesFallBackAndNullFilesDrawNothing() throws {
        let m = try manifest()
        #expect(m.eyes(.open) == nil)                                   // base shows open eyes
        #expect(m.eyes(.closed)?.file == "eyes_closed.png")
        #expect(m.eyes(.half)?.file == "eyes_closed.png")               // closest shape
        #expect(m.eyes(.happyClosed)?.file == "eyes_closed.png")
        #expect(m.eyes(.surprised) == nil)                              // layer default: open = the base
        #expect(m.eyes(.lookUp)?.file == "eyes_look_up.png")
        #expect(m.mouth(.u)?.file == "mouth_o.png")
        #expect(m.mouth(.i)?.file == "mouth_a.png")
        #expect(m.mouth(.frown) == nil && m.mouth(.closed) == nil)
        #expect(m.brows(.worried)?.file == "brows_sad.png" && m.brows(.focused) == nil && m.brows(.none) == nil)
        #expect(m.blush(true)?.file == "blush_on.png" && m.blush(false) == nil)
        #expect(m.asset(try #require(m.mouth(.a))) == "amika_alive_watch-41_mouth_a")
    }

    @Test func picksTheTargetForTheScreen() {
        #expect(AliveManifest.watchTargets(forScreenWidthPixels: 324).first == "watch-40")
        #expect(AliveManifest.watchTargets(forScreenWidthPixels: 410).first == "watch-49")
        #expect(AliveManifest.watchTargets(forScreenWidthPixels: 416).first == "watch-46")
        #expect(AliveManifest.watchTargets(forScreenWidthPixels: 352).count == 7)
        #expect(AliveManifest.manifestAsset(target: "phone") == "amika_alive_phone_manifest")
        #expect(AliveManifest.imageAsset(target: "phone", file: "sub/eyes_half.png") == "amika_alive_phone_eyes_half")
    }

    @Test func patchesFollowTheDirectorFrame() throws {
        let m = try manifest()
        var frame = AliveDirector.still(.idle)
        frame.mouth = .smile
        frame.blush = true
        #expect(m.patches(for: frame).map(\.file) == ["mouth_smile.png", "blush_on.png"])
        frame.eyes = .closed
        frame.mouth = .o
        frame.blush = false
        frame.brows = .worried
        #expect(m.patches(for: frame).map(\.file) == ["eyes_closed.png", "brows_sad.png", "mouth_o.png"])
    }

    @Test func poseSwaySequenceIsValidatedButNotDrawn() throws {
        let json = Self.sample.replacingOccurrences(of: "\"emotions\":", with: """
        "sequences": {"sway": {"fps": 10, "loop": true, "frames": [
          {"file": null},
          {"file": "sway_1.png", "x": 0, "y": 0, "width": 260, "height": 200, "head": {"yaw": 0.2, "pitch": 0, "roll": -0.1}}]}},
        "emotions":
        """)
        let m = try manifest(json)
        #expect(m.sequences?["sway"]?.frames.count == 2 && m.sequences?["sway"]?.frames[0].file == nil)
        var frame = AliveDirector.still(.idle)
        frame.eyes = .closed
        #expect(m.patches(for: frame).first?.file == "eyes_closed.png")
        #expect(!m.patches(for: frame).contains { $0.file == "sway_1.png" })
        #expect(throws: AliveManifest.Problem.badPatch("sequences.sway[1]")) {
            try manifest(json.replacingOccurrences(of: "\"sway_1.png\", \"x\": 0", with: "\"sway_1.png\", \"x\": 10"))
        }
        #expect(throws: AliveManifest.Problem.badPatch("sequences.sway")) {
            try manifest(json.replacingOccurrences(of: "\"fps\": 10", with: "\"fps\": 0"))
        }
    }
}

// MARK: - Lab

@Suite("Alive Lab check")
struct AliveLabTests {
    @Test func framesBecomeIntervalsAndCPU() {
        var run = AliveLabRun(device: .watch)
        for t in [0.0, 0.0333, 0.0334, 0.0667, 0.1667] { run.frame(at: t) }  // 0.0334 is a duplicate of 0.0333
        #expect(run.frameTimes.count == 4)
        let ms = run.intervalsMs.map { Int($0.rounded()) }
        #expect(ms == [33, 33, 100])
        let results = run.results(cpuSeconds: 1.5, wallSeconds: 10, at: 99)
        #expect(results.map(\.check) == [.aliveFrameWatch, .aliveCPUWatch])
        #expect(results[0].status == .info && results[0].samples == 3 && results[0].maxMs.map { Int($0.rounded()) } == 100)
        #expect(results[1].status == .info && results[1].value == 15 && results[1].unit == .pct)
        let phone = AliveLabRun(device: .phone).results(cpuSeconds: nil, wallSeconds: 10, at: 1)
        #expect(phone.map(\.check) == [.aliveFramePhone, .aliveCPUPhone])
        #expect(phone.allSatisfy { $0.status == .notMeasured })
        #expect(LabCheck.aliveCPUWatch.device == .watch && LabCheck.aliveFramePhone.device == .phone)
        #expect(LabCheck.aliveFrameWatch.budget == nil && LabCheck.aliveFrameWatch.unit == .ms)
    }

    @Test func testVoiceMovesTheMouthThroughTheVowels() {
        let voice = AliveLabRun.testVoice(seconds: 2.2)
        #expect(voice.count == Int(2.2 * 24_000) * 2)
        var track = MouthTrack()
        track.append(pcm16: voice)
        track.finish()
        let shapes = Set(track.keyframes.map(\.shape.mouth))
        #expect(shapes.isSuperset(of: [.closed, .a, .i, .e, .o]), "\(shapes)")
        #expect(track.keyframes.contains { $0.shape.open > 0.5 })
    }
}

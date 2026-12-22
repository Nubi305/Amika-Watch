import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/live-3d.md step 2: MotionDirector held to docs/research/MOTION_SPEC.md's acceptance checks, measured on
// its own output over simulated minutes. Times are made up (R-024); each check runs on several seeds.

private let seeds: [UInt64] = [1, 7, 42, 1234, 98765]

/// One sampled frame.
private struct Sample {
    let t: TimeInterval
    let frame: MotionFrame
}

/// Runs a director from 0 to `seconds` at `hz`, with `state` (or `stateAt`) and the events given.
private func simulate(seed: UInt64, seconds: Double, hz: Double, state: PetState = .idle,
                      stateAt: ((TimeInterval) -> PetState)? = nil,
                      voice: ((TimeInterval) -> MotionVoice?)? = nil,
                      conditions: MotionConditions = MotionConditions(),
                      cues: [(TimeInterval, MotionCue)] = [], plan: SpeechPlan? = nil,
                      planAt: TimeInterval = 0) -> [Sample] {
    var director = MotionDirector(seed: seed, start: 0)
    var pending = cues.sorted { $0.0 < $1.0 }
    var planned = plan == nil
    var out: [Sample] = []
    out.reserveCapacity(Int(seconds * hz) + 1)
    let n = Int(seconds * hz)
    for i in 0...n {
        let t = Double(i) / hz
        while let first = pending.first, first.0 <= t {
            director.cue(first.1, at: first.0)
            pending.removeFirst()
        }
        if !planned, let plan, t >= planAt {
            director.speak(plan, now: t)
            planned = true
        }
        let input = MotionInput(state: stateAt?(t) ?? state, voice: voice?(t), conditions: conditions)
        out.append(Sample(t: t, frame: director.frame(at: t, input: input)))
    }
    return out
}

/// Blinks seen in the output: (start, length) where the blink weight is 0.1 above the lids' floor (take 4: they sit
/// lower while she looks down).
private func blinks(_ samples: [Sample]) -> [(start: Double, length: Double)] {
    var out: [(Double, Double)] = []
    var start: Double?
    for s in samples {
        let closed = s.frame[.blink] - s.frame.trace.lid > 0.1
        if closed, start == nil { start = s.t }
        if !closed, let b = start {
            out.append((b, s.t - b))
            start = nil
        }
    }
    return out
}

private func mean(_ x: [Double]) -> Double { x.reduce(0, +) / Double(max(1, x.count)) }

private func sd(_ x: [Double]) -> Double {
    let m = mean(x)
    return (x.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(max(1, x.count - 1))).squareRoot()
}

private func correlation(_ a: [Double], _ b: [Double]) -> Double {
    let ma = mean(a), mb = mean(b)
    var num = 0.0, da = 0.0, db = 0.0
    for i in a.indices {
        num += (a[i] - ma) * (b[i] - mb)
        da += (a[i] - ma) * (a[i] - ma)
        db += (b[i] - mb) * (b[i] - mb)
    }
    return da == 0 || db == 0 ? 0 : num / (da * db).squareRoot()
}

/// A talking turn of `seconds` from 0: a viseme every 120 ms, a stress every 0.6-0.9 s.
private func talkingPlan(seconds: Double) -> SpeechPlan {
    var visemes: [VisemeSpan] = []
    var t = 0.0
    var k = 0
    while t < seconds {
        visemes.append(VisemeSpan(start: t, end: t + 0.1, shape: MotionExpression.mouth[k % 5]))
        t += 0.12
        k += 1
    }
    var stresses: [Double] = []
    var s = 0.4
    while s < seconds {
        stresses.append(s)
        s += 0.6 + 0.3 * Double((stresses.count * 7) % 10) / 10
    }
    return SpeechPlan(start: 0, end: seconds, stresses: stresses, visemes: visemes)
}

@Suite("MotionDirector: MOTION_SPEC acceptance")
struct MotionSpecTests {
    // MARK: Blinks

    @Test(arguments: seeds)
    func idleBlinksAtAHumanRateWithIrregularGaps(seed: UInt64) {
        let samples = simulate(seed: seed, seconds: 180, hz: 200)
        let b = blinks(samples)
        let perMinute = Double(b.count) / 3
        #expect((12...25).contains(perMinute), "idle blinks a minute: \(perMinute)")
        let gaps = zip(b.dropFirst(), b).map { $0.start - $1.start }
        let cv = sd(gaps) / mean(gaps)
        #expect(cv > 0.5, "gap coefficient of variation \(cv)")
        // Measured 0.1 above the lids' floor, a blink while she looks down reads a sample (5 ms) shorter.
        for blink in b { #expect((0.095...0.4).contains(blink.length), "a blink of \(blink.length) s") }
    }

    @Test(arguments: seeds)
    func talkingBlinksFaster(seed: UInt64) {
        // Ten minutes: blinks are random, and over three a fair rate of 26 still lands outside 20-30 now and then.
        let samples = simulate(seed: seed, seconds: 600, hz: 100, state: .talking, plan: talkingPlan(seconds: 601))
        let b = blinks(samples)
        let perMinute = Double(b.count) / 10
        #expect((20...30).contains(perMinute), "talking blinks a minute: \(perMinute)")
        let gaps = zip(b.dropFirst(), b).map { $0.start - $1.start }
        #expect(sd(gaps) / mean(gaps) > 0.5)
        // Measured 0.1 above the lids' floor: a sample (10 ms) shorter at most while she looks down.
        for blink in b { #expect((0.09...0.4).contains(blink.length), "a blink of \(blink.length) s") }
    }

    @Test(arguments: seeds)
    func aBigGazeShiftBringsABlink(seed: UInt64) {
        let samples = simulate(seed: seed, seconds: 180, hz: 200)
        let shifts = gazeShifts(samples).filter { $0.amplitude > 15 }
        #expect(shifts.count >= 5, "\(shifts.count) shifts over 15 degrees")
        let b = blinks(samples)
        var withBlink = 0
        for shift in shifts where b.contains(where: { abs($0.start - shift.start) < 0.06 || ($0.start <= shift.start && $0.start + $0.length + 0.35 > shift.start) }) {
            withBlink += 1
        }
        // Every one, except where the eyes were still busy with the last blink: the layer skips a request within 0.25 s
        // of a blink's end, and the 10% threshold here sees each blink start ~30 ms late and end ~60 ms early.
        #expect(withBlink == shifts.count, "\(withBlink) of \(shifts.count) big shifts came with a blink")
    }

    // MARK: Gaze

    /// Saccades seen in the output: (start, length, amplitude) of each stretch where the gaze moves.
    private func gazeShifts(_ samples: [Sample]) -> [(start: Double, length: Double, amplitude: Double)] {
        var out: [(Double, Double, Double)] = []
        var start: Int?
        for i in 1..<samples.count {
            let a = samples[i - 1].frame.trace, b = samples[i].frame.trace
            let moving = abs(a.gazeYaw - b.gazeYaw) + abs(a.gazePitch - b.gazePitch) > 1e-7
            if moving, start == nil { start = i - 1 }
            if !moving, let s = start {
                let f = samples[s].frame.trace, l = samples[i - 1].frame.trace
                out.append((samples[s].t, samples[i - 1].t - samples[s].t, hypot(l.gazeYaw - f.gazeYaw, l.gazePitch - f.gazePitch)))
                start = nil
            }
        }
        return out
    }

    @Test(arguments: seeds)
    func idleGazeShiftsEveryTwoToFiveSeconds(seed: UInt64) {
        let samples = simulate(seed: seed, seconds: 180, hz: 100)
        let shifts = gazeShifts(samples)
        let gap = 180 / Double(shifts.count)
        #expect((2...5).contains(gap), "an idle gaze shift every \(gap) s")
    }

    @Test(arguments: seeds)
    func saccadesFollowTheMainSequence(seed: UInt64) {
        // 2 kHz: a 30 ms saccade is 60 samples.
        let samples = simulate(seed: seed, seconds: 60, hz: 2000, state: .listening)
        let shifts = gazeShifts(samples).filter { $0.amplitude > 1 }
        #expect(shifts.count >= 10)
        for s in shifts {
            // Lee, Badler & Badler: 20-30 ms + 2-2.7 ms a degree; ±30%.
            let low = 0.7 * (0.020 + 0.002 * s.amplitude), high = 1.3 * (0.030 + 0.0027 * s.amplitude)
            #expect((low...high).contains(s.length), "\(s.amplitude)° in \(s.length * 1000) ms")
        }
    }

    @Test(arguments: seeds)
    func listeningSheLooksAtThePersonSeventyToEightyPercent(seed: UInt64) {
        let samples = simulate(seed: seed, seconds: 600, hz: 20, state: .listening)
        let on = samples.filter { hypot($0.frame.trace.gazeYaw, $0.frame.trace.gazePitch) <= GazeLayer.atPerson }.count
        let share = Double(on) / Double(samples.count)
        #expect((0.70...0.80).contains(share), "eyes on the person \(share * 100)% of the time")
    }

    @Test(arguments: seeds)
    func thinkingSheLooksAwayMore(seed: UInt64) {
        let thinking = simulate(seed: seed, seconds: 300, hz: 20, state: .thinking)
        let listening = simulate(seed: seed, seconds: 300, hz: 20, state: .listening)
        func away(_ s: [Sample]) -> Double {
            Double(s.filter { hypot($0.frame.trace.gazeYaw, $0.frame.trace.gazePitch) > GazeLayer.atPerson }.count) / Double(s.count)
        }
        #expect(away(thinking) > 0.6 && away(thinking) > away(listening) + 0.3, "away thinking \(away(thinking)), listening \(away(listening))")
    }

    @Test(arguments: seeds)
    func theHeadFollowsBigShiftsAndTheEyesKeepTheGaze(seed: UInt64) {
        let samples = simulate(seed: seed, seconds: 120, hz: 50, state: .thinking)
        // Wherever she has held a gaze for half a second, eyes plus head point where the gaze says.
        var checked = 0
        for (i, s) in samples.enumerated() where i > 25 {
            let earlier = samples[i - 25].frame.trace
            guard earlier.gazeYaw == s.frame.trace.gazeYaw, earlier.gazePitch == s.frame.trace.gazePitch else { continue }
            // A look-around carries the eyes with the head on purpose: its turn is a look, not a gaze to hold.
            guard s.frame.trace.variant != MotionClip.lookAround.name else { continue }
            let turn = MotionDirector.headTurn(s.frame.pose)
            let eye = s.frame.pose[.leftEye]
            #expect(abs(turn.yaw + eye.yaw - s.frame.trace.gazeYaw) < 0.01)
            #expect(abs(turn.pitch + eye.pitch - s.frame.trace.gazePitch) < 0.01)
            if abs(s.frame.trace.gazeYaw) > 18 { #expect(abs(turn.yaw) > 3, "the head stayed put for a \(s.frame.trace.gazeYaw)° look") }
            checked += 1
        }
        #expect(checked > 1000)
    }

    // MARK: Body

    @Test(arguments: seeds)
    func sheBreathesTwelveToTwentyTimesAMinute(seed: UInt64) {
        // With Reduce Motion only the breath moves her chest, so each rise is a breath.
        let samples = simulate(seed: seed, seconds: 180, hz: 20, conditions: MotionConditions(reduceMotion: true))
        let chest = samples.map { $0.frame.pose[.chest].pitch }
        var breaths = 0
        var high = false
        for c in chest {
            if !high, c < -1.2 { high = true; breaths += 1 }
            if high, c > -0.2 { high = false }
        }
        let perMinute = Double(breaths) / 3
        #expect((12...20).contains(perMinute), "\(perMinute) breaths a minute")
    }

    @Test(arguments: seeds)
    func eachInhaleIsShorterThanItsExhale(seed: UInt64) {
        var breath = BreathLayer(seed: seed, start: 0)
        var rising = 0, falling = 0
        var last = breath.value(at: 0)
        for i in 1...6000 {
            let v = breath.value(at: Double(i) / 100)
            if v > last { rising += 1 } else if v < last { falling += 1 }
            last = v
        }
        #expect(rising < falling)
    }

    @Test(arguments: seeds)
    func weightShiftsComeEveryTwentyToSixtySeconds(seed: UInt64) {
        let samples = simulate(seed: seed, seconds: 600, hz: 20)
        var shifts: [Double] = []
        var side = 0
        for s in samples {
            let x = s.frame.pose.hipsOffset.x
            if x > 0.01, side != 1 { if side != 0 { shifts.append(s.t) }; side = 1 }
            if x < -0.01, side != -1 { if side != 0 { shifts.append(s.t) }; side = -1 }
        }
        #expect(shifts.count >= 9, "\(shifts.count) weight shifts in 10 minutes")
        for (a, b) in zip(shifts, shifts.dropFirst()) {
            // At least one a minute, at most one every 15 s.
            #expect((15...62).contains(b - a), "\(b - a) s between weight shifts")
        }
    }

    @Test(arguments: seeds)
    func aWeightShiftBeginsWithAnticipation(seed: UInt64) {
        var layer = WeightShiftLayer(seed: seed, start: 0)
        var checked = 0
        var t = 0.0
        while t < 600 {
            _ = layer.value(at: t, allowed: true)
            let start = layer.start
            if start > 0, start <= t, t - start < 0.05 {
                // Read the shift: where it was, the farthest it went the other way first, where it lands.
                var probe = layer
                let from = probe.value(at: start, allowed: true)
                let to = probe.value(at: start + 3, allowed: true)
                var opposite = 0.0
                for k in 0...40 {
                    var p = layer
                    let v = p.value(at: start + Double(k) * 0.01, allowed: true)
                    opposite = max(opposite, (from - v) * (to > from ? 1 : -1))
                }
                #expect(opposite > 0.05 * abs(to - from), "no anticipation before a shift from \(from) to \(to)")
                checked += 1
            }
            t += 0.05
        }
        #expect(checked >= 9)
    }

    @Test(arguments: seeds)
    func swayStaysInItsBand(seed: UInt64) {
        let sway = SwayLayer(seed: seed)
        for noise in [sway.hips, sway.spine, sway.chest] {
            #expect((0.05...0.5).contains(noise.frequency))
            // 20 minutes at 4 Hz; the share of power (mean removed) between 0.04 and 0.6 Hz.
            let n = 4800, rate = 4.0
            let x = (0..<n).map { noise.value(Double($0) / rate) }
            let m = mean(x)
            var inBand = 0.0, total = 0.0
            for k in 1..<(n / 2) {
                let f = Double(k) * rate / Double(n)
                var re = 0.0, im = 0.0
                for i in stride(from: 0, to: n, by: 1) {
                    let a = 2 * Double.pi * Double(k * i) / Double(n)
                    re += (x[i] - m) * cos(a)
                    im -= (x[i] - m) * sin(a)
                }
                let power = re * re + im * im
                total += power
                if f >= 0.04 && f <= 0.6 { inBand += power }
            }
            #expect(inBand / total > 0.85, "\(inBand / total) of the sway's power in 0.04-0.6 Hz at \(noise.frequency) Hz")
        }
    }

    @Test(arguments: seeds)
    func noPoseRepeatsAtLagsOfTwoToSixtySeconds(seed: UInt64) {
        // Head and hips over a minute, against the same minute shifted by each lag from 2 to 60 s.
        let hz = 10.0
        let samples = simulate(seed: seed, seconds: 125, hz: hz)
        func channels(_ s: Sample) -> [Double] {
            let p = s.frame.pose
            let turn = MotionDirector.headTurn(p)
            return [turn.yaw, turn.pitch, p[.head].roll + p[.neck].roll, p.hipsOffset.x * 100, p.hipsOffset.z * 100, p[.hips].roll]
        }
        let rows = samples.map(channels)
        let window = Int(60 * hz)
        var worst = -1.0
        for lag in stride(from: Int(2 * hz), through: Int(60 * hz), by: 5) {
            var a: [Double] = [], b: [Double] = []
            for c in 0..<rows[0].count {
                let x = (0..<window).map { rows[$0][c] }, y = (0..<window).map { rows[$0 + lag][c] }
                let (mx, sx, my, sy) = (mean(x), max(sd(x), 1e-9), mean(y), max(sd(y), 1e-9))
                a += x.map { ($0 - mx) / sx }
                b += y.map { ($0 - my) / sy }
            }
            worst = max(worst, correlation(a, b))
        }
        #expect(worst <= 0.95, "head and hips correlate \(worst) with themselves at some lag")
    }

    @Test(arguments: seeds)
    func baseIdlesNeverRepeatBackToBackAndVariantsAreRare(seed: UInt64) {
        var schedule = IdleSchedule(seed: seed, start: 0)
        var lastBase = schedule.current
        var changes = 0
        var variantStarts: [(name: String, at: Double)] = []
        var wasPlaying: Int?
        for i in 0...(3600 * 10) {
            let t = Double(i) / 10
            schedule.advance(to: t, variantsAllowed: true)
            if schedule.current != lastBase {
                #expect(schedule.previous == lastBase)
                lastBase = schedule.current
                changes += 1
            }
            // The same idle again stands on the other foot, mirrored (take 5), so she never stands the same way twice
            // running; a symmetric idle (rest) is never picked again straight away.
            if schedule.previous == schedule.current {
                #expect(schedule.previousSide == -schedule.side, "the same base idle twice in a row, on the same foot")
                #expect(!IdleSchedule.symmetric[schedule.current])
            }
            if let v = schedule.variant, v != wasPlaying || schedule.variantStart > (variantStarts.last?.at ?? -1) {
                if variantStarts.last?.at != schedule.variantStart {
                    variantStarts.append((MotionClip.variants[v].name, schedule.variantStart))
                }
            }
            wasPlaying = schedule.variant
        }
        #expect(changes > 120, "\(changes) base idle changes in an hour")
        #expect(variantStarts.count >= 15, "\(variantStarts.count) variants in an hour")
        for (a, b) in zip(variantStarts, variantStarts.dropFirst()) {
            #expect(b.at - a.at >= 60, "variants \(b.at - a.at) s apart")
            #expect(b.at - a.at <= 252, "variants \(b.at - a.at) s apart")
        }
        for (i, v) in variantStarts.enumerated() {
            for w in variantStarts[(i + 1)...] where w.name == v.name {
                #expect(w.at - v.at >= 300, "\(v.name) twice within 5 minutes")
            }
        }
    }

    @Test(arguments: seeds)
    func theOutputCarriesTheVariantsAndBaseIdles(seed: UInt64) {
        let samples = simulate(seed: seed, seconds: 600, hz: 5)
        let variants = Set(samples.compactMap(\.frame.trace.variant))
        let bases = Set(samples.map(\.frame.trace.baseClip))
        #expect(variants.count >= 2 && bases.count >= 2)
    }

    // MARK: Listening

    @Test(arguments: seeds)
    func sheReactsWithinAQuarterSecondOfThePersonFinishing(seed: UInt64) {
        let hz = 500.0
        let end = 30.0
        let plain = simulate(seed: seed, seconds: 32, hz: hz, state: .listening)
        let cued = simulate(seed: seed, seconds: 32, hz: hz, state: .listening, cues: [(end, .personFinished)])
        var first: Double?
        for (a, b) in zip(plain, cued) where a.t >= end {
            let ta = MotionDirector.headTurn(a.frame.pose), tb = MotionDirector.headTurn(b.frame.pose)
            let eyes = abs(a.frame.trace.gazeYaw - b.frame.trace.gazeYaw) + abs(a.frame.trace.gazePitch - b.frame.trace.gazePitch)
            if abs(ta.pitch - tb.pitch) > 0.5 || eyes > 1 { first = b.t; break }
        }
        let latency = (first ?? .infinity) - end
        #expect(latency <= 0.25, "first visible reaction \(latency * 1000) ms after they finished")
        #expect(latency > 0.05, "a reaction before they finished could not be one")
    }

    @Test(arguments: seeds)
    func sheNodsAboutSevenHundredMillisecondsAfterALowPitchPause(seed: UInt64) {
        let hz = 200.0
        let cue = 20.0
        let plain = simulate(seed: seed, seconds: 23, hz: hz, state: .listening)
        let cued = simulate(seed: seed, seconds: 23, hz: hz, state: .listening, cues: [(cue, .lowPitchStretch)])
        var onset: Double?
        var peak = 0.0, peakAt = 0.0
        for (a, b) in zip(plain, cued) where a.t >= cue {
            let d = b.frame.pose[.head].pitch - a.frame.pose[.head].pitch
            if onset == nil, d > 0.3 { onset = b.t - cue }
            if d > peak { peak = d; peakAt = b.t - cue }
        }
        #expect((0.65...0.8).contains(onset ?? -1), "the nod began \(onset ?? -1) s after the pause")
        #expect(peak > 2 && (0.8...1.1).contains(peakAt), "the nod: \(peak)° at \(peakAt) s")
    }

    // MARK: Speaking

    @Test(arguments: seeds)
    func theMouthLeadsTheVoiceByOneToThreeHundredMilliseconds(seed: UInt64) {
        let audio = 10.0
        let plan = SpeechPlan(start: audio, end: audio + 2, visemes: [VisemeSpan(start: audio, end: audio + 0.3, shape: .aa)])
        let samples = simulate(seed: seed, seconds: 12, hz: 1000, state: .talking, plan: plan, planAt: 5)
        let onset = samples.first { s in MotionExpression.mouth.contains { s.frame[$0] > 0.1 } }?.t ?? .infinity
        let lead = audio - onset
        #expect((0.1...0.3).contains(lead), "the mouth opened \(lead * 1000) ms before the voice")
    }

    @Test(arguments: seeds)
    func aGestureStartsBeforeItsWordNeverAfter(seed: UInt64) {
        let word = 8.0
        let plan = SpeechPlan(start: 6, end: 10, gestures: [GestureCue(gesture: .openPalms, wordTime: word)])
        let samples = simulate(seed: seed, seconds: 11, hz: 100, state: .talking, plan: plan, planAt: 5)
        let start = samples.first { $0.frame.trace.gesture == "openPalms" }?.t ?? .infinity
        #expect(start < word && word - start <= 1.0 && word - start >= 0.4, "the gesture started \(word - start) s before its word")
    }

    @Test func gestureLeadsCenterOnThreeQuartersOfASecond() {
        var leads: [Double] = []
        for seed in UInt64(0)..<41 {
            var layer = SpeechLayer(seed: seed)
            layer.set(SpeechPlan(start: 0, end: 5, gestures: [GestureCue(gesture: .shrug, wordTime: 3)]), now: 0)
            leads.append(3 - layer.gestures[0].start)
        }
        let median = leads.sorted()[leads.count / 2]
        #expect(abs(median - 0.75) < 0.1, "median lead \(median) s")
    }

    @Test func aGestureTooLateForItsWordIsDropped() {
        var layer = SpeechLayer(seed: 3)
        layer.set(SpeechPlan(start: 0, end: 5, gestures: [GestureCue(gesture: .wave, wordTime: 1.1)]), now: 1)
        #expect(layer.gestures.isEmpty)
    }

    @Test(arguments: seeds)
    func beatsPeakOnStressedSyllables(seed: UInt64) {
        let stresses = [6.3, 7.1, 7.9, 8.8]
        let with = simulate(seed: seed, seconds: 10, hz: 1000, state: .talking,
                            plan: SpeechPlan(start: 6, end: 9.5, stresses: stresses), planAt: 5)
        let without = simulate(seed: seed, seconds: 10, hz: 1000, state: .talking,
                               plan: SpeechPlan(start: 6, end: 9.5), planAt: 5)
        let diff = zip(with, without).map { $0.frame.pose[.rightLowerArm].yaw - $1.frame.pose[.rightLowerArm].yaw }
        for s in stresses {
            let lo = Int((s - 0.25) * 1000), hi = Int((s + 0.25) * 1000)
            let peak = (lo...hi).max { diff[$0] < diff[$1] }!
            #expect(abs(Double(peak) / 1000 - s) <= 0.02, "a beat peaked at \(Double(peak) / 1000) for a stress at \(s)")
            #expect(diff[peak] > 3)
        }
    }

    @Test(arguments: seeds)
    func herHeadFollowsHerVoicesPitch(seed: UInt64) {
        let plan = SpeechPlan(start: 0, end: 60)
        let voice: (TimeInterval) -> MotionVoice? = { t in MotionVoice(loudness: 0.6, pitch: sin(t * 1.3) * cos(t * 0.37)) }
        let speaking = simulate(seed: seed, seconds: 60, hz: 30, state: .talking, voice: voice, plan: plan)
        let silent = simulate(seed: seed, seconds: 60, hz: 30, state: .talking, plan: plan)
        let headPitch = zip(speaking, silent).map { $0.frame.pose[.head].pitch - $1.frame.pose[.head].pitch }
        let pitch = speaking.map { -(voice($0.t)?.pitch ?? 0) }
        #expect(correlation(headPitch, pitch) > 0.8)
        let roll = zip(speaking, silent).map { abs($0.frame.pose[.head].roll - $1.frame.pose[.head].roll) }
        #expect(roll.max()! > 0.3, "her head never tilted with her voice")
    }

    @Test(arguments: seeds)
    func talkingSheLooksBackForTheEndOfHerTurn(seed: UInt64) {
        let samples = simulate(seed: seed, seconds: 20, hz: 50, state: .talking, plan: SpeechPlan(start: 0, end: 20))
        let tail = samples.filter { $0.t >= 17.8 && $0.t < 20 }
        let on = tail.filter { hypot($0.frame.trace.gazeYaw, $0.frame.trace.gazePitch) <= GazeLayer.atPerson }.count
        #expect(Double(on) / Double(tail.count) > 0.9)
    }

    // MARK: Conditions

    @Test(arguments: seeds)
    func reduceMotionLeavesOnlyBreathAndBlinks(seed: UInt64) {
        let samples = simulate(seed: seed, seconds: 120, hz: 20, conditions: MotionConditions(reduceMotion: true))
        var breath = BreathLayer(seed: seed, start: 0)
        for s in samples {
            var expected = MotionClip.rest.pose(at: 0)
            expected.add(BreathLayer.pose(breath.value(at: s.t)))
            for bone in MotionBone.allCases where bone != .leftEye && bone != .rightEye {
                let got = s.frame.pose[bone], want = expected[bone]
                #expect(abs(got.pitch - want.pitch) < 1e-9 && abs(got.yaw - want.yaw) < 1e-9 && abs(got.roll - want.roll) < 1e-9,
                        "\(bone) moved under Reduce Motion")
            }
            #expect(s.frame.pose.hipsOffset == .zero)
            #expect(s.frame.trace.variant == nil && s.frame.trace.gesture == nil)
        }
        #expect(blinks(samples).count >= 20)
    }

    @Test(arguments: seeds)
    func aCareTurnHasNoVariantNoWeightShiftNoGesture(seed: UInt64) {
        let plan = SpeechPlan(start: 2, end: 60, gestures: [GestureCue(gesture: .wave, wordTime: 10)])
        let samples = simulate(seed: seed, seconds: 600, hz: 5, conditions: MotionConditions(care: true), plan: plan)
        #expect(samples.allSatisfy { $0.frame.trace.variant == nil && $0.frame.trace.gesture == nil })
        let x = samples.map { $0.frame.pose.hipsOffset.x }
        #expect(x.max()! - x.min()! < 0.012, "her hips travelled \(x.max()! - x.min()!) m")
    }

    // MARK: Soundness

    @Test func theSameSeedAndTimesGiveTheSameFrames() {
        let a = simulate(seed: 5, seconds: 30, hz: 30, state: .listening, cues: [(10, .lowPitchStretch), (20, .personFinished)])
        let b = simulate(seed: 5, seconds: 30, hz: 30, state: .listening, cues: [(10, .lowPitchStretch), (20, .personFinished)])
        #expect(zip(a, b).allSatisfy { $0.frame == $1.frame })
        let c = simulate(seed: 6, seconds: 30, hz: 30, state: .listening)
        #expect(zip(a, c).contains { $0.frame != $1.frame })
    }

    @Test(arguments: seeds)
    func everyValueStaysFiniteBoundedAndSmooth(seed: UInt64) {
        var random = AliveRandom(seed: seed)
        var cues: [(Double, MotionCue)] = []
        for _ in 0..<80 { cues.append((random.uniform(0...600), random.unit() < 0.5 ? .lowPitchStretch : .personFinished)) }
        let plan = talkingPlan(seconds: 60)
        let shifted = SpeechPlan(start: 300, end: 360, stresses: plan.stresses.map { $0 + 300 },
                                 visemes: plan.visemes.map { VisemeSpan(start: $0.start + 300, end: $0.end + 300, shape: $0.shape) },
                                 gestures: [GestureCue(gesture: .wave, wordTime: 303), GestureCue(gesture: .shrug, wordTime: 320)])
        let states: [PetState] = [.idle, .listening, .thinking, .happy, .sad, .sleeping]
        let samples = simulate(seed: seed, seconds: 600, hz: 60, stateAt: { t in t >= 300 && t < 360 ? .talking : states[Int(t / 50) % states.count] },
                               voice: { t in MotionVoice(loudness: 0.5 + 0.5 * sin(t * 7), pitch: sin(t * 2)) },
                               cues: cues, plan: shifted, planAt: 299)
        var previous: MotionFrame?
        for s in samples {
            for a in s.frame.pose.angles {
                #expect(a.pitch.isFinite && a.yaw.isFinite && a.roll.isFinite)
                #expect(abs(a.pitch) < 180 && abs(a.yaw) < 180 && abs(a.roll) < 180)
            }
            #expect(s.frame.expressions.allSatisfy { $0 >= 0 && $0 <= 1 })
            if let previous {
                // At 60 fps no body bone jumps more than 6° a frame (360°/s; a wave's hand swings at about 250°/s).
                for bone in MotionBone.allCases where bone != .leftEye && bone != .rightEye {
                    let a = previous.pose[bone], b = s.frame.pose[bone]
                    let jump = max(abs(a.pitch - b.pitch), abs(a.yaw - b.yaw), abs(a.roll - b.roll))
                    #expect(jump < 6, "\(bone) jumped \(jump)° in one frame at \(s.t) s")
                }
            }
            previous = s.frame
        }
    }

    // A restart takes microseconds; replaying the gap's blinks and glances takes seconds (ci-green: with the catch-up
    // off, three days took 0.81 s on Linux, so the one-minute time limit this test had never told them apart, and it
    // counted the minutes swift-testing kept the test queued behind others, Compile 50986832529). The frame after a
    // year-long gap is timed on its own, inside the test: under a second, whatever the runner's queue (a replay took 23.5 s).
    @Test func aLongGapRestartsTheSchedulesInsteadOfReplayingThem() {
        var director = MotionDirector(seed: 9, start: 0)
        _ = director.frame(at: 1, input: MotionInput(state: .idle))
        let gap = 86_400.0 * 365
        var frame = director.frame(at: 2, input: MotionInput(state: .idle))
        let took = ContinuousClock().measure { frame = director.frame(at: gap, input: MotionInput(state: .idle)) }
        #expect(took < .seconds(1), "the frame after a year-long gap took \(took): the schedules replayed it")
        #expect(frame.pose.angles.allSatisfy { $0.pitch.isFinite })
        let next = director.frame(at: gap + 1, input: MotionInput(state: .idle))
        #expect(next.pose.angles.allSatisfy { abs($0.roll) < 180 })
    }

    @Test func herEmotionEasesInAndOut() {
        var director = MotionDirector(seed: 2, start: 0)
        var happy: [Double] = []
        for i in 0...300 {
            let t = Double(i) / 100
            happy.append(director.frame(at: t, input: MotionInput(state: t < 1 ? .idle : .happy))[.happy])
        }
        #expect(happy[99] == 0)
        #expect(happy[110] > 0 && happy[110] < 0.6)
        #expect(abs(happy[300] - 0.7) < 0.01)
    }
}

@Suite("MotionDirector: parts")
struct MotionPartsTests {
    @Test func quaternionsAreUnitAndComposeYawPitchRoll() {
        let q = BoneAngles(pitch: 30, yaw: 0, roll: 0).quaternion
        #expect(abs(q.x - sin(15 * Double.pi / 180)) < 1e-12 && abs(q.w - cos(15 * Double.pi / 180)) < 1e-12)
        let r = BoneAngles(roll: -72).quaternion
        #expect(abs(r.z - sin(-36 * Double.pi / 180)) < 1e-12)
        var random = AliveRandom(seed: 11)
        for _ in 0..<200 {
            let a = BoneAngles(pitch: random.uniform(-90...90), yaw: random.uniform(-90...90), roll: random.uniform(-90...90))
            let q = a.quaternion
            #expect(abs(q.x * q.x + q.y * q.y + q.z * q.z + q.w * q.w - 1) < 1e-12)
            // Rotating +Z (her forward) by yaw then pitch (roll leaves it alone) points it where those angles say.
            let (x, y, z, w) = (q.x, q.y, q.z, q.w)
            let fwd = (2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y))
            let p = a.pitch * Double.pi / 180, yw = a.yaw * Double.pi / 180
            #expect(abs(fwd.0 - sin(yw) * cos(p)) < 1e-9 && abs(fwd.1 + sin(p)) < 1e-9 && abs(fwd.2 - cos(yw) * cos(p)) < 1e-9)
        }
    }

    @Test func theBonesAreTheVRMHumanoidsNames() {
        #expect(MotionBone.leftUpperArm.vrmName == "leftUpperArm")
        #expect(MotionBone.upperChest.vrmName == "upperChest")
        #expect(MotionExpression.blink.vrmPreset == "blink" && MotionExpression.mouth.map(\.vrmPreset) == ["aa", "ih", "ou", "ee", "oh"])
    }

    @Test func herArmsHangAtHerSides() {
        let rest = MotionClip.rest.pose(at: 0)
        #expect(rest[.leftUpperArm].roll < -60 && rest[.rightUpperArm].roll > 60)
        for clip in MotionClip.baseIdles {
            let p = clip.pose(at: 0)
            #expect(p[.leftUpperArm].roll < -40 && p[.rightUpperArm].roll > 40, "\(clip.name) lifts an arm")
        }
    }

    @Test func phasesComeFromHerState() {
        #expect(MotionPhase(.listening) == .listening)
        #expect(MotionPhase(.working) == .thinking)
        #expect(MotionPhase(.talking) == .talking)
        #expect(MotionPhase(.listeningForWakeWord) == .idle)
    }

    @Test func noiseIsSmoothBoundedAndSeeded() {
        let a = MotionNoise(seed: 1, frequency: 0.2), b = MotionNoise(seed: 1, frequency: 0.2), c = MotionNoise(seed: 2, frequency: 0.2)
        var differs = false
        for i in 0..<2000 {
            let t = Double(i) * 0.05
            #expect(a.value(t) == b.value(t))
            #expect(abs(a.value(t)) <= 1)
            #expect(abs(a.value(t + 0.05) - a.value(t)) < 0.1)
            if a.value(t) != c.value(t) { differs = true }
        }
        #expect(differs)
        #expect(MotionNoise(seed: 3, frequency: 0.3).value(-12.5).isFinite)
    }

    @Test func intentRulesPickTheGestureAndItsWord() {
        func pick(_ s: String) -> (ReplyIntent, Int?) {
            let r = GestureRules.intent(of: GestureRules.words(s))
            return (r.intent, r.word)
        }
        #expect(pick("Hey, you're back!") == (.greeting, 0))
        #expect(pick("Okay, bye for now") == (.farewell, 1))
        #expect(pick("Yes, let's do that.") == (.agreeing, 0))
        #expect(pick("I'm not sure it will rain.") == (.unsure, 1))
        #expect(pick("Maybe tomorrow?") == (.unsure, 0))
        #expect(pick("Aww, thank you.") == (.shy, 0))
        #expect(pick("It works because the battery sleeps.") == (.explaining, 2))
        #expect(pick("The kettle is on.") == (.plain, nil))
        #expect(pick("Here\u{2019}s the plan") == (.explaining, 0))
        #expect(ReplyIntent.greeting.gesture == .wave && ReplyIntent.unsure.gesture == .shrug && ReplyIntent.plain.gesture == nil)
        #expect(MotionGesture.allCases.allSatisfy { $0.clip.stroke > 0 && $0.clip.length > $0.clip.stroke })
    }

    @Test func overlaysTakeTheirOwnBonesAndAddTheRest() {
        let base = MotionClip.rest.pose(at: 0)
        let full = motionOverlay(base, clip: .hairTouch, at: 1.8, weight: 1)
        #expect(full[.rightUpperArm] == MotionClip.hairTouch.pose(at: 1.8)[.rightUpperArm])
        #expect(full[.leftUpperArm] == base[.leftUpperArm], "hairTouch moved the other arm")
        #expect(full[.head].roll != 0)
        let none = motionOverlay(base, clip: .hairTouch, at: 1.8, weight: 0)
        #expect(none == base)
    }
}

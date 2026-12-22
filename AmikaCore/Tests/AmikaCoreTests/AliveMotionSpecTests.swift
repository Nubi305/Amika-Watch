import Foundation
import Testing
@testable import AmikaCore

// docs/research/MOTION_SPEC.md, "Acceptance checks": each check over simulated minutes, on the art pack's director
// (AliveDirector, BodyLife). Seeds and times are injected: nothing here reads the clock (R-024).
@Suite("Alive motion spec")
struct AliveMotionSpecTests {
    /// Frames at `fps` from `from` for `seconds`.
    static func frames(_ director: inout AliveDirector, from: Double = 0, seconds: Double, fps: Double = 30,
                       state: (Double) -> PetState, speech: ((Double) -> MouthShape?)? = nil,
                       conditions: AliveConditions = AliveConditions(), hear: ((Double) -> Double)? = nil) -> [(t: Double, f: AliveFrame)] {
        (0..<Int(seconds * fps)).map { i in
            let t = from + Double(i) / fps
            if let hear { director.hear(level: hear(t), at: t) }
            return (t, director.frame(at: t, state: state(t), speech: speech?(t), conditions: conditions))
        }
    }

    /// Blink starts and lengths seen in frames (eyes leave fully open, then return).
    static func blinks(_ frames: [(t: Double, f: AliveFrame)]) -> [(start: Double, length: Double)] {
        var out: [(Double, Double)] = []
        var started: Double?
        var lastOpen = frames.first?.t ?? 0
        for (t, f) in frames {
            if f.eyeOpenness < 1 {
                if started == nil { started = lastOpen }
            } else {
                if let s = started { out.append((s, t - s)) }
                started = nil
                lastOpen = t
            }
        }
        return out
    }

    static func cv(_ xs: [Double]) -> Double {
        let mean = xs.reduce(0, +) / Double(xs.count)
        let sd = (xs.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(xs.count)).squareRoot()
        return sd / mean
    }

    /// Speech that comes and goes like syllables in sentences, from a seed (her voice's openness).
    static func speech(seed: UInt64) -> (Double) -> MouthShape {
        { t in
            let syllable = max(0, floor(t / 0.22))
            var r = AliveRandom(seed: seed &+ UInt64(syllable) &* 0x9E37)
            let sentenceGap = Int(syllable) % 17 >= 15
            let open = sentenceGap ? 0 : r.uniform(0.15...0.95) * max(0, sin(.pi * (t / 0.22 - syllable)))
            return MouthShape(mouth: open > 0.05 ? .a : .closed, open: open)
        }
    }

    // MARK: eyes

    @Test func blinksOverThreeMinutesMeetTheSpecIdleAndTalking() {
        for seed: UInt64 in [1, 2, 3] {
            var idle = AliveDirector(seed: seed, start: 0)
            let idleBlinks = Self.blinks(Self.frames(&idle, seconds: 180, fps: 60, state: { _ in .idle }))
            var talking = AliveDirector(seed: seed, start: 0)
            let talkBlinks = Self.blinks(Self.frames(&talking, seconds: 180, fps: 60, state: { _ in .talking },
                                                     speech: Self.speech(seed: seed)))
            for (name, list, range) in [("idle", idleBlinks, 12.0...25.0), ("talking", talkBlinks, 20.0...30.0)] {
                let perMinute = Double(list.count) / 3
                #expect(range.contains(perMinute), "seed \(seed) \(name): \(perMinute) a minute")
                let gaps = zip(list, list.dropFirst()).map { $1.start - $0.start }
                print(String(format: "MOTION-SPEC blinks seed %d %@: %.1f/min, gap CV %.2f, %.0f-%.0f ms", Int(seed), name,
                             perMinute, Self.cv(gaps), 1000 * list.map(\.length).min()!, 1000 * list.map(\.length).max()!))
                #expect(Self.cv(gaps) > 0.5, "seed \(seed) \(name): gap CV \(Self.cv(gaps))")
                // Each blink 100-400 ms (seen at 60 fps: within a frame of it).
                #expect(list.allSatisfy { $0.length >= 0.1 - 1.0 / 60 && $0.length <= 0.4 + 1.0 / 60 },
                        "seed \(seed) \(name): \(list.map(\.length).min()!)...\(list.map(\.length).max()!)")
            }
            // Review-49: talking, she blinks more often than idle, for every seed (not only within each range).
            #expect(talkBlinks.count > idleBlinks.count, "seed \(seed): talking \(talkBlinks.count), idle \(idleBlinks.count)")
        }
    }

    @Test func aBigGazeShiftBringsABlink() {
        var director = AliveDirector(seed: 8, start: 0)
        var gaze = GazeSchedule(seed: 8, start: 0)
        // The same schedule outside the director tells where its jumps are.
        var bigJumps: [Double] = []
        var seen = -Double.infinity
        let frames = Self.frames(&director, seconds: 300, fps: 60, state: { _ in .idle })
        for (t, _) in frames {
            _ = gaze.idle(at: t)
            if gaze.lastJump.at > seen {
                seen = gaze.lastJump.at
                if gaze.lastJump.degrees >= GazeSchedule.blinkDegrees { bigJumps.append(seen) }
            }
        }
        #expect(bigJumps.count >= 10, "\(bigJumps.count) big jumps")
        let blinks = Self.blinks(frames)
        // A blink starts within a frame or two of each big jump, unless one had just happened (within 0.6 s) or was
        // about to (within 0.3 s).
        for jump in bigJumps {
            let near = blinks.contains { abs($0.start - jump) <= 2.0 / 60 || (jump - $0.start > 0 && jump - $0.start < 0.6)
                || ($0.start - jump > 0 && $0.start - jump <= 0.3 + 1.0 / 60) }
            #expect(near, "no blink with the jump at \(jump)")
        }
    }

    @Test func idleGazeShiftsEveryTwoToFiveSecondsAsJumpsThatHold() {
        var gaze = GazeSchedule(seed: 21, start: 0)
        var jumps: [(at: Double, degrees: Double)] = []
        var seen = -Double.infinity
        var samples: [(Double, (x: Double, y: Double))] = []
        for i in 0..<(600 * 1000) {
            let t = Double(i) / 1000
            let g = gaze.idle(at: t)
            if i % 2 == 0 { samples.append((t, g)) }
            if gaze.lastJump.at > seen {
                seen = gaze.lastJump.at
                jumps.append(gaze.lastJump)
            }
        }
        let gaps = zip(jumps, jumps.dropFirst()).map { $1.at - $0.at }
        #expect(gaps.allSatisfy { $0 >= 2 - 1e-9 && $0 <= 5 + 1e-9 }, "gaps \(gaps.min()!)...\(gaps.max()!)")
        // Each saccade lasts within 30 % of 20-30 ms + 2-2.7 ms a degree (Lee, Badler & Badler 2002), then holds.
        var checked = 0
        for jump in jumps.prefix(60) {
            let during = samples.filter { $0.0 >= jump.at && $0.0 <= jump.at + 0.3 }
            guard let end = during.dropFirst().first(where: { s in
                let next = during.first { $0.0 > s.0 }
                return next.map { $0.1 == s.1 } ?? false
            })?.0 else { continue }
            let measured = end - jump.at
            let low = 0.020 + 0.0020 * jump.degrees, high = 0.030 + 0.0027 * jump.degrees
            #expect(measured >= 0.7 * low && measured <= 1.3 * high, "\(jump.degrees)°: \(measured) s")
            checked += 1
        }
        #expect(checked >= 40)
    }

    // MARK: body

    @Test func breathInTheDirectorIsTwelveToTwentyAMinute() {
        var director = AliveDirector(seed: 4, start: 0)
        let scales = Self.frames(&director, seconds: 180, fps: 20, state: { _ in .idle }).map(\.f.scale)
        // Count breaths as crossings up through the middle of the breath.
        var breaths = 0
        for (a, b) in zip(scales, scales.dropFirst()) where a < 1.015 && b >= 1.015 { breaths += 1 }
        let perMinute = Double(breaths) / 3
        print(String(format: "MOTION-SPEC breath: %.1f/min", perMinute))
        #expect(perMinute >= 12 && perMinute <= 20, "\(perMinute) a minute")
    }

    @Test func swayIsNoiseInTheSpecBandNotASine() {
        // Ten minutes of the sway channel at 20 Hz: its power sits in 0.05-0.5 Hz and it never repeats.
        let rate = 20.0
        let xs = (0..<Int(600 * rate)).map { AliveDirector.swayNoise(Double($0) / rate, seed: 77) }
        let mean = xs.reduce(0, +) / Double(xs.count)
        let centered = xs.map { $0 - mean }
        var inBand = 0.0, total = 0.0
        let n = Double(centered.count)
        for k in 1...Int(2.0 * 600) {   // up to 2 Hz
            let f = Double(k) / 600
            var re = 0.0, im = 0.0
            for (i, x) in centered.enumerated() where i % 2 == 0 {
                let a = 2 * .pi * f * Double(i) / rate
                re += x * cos(a)
                im += x * sin(a)
            }
            let p = (re * re + im * im) / n
            total += p
            if f >= 0.05 && f <= 0.5 { inBand += p }
        }
        print(String(format: "MOTION-SPEC sway: %.3f of power in 0.05-0.5 Hz", inBand / total))
        #expect(inBand / total > 0.9, "in band \(inBand / total)")
        // Not a sine: the time between zero crossings varies widely.
        var crossings: [Double] = []
        for i in 1..<centered.count where (centered[i - 1] < 0) != (centered[i] < 0) { crossings.append(Double(i) / rate) }
        let halfPeriods = zip(crossings, crossings.dropFirst()).map { $1 - $0 }
        #expect(halfPeriods.count > 10 && Self.cv(halfPeriods) > 0.3, "half-period CV \(Self.cv(halfPeriods))")
    }

    /// Review-49: the gaps between weight shifts (lastWeightShift) fall within 8-25 s (the motion critic's pace), for each seed.
    @Test func weightShiftsComeEveryEightToTwentyFiveSeconds() {
        for seed: UInt64 in [1, 2, 3] {
            var life = BodyLife(seed: seed, start: 0)
            var shifts: [Double] = []
            for i in 0..<(1_800 * 10) {
                _ = life.pose(at: Double(i) / 10, state: .working, breath: 0, headX: 0, headRoll: 0, hour: nil)
                if life.lastWeightShift > (shifts.last ?? 0) { shifts.append(life.lastWeightShift) }
            }
            let gaps = zip(shifts, shifts.dropFirst()).map { $1 - $0 }
            print(String(format: "MOTION-SPEC weight shifts seed %d: %d in 30 min, gaps %.1f-%.1f s", Int(seed), shifts.count,
                         gaps.min() ?? 0, gaps.max() ?? 0))
            #expect(gaps.count >= 72, "seed \(seed): \(gaps.count) gaps")
            #expect(gaps.allSatisfy { $0 >= 8 && $0 <= 25 + 0.1 }, "seed \(seed): \(gaps.min() ?? 0)...\(gaps.max() ?? 0)")
        }
    }

    /// Review-49: her hair and skirt trail what moves them by 100-250 ms. The lag is where the cross-correlation between
    /// the anchor's push (minus its speed: head and hips for the hair, hips for the skirt) and the swing peaks, over two
    /// minutes of a made-up head motion at 120 fps.
    @Test func hairAndSkirtTrailTheirAnchorByOneHundredToTwoHundredFiftyMilliseconds() {
        let fps = 120.0
        func lag(_ anchor: [Double], _ swing: [Double]) -> Double {
            let push = zip(anchor, anchor.dropFirst()).map { -($1 - $0) * fps }
            let s = Array(swing.dropFirst())
            var best = (k: 0, c: -Double.infinity)
            for k in 0..<Int(0.6 * fps) {
                var c = 0.0
                for i in 0..<(push.count - k) { c += push[i] * s[i + k] }
                if c > best.c { best = (k, c) }
            }
            return Double(best.k) / fps
        }
        for seed: UInt64 in [1, 2, 3] {
            var life = BodyLife(seed: seed, start: 0)
            var hair: [Double] = [], skirt: [Double] = [], head: [Double] = [], hips: [Double] = []
            for i in 0..<Int(120 * fps) {
                let t = Double(i) / fps
                let headX = 6 * AliveDirector.swayNoise(t * 3, seed: seed &+ 99)
                let pose = life.pose(at: t, state: .working, breath: 0, headX: headX, headRoll: 0, hour: nil)
                hair.append(pose.hairSwing)
                skirt.append(pose.skirtSwing)
                hips.append(pose.hipX)
                head.append(headX + 0.7 * pose.hipX)   // the hair's anchor, as BodyLife pushes it
            }
            let hairLag = lag(head, hair), skirtLag = lag(hips, skirt)
            print(String(format: "MOTION-SPEC lag seed %d: hair %.0f ms, skirt %.0f ms", Int(seed), 1000 * hairLag, 1000 * skirtLag))
            #expect((0.1...0.25).contains(hairLag), "seed \(seed): hair \(hairLag) s")
            #expect((0.1...0.25).contains(skirtLag), "seed \(seed): skirt \(skirtLag) s")
        }
    }

    @Test func weightShiftsAnticipateTheyFirstPressOntoTheLegTheyLeave() {
        var life = BodyLife(seed: 5, start: 0)
        var seen = life.lastWeightShift
        var checked = 0
        var history: [(t: Double, w: Double)] = []
        for i in 0..<(600 * 60) {
            let t = Double(i) / 60
            let pose = life.pose(at: t, state: .working, breath: 0, headX: 0, headRoll: 0, hour: nil)
            history.append((t, pose.weight))
            if life.lastWeightShift > seen {
                seen = life.lastWeightShift
                guard let before = history.last(where: { $0.t < seen })?.w, abs(before) > 0.3 else { continue }
                // Over the next half second her weight goes further onto the leg she is on, then across.
                var probe = life
                let ahead = (1...30).map { k -> Double in
                    let tt = t + Double(k) / 60
                    return probe.pose(at: tt, state: .working, breath: 0, headX: 0, headRoll: 0, hour: nil).weight
                }
                let deepest = before < 0 ? ahead.min()! : ahead.max()!
                #expect(abs(deepest) > abs(before) + 0.02, "at \(seen): \(before) -> \(deepest)")
                checked += 1
            }
        }
        #expect(checked >= 8)
    }

    @Test func variantsComeEveryTwelveToThirtySecondsNeverTheSameTwiceInAMinute() {
        for seed: UInt64 in [1, 2, 3] {
            var life = BodyLife(seed: seed, start: 0)
            var starts: [(t: Double, f: BodyFidget)] = []
            var last: BodyFidget?
            for i in 0..<(3600 * 10) {
                let t = Double(i) / 10
                let pose = life.pose(at: t, state: .idle, breath: 0, headX: 0, headRoll: 0, hour: nil)
                if let f = pose.fidget, f != last { starts.append((t, f)) }
                last = pose.fidget
            }
            #expect(Set(starts.map(\.f)) == Set(BodyFidget.variants), "seed \(seed): \(Set(starts.map(\.f)))")
            let gaps = zip(starts, starts.dropFirst()).map { $1.t - $0.t }
            let perMinute = Double(starts.count) / 60
            print(String(format: "MOTION-SPEC variants seed %d: %.2f/min, shortest gap %.0f s", Int(seed), perMinute, gaps.min()!))
            #expect(perMinute >= 1.5 && perMinute <= 5, "seed \(seed): \(perMinute) a minute")
            #expect(gaps.allSatisfy { $0 >= 11.9 }, "seed \(seed): \(gaps.min()!)")
            for v in BodyFidget.variants {
                let times = starts.filter { $0.f == v }.map(\.t)
                #expect(zip(times, times.dropFirst()).allSatisfy { $1 - $0 >= 60 - 0.1 }, "seed \(seed) \(v)")
            }
        }
    }

    /// MOTION_SPEC "No repeats": over 60 s, no lag of 2-60 s where her head or hip pose correlates above 0.95 with
    /// itself, so there is no loop to spot. Measured on each channel's motion (its change from frame to frame), since
    /// a slow channel trivially resembles itself two seconds later; the raw poses are checked at lags of 10-60 s.
    @Test func noPoseRepeatsWithinAMinute() {
        for seed: UInt64 in [1, 2, 3] {
            var director = AliveDirector(seed: seed, start: 0)
            let fps = 10.0
            let frames = Self.frames(&director, seconds: 130, fps: fps, state: { _ in .idle }).map(\.f)
            let channels: [(String, [Double])] = [
                ("head roll", frames.map(\.headRoll)), ("head x", frames.map(\.headX)), ("head y", frames.map(\.headY)),
                ("hip x", frames.map(\.body.hipX)), ("torso", frames.map(\.body.torsoRoll)),
            ]
            let window = Int(60 * fps)
            func corr(_ a: ArraySlice<Double>, _ b: ArraySlice<Double>) -> Double {
                let ma = a.reduce(0, +) / Double(a.count), mb = b.reduce(0, +) / Double(b.count)
                var sab = 0.0, saa = 0.0, sbb = 0.0
                for (x, y) in zip(a, b) { sab += (x - ma) * (y - mb); saa += (x - ma) * (x - ma); sbb += (y - mb) * (y - mb) }
                return saa > 0 && sbb > 0 ? sab / (saa * sbb).squareRoot() : 0
            }
            for (name, xs) in channels {
                let motion = zip(xs, xs.dropFirst()).map { $1 - $0 }
                var worstMotion = -1.0, worstRaw = -1.0
                for lag in Int(2 * fps)...Int(60 * fps) {
                    worstMotion = max(worstMotion, corr(motion[0..<window], motion[lag..<(lag + window)]))
                    if lag >= Int(10 * fps) { worstRaw = max(worstRaw, corr(xs[0..<window], xs[lag..<(lag + window)])) }
                }
                print(String(format: "MOTION-SPEC repeats seed %d %@: motion %.2f (2-60 s), pose %.2f (10-60 s)", Int(seed), name,
                             worstMotion, worstRaw))
                #expect(worstMotion < 0.95, "seed \(seed) \(name): motion correlates \(worstMotion)")
                #expect(worstRaw < 0.95, "seed \(seed) \(name): pose correlates \(worstRaw) at 10-60 s")
            }
        }
    }

    // MARK: conversation

    /// Their voice, as VoiceActivity's level: speech at 0.5 with a dip at `pause` (0.3 s of quiet), stopping at `stop`.
    static func voice(pause: Double, stop: Double) -> (Double) -> Double {
        { t in
            if t >= stop { return 0.02 }
            if t >= pause && t < pause + 0.3 { return 0.03 }
            return t >= 1 ? 0.5 : 0.02
        }
    }

    @Test func listeningSheNodsAboutSevenHundredMillisecondsAfterTheirPause() {
        var cues = ListenCues()
        let level = Self.voice(pause: 4, stop: 9)
        var nods: [Double] = []
        for i in 0..<(10 * 50) {
            let t = Double(i) / 50
            cues.hear(level: level(t), at: t)
            if let at = cues.takeNod(at: t) { nods.append(at) }
        }
        // One nod for the pause (4 s), 0.7 s after the quiet began; one for the stop (9 s): 4 s or more apart.
        #expect(nods.count == 2, "\(nods)")
        #expect(nods.first.map { abs($0 - 4.7) < 0.03 } == true, "\(nods)")
        // A short dip (under 110 ms) is not a pause.
        var short = ListenCues()
        var shortNods = 0
        for i in 0..<(6 * 50) {
            let t = Double(i) / 50
            short.hear(level: t >= 1 && !(t >= 3 && t < 3.06) ? 0.5 : 0.02, at: t)
            if short.takeNod(at: t) != nil, t < 5.5 { shortNods += 1 }
        }
        #expect(shortNods == 0)
        // In the director her head dips with the nod: headY is lower (down) after the pause than in a twin who heard none.
        var heard = AliveDirector(seed: 6, start: 0), deaf = AliveDirector(seed: 6, start: 0)
        let a = Self.frames(&heard, seconds: 6, fps: 50, state: { _ in .listening }, hear: Self.voice(pause: 4, stop: 99))
        let b = Self.frames(&deaf, seconds: 6, fps: 50, state: { _ in .listening }, hear: { $0 >= 1 ? 0.5 : 0.02 })
        let dips = zip(a, b).filter { $0.0.t >= 4.7 && $0.0.t < 5.5 }.map { $0.0.f.headY - $0.1.f.headY }
        #expect(dips.max()! > 0.5, "nod depth \(dips.max()!)")
        // Before the pause the two are the same (at the pause she also readies to answer: a glance moves her head).
        #expect(zip(a, b).filter { $0.0.t < 4 }.allSatisfy { abs($0.0.f.headY - $0.1.f.headY) < 1e-9 })
    }

    @Test func sheReactsWithinAQuarterSecondOfThemFinishing() {
        for seed: UInt64 in 1...12 {
            let stop = 6.0 + Double(seed) * 0.37
            var finished = AliveDirector(seed: seed, start: 0), going = AliveDirector(seed: seed, start: 0)
            let a = Self.frames(&finished, seconds: stop + 1, fps: 60, state: { _ in .listening },
                                hear: { $0 >= stop ? 0.02 : ($0 >= 1 ? 0.5 : 0.02) })
            let b = Self.frames(&going, seconds: stop + 1, fps: 60, state: { _ in .listening },
                                hear: { $0 >= 1 ? 0.5 : 0.02 })
            // Her first visible difference from the twin who still hears them: her eyes or her breath.
            let first = zip(a, b).first { x, y in
                abs(x.f.gazeX - y.f.gazeX) > 0.05 || abs(x.f.gazeY - y.f.gazeY) > 0.05 || abs(x.f.scale - y.f.scale) > 0.001
            }?.0.t
            if let f = first { print(String(format: "MOTION-SPEC reaction seed %d: %.0f ms", Int(seed), 1000 * (f - stop))) }
            #expect(first.map { $0 >= stop && $0 - stop <= 0.25 } == true, "seed \(seed): \(String(describing: first.map { $0 - stop }))")
        }
    }

    @Test func speakingHerHeadFollowsHerVoicesLoudness() {
        var director = AliveDirector(seed: 3, start: 0)
        let voice = Self.speech(seed: 3)
        let frames = Self.frames(&director, seconds: 60, fps: 30, state: { _ in .talking }, speech: voice)
        // Her voice's loudness as a 0.35 s envelope against how far her head dips (y down): they rise together. The
        // second after each sentence ends is left out: there she gives a small settling nod, which is its own move.
        var env = 0.0
        var pairs: [(Double, Double)] = []
        var quietSince: Double?
        for (t, f) in frames {
            let open = voice(t).open
            env += (open - env) * (1 - exp(-(1.0 / 30) / 0.35))
            if open < 0.05 { quietSince = quietSince ?? t } else if let q = quietSince, t - q > 0.3 { quietSince = nil }
            let sentenceEnd = frames.contains { $0.t > t - 1.2 && $0.t <= t && voice($0.t).open == 0 && voice($0.t - 0.3).open == 0 }
            if t > 2, !sentenceEnd { pairs.append((env, f.headY)) }
        }
        let ml = pairs.map(\.0).reduce(0, +) / Double(pairs.count), mh = pairs.map(\.1).reduce(0, +) / Double(pairs.count)
        var s = 0.0, sl = 0.0, sh = 0.0
        for (l, h) in pairs { s += (l - ml) * (h - mh); sl += (l - ml) * (l - ml); sh += (h - mh) * (h - mh) }
        let r = s / (sl * sh).squareRoot()
        print(String(format: "MOTION-SPEC speaking: head and voice correlate %.2f", r))
        #expect(r > 0.4, "head and voice correlate \(r)")
    }
}

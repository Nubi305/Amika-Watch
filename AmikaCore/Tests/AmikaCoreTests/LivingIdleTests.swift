import Foundation
import Testing
@testable import AmikaCore

// Her body when nothing happens, and how a movement goes through her (docs/ALIVE.md): she plays the pack's quiet clips by herself, her
// weight goes from leg to leg, hips first, then shoulders, then head, with her feet planted. Seeds and times are made up.

private let v8: [BodyClipName: TimeInterval] = [.hair: 2.1, .chest: 1.8, .wave: 2, .chin: 2, .shrug: 1.7, .hips: 2, .clasped: 2]
private let seeds: [UInt64] = [1, 7, 42, 1234, 98765, 5, 77, 2024]

private func idle(seed: UInt64, seconds: Double, pack: [BodyClipName: TimeInterval], conditions: AliveConditions = AliveConditions(hour: 15), hz: Double = 60) -> [(t: Double, frame: AliveFrame)] {
    var d = AliveDirector(seed: seed, start: 0)
    d.clipLengths = pack
    return (0..<Int(seconds * hz)).map { let t = Double($0) / hz; return (t, d.frame(at: t, state: .idle, conditions: conditions)) }
}

private func starts(_ shots: [(t: Double, frame: AliveFrame)]) -> [(t: Double, name: BodyClipName)] {
    zip(shots, shots.dropFirst()).compactMap { a, b in b.frame.body.clip.flatMap { c in a.frame.body.clip == nil ? (b.t, c.name) : nil } }
}

/// Where the best match of `b` against `a` lies, seconds later (their speeds, over many shifts).
private func lag(_ a: [Double], _ b: [Double], hz: Double) -> Double {
    func speeds(_ x: [Double]) -> [Double] { zip(x, x.dropFirst()).map { $1 - $0 } }
    let u = speeds(a), v = speeds(b)
    var best = (score: -Double.infinity, k: 0)
    for k in 0..<Int(0.8 * hz) {
        var uv = 0.0, uu = 0.0, vv = 0.0
        for i in 0..<(u.count - k) { uv += u[i] * v[i + k]; uu += u[i] * u[i]; vv += v[i + k] * v[i + k] }
        let score = uv / (uu * vv).squareRoot()
        if score > best.score { best = (score, k) }
    }
    return Double(best.k) / hz
}

@Suite("Her body when nothing happens")
struct LivingIdleTests {
    /// The planner loops until a shift may start: put off to `later`, it must be allowed there, whatever the rounding (it
    /// hung for ever at some small times before). The app's own clock (seconds since 2001) is so big that it did not show.
    @Test func aShiftPutOffOnceIsAllowedThen() {
        for clock in [1.0, 60, 1e5, 8e8] {
            for i in 0..<5000 {
                let last = clock * Double(i) / 4999 + 0.1 / 3
                guard let later = BodyLife.tooSoon(last + 1, after: last) else { Issue.record("\(last): not put off"); continue }
                #expect(BodyLife.tooSoon(later, after: last) == nil, "\(last)")
            }
        }
        #expect(BodyLife.tooSoon(3, after: -.infinity) == nil)
    }

    /// They pause as they speak: she plays the pack's drawn nod, once for the pause; not in care or calm, nor when nobody speaks.
    @Test func aDrawnNodAnswersTheirPause() {
        func names(_ c: AliveConditions, state: PetState = .listening, pack: [BodyClipName: TimeInterval] = [.listenNod: 1.6]) -> [(t: Double, name: BodyClipName)] {
            var d = AliveDirector(seed: 7, start: 0)
            d.clipLengths = pack
            return starts((0..<360).map { i in
                let t = Double(i) / 60
                d.hear(level: AliveMotionSpecTests.voice(pause: 4, stop: 30)(t), at: t)
                return (t, d.frame(at: t, state: state, conditions: c))
            })
        }
        let s = names(AliveConditions(hour: 15))
        #expect(s.map(\.name) == [.listenNod] && s.allSatisfy { $0.t > 4 && $0.t < 5.5 }, "\(s)")
        for c in [AliveConditions(hour: 15, care: true), AliveConditions(reduceMotion: true, hour: 15), AliveConditions(lowPower: true, hour: 15)] {
            #expect(names(c).isEmpty)
        }
        #expect(names(AliveConditions(hour: 15), state: .idle).isEmpty)
        #expect(names(AliveConditions(hour: 15), pack: v8).isEmpty)
    }

    @Test func shePlaysThePacksQuietClipsByHerself() {
        for seed in seeds {
            let s = starts(idle(seed: seed, seconds: 120, pack: v8))
            #expect(s.count >= 4, "seed \(seed): \(s)")
            for (i, a) in s.enumerated() {
                #expect(BodyClipName.idle.contains(a.name))   // no wave, no shrug
                for b in s[(i + 1)...] where b.name == a.name { #expect(b.t - a.t >= 60 - 0.3, "\(a) \(b)") }
            }
        }
        #expect(!BodyClipName.idle.contains(.wave) && !BodyClipName.idle.contains(.shrug))
        // A pack that draws her standing shift uses it; a pack without clips keeps the fidgets of her rig.
        #expect(seeds.contains { starts(idle(seed: $0, seconds: 120, pack: [.standShift: 2])).contains { $0.name == .standShift } })
        #expect(seeds.contains { idle(seed: $0, seconds: 120, pack: [:]).contains { $0.frame.body.fidget != nil } })
    }

    @Test(arguments: [AliveConditions(hour: 15, care: true), AliveConditions(reduceMotion: true, hour: 15), AliveConditions(lowPower: true, hour: 15),
                      AliveConditions(luminanceReduced: true, hour: 15)])
    func noneInACareTurnOrACalmStill(conditions: AliveConditions) {
        for seed in seeds {
            let shots = idle(seed: seed, seconds: 120, pack: v8, conditions: conditions)
            #expect(starts(shots).isEmpty)
            #expect(!shots.contains { abs($0.frame.body.hipX) > 0.01 || abs($0.frame.body.torsoRoll) > 0.01 || abs($0.frame.body.hipDrop) > 0.01 })
        }
    }

    @Test func herWeightGoesFromLegToLegWithHerFeetPlanted() {
        var shifts = 0, minutes = 0.0, seam = 0.0, foot = 0.0
        for seed in seeds {
            let shots = idle(seed: seed, seconds: 300, pack: v8, hz: 30)
            minutes += 5
            shifts += zip(shots, shots.dropFirst()).filter { ($0.frame.body.hipX < 0) != ($1.frame.body.hipX < 0) && abs($1.frame.body.hipX - $0.frame.body.hipX) > 0.12 }.count
            for s in shots {
                let j = BodyJoints.posed(s.frame)
                foot = max(foot, (j.ankleLeft - BodySkeleton.ankleLeft).length, (j.ankleRight - BodySkeleton.ankleRight).length)
                seam = max(seam, abs(j.upper.apply(BodySkeleton.waist).x - j.lower.apply(BodySkeleton.waist).x))
            }
        }
        #expect((3...6).contains(Double(shifts) / minutes), "\(Double(shifts) / minutes) a minute")
        #expect(foot < 1e-6, "\(foot)")
        #expect(seam <= 1, "\(seam)")
    }

    @Test func aShiftGoesUpHerHipsThenShouldersThenHead() {
        let hz = 100.0
        for seed in seeds.prefix(4) {
            var b = BodyLife(seed: seed, start: 0)
            var hips: [Double] = [], shoulders: [Double] = [], head: [Double] = [], weights: [Double] = []
            for i in 0..<Int(300 * hz) {
                let p = b.pose(at: Double(i) / hz, state: .idle, breath: 0, headX: 0, headRoll: 0, hour: 15)
                hips.append(p.hipX)
                shoulders.append(p.torsoRoll)   // the tilt of her shoulders
                // Her head's own tilt goes against her shoulders'.
                head.append(-b.headWithBody.roll)
                weights.append(p.weight)
            }
            let up = lag(hips, shoulders, hz: hz), top = lag(shoulders, head, hz: hz)
            if ProcessInfo.processInfo.environment["AMIKA_MEASURE"] != nil { print("MEASURE lag hips-shoulders \(up) shoulders-head \(top)") }
            #expect((0.1...0.25).contains(up), "\(up)")
            #expect((0.1...0.25).contains(top), "\(top)")
        }
        // Each spring passes its mark by no more than 15 %.
        for (w, z) in [(3.0, 0.75), (BodyLife.torsoPace, 0.6)] {
            var s = BodySpring(omega: w, zeta: z), most = 0.0
            for _ in 0..<600 { s.step(toward: 1, dt: 0.01); most = max(most, s.value) }
            #expect(most > 1 && most <= 1.15, "\(most)")
        }
    }

    @Test func herHeadGoesDownOnAStressAndNeverUpMuch() {
        let pointsPerUnit = 660.0 / 400
        var deepest: [Double] = []
        for seed in seeds {
            var d = AliveDirector(seed: seed, start: 0)
            let plan = SpokenLine(systemVoice: "The market was busy this morning, and the baker had kept a loaf for the neighbours. They talked about the rain for a while, and somebody had brought a dog.").starting(at: 2)
            d.speak(plan, at: 1.4)
            var y: [(t: Double, y: Double)] = []
            for i in 0..<Int((plan.end + 1) * 60) {
                let t = Double(i) / 60
                let f = d.frame(at: t, state: t >= 2 && t < plan.end ? .talking : .idle, conditions: AliveConditions(hour: 15))
                y.append((t, f.headY))
                #expect(f.headY >= -HeadMotion.upLimit - 1e-9)
            }
            // The dips her line makes, from the rest around them.
            for i in y.indices.dropFirst(24).dropLast(24) where y[i].t > 2 && y[i].t < plan.end && y[i].y > y[i - 1].y && y[i].y == y[(i - 24)...(i + 24)].map(\.y).max() {
                let dip = y[i].y - min(y[(i - 24)..<i].map(\.y).min()!, y[(i + 1)...(i + 24)].map(\.y).min()!)
                if dip * pointsPerUnit > 2 {
                    deepest.append(dip * pointsPerUnit)
                    #expect(plan.stresses.contains { abs($0 - y[i].t) < 0.15 }, "\(y[i])")
                }
            }
        }
        if ProcessInfo.processInfo.environment["AMIKA_MEASURE"] != nil { print("MEASURE dips \(deepest.map { ($0 * 10).rounded() / 10 })") }
        #expect(deepest.count >= 8 && deepest.allSatisfy { $0 <= 8 })
        #expect(deepest.filter { $0 >= 4 }.count * 2 >= deepest.count)
    }
}

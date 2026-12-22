import Foundation
import Testing
@testable import AmikaCore

// ci-green (Compile 50998758663): the motion frame path runs its per-bone loops as counted loops over the buffers, and
// a talking frame reads only the sounds, closures and stresses near its time. These hold both to the old answers,
// bit for bit.

private func bits(_ a: BoneAngles) -> [UInt64] { [a.pitch.bitPattern, a.yaw.bitPattern, a.roll.bitPattern] }

private func randomPose(_ r: inout AliveRandom) -> MotionPose {
    func value() -> Double {
        // Ordinary angles, tiny ones and big ones, either sign: the sums round differently in each range.
        let scale = [1e-9, 1, 45, 1e6][Int(r.unit() * 4) % 4]
        return (r.unit() * 2 - 1) * scale
    }
    var p = MotionPose()
    for i in p.angles.indices { p.angles[i] = BoneAngles(pitch: value(), yaw: value(), roll: value()) }
    p.hipsOffset = MotionOffset(x: value(), y: value(), z: value())
    return p
}

@Suite("ci-green: the motion frame path gives the same bits as before")
struct MotionFramePathTests {
    @Test func addAndMixAreTheOldFormulasBitForBit() {
        var r = AliveRandom(seed: 11)
        for _ in 0 ..< 2_000 {
            let a = randomPose(&r), b = randomPose(&r)
            let w = [0.0, 1, 0.5, -0.25, r.unit(), r.unit() * 3 - 1][Int(r.unit() * 6) % 6]
            var added = a
            added.add(b, weight: w)
            let mixed = MotionPose.mix(a, b, w)
            for i in a.angles.indices {
                // The formulas the loops had before: `angles[i] + other.angles[i] * weight` and BoneAngles.mix.
                let oldAdd = w == 0 ? a.angles[i] : a.angles[i] + b.angles[i] * w
                #expect(bits(added.angles[i]) == bits(oldAdd), "add, bone \(i), weight \(w)")
                #expect(bits(mixed.angles[i]) == bits(BoneAngles.mix(a.angles[i], b.angles[i], w)), "mix, bone \(i), weight \(w)")
            }
            let mirrored = a.mirrored()
            for bone in MotionBone.allCases {
                let twin = a[bone.mirror]
                #expect(bits(mirrored[bone]) == bits(BoneAngles(pitch: twin.pitch, yaw: -twin.yaw, roll: -twin.roll)))
            }
            #expect(mirrored.mirrored() == a)
        }
    }

    /// A plan with sounds of every length (one far longer than the rest, as a sentence's held last vowel), lip
    /// closures of every length and stresses close together and far apart.
    private static func plan(_ r: inout AliveRandom) -> SpeechPlan {
        var visemes: [VisemeSpan] = []
        var lips: [ClosedRange<TimeInterval>] = []
        var stresses: [TimeInterval] = []
        var t = 0.0
        while t < 120 {
            let d = r.unit() < 0.02 ? r.uniform(1...4) : r.uniform(0.01...0.3)
            visemes.append(VisemeSpan(start: t, end: t + d, shape: MotionExpression.mouth[Int(r.unit() * 5) % 5],
                                      weight: r.uniform(0.2...1)))
            if r.unit() < 0.2 { let l = r.uniform(0.02...(r.unit() < 0.05 ? 2 : 0.2)); lips.append(t ... t + l) }
            if r.unit() < 0.3 { stresses.append(t + r.uniform(0...0.1)) }
            t += r.uniform(0...0.25)
        }
        return SpeechPlan(start: 0, end: t, stresses: stresses, visemes: visemes, lips: lips)
    }

    @Test(arguments: [UInt64(3), 17, 99])
    func aFrameReadsOnlyTheSpansNearItsTimeAndGetsTheSameMouthAndBeat(seed: UInt64) {
        var r = AliveRandom(seed: seed)
        let plan = Self.plan(&r)
        var layer = SpeechLayer(seed: seed)
        layer.set(plan, now: 0)
        var t = -1.0
        while t < plan.end + 2 {
            let whole = SpeechLayer.mouthWeights(plan, at: t, sounds: 0 ..< plan.visemes.count, closures: 0 ..< plan.lips.count)
            #expect(layer.mouth(at: t).map(\.bitPattern) == MotionMouth.blend(whole).map(\.bitPattern), "mouth at \(t)")
            let beat = SpeechLayer.beat(plan.stresses, sizes: layer.beatSizes, at: t, range: 0 ..< plan.stresses.count)
            #expect(bits(layer.beats(at: t)[.head]) == bits(BoneAngles(pitch: 1.2 * beat)), "beat at \(t)")
            t += r.uniform(0.001...0.03)
        }
    }

    @Test func tenMinutesOfTalkReadAFewSpansAFrameNotThePlan() {
        // The work bound, not a time: the window holds the sounds that can touch the frame and no more.
        var r = AliveRandom(seed: 5)
        var visemes: [VisemeSpan] = []
        var t = 0.0
        while t < 600 { visemes.append(VisemeSpan(start: t, end: t + 0.1, shape: .aa)); t += 0.12 }
        var layer = SpeechLayer(seed: 1)
        var stresses: [TimeInterval] = []
        for k in stride(from: 0.4, to: 600, by: 0.7) { stresses.append(k) }
        layer.set(SpeechPlan(start: 0, end: 600, stresses: stresses, visemes: visemes), now: 0)
        #expect(visemes.count == 5_000 && stresses.count > 800)
        for _ in 0 ..< 200 {
            let at = r.uniform(0...600)
            #expect(layer.soundWindow(at: at).count < 25, "\(layer.soundWindow(at: at).count) sounds read at \(at)")
            #expect(layer.stressWindow(at: at).count < 6, "\(layer.stressWindow(at: at).count) stresses read at \(at)")
        }
    }
}

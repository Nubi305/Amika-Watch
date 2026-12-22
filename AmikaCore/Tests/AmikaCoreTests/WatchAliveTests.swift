import Foundation
import Testing
@testable import AmikaCore

// watch-alive step 1 (docs/briefs/watch-alive.md): her face on the Watch is alive at a rate the Watch can afford, and
// still with the wrist down or in Low Power. Each test samples AliveDirector at the Watch's own frame times, so what
// it proves is what the Watch draws. The hour is always made up (R-024); the seed is fixed.

@Suite("WatchAlive")
struct WatchAliveTests {
    private static let awake = WatchAlive.conditions(reduceMotion: false, luminanceReduced: false, lowPower: false,
                                                     hour: 14)

    /// The frames the Watch draws over `seconds` of `state`, at the interval WatchAlive gives.
    private static func frames(_ state: PetState, seconds: Double, conditions: AliveConditions = awake,
                               speech: ((Double) -> MouthShape?)? = nil, seed: UInt64 = 7) -> [AliveFrame] {
        guard let step = WatchAlive.frameInterval(state: state, speaking: speech != nil, conditions: conditions,
                                                  wristDown: false) else { return [] }
        var director = AliveDirector(seed: seed, start: 0)
        return stride(from: 0.0, to: seconds, by: step).map {
            director.frame(at: $0, state: state, speech: speech?($0), conditions: conditions)
        }
    }

    @Test func budget() {
        let c = Self.awake
        #expect(WatchAlive.frameInterval(state: .idle, speaking: false, conditions: c, wristDown: false) == 1.0 / 15)
        #expect(WatchAlive.frameInterval(state: .listening, speaking: false, conditions: c, wristDown: false) == 1.0 / 15)
        #expect(WatchAlive.frameInterval(state: .talking, speaking: true, conditions: c, wristDown: false) == 1.0 / 30)
        #expect(WatchAlive.frameInterval(state: .idle, speaking: true, conditions: c, wristDown: false) == 1.0 / 30)
        // Never faster than the iPhone's plan.
        for state in PetState.allCases {
            for speaking in [false, true] {
                let watch = WatchAlive.frameInterval(state: state, speaking: speaking, conditions: c, wristDown: false)
                let phone = AliveDirector.frameInterval(state: state, speaking: speaking, conditions: c)
                if let watch, let phone { #expect(watch >= phone) } else { #expect(watch == nil && phone == nil) }
            }
        }
    }

    /// Wrist down: nothing is drawn, whatever she is doing, her voice included.
    @Test func wristDownIsStill() {
        for state in PetState.allCases {
            for speaking in [false, true] {
                #expect(WatchAlive.frameInterval(state: state, speaking: speaking, conditions: Self.awake,
                                                 wristDown: true) == nil)
            }
        }
    }

    /// Low Power: still while idle; only her mouth redraws while her voice plays, at 15 fps, with no sway or breath.
    @Test func lowPowerPauses() {
        let low = WatchAlive.conditions(reduceMotion: false, luminanceReduced: false, lowPower: true, hour: 14)
        #expect(WatchAlive.frameInterval(state: .idle, speaking: false, conditions: low, wristDown: false) == nil)
        #expect(WatchAlive.frameInterval(state: .talking, speaking: true, conditions: low, wristDown: false) == 1.0 / 15)
        let speech: (Double) -> MouthShape? = { t in MouthShape(mouth: Int(t * 10) % 2 == 0 ? .a : .closed, open: 0.6) }
        let talk = Self.frames(.talking, seconds: 3, conditions: low, speech: speech)
        #expect(talk.count == 45)
        #expect(Set(talk.map(\.mouth)).count >= 2)
        #expect(talk.allSatisfy { $0.scale == 1 && $0.swayDegrees == 0 })
        // Always On (the wrist lowered with the display on): still, her mouth too.
        let dim = WatchAlive.conditions(reduceMotion: false, luminanceReduced: true, lowPower: false, hour: 14)
        #expect(WatchAlive.frameInterval(state: .talking, speaking: true, conditions: dim, wristDown: false) == nil)
    }

    /// At 15 fps every blink in two minutes is drawn on at least one frame (half shut or shut).
    @Test func everyBlinkLandsOnAFrame() {
        let seconds = 120.0
        var plan = BlinkSchedule(seed: 7, start: 0)
        let blinks = plan.blinks(from: 0, to: seconds - 1)
        #expect(blinks.count >= 20)
        var director = BlinkSchedule(seed: 7, start: 0)
        let step = WatchAlive.idleInterval
        let shut = stride(from: 0.0, to: seconds, by: step).filter { director.openness(at: $0) < 0.7 }
        for blink in blinks {
            #expect(shut.contains { $0 >= blink.start && $0 < blink.start + blink.length },
                    "the blink at \(blink.start) s is not on a Watch frame")
        }
    }

    /// Idle at the Watch's rate she breathes, blinks, sways and glances: none of it frozen.
    @Test func idleIsAlive() {
        let f = Self.frames(.idle, seconds: 30)
        #expect(f.count == 450)
        #expect(f.allSatisfy { !$0.still })
        let scales = f.map(\.scale)
        #expect((scales.max() ?? 1) - (scales.min() ?? 1) > 0.005)            // breath
        #expect(f.contains { $0.eyeOpenness < 0.7 })                             // a blink
        #expect(Set(f.map { Int(($0.gazeX * 10).rounded()) }).count >= 3)       // glances
        #expect(f.contains { abs($0.swayDegrees) > 0.05 })                       // sway
    }

    /// Her mouth moves with her voice at the Watch's talking rate.
    @Test func mouthFollowsHerVoice() {
        let shapes: [AliveMouth] = [.a, .closed, .o, .closed, .i, .e, .closed, .u]
        let speech: (Double) -> MouthShape? = { t in
            let m = shapes[Int(t * 8) % shapes.count]
            return MouthShape(mouth: m, open: m == .closed ? 0 : 0.7)
        }
        let f = Self.frames(.talking, seconds: 2, speech: speech)
        #expect(f.count == 60)
        #expect(Set(f.map(\.mouth)).count >= 4)
        #expect(f.contains { $0.mouthOpen > 0.5 } && f.contains { $0.mouthOpen < 0.1 })
    }

    /// Late at night her lids are heavier and her breath slower than in the afternoon.
    @Test func sleepyAtNight() {
        let night = WatchAlive.conditions(reduceMotion: false, luminanceReduced: false, lowPower: false, hour: 2)
        let late = Self.frames(.idle, seconds: 30, conditions: night)
        let day = Self.frames(.idle, seconds: 30)
        #expect((late.map(\.eyeOpenness).max() ?? 1) <= 0.72)
        #expect((day.map(\.eyeOpenness).max() ?? 0) == 1)
        #expect(AliveDirector.breathLength(hour: 2) > AliveDirector.breathLength(hour: 14))
        // Her head droops a little.
        let lateY = late.map(\.headY).reduce(0, +) / Double(late.count)
        let dayY = day.map(\.headY).reduce(0, +) / Double(day.count)
        #expect(lateY > dayY)
        // Talking at night she is awake for it: no heavy lids.
        #expect(AliveDirector.sleepyLids(hour: 2, state: .talking) == 1)
    }

    /// Asleep (quiet hours) she is a still frame on the Watch.
    @Test func asleepIsStill() {
        #expect(WatchAlive.frameInterval(state: .sleeping, speaking: false, conditions: Self.awake, wristDown: false) == nil)
    }
}

/// Review-64 SHOULD: the fixed-rate players (the PNG set, her full body) pause as the alive face does.
@Suite("WatchAlive fixed-rate players")
struct WatchAliveFixedRateTests {
    @Test func pausesWithTheWristDownInAlwaysOnAndInLowPower() {
        let awake = AliveConditions(hour: 14)
        #expect(WatchAlive.fixedRateInterval(0.05, speaking: false, conditions: awake, wristDown: false) == 0.05)
        for speaking in [false, true] {
            #expect(WatchAlive.fixedRateInterval(0.05, speaking: speaking, conditions: awake, wristDown: true) == nil)
            #expect(WatchAlive.fixedRateInterval(0.05, speaking: speaking, conditions: AliveConditions(luminanceReduced: true),
                                                 wristDown: false) == nil)
            #expect(WatchAlive.fixedRateInterval(0.05, speaking: speaking, conditions: AliveConditions(reduceMotion: true),
                                                 wristDown: false) == nil)
        }
        // Low Power: still while she is quiet; her voice keeps her moving.
        #expect(WatchAlive.fixedRateInterval(0.05, speaking: false, conditions: AliveConditions(lowPower: true), wristDown: false) == nil)
        #expect(WatchAlive.fixedRateInterval(1.0 / 60, speaking: true, conditions: AliveConditions(lowPower: true),
                                             wristDown: false) == 1.0 / 60)
    }
}

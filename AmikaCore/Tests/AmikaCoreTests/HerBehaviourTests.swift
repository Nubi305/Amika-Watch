import Foundation
import Testing
@testable import AmikaCore

// Steal sweep #19: her behaviour as a state machine. The real parts are driven through made-up days (R-024: the clock
// is a counter) and every change is checked against the allowed next states.
@Suite("Her behaviour: one state machine with allowed next states")
struct HerBehaviourTests {
    @Test func calmLeadsOnlyHomeOrToHerAnswer() {
        #expect(HerBehaviour.calm.next == [.home, .talking])
        for state in HerBehaviour.allCases { #expect(state.allows(.calm), "\(state) must give way to care") }
        #expect(!HerBehaviour.calm.allows(.walking) && !HerBehaviour.calm.allows(.calling))
    }

    @Test func careWinsOverEverything() {
        let out = WanderFrame(x: 0.5, facing: .right, phase: .out, stepPhase: 0.3)
        #expect(HerBehaviour.of(walk: out, touch: .callOut, state: .talking, care: true) == .calm)
        #expect(HerBehaviour.of(walk: out, touch: nil, state: .idle, care: false) == .walking)
        let peek = WanderFrame(x: HomeWander.peekReach, facing: .right, phase: .pause, stepPhase: 0)
        #expect(HerBehaviour.of(walk: peek, touch: nil, state: .idle, care: false) == .peeking)
        #expect(HerBehaviour.of(walk: .home, touch: .smile, state: .idle, care: false) == .touched)
        #expect(HerBehaviour.of(walk: .home, touch: nil, state: .thinking, care: false) == .talking)
    }

    /// Six made-up hours at 10 frames a second: walks, peeks, taps, holds, calls, talks and two care episodes.
    @Test(arguments: [UInt64(1), 9, 23])
    func aLongDayMakesOnlyAllowedChanges(seed: UInt64) {
        var wander = HomeWander(seed: seed, start: 0)
        var random = AliveRandom(seed: seed ^ 0xBE4A)
        var watch = HerBehaviourWatch()
        var touch: TouchReply?
        var careUntil = -1.0, talkUntil = -1.0
        var seen = Set<HerBehaviour>()
        var t = 0.0
        while t < 6 * 3600 {
            let care = t < careUntil
            let roll = random.unit()
            if !care, roll < 0.0004 { careUntil = t + 900 }                     // a flagged turn: care for 15 minutes
            else if roll < 0.0012 { talkUntil = t + 20 }                        // they talk to her
            else if roll < 0.0030, touch == nil {
                let kind: TouchKind = roll < 0.0016 ? .hold : roll < 0.0020 ? .call : .tap
                let area = TouchArea.allCases[Int(random.unit() * 3.99)]
                touch = TouchReply(kind: kind, at: t, care: care, still: false, area: area, knows: random.unit() < 0.5)
                if kind != .tap { wander.callHome(at: t) }
            }
            if var held = touch, held.kind == .hold, t - held.start > 1.5 { held.letGo(at: t); touch = held }
            if let reply = touch, reply.done(at: t) { touch = nil }
            let state: PetState = t < talkUntil ? .talking : .idle
            let conditions = WanderConditions(care: care, busy: state != .idle, hour: 14)
            let walk = wander.frame(at: t, conditions: conditions)
            let now = HerBehaviour.of(walk: walk, touch: touch?.answer, state: state, care: care)
            seen.insert(now)
            watch.saw(now)
            t += 0.1
        }
        #expect(watch.refused.isEmpty, "seed \(seed): \(watch.refused.prefix(5))")
        #expect(seen.isSuperset(of: [.home, .walking, .stopped, .touched, .talking, .calm]), "seed \(seed): \(seen)")
    }

    @Test func aRefusedChangeIsCounted() {
        var watch = HerBehaviourWatch()
        watch.saw(.calm)
        watch.saw(.walking)
        #expect(watch.refused == ["calm -> walking"])
    }
}

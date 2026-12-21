import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/float.md: her window over the iPhone's screen. The frame pipeline's logic: frames advance, the cadence
// holds, she pauses or slows on Low Power and heat, she is calm during care, she walks and comes back, she sleeps late
// at night. Every time and hour is made up (R-024).
@Suite("Float life")
struct FloatLifeTests {
    // MARK: cadence

    @Test func livelyAt15CalmAt5PausedOnCriticalHeatOrLowMemory() {
        #expect(FloatCadence.fps(FloatConditions(hour: 14)) == 15)
        #expect(FloatCadence.fps(FloatConditions(lowPower: true, hour: 14)) == 5)
        #expect(FloatCadence.fps(FloatConditions(heat: .fair, hour: 14)) == 15)
        #expect(FloatCadence.fps(FloatConditions(heat: .serious, hour: 14)) == 5)
        #expect(FloatCadence.fps(FloatConditions(heat: .critical, hour: 14)) == nil)
        #expect(FloatCadence.fps(FloatConditions(memoryLow: true, hour: 14)) == nil)
        #expect(FloatCadence.fps(FloatConditions(care: true, hour: 14)) == 5)
        #expect(FloatCadence.fps(FloatConditions(hour: 2)) == 5)
    }

    @Test func framesAdvanceOncePerSlotAndTheCadenceHolds() {
        var clock = FloatClock(start: 100)
        var times: [TimeInterval] = []
        // A driver that wakes far more often than the rate (every 10 ms for 4 s): 15 frames a second, no more.
        for i in 0..<400 {
            if let t = clock.due(at: 100 + Double(i) * 0.01, fps: 15) { times.append(t) }
        }
        #expect(times.count == 60)
        #expect(clock.drawn == 60)
        for (a, b) in zip(times, times.dropFirst()) {
            #expect(b > a)
            #expect(abs((b - a) - 1.0 / 15) < 1e-9)
        }
    }

    @Test func aLateWakeDrawsOneFrameNotABacklog() {
        var clock = FloatClock(start: 0)
        #expect(clock.due(at: 0, fps: 15) == 0)
        // Woken a whole second late: one frame, at the latest slot.
        let t = clock.due(at: 1.0, fps: 15)
        #expect(t == 1.0)
        #expect(clock.due(at: 1.0, fps: 15) == nil)
        #expect(clock.drawn == 2)
    }

    @Test func pausedDrawsNothingAndARateChangeReanchors() {
        var clock = FloatClock(start: 0)
        _ = clock.due(at: 0, fps: 15)
        for i in 1...100 { #expect(clock.due(at: Double(i) * 0.05, fps: nil) == nil) }
        #expect(clock.wait(after: 5) == 1)
        // Back at 5 fps: a frame at once, then every 0.2 s.
        #expect(clock.due(at: 6, fps: 5) == 6)
        #expect(clock.due(at: 6.1, fps: 5) == nil)
        #expect(clock.due(at: 6.2, fps: 5) == 6.2)
        #expect(abs(clock.wait(after: 6.25) - 0.15) < 1e-9)
    }

    // MARK: her walks

    @Test func sheRestsWalksAFewStepsWithinTheWindowAndComesBack() {
        var stroll = FloatStroll(seed: 7, start: 0)
        var frames: [FloatStrollFrame] = []
        for i in 0..<(120 * 15) { frames.append(stroll.frame(at: Double(i) / 15, still: false)) }
        #expect(frames.allSatisfy { abs($0.x) <= FloatStroll.reach + 1e-9 })
        #expect(frames.contains { $0.walking })
        #expect(frames.contains { !$0.walking })
        // She goes out and comes home: far from the middle at some point, back in it later.
        let far = frames.firstIndex { abs($0.x) >= FloatStroll.nearest - 1e-9 }
        #expect(far != nil)
        if let far { #expect(frames[far...].contains { abs($0.x) < 1e-9 && !$0.walking }) }
        // While walking her steps lift her and shift her weight; standing, neither.
        #expect(frames.filter(\.walking).contains { $0.lift > 1 && abs($0.weight) > 0.5 })
        #expect(frames.filter { !$0.walking }.allSatisfy { $0.lift == 0 && $0.weight == 0 })
        // She moves smoothly: no jump bigger than one frame's walk.
        for (a, b) in zip(frames, frames.dropFirst()) {
            #expect(abs(b.x - a.x) <= FloatStroll.speed / 15 + 1e-9)
        }
    }

    @Test func theSameSeedWalksTheSameWay() {
        var a = FloatStroll(seed: 42, start: 10), b = FloatStroll(seed: 42, start: 10)
        for i in 0..<900 {
            let t = 10 + Double(i) / 15
            #expect(a.frame(at: t, still: false) == b.frame(at: t, still: false))
        }
    }

    @Test func stillSheStopsWhereSheIsAndStartsNoWalk() {
        var stroll = FloatStroll(seed: 7, start: 0)
        var t = 0.0
        // Until she is mid-walk.
        while !stroll.frame(at: t, still: false).walking { t += 1.0 / 15 }
        t += 1
        let before = stroll.frame(at: t, still: false)
        #expect(before.walking)
        // Care (or asleep): from the next frame on, she stands there for minutes.
        var frames: [FloatStrollFrame] = []
        for i in 1...(300 * 5) { frames.append(stroll.frame(at: t + Double(i) / 5, still: true)) }
        #expect(frames.allSatisfy { !$0.walking && $0.lift == 0 })
        let x = frames[0].x
        #expect(abs(x - before.x) <= FloatStroll.speed / 5 + 1e-9)
        #expect(frames.allSatisfy { $0.x == x })
    }

    // MARK: calm, sleep

    @Test func careAndNightAreStillAndCareKeepsHerSoft() {
        #expect(FloatConditions(care: true, hour: 14).still)
        #expect(FloatConditions(care: true, hour: 14).alive.care)
        #expect(FloatConditions(hour: 23.5).still)
        #expect(FloatConditions(hour: 3).still)
        #expect(!FloatConditions(hour: 6).still)
        #expect(!FloatConditions(hour: 22.9).still)
        #expect(FloatConditions(lowPower: true, hour: 14).alive.lowPower)
        #expect(FloatConditions(heat: .serious, hour: 14).alive.lowPower)
        #expect(!FloatConditions(heat: .fair, hour: 14).still)
        #expect(!FloatSleep.asleep(hour: nil))
    }

    @Test func careMakesNoFidgetInHerLifeLayer() {
        // Her director in care (the life layer the window draws): breath and blinks, never a fidget or a clip.
        var director = AliveDirector(seed: 3, start: 0)
        let care = FloatConditions(care: true, hour: 14).alive
        for i in 0..<(120 * 5) {
            let f = director.frame(at: Double(i) / 5, state: .idle, conditions: care)
            #expect(f.body.fidget == nil || f.body.fidget == .lookAround)
            #expect(f.body.clip == nil)
        }
    }

    // MARK: words

    @Test func comeWithMeIsAClosedSetOfWholeSayings() {
        #expect(FloatAsk.matches("Amika, come with me"))
        #expect(FloatAsk.matches("come with me!"))
        #expect(FloatAsk.matches("  Hey Amika, come with me. "))
        #expect(!FloatAsk.matches("I wish you could come with me"))
        #expect(!FloatAsk.matches("come with me to the doctor tomorrow"))
        #expect(!FloatAsk.matches("I feel like I'm floating away"))
        #expect(!FloatAsk.matches(""))
    }
}

// docs/briefs/float.md steps 3 and 4: she waves and says a due line once, never in care or a flagged one, never a
// stale one; the frame budget slows her when drawing is slow. Every time is made up (R-024).
@Suite("Float attention")
struct FloatAttentionTests {
    static let t0 = Date(timeIntervalSinceReferenceDate: 10_000)
    static func at(_ s: Double) -> Date { t0.addingTimeInterval(s) }
    static let none: @Sendable (String) -> Bool = { _ in false }

    @Test func aDueLineIsSaidOnceWithAWaveThenTheBubbleGoes() {
        var a = FloatAttention()
        let lines = [FloatLine(id: "r1", text: "Time for your call with Sam.", at: Self.at(0))]
        #expect(a.next(lines, now: Self.at(-1), care: false, flagged: Self.none) == nil)
        #expect(a.next(lines, now: Self.at(0.5), care: false, flagged: Self.none)?.id == "r1")
        let b = a.bubble(at: Self.at(1), care: false)
        #expect(b?.text == "Time for your call with Sam.")
        #expect(b?.waving == true)
        #expect(a.bubble(at: Self.at(0.5 + FloatAttention.waveSeconds + 0.1), care: false)?.waving == false)
        #expect(a.bubble(at: Self.at(0.5 + FloatAttention.bubbleSeconds), care: false) == nil)
        // Said once: never again.
        #expect(a.next(lines, now: Self.at(20), care: false, flagged: Self.none) == nil)
    }

    @Test func oneLineAtATimeEarliestFirst() {
        var a = FloatAttention()
        let lines = [FloatLine(id: "b", text: "Second", at: Self.at(2)), FloatLine(id: "a", text: "First", at: Self.at(1))]
        #expect(a.next(lines, now: Self.at(3), care: false, flagged: Self.none)?.id == "a")
        #expect(a.next(lines, now: Self.at(4), care: false, flagged: Self.none) == nil, "the first bubble is still up")
        #expect(a.next(lines, now: Self.at(3 + FloatAttention.bubbleSeconds), care: false, flagged: Self.none)?.id == "b")
    }

    @Test func inCareNoWaveNoLineAndNotLaterEither() {
        var a = FloatAttention()
        let lines = [FloatLine(id: "r1", text: "Your reminder", at: Self.at(0))]
        #expect(a.next(lines, now: Self.at(1), care: true, flagged: Self.none) == nil)
        #expect(a.bubble(at: Self.at(1), care: true) == nil)
        #expect(a.next(lines, now: Self.at(60), care: false, flagged: Self.none) == nil, "passed over, not said late")
        // Care starting while a bubble is up takes it away at once.
        var b = FloatAttention()
        _ = b.next([FloatLine(id: "x", text: "Hello", at: Self.at(0))], now: Self.at(0), care: false, flagged: Self.none)
        #expect(b.bubble(at: Self.at(1), care: true) == nil)
        #expect(b.bubble(at: Self.at(1.5), care: false) == nil)
    }

    @Test func theCrisisScreenComesFirstAndStaleOrEmptyLinesAreNotSaid() {
        var a = FloatAttention()
        let lines = [FloatLine(id: "flag", text: "FLAGGED words", at: Self.at(0)),
                     FloatLine(id: "old", text: "An old one", at: Self.at(-FloatAttention.stale - 10)),
                     FloatLine(id: "empty", text: "   ", at: Self.at(0)),
                     FloatLine(id: "ok", text: "A fine one", at: Self.at(1))]
        let said = a.next(lines, now: Self.at(2), care: false, flagged: { $0.contains("FLAGGED") })
        #expect(said?.id == "ok")
    }

    @Test func aLongLineIsCut() {
        var a = FloatAttention()
        let long = String(repeating: "word ", count: 100)
        let said = a.next([FloatLine(id: "l", text: long, at: Self.at(0))], now: Self.at(0), care: false, flagged: Self.none)
        #expect((said?.text.count ?? 0) <= FloatAttention.textMax)
    }

    @Test func theBudgetSlowsHerWhenFramesAreSlowAndRecovers() {
        var b = FloatBudget()
        #expect(b.fps(15) == 15)
        for _ in 0..<FloatBudget.window { b.record(0.005) }
        #expect(!b.over)
        #expect(b.fps(15) == 15)
        for _ in 0..<FloatBudget.window { b.record(0.08) }
        #expect(b.over)
        #expect(b.fps(15) == 5)
        #expect(b.fps(nil) == nil)
        for _ in 0..<FloatBudget.window { b.record(0.004) }
        #expect(!b.over)
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// She wanders Home (docs/briefs/alive-phone.md, step 1): the first walk comes soon, a walk goes out and comes back,
/// Reduce Motion, Low Power, a hot phone and care keep her home, and she stops while she talks. Made-up times only
/// (R-024: no real date or hour).
@Suite struct HomeWanderTests {
    /// Runs the wander at 30 frames a second from `from` to `to`, returning every frame.
    static func run(_ w: inout HomeWander, from: TimeInterval, to: TimeInterval,
                    _ conditions: (TimeInterval) -> WanderConditions = { _ in WanderConditions() }) -> [(TimeInterval, WanderFrame)] {
        var out: [(TimeInterval, WanderFrame)] = []
        var t = from
        while t <= to {
            out.append((t, w.frame(at: t, conditions: conditions(t))))
            t += 1.0 / 30
        }
        return out
    }

    @Test func firstWalkStartsWithinSixSecondsForEverySeed() {
        for seed in UInt64(0)..<200 {
            var w = HomeWander(seed: seed, start: 1000)
            let frames = Self.run(&w, from: 1000, to: 1006.1)
            #expect(frames.contains { $0.1.walking }, "seed \(seed): no walk in the first 6 s")
            #expect(frames.first?.1 == .home)
        }
    }

    @Test func aWalkGoesOutPausesAndComesBackHome() {
        for seed in UInt64(0)..<50 {
            var w = HomeWander(seed: seed, start: 0)
            let frames = Self.run(&w, from: 0, to: 20)
            let far = frames.map { abs($0.1.x) }.max() ?? 0
            #expect(far >= HomeWander.reach.lowerBound - 0.001 && far <= HomeWander.peekReach + 0.0001, "seed \(seed): reach \(far)")
            let phases = frames.map(\.1.phase)
            guard let outAt = phases.firstIndex(of: .out), let pauseAt = phases.firstIndex(of: .pause),
                  let backAt = phases.firstIndex(of: .back) else {
                Issue.record("seed \(seed): phases \(Set(phases))"); continue
            }
            #expect(outAt < pauseAt && pauseAt < backAt)
            // Home again, idle, by 20 s (6 s start + about 3 s out + 3 s pause + 3 s back).
            #expect(frames.last?.1.x == 0 && frames.last?.1.phase == .idle, "seed \(seed)")
            // She never leaves her band, and moves smoothly (no jump larger than one frame's walk).
            for pair in zip(frames, frames.dropFirst()) {
                #expect(abs(pair.1.1.x) <= HomeWander.peekReach + 0.0001)
                #expect(abs(pair.1.1.x - pair.0.1.x) <= HomeWander.speed / 30 + 1e-9)
            }
        }
    }

    @Test func sheFacesTheWaySheWalksAndOnlyTheLeftwardWalkClipIsMirrored() {
        var w = HomeWander(seed: 7, start: 0)
        var previous = 0.0
        for (_, f) in Self.run(&w, from: 0, to: 20) {
            if f.walking {
                if f.x != previous { #expect(f.facing == (f.x > previous ? .right : .left)) }
                #expect(f.mirrorClip == (f.facing == .left))
            } else {
                #expect(!f.mirrorClip)
            }
            previous = f.x
        }
    }

    @Test func walksRepeatAfterAGapAndGoBothWays() {
        var w = HomeWander(seed: 3, start: 0)
        let frames = Self.run(&w, from: 0, to: 600)
        var starts = 0
        var sides = Set<Bool>()
        for pair in zip(frames, frames.dropFirst()) where pair.0.1.phase == .idle && pair.1.1.phase == .out {
            starts += 1
        }
        for (_, f) in frames where abs(f.x) > 0.5 { sides.insert(f.x > 0) }
        // About 600 / (40 s gap + 10 s walk): between 8 and 20 walks, to both sides.
        #expect((8...20).contains(starts), "walks: \(starts)")
        #expect(sides.count == 2)
    }

    @Test func nightMeansFewerWalks() {
        func count(_ hour: Double) -> Int {
            var w = HomeWander(seed: 11, start: 0)
            let frames = Self.run(&w, from: 0, to: 900) { _ in WanderConditions(hour: hour) }
            return zip(frames, frames.dropFirst()).filter { $0.0.1.phase == .idle && $0.1.1.phase == .out }.count
        }
        #expect(count(2) * 2 < count(14))
    }

    @Test(arguments: ["reduceMotion", "lowPower", "hot", "care"])
    func aHoldingConditionCutsTheWalkAndKeepsHerHome(_ which: String) {
        func held(_ on: Bool) -> WanderConditions {
            var c = WanderConditions()
            switch which {
            case "reduceMotion": c.reduceMotion = on
            case "lowPower": c.lowPower = on
            case "hot": c.hot = on
            default: c.care = on
            }
            return c
        }
        // Held from the start: never a walk.
        var w = HomeWander(seed: 1, start: 0)
        for (_, f) in Self.run(&w, from: 0, to: 120, { _ in held(true) }) {
            #expect(f == .home)
        }
        // Held mid-walk: home at once, and no walk for a full gap after it ends.
        var v = HomeWander(seed: 1, start: 0)
        let before = Self.run(&v, from: 0, to: 30)
        guard let walkAt = before.first(where: { $0.1.walking && abs($0.1.x) > 0.3 })?.0 else {
            Issue.record("no walk"); return
        }
        var v2 = HomeWander(seed: 1, start: 0)
        let frames = Self.run(&v2, from: 0, to: walkAt + 30) { t in held(t >= walkAt && t < walkAt + 5) }
        for (t, f) in frames where t >= walkAt && t < walkAt + 5 { #expect(f == .home) }
        for (t, f) in frames where t >= walkAt + 5 && t < walkAt + 5 + HomeWander.gap.lowerBound - 1 { #expect(!f.walking) }
    }

    @Test func sheStopsWhereSheIsWhileBusyAndCarriesOnAfter() {
        var w = HomeWander(seed: 5, start: 0)
        let probe = Self.run(&w, from: 0, to: 30)
        guard let walkAt = probe.first(where: { $0.1.walking && abs($0.1.x) > 0.2 })?.0 else {
            Issue.record("no walk"); return
        }
        var v = HomeWander(seed: 5, start: 0)
        let frames = Self.run(&v, from: 0, to: walkAt + 30) { t in WanderConditions(busy: t >= walkAt && t < walkAt + 4) }
        let busy = frames.filter { $0.0 >= walkAt && $0.0 < walkAt + 4 }
        let xs = Set(busy.dropFirst().map(\.1.x))
        #expect(xs.count == 1, "she moved while busy")
        #expect(busy.allSatisfy { !$0.1.walking })
        // Afterwards she finishes the walk and is home again.
        #expect(frames.last?.1.x == 0)
        // Busy at home: no walk starts.
        var idle = HomeWander(seed: 5, start: 0)
        for (_, f) in Self.run(&idle, from: 0, to: 60, { _ in WanderConditions(busy: true) }) { #expect(f == .home) }
    }

    @Test func timeGoingBackwardsDoesNotMoveHer() {
        var w = HomeWander(seed: 2, start: 100)
        _ = Self.run(&w, from: 100, to: 108)
        let a = w.frame(at: 108, conditions: WanderConditions())
        let b = w.frame(at: 50, conditions: WanderConditions())
        #expect(a.x == b.x)
    }

    @Test func steppingLiftsTheLegsInTurnAndRestsAtZero() {
        let rest = BodyPose.rest
        #expect(rest.stepping(phase: 0.3, amount: 0) == rest)
        let left = rest.stepping(phase: 0.25)
        let right = rest.stepping(phase: 0.75)
        #expect(left.weight > 0.9 && right.weight < -0.9)
        #expect(left.hipDrop > 0 && right.hipDrop > 0)
        #expect(left.hipX > 0 && right.hipX < 0)
        // Her joints follow the stepping pose: the leg off the ground bends, and the other way half a stride on.
        var frame = AliveDirector.still(.idle)
        frame.body = rest
        let standing = BodyJoints.posed(frame)
        frame.body = left
        let l = BodyJoints.posed(frame)
        frame.body = right
        let r = BodyJoints.posed(frame)
        #expect(l.kneeRight != standing.kneeRight && r.kneeLeft != standing.kneeLeft)
        #expect(l.hipLeft.x > standing.hipLeft.x && r.hipLeft.x < standing.hipLeft.x)
    }

    @Test func theWalkClipLoopsWhileSheWalksAndStopsAfter() {
        var life = BodyLife(seed: 1, start: 0)
        life.clipLengths = [.walk: 2.0, .wave: 1.5]
        life.walking = true
        var seen = 0
        var t = 0.0
        while t < 7 {
            let pose = life.pose(at: t, state: .idle, breath: 0, headX: 0, headRoll: 0, hour: 14)
            if pose.clip?.name == .walk { seen += 1 }
            t += 0.1
        }
        #expect(seen >= 65, "walk clip shown \(seen) of 70 frames")
        life.walking = false
        let after = life.pose(at: t + 0.1, state: .idle, breath: 0, headX: 0, headRoll: 0, hour: 14)
        #expect(after.clip?.name != .walk)
        // Never in care.
        var care = BodyLife(seed: 1, start: 0)
        care.clipLengths = [.walk: 2.0]
        care.walking = true
        let pose = care.pose(at: 1, state: .idle, breath: 0, headX: 0, headRoll: 0, hour: 14, care: true)
        #expect(pose.clip == nil)
    }

    /// Frame budget: once a second at home, 30 a second only while she walks or pauses out on her band; at one frame a
    /// second, the first walk still starts at most a second late and a walk still comes home.
    @Test func homeAsksOnceASecondAndAWalkThirtyTimes() {
        #expect(HomeWander.frameInterval(.home) == 1)
        #expect(HomeWander.frameInterval(WanderFrame(x: 0.3, facing: .right, phase: .out, stepPhase: 0.2)) == 1.0 / 30)
        #expect(HomeWander.frameInterval(WanderFrame(x: 0.8, facing: .right, phase: .pause, stepPhase: 0)) == 1.0 / 30)
        #expect(HomeWander.frameInterval(WanderFrame(x: 0.4, facing: .left, phase: .back, stepPhase: 0.5)) == 1.0 / 30)
        for seed in UInt64(0)..<50 {
            var w = HomeWander(seed: seed, start: 0)
            var t = 0.0
            var frame = w.frame(at: t, conditions: WanderConditions())
            var walkedAt: TimeInterval?
            var home = false
            while t < 40, !home {
                t += HomeWander.frameInterval(frame)
                frame = w.frame(at: t, conditions: WanderConditions())
                if frame.walking, walkedAt == nil { walkedAt = t }
                if walkedAt != nil, frame.phase == .idle { home = frame.x == 0 }
            }
            #expect((walkedAt ?? .infinity) <= HomeWander.firstWalk.upperBound + 1, "seed \(seed): first walk at \(String(describing: walkedAt))")
            #expect(home, "seed \(seed): not home again by \(t)")
        }
    }
}

// Steal sweep #20: she peeks from the screen edge, and her eyes follow a finger. Made-up clocks (R-024).
@Suite("She peeks from the edge; her eyes follow a finger")
struct WanderPeekTests {
    private let calm = WanderConditions(reduceMotion: false, lowPower: false, hot: false, care: false, busy: false, hour: 14)

    /// Two hours of wandering at 10 frames a second.
    private func frames(seed: UInt64, conditions: WanderConditions) -> [WanderFrame] {
        var wander = HomeWander(seed: seed, start: 0)
        return stride(from: 0.0, through: 7200, by: 0.1).map { wander.frame(at: $0, conditions: conditions) }
    }

    @Test func aboutOneWalkInFourIsAPeekAndSheLooksBackInAtThem() {
        var walks = 0, peeks = 0
        for seed: UInt64 in 1...6 {
            let all = frames(seed: seed, conditions: calm)
            var wasIdle = true, peeked = false
            for f in all {
                if f.phase == .out, wasIdle { walks += 1; peeked = false }
                if f.peeking, !peeked {
                    peeks += 1; peeked = true
                    #expect(abs(f.x - (f.x > 0 ? 1 : -1) * HomeWander.peekReach) < 1e-9)
                    let look = f.look
                    #expect(look.map { ($0.x > 0) == (f.x < 0) } == true, "she looks back in, toward home")
                }
                wasIdle = f.phase == .idle
            }
        }
        #expect(walks > 40)
        #expect(peeks > walks / 8 && peeks < walks / 2, "\(peeks) peeks in \(walks) walks")
    }

    @Test func careAndReduceMotionNeverPeek() {
        for held in [WanderConditions(reduceMotion: true, lowPower: false, hot: false, care: false, busy: false, hour: 14),
                     WanderConditions(reduceMotion: false, lowPower: false, hot: false, care: true, busy: false, hour: 14)] {
            #expect(!frames(seed: 3, conditions: held).contains { $0.peeking || $0.x != 0 })
        }
    }

    @Test func sheLooksTheWaySheGoesAndNotAtHome() {
        #expect(WanderFrame.home.look == nil)
        let out = WanderFrame(x: 0.4, facing: .left, phase: .out, stepPhase: 0.2)
        #expect(out.look?.x == -0.7)
        let stop = WanderFrame(x: 0.8, facing: .right, phase: .pause, stepPhase: 0)
        #expect(!stop.peeking && stop.look?.x == 0.7)
    }

    @Test func aFingerBecomesAPointAcrossHer() {
        let centre = FingerLook.point(x: 50, y: 100, width: 100, height: 200)
        #expect(centre?.x == 0 && centre?.y == 0)
        let corner = FingerLook.point(x: -40, y: 400, width: 100, height: 200)
        #expect(corner?.x == -1 && corner?.y == 1)
        #expect(FingerLook.point(x: 1, y: 1, width: 0, height: 10) == nil)
        #expect(FingerLook.point(x: .nan, y: 1, width: 10, height: 10) == nil)
    }
}

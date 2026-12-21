import Foundation
import Testing
@testable import AmikaCore

// Desk life (docs/briefs/desk-life.md): every transition of the engine, with a fixed clock and made-up screens.
// No test reads the real date or hour (R-024).

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
/// A 1440x900 display whose visible frame leaves out a 25-point menu bar and a 70-point Dock.
private let screen = DeskRect(x: 0, y: 70, width: 1440, height: 805)

private func world(_ seconds: TimeInterval, _ change: (inout DeskWorld) -> Void = { _ in }) -> DeskWorld {
    var w = DeskWorld(now: t0.addingTimeInterval(seconds), visibleFrame: screen)
    w.secondsSinceInput = 60
    w.secondsSinceKey = 60
    change(&w)
    return w
}

private func glance(_ id: String, at seconds: TimeInterval, _ source: DeskSource = .mail, names: [String] = ["Sam"]) -> DeskGlance {
    DeskGlance(id: id, source: source, at: t0.addingTimeInterval(seconds), count: 1, names: names)
}

/// Ticks every `step` seconds from `from` to `to`, returning each frame.
private func run(_ life: inout DeskLife, from: TimeInterval, to: TimeInterval, step: TimeInterval = 1,
                 _ change: (inout DeskWorld) -> Void = { _ in }) -> [DeskFrame] {
    var frames: [DeskFrame] = []
    var s = from
    while s <= to {
        frames.append(life.tick(world(s, change)))
        s += step
    }
    return frames
}

@Suite struct DeskLifeTransitionTests {
    @Test func startsIdleAtTheBottomRightAboveTheDock() {
        var life = DeskLife()
        let f = life.tick(world(0))
        #expect(f.state == .idle)
        #expect(f.rect.y == screen.y)
        #expect(f.rect.x + f.rect.width == screen.x + screen.width - DeskLife.edgeMargin)
        #expect(abs(f.rect.height - screen.height / 3) < 0.001)
        #expect(f.visible && f.fps == DeskLife.Fps.still && f.dim == 0 && f.breathRate == 1)
    }

    @Test func wandersRarelyAndCalmly() {
        var life = DeskLife()
        let frames = run(&life, from: 0, to: 1800)
        let starts = zip(frames, frames.dropFirst()).filter { $0.state != .wander && $1.state == .wander }.count
        // Calm: a gap of 6 to 12 minutes, so in 30 minutes 2 to 5 wanders.
        #expect((2...5).contains(starts))
        #expect(frames.prefix(Int(DeskPace.calm.wanderGap.lowerBound)).allSatisfy { $0.state != .wander })
        // Lively wanders more often.
        var lively = DeskLife(settings: { var s = DeskLifeSettings(); s.pace = .lively; return s }())
        let livelyFrames = run(&lively, from: 0, to: 1800)
        let livelyStarts = zip(livelyFrames, livelyFrames.dropFirst()).filter { $0.state != .wander && $1.state == .wander }.count
        #expect(livelyStarts > starts)
    }

    @Test func wanderStaysOnTheBottomFacesTheWayAndPlaysWalkWhenThePackHasIt() {
        var life = DeskLife(seed: 7)
        let frames = run(&life, from: 0, to: 1800) { $0.hasWalkClip = true }
        let walking = frames.filter { $0.state == .wander }
        #expect(!walking.isEmpty)
        for f in walking {
            #expect(f.rect.y == screen.y)
            #expect(f.clip == .walk && f.fps == DeskLife.Fps.moving && f.lean == DeskLife.walkLean)
            #expect(f.bob >= 0 && f.bob <= f.rect.height * DeskLife.bobShare + 0.001)
        }
        // Facing follows the direction of travel.
        for (a, b) in zip(frames, frames.dropFirst()) where a.state == .wander && b.state == .wander && a.rect.x != b.rect.x {
            #expect(b.facing == (b.rect.x < a.rect.x ? .left : .right))
        }
        // Without a walk clip she glides with idle.
        var glide = DeskLife(seed: 7)
        #expect(run(&glide, from: 0, to: 1800).filter { $0.state == .wander }.allSatisfy { $0.clip == .idle })
    }

    @Test func perchesAtAnEdgeAfterSomeWanders() {
        var life = DeskLife(seed: 3)
        let frames = run(&life, from: 0, to: 4 * 3600, step: 2)
        let perches = frames.filter { $0.state == .perch }
        #expect(!perches.isEmpty)
        for f in perches {
            let atLeft = abs(f.rect.x - (screen.x + DeskLife.edgeMargin)) < 0.001
            let atRight = abs(f.rect.x + f.rect.width - (screen.x + screen.width - DeskLife.edgeMargin)) < 0.001
            #expect(atLeft || atRight)
            #expect(f.rect.y == screen.y)
        }
    }

    @Test func looksAtANearbyMovingCursorWithinLimits() {
        var life = DeskLife()
        let rest = life.tick(world(0))
        let head = DeskPoint(x: rest.rect.x + rest.rect.width / 2, y: rest.rect.y + rest.rect.height * 0.85)
        let left = life.tick(world(1) { $0.cursor = DeskPoint(x: head.x - 400, y: head.y + 300); $0.secondsSinceInput = 0.5 })
        #expect(left.state == .look && left.fps == DeskLife.Fps.looking)
        #expect(abs(left.gaze.yaw) <= DeskLife.maxYaw && abs(left.gaze.pitch) <= DeskLife.maxPitch)
        #expect(left.gaze.pitch > 0)
        // A look is never drawn mirrored, so it is in screen terms: a cursor to her left is a negative yaw.
        #expect(!left.mirrored && left.gaze.yaw < 0 && left.gaze.eyeX < 0)
        // Far away, or not moving: she breathes and looks ahead.
        let far = life.tick(world(2) { $0.cursor = DeskPoint(x: 0, y: 870); $0.secondsSinceInput = 0.5 })
        #expect(far.state == .idle && far.gaze == .ahead)
        let stale = life.tick(world(3) { $0.cursor = DeskPoint(x: head.x - 100, y: head.y); $0.secondsSinceInput = 10 })
        #expect(stale.state == .idle)
        // A cursor right on her head or at the corner of the screen: the limits hold.
        for p in [DeskPoint(x: head.x, y: head.y), DeskPoint(x: head.x - 10_000, y: head.y + 10_000)] {
            let f = life.tick(world(4) { $0.cursor = p; $0.secondsSinceInput = 0 })
            #expect(abs(f.gaze.yaw) <= DeskLife.maxYaw && abs(f.gaze.pitch) <= DeskLife.maxPitch)
            #expect(abs(f.gaze.eyeX) <= 1 && abs(f.gaze.eyeY) <= 1)
        }
    }

    @Test func stepsAsideWhenTheCursorLingersOrAWindowIsDraggedOverHer() {
        var life = DeskLife()
        let rest = life.tick(world(0))
        let onHer = DeskPoint(x: rest.rect.x + rest.rect.width * 0.75, y: rest.rect.y + 50)
        let brief = life.tick(world(1) { $0.cursor = onHer; $0.cursorOnHerFor = 2 })
        #expect(brief.state != .stepAside)
        let step = life.tick(world(2) { $0.cursor = onHer; $0.cursorOnHerFor = DeskLife.lingerToStep })
        #expect(step.state == .stepAside)
        let after = run(&life, from: 3, to: 20)
        let end = after.last!
        #expect(end.state == .idle)
        // Away from the cursor (it was on her right side), by her width and more.
        #expect(rest.rect.x - end.rect.x >= rest.rect.width)
        #expect(screen.contains(end.rect))

        var dragged = DeskLife()
        let start = dragged.tick(world(0))
        #expect(dragged.tick(world(1) { $0.windowOverHer = true }).state == .stepAside)
        let moved = run(&dragged, from: 2, to: 20).last!
        #expect(abs(moved.rect.x - start.rect.x) >= start.rect.width)
    }

    @Test func stepsAsideAtOnceWithReduceMotion() {
        var life = DeskLife()
        let rest = life.tick(world(0))
        let f = life.tick(world(1) { $0.windowOverHer = true; $0.reduceMotion = true })
        #expect(f.state == .idle && abs(f.rect.x - rest.rect.x) >= rest.rect.width)
        // And she never wanders with Reduce Motion on.
        #expect(run(&life, from: 2, to: 3600) { $0.reduceMotion = true }.allSatisfy { $0.state != .wander })
    }

    @Test func peeksWithABubbleThatBatchesAndThenGoes() {
        var life = DeskLife()
        _ = life.tick(world(0))
        life.arrive(glance("m1", at: 1))
        #expect(life.tick(world(5)).bubble == nil) // waiting for others to join
        life.arrive(glance("m2", at: 10, .messages))
        let f = life.tick(world(21))
        #expect(f.state == .peek && f.lean == DeskLife.peekLean)
        #expect(f.bubble?.glances.map(\.id) == ["m1", "m2"])
        #expect(life.shown.count == 1)
        // It goes by itself after a while.
        let gone = life.tick(world(21 + DeskLife.bubbleShows))
        #expect(gone.bubble == nil && gone.state != .peek)
        // Three at once fill a bubble without waiting.
        for i in 0..<3 { life.arrive(glance("c\(i)", at: 100, .calendar)) }
        #expect(life.tick(world(100)).bubble?.glances.count == 3)
        life.dismissBubble()
        #expect(life.tick(world(101)).bubble == nil)
    }

    @Test func aNewerCountReplacesTheOneWaitingOrShowing() {
        var life = DeskLife()
        _ = life.tick(world(0))
        life.arrive(glance("mail", at: 1))
        life.arrive(DeskGlance(id: "mail", source: .mail, at: t0.addingTimeInterval(2), count: 3, names: ["Sam", "Ana"]))
        #expect(life.pending.count == 1 && life.pending[0].count == 3)
        let f = life.tick(world(30))
        life.arrive(DeskGlance(id: "mail", source: .mail, at: t0.addingTimeInterval(31), count: 4, names: ["Sam", "Ana"]))
        #expect(f.bubble != nil && life.bubble?.glances.first?.count == 4 && life.pending.isEmpty)
    }

    @Test func sleepsAfterALongStillnessOrAtNightAndWakesOnInput() {
        var life = DeskLife()
        let f = life.tick(world(0) { $0.secondsSinceInput = DeskLife.sleepAfter })
        #expect(f.state == .sleep && f.dim == DeskLife.sleepDim && f.breathRate == DeskLife.sleepBreath)
        #expect(f.fps == DeskLife.Fps.asleep)
        #expect(life.tick(world(1) { $0.secondsSinceInput = 0.2 }).state != .sleep)
        #expect(life.tick(world(2) { $0.night = true }).state == .sleep)
        // "Sleep at night" off: night alone does not put her to sleep.
        life.settings.sleepAtNight = false
        #expect(life.tick(world(3) { $0.night = true }).state != .sleep)
        // Asleep she never wanders and brings nothing; what waits shows once she is awake.
        life.settings.sleepAtNight = true
        life.arrive(glance("m", at: 4))
        #expect(run(&life, from: 4, to: 3000) { $0.night = true }.allSatisfy { $0.state == .sleep && $0.bubble == nil })
        let morning = life.tick(world(3001) { $0.secondsSinceInput = 0 })
        #expect(morning.state == .peek)
    }

    @Test func placedByADragSheStaysAndWaitsAFullGap() {
        var life = DeskLife()
        _ = life.tick(world(0))
        let spot = DeskRect(x: 300, y: 400, width: 100, height: 100)
        life.placed(spot, now: t0.addingTimeInterval(1))
        let f = life.tick(world(2))
        #expect(f.rect.x == 300 && f.rect.y == 400)
        #expect(run(&life, from: 3, to: DeskPace.calm.wanderGap.lowerBound).allSatisfy { $0.state != .wander })
    }
}

@Suite struct DeskLifeRuleTests {
    /// Screens of every shape and place, including a small one, one to the left of the main and one above it.
    private static let screens: [DeskRect] = [
        DeskRect(x: 0, y: 70, width: 1440, height: 805),
        DeskRect(x: -1920, y: 0, width: 1920, height: 1055),
        DeskRect(x: 1440, y: 900, width: 1024, height: 743),
        DeskRect(x: 0, y: 0, width: 300, height: 200),
    ]

    @Test(arguments: screens)
    func neverLeavesTheVisibleFrame(area: DeskRect) {
        for seed in UInt64(1)...6 {
            var life = DeskLife(settings: { var s = DeskLifeSettings(); s.pace = .lively; return s }(), seed: seed)
            var s = 0.0
            var cursorOn = 0.0
            while s < 3 * 3600 {
                var w = DeskWorld(now: t0.addingTimeInterval(s), visibleFrame: area)
                w.secondsSinceKey = 60
                w.secondsSinceInput = Double(Int(s) % 700)
                let r = life.rect ?? area
                w.cursor = DeskPoint(x: r.x + r.width / 2, y: r.y + r.height / 2)
                cursorOn = Int(s) % 300 < 10 ? cursorOn + 1 : 0
                w.cursorOnHerFor = cursorOn
                w.windowOverHer = Int(s) % 977 == 0
                if Int(s) % 1200 == 0 { life.arrive(DeskGlance(id: "g\(s)", source: .mail, at: w.now)) }
                let f = life.tick(w)
                #expect(area.contains(f.rect), "seed \(seed) at \(s): \(f.rect) outside \(area)")
                s += 0.5
            }
        }
    }

    @Test func aWindowLeftOnAScreenThatShrankComesBackInside() {
        var life = DeskLife()
        _ = life.tick(world(0))
        life.placed(DeskRect(x: 1300, y: 700, width: 400, height: 400), now: t0)
        let small = DeskRect(x: 0, y: 0, width: 800, height: 600)
        let f = life.tick(DeskWorld(now: t0.addingTimeInterval(1), visibleFrame: small))
        #expect(small.contains(f.rect))
    }

    @Test func neverMovesWhileTypingOrDragging() {
        for busy in [{ (w: inout DeskWorld) in w.secondsSinceKey = 1 }, { (w: inout DeskWorld) in w.mouseDown = true }] {
            var life = DeskLife(settings: { var s = DeskLifeSettings(); s.pace = .lively; return s }())
            let first = life.tick(world(0, busy))
            let frames = run(&life, from: 1, to: 3600, busy)
            #expect(frames.allSatisfy { $0.rect == first.rect && $0.state != .wander && $0.state != .stepAside })
            // Not even when the cursor rests on her or a window is dragged over her.
            #expect(life.tick(world(3601) { busy(&$0); $0.windowOverHer = true; $0.cursorOnHerFor = 60 }).rect == first.rect)
        }
    }

    @Test func stopsWhereSheIsTheMomentTypingStarts() {
        var life = DeskLife(seed: 11)
        var s = 0.0
        var moving: DeskFrame?
        while moving == nil, s < 3600 {
            let f = life.tick(world(s))
            if f.state == .wander { moving = f }
            s += 1
        }
        let start = try! #require(moving)
        let typed = life.tick(world(s + 0.5) { $0.secondsSinceKey = 0 })
        #expect(typed.state != .wander)
        let later = run(&life, from: s + 1, to: s + 60) { $0.secondsSinceKey = 0.5 }
        #expect(later.allSatisfy { $0.rect == typed.rect })
        #expect(abs(typed.rect.x - start.rect.x) <= DeskPace.calm.speed * 1.5)
        // A pause shorter than wanderAfterKeys does not set her off either.
        let pause = run(&life, from: s + 61, to: s + 60 + DeskLife.wanderAfterKeys - 1) { $0.secondsSinceKey = $0.now.timeIntervalSince(t0) - (s + 60) }
        #expect(pause.allSatisfy { $0.state != .wander })
    }

    @Test func hiddenInFullScreenPresentationsAndScreenSharing() {
        let hides: [(inout DeskWorld) -> Void] = [{ $0.fullScreen = true }, { $0.presenting = true }, { $0.screenSharing = true }]
        for hide in hides {
            var life = DeskLife(settings: { var s = DeskLifeSettings(); s.pace = .lively; return s }())
            let first = life.tick(world(0))
            life.arrive(glance("m", at: 0))
            let frames = run(&life, from: 1, to: 1800, hide)
            #expect(frames.allSatisfy { $0.state == .hidden && !$0.visible && $0.bubble == nil && $0.fps == 0 })
            #expect(frames.allSatisfy { $0.rect == first.rect })
            // Back on the desk afterwards, at the same place.
            #expect(life.tick(world(1801)).visible)
        }
    }

    @Test func saysNothingInACareEpisode() {
        var life = DeskLife()
        _ = life.tick(world(0))
        life.arrive(glance("a", at: 0))
        life.arrive(glance("b", at: 0, .messages))
        let held = run(&life, from: 1, to: 3600) { $0.careHold = true }
        #expect(held.allSatisfy { $0.bubble == nil && $0.state != .peek })
        #expect(life.pending.isEmpty && life.droppedForCare == 2)
        // A bubble already showing goes the moment care starts.
        life.arrive(glance("c", at: 3601))
        life.arrive(glance("d", at: 3601))
        life.arrive(glance("e", at: 3601))
        #expect(life.tick(world(3601)).bubble != nil)
        #expect(life.tick(world(3602) { $0.careHold = true }).bubble == nil)
        // Arrivals during care never show, even after it ends.
        life.arrive(glance("f", at: 3603))
        _ = life.tick(world(3604) { $0.careHold = true })
        #expect(run(&life, from: 3605, to: 3700).allSatisfy { $0.bubble == nil })
    }

    /// A late flag (D-27801), or the Bridge answering `care`: the bubble showing and what waits go at once, before
    /// any frame, and a frame after shows nothing of them.
    @Test func aFlagThatLandsTakesTheBubbleShowingAtOnce() {
        var life = DeskLife()
        _ = life.tick(world(0))
        for id in ["a", "b", "c"] { life.arrive(glance(id, at: 0)) }
        #expect(life.tick(world(1)).bubble?.glances.count == 3)
        life.arrive(glance("d", at: 2, .messages))
        life.careBegan()
        #expect(life.bubble == nil && life.pending.isEmpty && life.droppedForCare == 4)
        let after = life.tick(world(3))
        #expect(after.bubble == nil && after.state != .peek)
        // Nothing waits to come back once the frames go on.
        #expect(run(&life, from: 4, to: 200).allSatisfy { $0.bubble == nil })
    }

    /// Her walk clip (art pack v9) is drawn facing right: mirrored on a walk to the left, never otherwise, and never
    /// her front-facing idle figure.
    @Test func onlyHerWalkClipToTheLeftIsMirrored() {
        var life = DeskLife(seed: 7)
        let frames = run(&life, from: 0, to: 3600) { $0.hasWalkClip = true }
        let walking = frames.filter { $0.clip == .walk }
        #expect(walking.contains { $0.facing == .left } && walking.contains { $0.facing == .right })
        #expect(walking.allSatisfy { $0.mirrored == ($0.facing == .left) })
        #expect(frames.filter { $0.clip != .walk }.allSatisfy { !$0.mirrored })
        #expect(frames.contains { $0.clip != .walk && $0.facing == .left })  // still, facing left: not mirrored
        // A pack with no walk clip moves her front-facing figure: never mirrored.
        var glide = DeskLife(seed: 7)
        #expect(run(&glide, from: 0, to: 3600).allSatisfy { !$0.mirrored && $0.clip == .idle })
    }

    /// Her walk has no mouth to move: the moment she listens, thinks or talks she stops where she is, and no walk
    /// starts while she does.
    @Test func sheStopsWalkingBeforeSheSpeaks() throws {
        var life = DeskLife(seed: 7)
        var t = 0.0
        var walking = life.tick(world(t) { $0.hasWalkClip = true })
        while walking.clip != .walk, t < 3600 {
            t += 1
            walking = life.tick(world(t) { $0.hasWalkClip = true })
        }
        try #require(walking.clip == .walk && walking.state == .wander)
        let stopped = life.tick(world(t + 0.1) { $0.hasWalkClip = true; $0.speaking = true })
        #expect(stopped.clip == .idle && stopped.state != .wander && !stopped.mirrored)
        let held = run(&life, from: t + 1, to: t + 1800) { $0.hasWalkClip = true; $0.speaking = true }
        #expect(held.allSatisfy { $0.clip == .idle && $0.state != .wander })
    }

    @Test func theCareHoldLastsTheEpisodeAndUntilAClearTurn() {
        var hold = DeskCareHold()
        #expect(!hold.holds(at: t0))
        hold.flag(at: t0)
        #expect(hold.holds(at: t0.addingTimeInterval(10)))
        // No turn of theirs since: the window stays (R-2200 ends it at a clear turn), however long.
        #expect(hold.holds(at: t0.addingTimeInterval(3 * 86400)))
        hold.clear(at: t0.addingTimeInterval(600))
        // A clear turn inside the episode's hour: still held until the hour is over.
        #expect(hold.holds(at: t0.addingTimeInterval(3599)))
        #expect(!hold.holds(at: t0.addingTimeInterval(3600)))
        // A clear "turn" stamped before the flag does not end it; a new flag starts again.
        hold.flag(at: t0.addingTimeInterval(4000))
        hold.clear(at: t0.addingTimeInterval(3999))
        #expect(hold.holds(at: t0.addingTimeInterval(9000)))
        hold.forget()
        #expect(!hold.holds(at: t0.addingTimeInterval(9000)))
        // A turn's care notice: a crisis category flags, the medical note alone or none is a clear turn.
        var turns = DeskCareHold()
        turns.turn(.medicalOnly, at: t0)
        #expect(!turns.holds(at: t0))
        turns.turn(CareNotice(categories: [.distress]), at: t0)
        #expect(turns.holds(at: t0.addingTimeInterval(1)))
        turns.turn(nil, at: t0.addingTimeInterval(4000))
        #expect(!turns.holds(at: t0.addingTimeInterval(4001)))
        // Codable, so the hold survives a relaunch.
        hold.flag(at: t0)
        let back = try! JSONDecoder().decode(DeskCareHold.self, from: JSONEncoder().encode(hold))
        #expect(back == hold)
    }

    @Test func theGlanceBudgetHolds() {
        var life = DeskLife()
        _ = life.tick(world(0))
        var bubbles: [Date] = []
        var s = 0.0
        // A new mail every minute for three hours, each bubble clicked away at once.
        while s < 3 * 3600 {
            if Int(s) % 60 == 0 { life.arrive(glance("m\(Int(s))", at: s)) }
            let f = life.tick(world(s))
            if let b = f.bubble { bubbles.append(b.shownAt); life.dismissBubble() }
            s += 1
        }
        for b in bubbles {
            let inHour = bubbles.filter { $0 >= b && $0.timeIntervalSince(b) < 3600 }.count
            #expect(inHour <= DeskLife.glancesPerHour)
        }
        #expect(bubbles.count >= DeskLife.glancesPerHour * 2)
        // Held ones were batched, not lost: later bubbles carry several glances.
        #expect(life.pending.count <= 60)
    }

    @Test func aBubbleWaitsWhileTheyType() {
        var life = DeskLife()
        _ = life.tick(world(0))
        life.arrive(glance("m", at: 0, names: ["Ana"]))
        let typing = run(&life, from: 1, to: 120) { $0.secondsSinceKey = 0.5 }
        #expect(typing.allSatisfy { $0.bubble == nil })
        // Shown once they stop.
        #expect(life.tick(world(121)).bubble?.glances.first?.id == "m")
    }

    @Test func focusAndQuietUntilTomorrowHoldBubblesAndWanders() {
        for quiet in [{ (w: inout DeskWorld) in w.focus = true }, { (w: inout DeskWorld) in w.quietUntilTomorrow = true }] {
            var life = DeskLife(settings: { var s = DeskLifeSettings(); s.pace = .lively; return s }())
            _ = life.tick(world(0))
            life.arrive(glance("m", at: 0, names: ["Ana"]))
            let frames = run(&life, from: 1, to: 1800, quiet)
            #expect(frames.allSatisfy { $0.bubble == nil && $0.state != .wander })
            // Shown once the Focus ends, if it is still fresh.
            #expect(life.tick(world(1801)).bubble?.glances.first?.id == "m")
        }
    }

    @Test func staleGlancesAreDropped() {
        var life = DeskLife()
        _ = life.tick(world(0))
        life.arrive(DeskGlance(id: "standup", source: .calendar, at: t0, expires: t0.addingTimeInterval(600), names: ["Standup"], minutesUntil: 10))
        _ = run(&life, from: 1, to: 700) { $0.focus = true }
        #expect(life.pending.isEmpty)
        #expect(life.tick(world(701)).bubble == nil)
    }

    @Test func noWanderWhenSwitchedOffOrInLowPowerMode() {
        var off = DeskLife(settings: { var s = DeskLifeSettings(); s.wander = false; return s }())
        #expect(run(&off, from: 0, to: 3600).allSatisfy { $0.state != .wander && $0.state != .perch })
        var low = DeskLife(settings: { var s = DeskLifeSettings(); s.pace = .lively; return s }())
        #expect(run(&low, from: 0, to: 3600) { $0.lowPower = true }.allSatisfy { $0.state != .wander })
    }

    @Test func fpsIsHighOnlyWhileMoving() {
        var life = DeskLife(seed: 5)
        for f in run(&life, from: 0, to: 3600) {
            switch f.state {
            case .wander, .stepAside: #expect(f.fps == DeskLife.Fps.moving)
            case .look: #expect(f.fps == DeskLife.Fps.looking)
            case .idle, .perch, .peek: #expect(f.fps == DeskLife.Fps.still)
            case .sleep: #expect(f.fps == DeskLife.Fps.asleep)
            case .hidden: #expect(f.fps == DeskLife.Fps.hidden)
            }
        }
    }

    @Test func deleteAllForgetsEverythingDeskLifeHolds() {
        var life = DeskLife()
        _ = life.tick(world(0))
        for i in 0..<3 { life.arrive(glance("g\(i)", at: 0)) }
        #expect(life.tick(world(1)).bubble != nil)
        life.arrive(glance("later", at: 2))
        life.forgetAll()
        #expect(life.bubble == nil && life.pending.isEmpty && life.shown.isEmpty && life.droppedForCare == 0)
    }

    @Test func theSameSeedRepeatsExactly() {
        var a = DeskLife(seed: 42), b = DeskLife(seed: 42)
        #expect(run(&a, from: 0, to: 3600, step: 5) == run(&b, from: 0, to: 3600, step: 5))
    }

    @Test func sizeIsAThirdOfTheScreenAndFits() {
        let s = DeskLife.size(for: screen)
        #expect(abs(s.height - screen.height / 3) < 0.001 && abs(s.width - max(s.height * DeskLife.aspect, DeskLife.minWidth)) < 0.001)
        let big = DeskLife.size(for: DeskRect(x: 0, y: 0, width: 3000, height: 1600), heightShare: 0.45)
        #expect(abs(big.width - big.height * DeskLife.aspect) < 0.001)
        let tiny = DeskRect(x: 0, y: 0, width: 100, height: 120)
        let t = DeskLife.size(for: tiny)
        #expect(t.width <= 100 && t.height <= 120)
    }
}

/// Her body on the desk: the walk clip loops while desk life says she walks; the cursor draws her eyes with no gesture.
@Suite struct DeskLifeBodyTests {
    private static func frames(walking: (Double) -> Bool, care: Bool = false,
                               lengths: [BodyClipName: TimeInterval] = [.walk: 1.0, .chest: 2.0, .wave: 2.0],
                               cues: [(Double, BodyCue)] = []) -> [(t: Double, frame: AliveFrame)] {
        var director = AliveDirector(seed: 9, start: 0)
        director.clipLengths = lengths
        var out: [(Double, AliveFrame)] = []
        for i in 0..<(10 * 30) {
            let t = Double(i) / 30
            director.walking = walking(t)
            for (at, cue) in cues where abs(at - t) < 1.0 / 60 { director.cue(cue, at: t) }
            out.append((t, director.frame(at: t, state: .idle, conditions: AliveConditions(hour: 15, care: care))))
        }
        return out
    }

    @Test func theWalkClipLoopsWhileSheWalksAndStopsWithHer() {
        let f = Self.frames(walking: { $0 >= 1 && $0 < 6 })
        for (t, frame) in f {
            if t >= 1 && t < 6 {
                #expect(frame.body.clip?.name == .walk, "t \(t)")
                #expect((frame.body.clip?.elapsed ?? -1) >= 0 && (frame.body.clip?.elapsed ?? 9) < 1.0 + 1e-9)
            } else {
                #expect(frame.body.clip?.name != .walk, "t \(t)")
            }
        }
        // It loops: the elapsed time comes back round more than once in five seconds of a one-second clip.
        let walking = f.filter { $0.t >= 1 && $0.t < 6 }.compactMap { $0.frame.body.clip?.elapsed }
        let wraps = zip(walking, walking.dropFirst()).filter { $1 < $0 }.count
        #expect(wraps >= 4)
    }

    @Test func noWalkClipNoWalkInACareTurnAndNoCueWhileWalking() {
        #expect(Self.frames(walking: { _ in true }, lengths: [.wave: 2]).allSatisfy { $0.frame.body.clip?.name != .walk })
        #expect(Self.frames(walking: { _ in true }, care: true).allSatisfy { $0.frame.body.clip == nil })
        let cued = Self.frames(walking: { _ in true }, cues: [(2, .greeting)])
        #expect(cued.allSatisfy { $0.frame.body.clip?.name == .walk })
    }

    @Test func theCursorDrawsHerEyesWithNoGesture() {
        var director = AliveDirector(seed: 9, start: 0)
        director.clipLengths = [.chest: 2, .wave: 2]
        var looked: AliveFrame?
        for i in 0..<(4 * 30) {
            let t = Double(i) / 30
            if i == 30 { director.look(x: 0.8, y: -0.5, at: t) }
            let f = director.frame(at: t, state: .idle, conditions: AliveConditions(hour: 15))
            #expect(f.body.clip == nil, "a look plays no gesture")
            if i == 40 { looked = f }
        }
        let f = try! #require(looked)
        #expect(f.gazeX > 0.5 && f.gazeY < -0.3)
    }
}

@Suite struct DeskChecksTests {
    @Test func mailMessagesAndUpdatesAreOffUntilTurnedOn() {
        let desk = DeskLifeSettings()
        let shared = AmikaSettings()
        for source in [DeskSource.mail, .messages, .updates] {
            #expect(!DeskChecks.isOn(source, desk: desk, shared: shared))
            #expect(!DeskChecks.followsExisting(source) && DeskChecks.note(source) == nil)
            var on = desk
            on.checks.insert(source)
            #expect(DeskChecks.isOn(source, desk: on, shared: shared))
        }
        #expect(!desk.showPreviews)
    }

    @Test func calendarAndRemindersFollowTheExistingSwitches() {
        var shared = AmikaSettings()
        shared.calendarContext = false
        #expect(!DeskChecks.isOn(.calendar, desk: DeskLifeSettings(), shared: shared))
        shared.calendarContext = true
        #expect(DeskChecks.isOn(.calendar, desk: DeskLifeSettings(), shared: shared))
        // Desk life's own set does not turn them on or off.
        var desk = DeskLifeSettings()
        desk.checks = [.calendar]
        shared.calendarContext = false
        #expect(!DeskChecks.isOn(.calendar, desk: desk, shared: shared))
        #expect(DeskChecks.isOn(.reminders, desk: DeskLifeSettings(), shared: shared))
        #expect(DeskChecks.note(.calendar) != nil && DeskChecks.note(.reminders) != nil)
    }

    @Test func settingsRoundTrip() throws {
        var s = DeskLifeSettings()
        s.pace = .lively
        s.checks = [.mail, .updates]
        s.showPreviews = true
        #expect(try JSONDecoder().decode(DeskLifeSettings.self, from: JSONEncoder().encode(s)) == s)
    }
}

@Suite("Desk life energy: her body draws no faster than the desk's rate")
struct DeskFrameCapTests {
    @Test func capsPausesAndLeavesTalkingAlone() {
        // 60 a second asked: capped to the frame's rate.
        #expect(DeskFrameCap.interval(1.0 / 60, fps: DeskLife.Fps.moving) == 1.0 / 30)
        #expect(DeskFrameCap.interval(1.0 / 60, fps: DeskLife.Fps.still) == 1.0 / 10)
        #expect(DeskFrameCap.interval(1.0 / 60, fps: DeskLife.Fps.asleep) == 1.0 / 5)
        // Already slower than the cap: kept.
        #expect(DeskFrameCap.interval(0.5, fps: DeskLife.Fps.moving) == 0.5)
        // Hidden or covered: paused.
        #expect(DeskFrameCap.interval(1.0 / 60, fps: 0) == nil)
        // Paused already: stays paused. No cap (she talks): her own rate.
        #expect(DeskFrameCap.interval(nil, fps: DeskLife.Fps.moving) == nil)
        #expect(DeskFrameCap.interval(1.0 / 60, fps: nil) == 1.0 / 60)
    }
}

@Suite("Desk life: the CPU measurement's wander gap")
struct DeskWanderGapOverrideTests {
    @Test func aShortGapKeepsHerWanderingWithinTheScreen() {
        var life = DeskLife()
        life.wanderGapOverride = 2...2
        let frames = run(&life, from: 0, to: 60, step: 1.0 / 30)
        let walks = zip(frames, frames.dropFirst()).filter { $0.0.state != .wander && $0.1.state == .wander }.count
        #expect(walks >= 3)
        #expect(frames.allSatisfy { screen.contains($0.rect) })
    }
}

import Foundation

// She wanders the app (docs/briefs/alive-phone.md, step 1; D-27810 being visibly alive). Home on the iPhone is her
// space: she idles where she stands (BodyLife breathes, blinks, glances, shifts her weight, stretches, grows sleepy
// late), and every so often she walks to one side of her band, stops and looks around, and walks back. The chat stays
// readable: she walks in her own band, behind or beside the words, never over the person's text (HomeStage).
//
// Ideas, not code (R-017): desk-life's wander on the Mac (DeskLife: walk, settle, come back; stop before she speaks;
// mirror only the walk clip). Pure and seeded: the view passes the time and the conditions each frame, and reads
// where she is, which way she faces and whether her legs step.
//
// Rules, each tested in HomeWanderTests:
// - The first walk starts within `firstWalk` of her appearing, so the person sees her move soon after opening.
// - A walk goes out to one side and back home; between walks she idles for `gap` (longer late at night).
// - Reduce Motion, Low Power, a hot phone and a care episode cut the walk: she is home at once, with no walk, until
//   the condition ends (R-2200: nothing but calm breathing in care). Reduce Motion keeps her smaller idle moves.
// - While she listens, thinks or talks she stops where she is and starts no walk (her walk clip has no mouth).

/// Which way she faces on her walk. Her front-facing figure is never mirrored; only the pack's walk clip is.
public enum WanderFacing: String, Sendable, Equatable {
    case left, right
}

public enum WanderPhase: String, Sendable, Equatable {
    /// At home, idling.
    case idle
    /// Walking out toward one side.
    case out
    /// Stopped at the far point, looking around.
    case pause
    /// Walking back home.
    case back
}

/// What the view reads each frame.
public struct WanderFrame: Sendable, Equatable {
    /// Where she stands, -1...1 of her band's half width (0: home, at the middle); past 1 on a peek (HomeWander.peekReach).
    public var x: Double
    public var facing: WanderFacing
    public var phase: WanderPhase
    /// Her legs step (walking out or back).
    public var walking: Bool { phase == .out || phase == .back }
    /// The step cycle, 0..<1, while walking (the drawn body's stride); 0 otherwise.
    public var stepPhase: Double
    /// The pack's walk clip is drawn mirrored (it faces right; she walks left).
    public var mirrorClip: Bool { walking && facing == .left }

    public static let home = WanderFrame(x: 0, facing: .right, phase: .idle, stepPhase: 0)

    /// She has slipped past the band's edge and stopped there, part hidden (steal sweep #20: she peeks from the edge).
    public var peeking: Bool { phase == .pause && abs(x) > 1 }

    /// Where her eyes go on the walk, each -1...1 (AliveDirector.look): the way she goes; out to the side when she
    /// stops; on a peek back in toward them, from the edge. nil at home (her own idle glances).
    public var look: (x: Double, y: Double)? {
        switch phase {
        case .idle: return nil
        case .out, .back: return (facing == .right ? 0.7 : -0.7, 0.05)
        case .pause: return peeking ? (x > 0 ? -0.8 : 0.8, 0) : (facing == .right ? 0.7 : -0.7, -0.15)
        }
    }
}

/// Her eyes follow a finger moved on her (steal sweep #20, idea only: its source is AGPL, R-017). A point in her view
/// becomes -1...1 across it (x right, y down), for AliveDirector.look, which keeps it within the head's turn limit.
public enum FingerLook {
    public static func point(x: Double, y: Double, width: Double, height: Double) -> (x: Double, y: Double)? {
        guard width > 0, height > 0, x.isFinite, y.isFinite else { return nil }
        func unit(_ v: Double, _ size: Double) -> Double { min(1, max(-1, v / size * 2 - 1)) }
        return (unit(x, width), unit(y, height))
    }
}

/// The conditions the wander reads each frame.
public struct WanderConditions: Sendable, Equatable {
    public var reduceMotion: Bool
    public var lowPower: Bool
    /// ProcessInfo.thermalState is serious or critical.
    public var hot: Bool
    /// A care episode (AliveConditions.care).
    public var care: Bool
    /// She is listening, thinking or talking.
    public var busy: Bool
    /// The local hour, 0...24 (nil: no time of day).
    public var hour: Double?

    public init(reduceMotion: Bool = false, lowPower: Bool = false, hot: Bool = false, care: Bool = false,
                busy: Bool = false, hour: Double? = nil) {
        (self.reduceMotion, self.lowPower, self.hot, self.care, self.busy, self.hour) =
            (reduceMotion, lowPower, hot, care, busy, hour)
    }

    /// No walking at all: she stays home.
    public var holdsHome: Bool { reduceMotion || lowPower || hot || care }

    /// Late at night (23:00 to 06:00) she is sleepy and wanders less.
    public var night: Bool {
        guard let hour else { return false }
        return hour >= 23 || hour < 6
    }
}

public struct HomeWander: Sendable, Equatable {
    /// The first walk starts this long after she appears.
    public static let firstWalk: ClosedRange<TimeInterval> = 3...6
    /// Idle between walks (by day; three times as long at night).
    public static let gap: ClosedRange<TimeInterval> = 25...55
    public static let nightGapFactor = 3.0
    /// How far out a walk goes, of the band's half width.
    public static let reach: ClosedRange<Double> = 0.6...1.0
    /// Walking speed, band half widths a second (about 3 s to the edge).
    public static let speed = 0.33
    /// How long she stops at the far point.
    public static let pauseLength: ClosedRange<TimeInterval> = 1.5...3
    /// Steps a second (a full cycle is two steps).
    public static let cyclesPerSecond = 0.9
    /// One walk in `peekOneIn` is a peek (steal sweep #20): she slips past the band's edge to `peekReach` (part of her
    /// off the screen), stops there looking back in at them, and comes home. Drawn from its own random stream, so the
    /// plain walks' draws are unchanged. Never in care, Reduce Motion, Low Power or heat (they hold her home).
    public static let peekOneIn = 4
    public static let peekReach = 1.35

    private var random: AliveRandom
    private var peekRandom: AliveRandom
    private var phase: WanderPhase = .idle
    private var x = 0.0
    private var target = 0.0
    private var facing: WanderFacing = .right
    /// When the next walk starts (idle), or the pause ends (pause).
    private var nextAt: TimeInterval
    private var last: TimeInterval
    private var stepPhase = 0.0
    /// The side of the last walk: the next goes the other way more often than not.
    private var lastSide = 1.0
    /// A long press called her home (callHome): she finishes the walk back even while busy (it starts a talk).
    private var called = false

    /// How often the view asks where she is (frame budget, alive-phone step 6): 30 a second while she is out on a
    /// walk, once a second while she is home (between walks, or held home by Reduce Motion, Low Power, heat or care),
    /// where nothing of the wander moves. A walk starts at most a second late; a long press is answered by her face.
    public static func frameInterval(_ frame: WanderFrame) -> TimeInterval {
        frame.phase == .idle ? 1 : 1.0 / 30
    }

    public init(seed: UInt64, start: TimeInterval) {
        random = AliveRandom(seed: seed)
        peekRandom = AliveRandom(seed: seed ^ 0x9EE6)
        last = start
        nextAt = start + random.uniform(Self.firstWalk)
    }

    /// Where she is at `t` (seconds, any monotonic clock). Time running backwards is treated as no time passing.
    public mutating func frame(at t: TimeInterval, conditions: WanderConditions) -> WanderFrame {
        let dt = max(0, min(t - last, 0.5))
        last = max(last, t)
        if conditions.holdsHome {
            // Home at once, with no walk; the next walk waits a full gap after the condition ends.
            phase = .idle
            x = 0
            stepPhase = 0
            called = false
            nextAt = max(nextAt, t + gap(conditions))
            return current
        }
        switch phase {
        case .idle:
            if conditions.busy { nextAt = max(nextAt, t + 2) }
            if t >= nextAt { startWalk() }
        case .out, .back:
            if conditions.busy && !called { break }
            let dir: Double = target > x ? 1 : -1
            let step = Self.speed * dt
            if abs(target - x) <= step {
                x = target
                if phase == .out {
                    phase = .pause
                    nextAt = t + random.uniform(Self.pauseLength)
                } else {
                    x = 0
                    phase = .idle
                    stepPhase = 0
                    called = false
                    nextAt = t + gap(conditions)
                }
            } else {
                x += dir * step
                facing = dir > 0 ? .right : .left
                stepPhase = (stepPhase + dt * Self.cyclesPerSecond).truncatingRemainder(dividingBy: 1)
            }
        case .pause:
            if !conditions.busy, t >= nextAt {
                phase = .back
                target = 0
                facing = x > 0 ? .left : .right
            }
        }
        if conditions.busy && !called { return WanderFrame(x: x, facing: facing, phase: phase == .idle ? .idle : .pause, stepPhase: 0) }
        return current
    }

    /// A long press on her (TouchReply): she walks home if she is out, even while busy (the press starts a talk),
    /// and starts no new walk for `stay` seconds.
    public mutating func callHome(at t: TimeInterval, stay: TimeInterval = 8) {
        switch phase {
        case .out, .pause:
            phase = .back
            target = 0
            facing = x > 0 ? .left : .right
            called = true
        case .back:
            called = true
        case .idle:
            break
        }
        nextAt = max(nextAt, t + stay)
    }

    private var current: WanderFrame {
        WanderFrame(x: x, facing: facing, phase: phase, stepPhase: phase == .out || phase == .back ? stepPhase : 0)
    }

    private mutating func gap(_ conditions: WanderConditions) -> TimeInterval {
        random.uniform(Self.gap) * (conditions.night ? Self.nightGapFactor : 1)
    }

    private mutating func startWalk() {
        // Two walks in three go the other way from the last one.
        let side = random.unit() < 2.0 / 3 ? -lastSide : lastSide
        lastSide = side
        target = side * random.uniform(Self.reach)
        if peekRandom.unit() < 1 / Double(Self.peekOneIn) { target = side * Self.peekReach }
        facing = side > 0 ? .right : .left
        phase = .out
    }
}

extension BodyPose {
    /// The drawn body stepping in place as she walks (no walk clip in the pack): the legs lift in turn, the hips sway
    /// toward the standing leg, the arms and skirt swing a little. `phase` is the step cycle, 0..<1; `amount` 0...1.
    public func stepping(phase: Double, amount: Double = 1) -> BodyPose {
        guard amount > 0 else { return self }
        var pose = self
        let a = 2 * Double.pi * phase
        let s = sin(a)
        // Weight on the leg that is down: the other one lifts (its hip drops, so its knee bends).
        pose.weight = max(-1, min(1, s)) * amount
        pose.hipDrop = max(pose.hipDrop, BodyLife.hipDropMax * abs(s) * amount)
        pose.hipX += 2.5 * s * amount
        pose.torsoRoll += -1.2 * s * amount
        pose.skirtSwing += 4 * s * amount
        pose.sleeveSwingLeft += 6 * s * amount
        pose.sleeveSwingRight += -6 * s * amount
        pose.hairSwing += 3 * cos(a) * amount
        pose.fidget = nil
        return pose
    }
}

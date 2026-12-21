import Foundation

// A buddy's idle life beyond its breath, bob and blink (docs/briefs/buddies.md step 3, the lead's 2026-12-20 note:
// the idea from an MIT-licensed desk pet, not its code). A pool of short "beats" made from transforms and the mood
// pictures: a look left or right, a hop, a wiggle, a yawn, a stretch, a happy bounce, a slow blink, a double blink, a
// tilt, a nod, a snuggle. A planner picks one now and then, by weight: never the same beat twice running, never a beat
// again before its cooldown, and the time of day shifts the weights (yawns and slow blinks at night, hops by day).
// "Idle animation: Full / Gentle / Still" sets how often (and the player's frame rate) to save battery; the Watch
// defaults to Gentle. Beats never play in care, beside the crisis card, while she speaks, or as a still.
// Every function takes its clock (R-024).

/// How lively a buddy is when nothing is happening (Settings > Her look > Idle animation).
public enum BuddyIdle: String, CaseIterable, Sendable, Codable {
    /// Beats every 5-10 s, drawn at 30 frames a second (the iPhone's and the Mac's default).
    case full
    /// Beats every 12-24 s at 12 frames a second (the Watch's default: its battery is small).
    case gentle
    /// No idle motion at all: the mood's still picture. Her mouth still moves with her voice.
    case still

    /// The stored and synced value: "" means each device's own default.
    public init(stored: String, watch: Bool) {
        self = BuddyIdle(rawValue: stored) ?? (watch ? .gentle : .full)
    }

    /// What the stored value is for an explicit choice.
    public var stored: String { rawValue }

    public var title: String {
        switch self {
        case .full: "Full"
        case .gentle: "Gentle"
        case .still: "Still"
        }
    }

    /// The player's timeline rate; 0 stops it while she is silent.
    public var framesPerSecond: Double {
        switch self {
        case .full: 30
        case .gentle: 12
        case .still: 0
        }
    }

    /// The pause after one beat ends and before the next starts, seconds. nil: no beats.
    public var gap: ClosedRange<TimeInterval>? {
        switch self {
        case .full: 5...10
        case .gentle: 12...24
        case .still: nil
        }
    }

    /// The setting's footer.
    public static let footer = "How much your buddy moves on its own. Gentle and Still save battery; the Watch starts on Gentle."
    public static let settingTitle = "Idle animation"
}

/// One idle beat.
public enum BuddyBeat: String, CaseIterable, Sendable {
    case lookLeft, lookRight, hop, doubleHop, wiggle, yawn, stretch, happyBounce, slowBlink, doubleBlink
    case tiltLeft, tiltRight, nod, snuggle

    /// How long it plays, seconds.
    public var length: TimeInterval {
        switch self {
        case .lookLeft, .lookRight: 1.4
        case .hop: 0.7
        case .doubleHop: 1.1
        case .wiggle, .nod: 0.9
        case .yawn: 2.0
        case .stretch, .tiltLeft, .tiltRight: 1.6
        case .happyBounce: 1.2
        case .slowBlink: 1.0
        case .doubleBlink: 0.6
        case .snuggle: 1.4
        }
    }

    /// The least time from one start of this beat to the next, seconds.
    public var cooldown: TimeInterval {
        switch self {
        case .yawn: 90
        case .stretch, .happyBounce, .doubleHop, .wiggle: 40
        case .hop, .snuggle, .tiltLeft, .tiltRight: 25
        case .lookLeft, .lookRight, .nod, .doubleBlink, .slowBlink: 15
        }
    }

    /// A big, playful beat: rare at night and when sleepy, none while she listens.
    var lively: Bool { [.hop, .doubleHop, .wiggle, .happyBounce].contains(self) }

    /// How likely it is now, against the others (0: not at all).
    public func weight(mood: BuddyMood, night: Bool) -> Double {
        var w: Double = switch self {
        case .lookLeft, .lookRight: 3
        case .slowBlink, .doubleBlink, .tiltLeft, .tiltRight, .nod: 2
        case .hop, .wiggle, .snuggle, .stretch: 1.5
        case .doubleHop, .happyBounce: 1
        case .yawn: 0.5
        }
        let sleepy = night || mood == .sleepy
        if sleepy {
            if lively { w *= 0.15 }
            if self == .yawn { w *= 6 }
            if self == .slowBlink || self == .snuggle { w *= 3 }
            if self == .stretch { w *= 2 }
        }
        switch mood {
        case .happy, .excited:
            if self == .happyBounce { w *= 3 }
            if self == .hop || self == .doubleHop { w *= 2 }
            if self == .yawn { w = 0 }
        case .listening:
            if lively || self == .yawn { w = 0 }
            if self == .tiltLeft || self == .tiltRight || self == .nod { w *= 2 }
        case .thinking:
            if lively || self == .yawn { w *= 0.2 }
            if self == .tiltLeft || self == .tiltRight || self == .lookLeft || self == .lookRight { w *= 2 }
        case .caring:
            w = 0  // care has no beats (BuddyMotion holds it still); this holds even for a caller that asks
        case .neutral, .sleepy, .blink, .talk:
            break
        }
        return w
    }

    /// Its pose `progress` of the way through (0...1). Starts and ends at rest, so it joins the idle motion seamlessly.
    public func pose(_ progress: Double) -> BuddyBeatPose {
        let p = min(1, max(0, progress))
        let e = sin(.pi * p)  // 0 → 1 → 0
        var pose = BuddyBeatPose()
        switch self {
        case .lookLeft, .lookRight:
            let side = self == .lookLeft ? -1.0 : 1.0
            let hold = min(1, e * 1.6)  // turns, holds a moment, turns back
            pose.offsetX = side * 0.035 * hold
            pose.rotation = side * 4 * hold
        case .hop:
            pose = Self.hop(p, height: 0.12)
        case .doubleHop:
            pose = p < 0.5 ? Self.hop(p * 2, height: 0.08) : Self.hop(p * 2 - 1, height: 0.08)
        case .wiggle:
            pose.rotation = 6 * sin(6 * .pi * p) * e
        case .yawn:
            pose.scaleY = 1 + 0.06 * e
            pose.scaleX = 1 - 0.03 * e
            if p > 0.25 && p < 0.75 { pose.picture = .talk }  // her mouth wide open: the talk picture
        case .stretch:
            pose.scaleY = 1 + 0.08 * e
            pose.scaleX = 1 - 0.05 * e
        case .happyBounce:
            pose.offsetY = -0.05 * abs(sin(3 * .pi * p))
            if p > 0.1 && p < 0.9 { pose.picture = .happy }
        case .slowBlink:
            if p > 0.35 && p < 0.75 { pose.picture = .blink }
        case .doubleBlink:
            if (p > 0.1 && p < 0.3) || (p > 0.55 && p < 0.75) { pose.picture = .blink }
        case .tiltLeft, .tiltRight:
            pose.rotation = (self == .tiltLeft ? -7 : 7) * min(1, e * 1.5)
        case .nod:
            pose.offsetY = 0.025 * max(0, sin(4 * .pi * p))
            pose.scaleY = 1 - 0.02 * max(0, sin(4 * .pi * p))
        case .snuggle:
            pose.scaleY = 1 - 0.05 * e
            pose.scaleX = 1 + 0.04 * e
            if p > 0.3 && p < 0.7 { pose.picture = .blink }  // eyes closed, content
        }
        return pose
    }

    /// One hop: a squash to push off, up, a squash on landing.
    static func hop(_ p: Double, height: Double) -> BuddyBeatPose {
        var pose = BuddyBeatPose()
        switch p {
        case ..<0.2:
            let s = sin(.pi * p / 0.2)
            pose.scaleY = 1 - 0.07 * s
            pose.scaleX = 1 + 0.05 * s
        case ..<0.8:
            let q = (p - 0.2) / 0.6
            pose.offsetY = -height * sin(.pi * q)
            pose.scaleY = 1 + 0.04 * sin(.pi * q)
            pose.scaleX = 1 - 0.03 * sin(.pi * q)
        default:
            let s = sin(.pi * (p - 0.8) / 0.2)
            pose.scaleY = 1 - 0.06 * s
            pose.scaleX = 1 + 0.04 * s
        }
        return pose
    }
}

/// A beat's pose at one instant: added to (offsets, rotation) or multiplied into (scales) the idle frame.
public struct BuddyBeatPose: Sendable, Equatable {
    /// Sideways, in fractions of the buddy's size; positive is right.
    public var offsetX = 0.0
    /// Up and down, in fractions of the buddy's size; negative is up.
    public var offsetY = 0.0
    /// Degrees, clockwise on screen, about the bottom centre.
    public var rotation = 0.0
    public var scaleX = 1.0
    public var scaleY = 1.0
    /// A picture in place of the mood's (a blink, the talk picture for a yawn, happy for a bounce).
    public var picture: BuddyMood?

    public init() {}
}

/// The beat playing now and how far through it is.
public struct BuddyBeatNow: Sendable, Equatable {
    public var beat: BuddyBeat
    public var progress: Double
}

/// Picks the beats. A value: the player keeps one per face and asks it at each frame with the frame's time.
public struct BuddyBeatPlanner: Sendable {
    /// Night for the weights, local hours (as BuddyMoods: 22:00 to 06:00).
    public static let nightStarts = BuddyMoods.nightStarts
    public static let nightEnds = BuddyMoods.nightEnds
    /// After a pause this long (the app in the background, the screen off), no backlog: the next beat waits a gap.
    public static let resumeAfter: TimeInterval = 30

    private var rng: UInt64
    private var current: (beat: BuddyBeat, start: TimeInterval)?
    private var nextAt: TimeInterval?
    private var lastAsked: TimeInterval?
    /// When each beat last started.
    public private(set) var started: [BuddyBeat: TimeInterval] = [:]
    public private(set) var last: BuddyBeat?

    public init(seed: UInt64) {
        rng = seed ^ 0xD1B5_4A32_D192_ED03
    }

    /// The beat at `t`, if one is playing. `calm` (care, a still condition, her voice) plays none and ends one under way.
    public mutating func beat(at t: TimeInterval, mood: BuddyMood, hour: Double?, idle: BuddyIdle,
                              calm: Bool = false) -> BuddyBeatNow? {
        guard t.isFinite else { return nil }
        defer { lastAsked = t }
        guard let gap = idle.gap, !calm else {
            current = nil
            nextAt = nil
            return nil
        }
        // A clock that went back, or a long pause: start afresh without a backlog.
        if let lastAsked, t < lastAsked || t - lastAsked > Self.resumeAfter {
            current = nil
            nextAt = nil
        }
        if let current {
            let progress = (t - current.start) / current.beat.length
            if progress < 1 { return BuddyBeatNow(beat: current.beat, progress: max(0, progress)) }
            self.current = nil
            nextAt = t + draw(gap)
        }
        guard let next = nextAt else {
            nextAt = t + draw(gap)
            return nil
        }
        guard t >= next else { return nil }
        let night = hour.map { $0 >= Self.nightStarts || $0 < Self.nightEnds } ?? false
        guard let beat = choose(at: t, mood: mood, night: night) else {
            nextAt = t + draw(gap)
            return nil
        }
        current = (beat, t)
        started[beat] = t
        last = beat
        return BuddyBeatNow(beat: beat, progress: 0)
    }

    /// The beats that may start at `t`: weighted above zero, cooled down, and not the one just played.
    public func eligible(at t: TimeInterval, mood: BuddyMood, night: Bool) -> [BuddyBeat] {
        BuddyBeat.allCases.filter { beat in
            beat != last && beat.weight(mood: mood, night: night) > 0
                && (started[beat].map { t - $0 >= beat.cooldown } ?? true)
        }
    }

    private mutating func choose(at t: TimeInterval, mood: BuddyMood, night: Bool) -> BuddyBeat? {
        let pool = eligible(at: t, mood: mood, night: night)
        let total = pool.reduce(0) { $0 + $1.weight(mood: mood, night: night) }
        guard total > 0 else { return nil }
        var pick = unit() * total
        for beat in pool {
            pick -= beat.weight(mood: mood, night: night)
            if pick < 0 { return beat }
        }
        return pool.last
    }

    private mutating func draw(_ range: ClosedRange<TimeInterval>) -> TimeInterval {
        range.lowerBound + unit() * (range.upperBound - range.lowerBound)
    }

    /// 0..<1 from a SplitMix64 step (UInt64 throughout: the Watch's Int is 32 bits).
    private mutating func unit() -> Double {
        let golden: UInt64 = 0x9E37_79B9_7F4A_7C15
        let mixA: UInt64 = 0xBF58_476D_1CE4_E5B9
        let mixB: UInt64 = 0x94D0_49BB_1331_11EB
        let unitBits: UInt64 = 1 << 53
        rng = rng &+ golden
        var z = rng
        z = (z ^ (z >> 30)) &* mixA
        z = (z ^ (z >> 27)) &* mixB
        z ^= z >> 31
        return Double(z >> 11) / Double(unitBits)
    }
}

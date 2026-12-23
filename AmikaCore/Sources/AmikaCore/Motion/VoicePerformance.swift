import Foundation

// Her body and face follow what she is saying (docs/briefs/voice-motion.md step 4; MOTION_SPEC rules 3 and 4), with no
// model: a line's phrases and stressed syllables (from Kokoro's own phoneme timings) and, when its audio was measured,
// how her voice moves over it (VoiceProsody) are turned once, when the line is set, into tracks the frames read:
//
//   - accents: the stresses that stand out, by the voice's loudness and pitch there, else by the vowel's length and
//     its place in the phrase;
//   - hands: strokes on some accents, each one of eight shapes (ArmShape) picked by what the sentence does and the word it
//     falls on, never the same shape twice running; between strokes close together the hands stay up, after a phrase they
//     rest;
//   - head and body: a small dip on every stress, a new way of holding herself each phrase;
//   - brows: raised on accents and held up through the end of a question; cheeks: a trace of a smile in lively phrases;
//   - breath and blinks: in at the pauses, a blink at some of them.
//
// Everything is drawn from the director's seeded stream, which moves on with every line, so the same words said twice
// do not look the same twice. The angles and rates are ours, tuned on the test rig.

/// One phrase of a line: words between two pauses or punctuation marks.
public struct SpeechPhrase: Sendable, Equatable {
    /// Its first and last sound.
    public var start: TimeInterval
    public var end: TimeInterval
    /// It ends in a question mark.
    public var asks: Bool

    public init(start: TimeInterval, end: TimeInterval, asks: Bool = false) {
        self.start = start
        self.end = end
        self.asks = asks
    }
}

struct VoicePerformance: Sendable, Equatable {
    /// Two strokes come at least this far apart.
    static let strokeGap: TimeInterval = 0.95
    /// Two accents come at least this far apart.
    static let accentGap: TimeInterval = 0.7
    /// A hand takes this long from rest to its stroke, and from one stroke to the next at least `quickRise`; more when it
    /// has far to go, so that no joint ever turns faster than `turning` degrees a second.
    static let rise: ClosedRange<Double> = 0.5...0.75
    static let quickRise: TimeInterval = 0.44
    static let turning = 220.0
    /// She puts a hand to her chest, points to the person or shrugs at most this often, seconds, and not on every word
    /// that would suit it.
    static let markedGap: TimeInterval = 8
    static let cueChance = 0.65
    /// Strokes further apart than this let the hands go down between them.
    static let together: TimeInterval = 2.0
    /// The hands' way back to rest.
    static let retract: ClosedRange<Double> = 0.7...1.1
    /// The dip of her head on a stress, up and back.
    static let dipRise: TimeInterval = 0.2
    static let dipFall: TimeInterval = 0.32
    /// Thinned dips (`thinDips`): the least time between two, how many phrases have none, how many a second, small one.
    static let dipGap: TimeInterval = 0.8
    /// The least time a dip takes for each degree it goes down.
    static let dipPace: TimeInterval = 0.13
    static let barePhrase = 0.3
    static let smallDip = 0.35
    /// The most a raised brow adds to `surprised`, and a lifted cheek to `happy`: VRM has no brow or cheek of its own.
    static let browShare = 0.2
    static let cheekShare = 0.16

    struct Accent: Sendable, Equatable {
        var time: TimeInterval
        /// 0.3 (the line's weakest stress) ... 1 (its strongest).
        var strength: Double
    }

    /// Both hands open; one held out; a count; her hand on her chest; an open hand to the person; a shrug; a sweep aside;
    /// a hand just turning over.
    enum Kind: Int, Sendable, CaseIterable {
        case open, offer, count, herself, you, shrug, aside, small

        /// The shape, and where the hand is on its way there (it comes in from above, or out from her).
        var shapes: (at: ArmShape, before: ArmShape) {
            switch self {
            case .open: (.open, .openBefore)
            case .offer: (.offer, .offerBefore)
            case .count: (.count, .countBefore)
            case .herself: (.herself, .herselfBefore)
            case .you: (.you, .youBefore)
            case .shrug: (.shrug, .shrugBefore)
            case .aside: (.aside, .asideBefore)
            case .small: (.small, .smallBefore)
            }
        }

        var twoHanded: Bool { self == .open || self == .shrug }
        /// These say something by themselves: they come seldom.
        var marked: Bool { self == .herself || self == .you || self == .shrug || self == .aside }
    }

    /// Which hand: her right, her left, or both (the second a little later and smaller).
    enum Side: Int, Sendable, CaseIterable { case right, left, both }

    struct Stroke: Sendable, Equatable {
        /// Its far point, on a stressed syllable.
        var time: TimeInterval
        var kind: Kind
        var side: Side
        var size: Double
    }

    /// A pose reached at a time; between two, eased at both ends.
    struct Key: Sendable, Equatable {
        var at: TimeInterval
        var pose: MotionPose
        /// For her hands: how far each arm is the pose's own and not her stance's, 0...1. The pose is already scaled by it.
        var right = 0.0
        var left = 0.0
        /// 1 when both hands do it together, 0 when one does.
        var pair = 0.0
        /// The way there is no straight line: this is added at its middle.
        var by: MotionPose?
        /// How fast she was still moving at the key before, a second: she slows down from there.
        var speed: MotionPose?

        var atRest: Bool { right == 0 && left == 0 }

        /// The same hands, less of them.
        func eased(_ k: Double, at t: TimeInterval) -> Key {
            Key(at: t, pose: MotionPose.mix(.zero, pose, k), right: right * k, left: left * k, pair: pair)
        }
    }

    /// Up over `rise` to its peak at `at`, held for `hold`, down over `fall`.
    struct Bump: Sendable, Equatable {
        var at: TimeInterval
        var rise: TimeInterval
        var hold: TimeInterval = 0
        var fall: TimeInterval
        var size: Double
        /// How fast it was still going when it began to fall, a second: a movement cut short slows down, it does not stop dead.
        var speed = 0.0
        var end: TimeInterval { at + hold + fall }

        func value(_ t: TimeInterval) -> Double {
            guard t > at - rise, t < end else { return 0 }
            if t < at { return size * motionEase((t - at + rise) / rise) }
            let u = (t - at - hold) / fall
            return t <= at + hold ? size : size * (1 - motionEase(u)) + (speed == 0 ? 0 : speed * fall * motionCarry(u))
        }

        /// This one going down from where it is at `t`, or nil when nothing of it shows.
        func ending(at t: TimeInterval, over fall: TimeInterval) -> Bump? {
            let v = value(t)
            return v > 0 ? Bump(at: t, rise: 1e-3, fall: fall, size: v, speed: (v - value(t - motionInstant)) / motionInstant) : nil
        }
    }

    struct Dip: Sendable, Equatable {
        var bump: Bump
        /// How far it also turns and tilts, against its nod.
        var yaw: Double
        var roll: Double
        /// How much its stress stands out in the line (Accent.strength).
        var strength = 0.0
    }

    private var random: AliveRandom
    /// Her hands' own stream: what they do changes nothing else she does.
    private var handsRandom: AliveRandom
    private(set) var accents: [Accent] = []
    private(set) var strokes: [Stroke] = []
    private(set) var hands: [Key] = []
    private(set) var body: [Key] = []
    private(set) var dips: [Dip] = []
    private(set) var brows: [Bump] = []
    private(set) var cheeks: [Bump] = []
    /// Where she breathes in and may blink: the ends of phrases with a pause after them.
    private(set) var pauses: [TimeInterval] = []
    private(set) var blinks: [TimeInterval] = []
    private var lastKind: Kind?
    private var lastSide: Side?
    private var lastMarked: [Kind: TimeInterval] = [:]

    init(seed: UInt64) {
        random = motionStream(seed, 11)
        handsRandom = motionStream(seed, 12)
    }

    // MARK: Planning a line

    /// Takes a new line at `now`, going on from wherever the last one left her hands and body. `busy`: when a gesture
    /// from her words has the arms.
    mutating func set(_ plan: SpeechPlan, now: TimeInterval, busy: [ClosedRange<TimeInterval>]) {
        let handsNow = Self.key(hands, at: now), bodyNow = Self.slowing(body, at: now)
        settle(at: now)
        let phrases = Self.phrases(of: plan)
        let voice = plan.voice.flatMap { $0.voiced > 0.05 ? $0 : nil }
        let weights = strengths(plan, phrases: phrases, voice: voice)
        accents = Self.apart(zip(plan.stresses, weights).map { Accent(time: $0, strength: $1) }, by: Self.accentGap)
        /// How lively each phrase is, 0...1: her voice's loudness against the line's loudest phrase, else a draw.
        let loud = phrases.map { voice?.over($0.start, $0.end).loudness ?? random.uniform(0.6...1) }
        let most = max(loud.max() ?? 1, 1e-6)
        let lively = loud.map { min(1, max(0, 1 - 2.2 * (1 - $0 / most))) }

        for (s, w) in zip(plan.stresses, weights) where s > now {
            let way: Double = random.unit() < 0.5 ? -1 : 1
            dips.append(Dip(bump: Bump(at: s, rise: Self.dipRise, fall: Self.dipFall, size: (0.6 + 2.2 * w * w) * random.uniform(0.75...1.1)),
                            yaw: way * random.uniform(0...0.5), roll: way * random.uniform(0...0.45), strength: w))
        }
        planHands(plan, phrases: phrases, lively: lively, now: now, from: handsNow, busy: busy)
        planBody(phrases, lively: lively, now: now, from: bodyNow, lineEnd: plan.end)
        planFace(phrases, lively: lively, now: now)
        pauses = zip(phrases, phrases.dropFirst()).filter { $1.start - $0.end >= 0.12 }.map { $0.0.end }
        blinks = (pauses + [plan.end]).filter { $0 > now && random.unit() < 0.7 }.map { $0 + random.uniform(-0.05...0.12) }
    }

    /// People do not nod on every stress. For her drawn figure, whose head is most of what moves: the strongest stress of
    /// a phrase takes a dip, now deep, now light, and one other a small one at times; some phrases go by with none.
    mutating func thinDips(_ phrases: [SpeechPhrase], after now: TimeInterval) {
        let ahead = dips.filter { $0.bump.at > now }
        dips.removeAll { $0.bump.at > now }
        let strongest = ahead.map(\.strength).max() ?? 0
        for (i, p) in phrases.enumerated() {
            let from = i == 0 ? -.infinity : p.start - 0.02, to = i + 1 < phrases.count ? phrases[i + 1].start - 0.02 : .infinity
            let here = ahead.filter { $0.bump.at >= from && $0.bump.at < to }
            guard var main = here.max(by: { $0.strength < $1.strength }) else { continue }
            let bare = random.unit() < Self.barePhrase && main.strength < strongest
            // Short phrases come quickly after each other: not a dip for each.
            if bare || dips.contains(where: { main.bump.at - $0.bump.at < Self.dipGap }) { continue }
            let (rise, fall) = (random.uniform(0.2...0.3), random.uniform(0.32...0.55))
            // A deep one takes longer, still on its word; with no time left for that it is a lighter one.
            func paced(_ b: Bump) -> Bump {
                var b = b
                b.rise = min(b.at - now, max(b.rise, Self.dipPace * b.size))
                b.size = min(b.size, b.rise / Self.dipPace)
                b.fall = max(b.fall, Self.dipPace * b.size)
                return b
            }
            main.bump = paced(Bump(at: main.bump.at, rise: rise, fall: fall, size: (0.9 + 1.5 * main.strength) * random.uniform(0.4...1.45)))
            var kept = [main]
            let others = here.filter { abs($0.bump.at - main.bump.at) >= Self.dipGap }
            if random.unit() < Self.smallDip, var small = others.max(by: { $0.strength < $1.strength }),
               !dips.contains(where: { small.bump.at - $0.bump.at < Self.dipGap }) {
                small.bump.size = main.bump.size * random.uniform(0.25...0.5)
                small.bump = paced(small.bump)
                kept.append(small)
            }
            dips += kept.sorted { $0.bump.at < $1.bump.at }
        }
    }

    /// She stops mid-line: nothing new starts, and what shows eases away.
    mutating func stop(at t: TimeInterval) {
        accents = []
        strokes = []
        pauses = []
        blinks = []
        hands = Self.down(Self.key(hands, at: t), from: t, over: 0.6)
        body = Self.slowing(body, at: t) + [Key(at: t + Self.slowTime + 0.9, pose: .zero)]
        settle(at: t)
    }

    /// The line's audio starts `d` later than planned: all of it moves.
    mutating func move(by d: TimeInterval) {
        accents = accents.map { Accent(time: $0.time + d, strength: $0.strength) }
        strokes = strokes.map { var s = $0; s.time += d; return s }
        hands = hands.map { var k = $0; k.at += d; return k }
        lastMarked = lastMarked.mapValues { $0 + d }
        body = body.map { Key(at: $0.at + d, pose: $0.pose) }
        dips = dips.map { var x = $0; x.bump.at += d; return x }
        brows = brows.map { var x = $0; x.at += d; return x }
        cheeks = cheeks.map { var x = $0; x.at += d; return x }
        pauses = pauses.map { $0 + d }
        blinks = blinks.map { $0 + d }
    }

    /// Where her body is at `t`, and the moment she takes to slow down there.
    private static func slowing(_ keys: [Key], at t: TimeInterval) -> [Key] {
        let pose = read(keys, at: t)
        var speed = MotionPose()
        speed.add(pose, weight: 1 / motionInstant)
        speed.add(read(keys, at: t - motionInstant), weight: -1 / motionInstant)
        return [Key(at: t, pose: pose), Key(at: t + slowTime, pose: pose, speed: speed)]
    }

    static let slowTime: TimeInterval = 0.3
    /// The fastest she turns her head from one hold to the next, degrees a second.
    static let turnSpeed = 15.0

    /// The last line's dips, brows and cheeks go down from where they are; what had not begun never does.
    private mutating func settle(at t: TimeInterval) {
        func ending(_ b: Bump) -> Bump? { b.ending(at: t, over: 0.35) }
        dips = dips.compactMap { d in ending(d.bump).map { Dip(bump: $0, yaw: d.yaw, roll: d.roll) } }
        brows = brows.compactMap(ending)
        cheeks = cheeks.compactMap(ending)
    }

    /// The line's own phrases, or (a plan made without them) its mouth shapes split where they stop for a quarter second.
    static func phrases(of plan: SpeechPlan) -> [SpeechPhrase] {
        if !plan.phrases.isEmpty { return plan.phrases }
        var out: [SpeechPhrase] = []
        for v in plan.visemes {
            if let last = out.last, v.start - last.end < 0.25 { out[out.count - 1].end = max(last.end, v.end) } else {
                out.append(SpeechPhrase(start: v.start, end: v.end))
            }
        }
        return out.isEmpty && plan.end > plan.start ? [SpeechPhrase(start: plan.start, end: plan.end)] : out
    }

    /// How much each stress stands out in its line, ranked: 0.3 the least, 1 the most.
    private mutating func strengths(_ plan: SpeechPlan, phrases: [SpeechPhrase], voice: VoiceProsody?) -> [Double] {
        let raw = plan.stresses.map { s -> Double in
            let vowel = plan.visemes.last { $0.start <= s + 0.02 && $0.end > s }.map { $0.end - max($0.start, s) } ?? 0.1
            let long = min(1, max(0, (vowel - 0.05) / 0.15))
            let phrase = phrases.last { $0.start <= s + 0.02 }
            // The last stress of a phrase carries it (its nuclear accent).
            let carries = phrase.map { p in !plan.stresses.contains { $0 > s && $0 < p.end } } ?? false
            var out = 0.3 * long + (carries ? 0.25 : 0) + 0.2 * random.unit()
            if let voice {
                let here = voice.over(s - 0.02, s + 0.18), around = phrase.map { voice.over($0.start, $0.end).loudness } ?? 0
                out += 0.9 * max(-0.3, here.loudness - around) + 0.5 * here.pitch
            }
            return out
        }
        guard raw.count > 1 else { return raw.map { _ in 1 } }
        let order = raw.indices.sorted { (raw[$0], $0) < (raw[$1], $1) }
        var out = raw
        for (rank, i) in order.enumerated() { out[i] = 0.3 + 0.7 * Double(rank) / Double(raw.count - 1) }
        return out
    }

    /// The strongest first, dropping any within `gap` of one already kept; back in time order.
    static func apart(_ all: [Accent], by gap: TimeInterval) -> [Accent] {
        var kept: [Accent] = []
        for a in all.sorted(by: { ($0.strength, $1.time) > ($1.strength, $0.time) })
        where kept.allSatisfy({ abs($0.time - a.time) >= gap }) { kept.append(a) }
        return kept.sorted { $0.time < $1.time }
    }

    private mutating func planHands(_ plan: SpeechPlan, phrases: [SpeechPhrase], lively: [Double], now: TimeInterval,
                                    from: Key, busy: [ClosedRange<TimeInterval>]) {
        // Some short phrases go by with her hands at rest; a longer one never does.
        let rests = phrases.map { $0.end - $0.start < 2 && handsRandom.unit() < 0.4 }
        let able = Self.apart(accents.filter { a in
            a.time - now >= Self.quickRise && !busy.contains { $0.contains(a.time) }
        }, by: Self.strokeGap).filter { handsRandom.unit() < 0.25 + 0.75 * $0.strength || $0.strength > 0.95 }
        func phrase(_ t: TimeInterval) -> Int? { phrases.lastIndex { $0.start <= t + 0.02 } }
        var picked = able.filter { a in !(phrase(a.time).map { rests[$0] } ?? false) }
        if picked.isEmpty, let strongest = able.max(by: { $0.strength < $1.strength }) { picked = [strongest] }

        strokes = []
        hands = [from]
        hands[0].at = now
        /// When the last stroke's short hold is over: the way to the next one starts no sooner.
        var free = now
        for (i, a) in picked.enumerated() {
            let k = phrase(a.time), energy = k.map { lively[$0] } ?? 0.7
            let held = hands[hands.count - 1]
            guard let (stroke, far, by) = choose(at: a.time, size: min(1.05, (0.65 + 0.35 * energy) * (0.72 + 0.28 * a.strength) * handsRandom.uniform(0.85...1.15)),
                                                 asks: k.map { phrases[$0].asks } ?? false, plan: plan, from: held, room: a.time - free) else { continue }
            strokes.append(stroke)
            let need = max(Self.quickRise, Self.time(from: held, to: far, by: by))
            let start = max(free, a.time - (held.atRest ? max(need, handsRandom.uniform(Self.rise)) : need))
            if start > held.at + 1e-6 { hands.append(held.eased(1, at: start)) }
            // From rest and back to it the two hands go together or one goes; there is no way between.
            if held.atRest { hands[hands.count - 1].pair = far.pair }
            var arrive = far
            arrive.at = a.time
            arrive.by = by
            hands.append(arrive)
            // A short hold that already gives a little, so the far point is the syllable's own.
            free = a.time + handsRandom.uniform(0.08...0.2)
            hands.append(far.eased(0.96, at: free))
            let next = i + 1 < picked.count ? picked[i + 1].time : .infinity
            if next - a.time <= Self.together {
                // The hands stay up between them, sinking a little.
                let sunk = next - Self.quickRise - 0.35
                if sunk > free + 0.25 { free = sunk; hands.append(far.eased(handsRandom.uniform(0.74...0.86), at: free)) }
            } else {
                // Held to the phrase's end when that is near, then down.
                let hold = k.map { min(0.6, max(0, phrases[$0].end - free)) } ?? 0
                if hold > 0.05 { free += hold; hands.append(far.eased(0.92, at: free)) }
                let down = max(Self.time(from: hands[hands.count - 1], to: Key(at: 0, pose: .zero)), handsRandom.uniform(Self.retract))
                free += down
                hands.append(Key(at: free, pose: .zero, pair: far.pair))
            }
        }
        // Whatever comes last goes down in the end, and what she was still doing from the line before.
        if let last = hands.last, !last.atRest { hands = hands.dropLast() + Self.down(last, from: last.at, over: 0.7) }
    }

    /// Two keys: as they are at `t`, then hanging.
    private static func down(_ key: Key, from t: TimeInterval, over seconds: TimeInterval) -> [Key] {
        let rest = Key(at: 0, pose: .zero)
        return key.atRest ? [Key(at: t, pose: .zero)]
            : [key.eased(1, at: t), Key(at: t + max(seconds, time(from: key, to: rest)), pose: .zero, pair: key.pair)]
    }

    /// How long her arms need from one key to another, bending by `by` on the way. What is not a key's own is her
    /// stance's: hanging, or clasped before her, whichever is farther. The ease goes at 1.875 at its fastest, half way; the bend at pi a quarter of the way, where the ease goes at 1.05.
    static func time(from a: Key, to b: Key, by: MotionPose? = nil) -> TimeInterval {
        var most = 0.0
        for side in [MotionSide.right, .left] {
            for bone in side.arm {
                let goes = b.pose[bone] + a.pose[bone] * -1, own = side == .right ? b.right - a.right : b.left - a.left
                var far = 0.0
                for stance in stances {
                    let d = goes + stance[bone] * -own
                    far = max(far, abs(d.pitch), abs(d.yaw), abs(d.roll))
                }
                let bend = by.map { max(abs($0[bone].pitch), abs($0[bone].yaw), abs($0[bone].roll)) } ?? 0
                most = max(most, 1.875 * far, 1.05 * far + .pi * bend)
            }
        }
        // From her clasped hands one waits for the other (handsPose), and then has less time.
        return most / turning * ((a.atRest ? b.pair : b.atRest ? a.pair : 0) > 0 ? 1.3 : 1)
    }

    private static let stances = [MotionClip.rest.pose(at: 0), MotionClip.handsFront.pose(at: 0)]

    /// The next stroke, where it takes her hands, and the bend of the way there; nil when no shape that fits what she says
    /// can be reached in `room` seconds, and her hands stay as they are.
    private mutating func choose(at t: TimeInterval, size: Double, asks: Bool, plan: SpeechPlan, from: Key,
                                 room: TimeInterval) -> (Stroke, Key, MotionPose)? {
        let meaning = plan.sentences.isEmpty && asks ? .question : plan.meaning(at: t)
        let still = meaning == .sad || meaning == .soft
        func due(_ kind: Kind) -> Bool {
            kind != lastKind && !(kind.marked && lastMarked[kind].map { t - $0 < Self.markedGap } ?? false)
        }
        var wanted: [Kind] = []
        // The word she stresses says which, some of the time.
        if let cue = plan.cues.min(by: { abs($0.time - t) < abs($1.time - t) }), abs(cue.time - t) < 0.3,
           handsRandom.unit() < Self.cueChance {
            let kind: Kind = switch cue.word {
            case .herself: .herself
            case .you: .you
            case .count: .count
            case .no: .aside
            case .unsure: .shrug
            }
            if !still || kind == .herself { wanted.append(kind) }
        }
        var likely = Self.likely(meaning)
        while !likely.isEmpty {
            var u = handsRandom.unit() * likely.reduce(0) { $0 + $1.1 }
            let i = likely.firstIndex { u -= $0.1; return u < 0 } ?? likely.count - 1
            wanted.append(likely.remove(at: i).0)
        }
        // One hand goes on with what it began more often than not.
        let other: Side = lastSide == .left ? .right : .left
        let hand: Side = lastSide == .right || lastSide == .left ? (handsRandom.unit() < 0.62 ? lastSide ?? .right : other)
            : (handsRandom.unit() < 0.6 ? .right : .left)
        let jitter = (upper: BoneAngles(pitch: handsRandom.uniform(-4...4), yaw: handsRandom.uniform(-5...5), roll: handsRandom.uniform(-3...3)),
                      lower: BoneAngles(yaw: handsRandom.uniform(-5...5)), hand: BoneAngles(pitch: handsRandom.uniform(-5...5), roll: handsRandom.uniform(-5...5)))
        for kind in wanted where due(kind) {
            let stroke = Stroke(time: t, kind: kind, side: kind.twoHanded ? .both : hand, size: still ? size * 0.6 : size)
            // Her hand on her chest is there or it is not; the others go less far when she says it lightly.
            let far = Self.key(kind.shapes.at, stroke, share: kind == .herself ? 1 : min(1, 0.58 + 0.42 * stroke.size), jitter: jitter)
            let before = Self.key(kind.shapes.before, stroke, share: far.right > 0 ? far.right : far.left, jitter: jitter)
            var by = before.pose
            by.add(far.pose, weight: -1)
            // With little time it goes the straighter way, and with too little for that another shape is taken.
            guard let bend = [1, 0.5, 0.0].first(where: { Self.time(from: from, to: far, by: MotionPose.mix(.zero, by, $0)) <= room }) else { continue }
            by = MotionPose.mix(.zero, by, bend)
            lastKind = kind
            lastSide = stroke.side
            if kind.marked { lastMarked[kind] = t }
            return (stroke, far, by)
        }
        return nil
    }

    /// Which shapes suit a sentence, and how much.
    static func likely(_ meaning: LineMeaning) -> [(Kind, Double)] {
        switch meaning {
        case .plain: [(.small, 4), (.offer, 3), (.open, 2), (.aside, 0.5), (.herself, 0.3)]
        case .question: [(.offer, 3), (.open, 2.5), (.small, 2), (.you, 1.5)]
        case .list: [(.count, 5), (.offer, 1.5), (.small, 1.5), (.open, 1)]
        case .dontKnow: [(.shrug, 5), (.open, 2), (.small, 2), (.offer, 1)]
        case .goodNews, .joke: [(.open, 4), (.offer, 2), (.herself, 1), (.small, 1)]
        case .fond: [(.herself, 3), (.offer, 2), (.small, 2), (.open, 1)]
        case .sad, .soft: [(.small, 3), (.herself, 1)]
        }
    }

    /// A shape on the side its stroke is for, `share` of the way from her stance. Both hands are never twins (MOTION_SPEC
    /// rule 10): the shapes for two are solved unlike, and the jitter goes one way on one arm and the other on the other.
    private static func key(_ shape: ArmShape, _ stroke: Stroke, share: Double,
                            jitter: (upper: BoneAngles, lower: BoneAngles, hand: BoneAngles)) -> Key {
        var p = shape.pose
        if stroke.kind != .herself {
            for (side, k) in [(MotionSide.right, 1.0), (.left, 0.6)] where side == .right || shape.hasLeft {
                p[side.arm[1]] = p[side.arm[1]] + jitter.upper * k
                p[side.arm[2]] = p[side.arm[2]] + jitter.lower * k
                p[side.arm[3]] = p[side.arm[3]] + jitter.hand * k
            }
        }
        if stroke.side == .left { p = p.mirrored() }
        return Key(at: stroke.time, pose: MotionPose.mix(.zero, p, share),
                   right: stroke.side == .left ? 0 : share, left: stroke.side == .right ? 0 : share, pair: stroke.side == .both ? 1 : 0)
    }

    /// Each phrase she holds herself a little differently: her head turned and tilted, her chest with it, leaning in
    /// when she is lively. Level again after the line.
    private mutating func planBody(_ phrases: [SpeechPhrase], lively: [Double], now: TimeInterval, from: [Key], lineEnd: TimeInterval) {
        body = from
        func reach(_ pose: MotionPose, at t: TimeInterval, over length: TimeInterval) {
            let last = body[body.count - 1]
            // A far turn takes longer, so none is a snap: it starts sooner, and where it cannot it is there later.
            func roll(_ p: MotionPose) -> Double { p[.neck].roll + p[.head].roll }
            let need = max(0.45, 1.875 * abs(roll(pose) - roll(last.pose)) / Self.turnSpeed)
            let start = max(last.at, t - max(length, need))
            if start > last.at { body.append(Key(at: start, pose: last.pose)) }
            body.append(Key(at: max(start + need, t), pose: pose))
        }
        var tilt: Double = random.unit() < 0.5 ? -1 : 1
        for (p, energy) in zip(phrases, lively) where p.end > now {
            var changes = [p.start + 0.4]
            // A long phrase shifts again on one of its accents.
            if p.end - p.start > 3, let mid = accents.first(where: { $0.time > p.start + 1.6 && $0.time < p.end - 0.6 }) { changes.append(mid.time) }
            for at in changes {
                if random.unit() < 0.65 { tilt = -tilt }
                let roll = tilt * random.uniform(0.8...3.4), yaw = random.uniform(-3.5...3.5), pitch = random.uniform(-1.6...1.4)
                reach(Self.hold(pitch: pitch, yaw: yaw, roll: roll, lean: random.uniform(0.3...1) * energy), at: at, over: 0.8)
            }
            if p.asks {
                // A question ends with her head tilted and a little up.
                reach(Self.hold(pitch: -2, yaw: random.uniform(-2...2), roll: tilt * random.uniform(3...4.6), lean: 0.8), at: p.end, over: 0.7)
            }
        }
        reach(.zero, at: max(lineEnd, body[body.count - 1].at) + 1.1, over: 1)
    }

    private static func hold(pitch: Double, yaw: Double, roll: Double, lean: Double) -> MotionPose {
        var p = MotionPose()
        p[.spine] = BoneAngles(pitch: 1.2 * lean, yaw: 0.25 * yaw)
        p[.chest] = BoneAngles(pitch: 0.8 * lean, yaw: 0.35 * yaw, roll: -0.25 * roll)
        p[.neck] = BoneAngles(pitch: 0.4 * pitch - 0.8 * lean, yaw: 0.4 * yaw, roll: 0.4 * roll)
        p[.head] = BoneAngles(pitch: 0.6 * pitch - 1.2 * lean, yaw: 0.6 * yaw, roll: 0.6 * roll)
        return p
    }

    private mutating func planFace(_ phrases: [SpeechPhrase], lively: [Double], now: TimeInterval) {
        for a in accents where a.time > now && a.strength > 0.45 && random.unit() < 0.8 {
            brows.append(Bump(at: a.time, rise: random.uniform(0.14...0.22), hold: random.uniform(0.06...0.24),
                              fall: random.uniform(0.3...0.55), size: a.strength * random.uniform(0.6...1)))
        }
        for (p, energy) in zip(phrases, lively) where p.end > now {
            let length = p.end - p.start
            if p.asks {
                let up = max(max(now, p.start) + 0.1, p.end - min(0.7, 0.5 * length))
                brows.append(Bump(at: up, rise: 0.25, hold: max(0.1, p.end + 0.1 - up), fall: 0.5, size: 1))
            }
            if energy > 0.45, length > 0.6, p.start > now, random.unit() < 0.7 {
                cheeks.append(Bump(at: p.start + 0.4, rise: 0.4, hold: max(0, length - 0.5), fall: 0.8,
                                   size: energy * random.uniform(0.4...1)))
            }
        }
    }

    // MARK: Reading a frame

    static func read(_ keys: [Key], at t: TimeInterval) -> MotionPose { key(keys, at: t).pose }

    /// The keys at `t`.
    static func key(_ keys: [Key], at t: TimeInterval) -> Key {
        guard let first = keys.first, let last = keys.last else { return Key(at: t, pose: .zero) }
        if t <= first.at { return first }
        if t >= last.at { return last }
        // The last key at or before `t`.
        var lo = 0, hi = keys.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if keys[mid].at <= t { lo = mid } else { hi = mid }
        }
        let a = keys[lo], b = keys[hi]
        if a.pose == b.pose, b.by == nil, b.speed == nil { return a }
        let u = (t - a.at) / max(1e-9, b.at - a.at), w = motionEase2(u)
        var pose = MotionPose.mix(a.pose, b.pose, w)
        // The bend is over a little before the end, so the last stretch is the stroke itself.
        if let by = b.by { pose.add(by, weight: motionBump(u)) }
        if let speed = b.speed { pose.add(speed, weight: (b.at - a.at) * motionCarry(u)) }
        return Key(at: t, pose: pose, right: a.right + (b.right - a.right) * w, left: a.left + (b.left - a.left) * w,
                   pair: a.pair + (b.pair - a.pair) * w)
    }

    /// What her hands add to `base` (her stance with any gesture on it) to be where the strokes have them. A hand on her
    /// hip stays there, one lying under the other does not leave without it, and the other one does its strokes.
    func handsPose(at t: TimeInterval, over base: MotionPose, holding: HandHold = HandHold()) -> MotionPose {
        let key = Self.key(hands, at: t)
        guard !key.atRest else { return .zero }
        let twin = key.pose.mirrored()
        // With both, the lower hand follows once the upper one is off it, and is back before the upper is laid on it.
        let both = key.pair * motionEase((max(key.right, key.left) - 0.12) / 0.6)
        var p = MotionPose()
        for bone in ArmShape.trunk { p[bone] = key.pose[bone] }
        let stay = (right: 1 - (1 - holding.rightOnHip) * (1 - holding.rightUnder * (1 - both)),
                    left: 1 - (1 - holding.leftOnHip) * (1 - holding.leftUnder * (1 - both)))
        for (side, own, other, keeps, swaps) in [(MotionSide.right, key.right, key.left, stay.right, stay.left),
                                                 (.left, key.left, key.right, stay.left, stay.right)] {
            // Its own stroke, and the one the other hand would have made.
            let mine = 1 - keeps, theirs = swaps * (1 - own) * (1 - keeps), w = own * mine + other * theirs
            guard w > 0 else { continue }
            // The upper of two clasped hands comes off the other before it goes anywhere, and is laid on it from above.
            let above = side == .right ? holding.leftUnder : holding.rightUnder
            let late = 1 - above * (1 - w) * (1 - w)
            for bone in side.arm { p[bone] = (key.pose[bone] * mine + twin[bone] * theirs + base[bone] * -w) * late }
            p[side] = (key.pose[side] * mine + twin[side] * theirs + base[side] * -w) * late
            HandHold.lift(&p, side, by: above * motionBump(min(1, w / 0.5)))
        }
        return p
    }

    /// Her head's dips on the stresses, and how she holds herself this phrase.
    func bodyPose(at t: TimeInterval) -> MotionPose {
        var p = Self.read(body, at: t)
        for d in dips {
            let a = d.bump.value(t)
            guard a != 0 else { continue }
            p[.neck] = p[.neck] + BoneAngles(pitch: 0.4 * a, yaw: 0.4 * d.yaw * a, roll: 0.4 * d.roll * a)
            p[.head] = p[.head] + BoneAngles(pitch: 0.6 * a, yaw: 0.6 * d.yaw * a, roll: 0.6 * d.roll * a)
        }
        return p
    }

    /// 0...1: how far her brows are up, and her cheeks.
    func brow(at t: TimeInterval) -> Double { min(1, brows.reduce(0) { max($0, $1.value(t)) }) }
    func cheek(at t: TimeInterval) -> Double { min(1, cheeks.reduce(0) { max($0, $1.value(t)) }) }

    /// 0...1: how solid raised brows are drawn: a drawing has them up or not, so they come and go within a few frames and
    /// never stay half-way, where two pairs would show. A lift too small to draw is left out.
    func drawnBrow(at t: TimeInterval) -> Double {
        brows.filter { $0.size >= 0.5 }.reduce(0) { max($0, motionEase(min(1, max(0, ($1.value(t) / $1.size - 0.4) / 0.3)))) }
    }

    /// The blinks that fell due since the last call.
    mutating func blinksDue(at t: TimeInterval) -> [TimeInterval] {
        let due = blinks.filter { $0 <= t }
        if !due.isEmpty { blinks.removeAll { $0 <= t } }
        return due
    }
}

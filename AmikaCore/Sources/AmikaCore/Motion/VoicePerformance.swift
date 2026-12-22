import Foundation

// Her body and face follow what she is saying (docs/briefs/voice-motion.md step 4; MOTION_SPEC rules 3 and 4), with no
// model: a line's phrases and stressed syllables (from Kokoro's own phoneme timings) and, when its audio was measured,
// how her voice moves over it (VoiceProsody) are turned once, when the line is set, into tracks the frames read:
//
//   - accents: the stresses that stand out, by the voice's loudness and pitch there, else by the vowel's length and
//     its place in the phrase;
//   - hands: strokes on some accents, one hand, the other or both, of five kinds, never the same kind and side twice
//     running; between strokes close together the hands stay up, after a phrase they rest;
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
    /// From rest a hand needs this long to reach its stroke; between strokes, less.
    static let rise: ClosedRange<Double> = 0.45...0.65
    static let quickRise: TimeInterval = 0.44
    /// Strokes further apart than this let the hands go down between them.
    static let together: TimeInterval = 2.0
    /// The hands' way back to rest.
    static let retract: ClosedRange<Double> = 0.7...1.1
    /// The dip of her head on a stress, up and back.
    static let dipRise: TimeInterval = 0.2
    static let dipFall: TimeInterval = 0.32
    /// Thinned dips (`thinDips`): the least time between two, how many phrases have none, how many a second, small one.
    static let dipGap: TimeInterval = 0.8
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

    enum Kind: Int, Sendable, CaseIterable { case lift, open, forward, turn, flick }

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
    }

    /// Up over `rise` to its peak at `at`, held for `hold`, down over `fall`.
    struct Bump: Sendable, Equatable {
        var at: TimeInterval
        var rise: TimeInterval
        var hold: TimeInterval = 0
        var fall: TimeInterval
        var size: Double
        var end: TimeInterval { at + hold + fall }

        func value(_ t: TimeInterval) -> Double {
            guard t > at - rise, t < end else { return 0 }
            if t < at { return size * motionEase((t - at + rise) / rise) }
            return t <= at + hold ? size : size * (1 - motionEase((t - at - hold) / fall))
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

    init(seed: UInt64) {
        random = motionStream(seed, 11)
    }

    // MARK: Planning a line

    /// Takes a new line at `now`, going on from wherever the last one left her hands and body. `busy`: when a gesture
    /// from her words has the arms.
    mutating func set(_ plan: SpeechPlan, now: TimeInterval, busy: [ClosedRange<TimeInterval>]) {
        let handsNow = Self.read(hands, at: now), bodyNow = Self.read(body, at: now)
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
            main.bump = Bump(at: main.bump.at, rise: random.uniform(0.2...0.3), fall: random.uniform(0.32...0.55),
                             size: (0.9 + 1.5 * main.strength) * random.uniform(0.4...1.45))
            var kept = [main]
            let others = here.filter { abs($0.bump.at - main.bump.at) >= Self.dipGap }
            if random.unit() < Self.smallDip, var small = others.max(by: { $0.strength < $1.strength }),
               !dips.contains(where: { small.bump.at - $0.bump.at < Self.dipGap }) {
                small.bump.size = main.bump.size * random.uniform(0.25...0.5)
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
        hands = [Key(at: t, pose: Self.read(hands, at: t)), Key(at: t + 0.6, pose: .zero)]
        body = [Key(at: t, pose: Self.read(body, at: t)), Key(at: t + 0.9, pose: .zero)]
        settle(at: t)
    }

    /// The line's audio starts `d` later than planned: all of it moves.
    mutating func move(by d: TimeInterval) {
        accents = accents.map { Accent(time: $0.time + d, strength: $0.strength) }
        strokes = strokes.map { var s = $0; s.time += d; return s }
        hands = hands.map { Key(at: $0.at + d, pose: $0.pose) }
        body = body.map { Key(at: $0.at + d, pose: $0.pose) }
        dips = dips.map { var x = $0; x.bump.at += d; return x }
        brows = brows.map { var x = $0; x.at += d; return x }
        cheeks = cheeks.map { var x = $0; x.at += d; return x }
        pauses = pauses.map { $0 + d }
        blinks = blinks.map { $0 + d }
    }

    /// The last line's dips, brows and cheeks go down from where they are; what had not begun never does.
    private mutating func settle(at t: TimeInterval) {
        func ending(_ b: Bump) -> Bump? {
            let v = b.value(t)
            return v > 0 ? Bump(at: t, rise: 1e-3, fall: 0.35, size: v) : nil
        }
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
                                    from: MotionPose, busy: [ClosedRange<TimeInterval>]) {
        // Some short phrases go by with her hands at rest; a longer one never does.
        let rests = phrases.map { $0.end - $0.start < 1.6 && random.unit() < 0.3 }
        let able = Self.apart(accents.filter { a in
            a.time - now >= Self.quickRise && !busy.contains { $0.contains(a.time) }
        }, by: Self.strokeGap).filter { random.unit() < 0.4 + 0.6 * $0.strength || $0.strength > 0.95 }
        func phrase(_ t: TimeInterval) -> Int? { phrases.lastIndex { $0.start <= t + 0.02 } }
        var picked = able.filter { a in !(phrase(a.time).map { rests[$0] } ?? false) }
        if picked.isEmpty, let strongest = able.max(by: { $0.strength < $1.strength }) { picked = [strongest] }

        strokes = []
        hands = [Key(at: now, pose: from)]
        if from != .zero { hands.append(Key(at: now + 0.6, pose: .zero)) }
        for a in picked {
            let k = phrase(a.time), energy = k.map { lively[$0] } ?? 0.7
            strokes.append(draw(at: a.time, size: min(1.05, (0.65 + 0.35 * energy) * (0.72 + 0.28 * a.strength) * random.uniform(0.85...1.15)),
                              asks: k.map { phrases[$0].asks } ?? false))
        }
        let shapes = strokes.map { shape($0) }
        for (i, a) in picked.enumerated() {
            let k = phrase(a.time), far = shapes[i]
            let before = hands[hands.count - 1]
            // Up: from rest over its own rise, or straight on from the ready pose of the stroke before.
            let start = a.time - (before.pose == .zero ? random.uniform(Self.rise) : Self.quickRise)
            if start > before.at { hands.append(Key(at: start, pose: before.pose)) } else if start < now, hands.count > 1 {
                // The last line's hands were on their way down: go on from where they are.
                hands = [Key(at: now, pose: from)]
            }
            while hands.count > 1, let last = hands.last, last.at > a.time - Self.quickRise + 1e-9 { hands.removeLast() }
            hands.append(Key(at: a.time, pose: far))
            // A short hold that already gives a little, so the far point is the syllable's own.
            let held = a.time + random.uniform(0.08...0.2)
            hands.append(Key(at: held, pose: MotionPose.mix(.zero, far, 0.88)))
            let gap = i + 1 < picked.count ? picked[i + 1].time - a.time : .infinity
            if gap <= Self.together {
                let ready = min(held + random.uniform(0.3...0.45), a.time + gap - Self.quickRise)
                // Up between them, but well under the smaller of the two: a small stroke after a big one still rises.
                let least = min(1, Self.reach(shapes[i + 1]) / Self.reach(far))
                if ready > held + 0.12 { hands.append(Key(at: ready, pose: MotionPose.mix(.zero, far, least * random.uniform(0.4...0.58)))) }
            } else {
                // Held to the phrase's end when that is near, then down.
                let hold = k.map { min(0.6, max(0, phrases[$0].end - held)) } ?? 0
                if hold > 0.05 { hands.append(Key(at: held + hold, pose: MotionPose.mix(.zero, far, 0.76))) }
                hands.append(Key(at: held + hold + min(random.uniform(Self.retract), max(0.55, gap - 1.4)), pose: .zero))
            }
        }
    }

    /// How far a pose takes her arms, degrees summed.
    static func reach(_ p: MotionPose) -> Double {
        max(1e-6, p.angles.reduce(0) { $0 + abs($1.pitch) + abs($1.yaw) + abs($1.roll) })
    }

    /// A stroke's kind and side: never both the same as the one before; an open hand is likelier in a question.
    private mutating func draw(at t: TimeInterval, size: Double, asks: Bool) -> Stroke {
        var kind = Kind.lift, side = Side.right
        repeat {
            let u = random.unit(), v = random.unit()
            kind = asks && u < 0.4 ? .open : Kind.allCases[Int(random.next() % UInt64(Kind.allCases.count))]
            side = v < 0.46 ? .right : (v < 0.74 ? .left : .both)
        } while kind == lastKind || (side == lastSide && side == .both)
        lastKind = kind
        lastSide = side
        return Stroke(time: t, kind: kind, side: side, size: size)
    }

    /// The far point of a stroke, as turns added to where her arms are. Written for her right arm; the left mirrors it.
    /// A hanging arm's elbow bends with the lower arm's yaw, points where the upper arm's yaw turns it (+ across her
    /// belly, - out to the side) and turns the palm up with a negative pitch.
    private mutating func shape(_ s: Stroke) -> MotionPose {
        func arm(_ size: Double) -> MotionPose {
            var p = MotionPose()
            let turn = random.uniform(-6...6)
            switch s.kind {
            case .lift:
                p[.rightUpperArm] = BoneAngles(pitch: -8, yaw: turn - 14, roll: -4)
                p[.rightLowerArm] = BoneAngles(pitch: -12, yaw: 64)
                p[.rightHand] = BoneAngles(pitch: 6, yaw: -12)
            case .open:
                p[.rightUpperArm] = BoneAngles(pitch: -6, yaw: turn - 44, roll: -7)
                p[.rightLowerArm] = BoneAngles(pitch: -58, yaw: 60)
                p[.rightHand] = BoneAngles(pitch: -14, yaw: -10)
            case .forward:
                p[.rightUpperArm] = BoneAngles(pitch: -18, yaw: turn - 18, roll: -3)
                p[.rightLowerArm] = BoneAngles(pitch: -28, yaw: 50)
                p[.rightHand] = BoneAngles(pitch: -6, yaw: -16)
            case .turn:
                p[.rightUpperArm] = BoneAngles(pitch: -4, yaw: turn + 6, roll: -2)
                p[.rightLowerArm] = BoneAngles(pitch: -40, yaw: 62)
                p[.rightHand] = BoneAngles(pitch: -20, yaw: 8)
            case .flick:
                p[.rightUpperArm] = BoneAngles(pitch: -5, yaw: turn - 24, roll: -4)
                p[.rightLowerArm] = BoneAngles(pitch: -20, yaw: 46)
                p[.rightHand] = BoneAngles(pitch: -10, yaw: -26)
            }
            var out = MotionPose()
            out.add(p, weight: size)
            return out
        }
        switch s.side {
        case .right: return arm(s.size)
        case .left: return arm(s.size).mirrored()
        case .both:
            // Not mirror-image twins (MOTION_SPEC rule 10): one hand leads and the other does less.
            var p = arm(s.size * 0.95)
            let other = arm(s.size * random.uniform(0.6...0.85)).mirrored()
            p.add(other)
            return random.unit() < 0.6 ? p : p.mirrored()
        }
    }

    /// Each phrase she holds herself a little differently: her head turned and tilted, her chest with it, leaning in
    /// when she is lively. Level again after the line.
    private mutating func planBody(_ phrases: [SpeechPhrase], lively: [Double], now: TimeInterval, from: MotionPose, lineEnd: TimeInterval) {
        body = [Key(at: now, pose: from)]
        func reach(_ pose: MotionPose, at t: TimeInterval, over length: TimeInterval) {
            let last = body[body.count - 1]
            let start = max(last.at, t - length)
            if start > last.at { body.append(Key(at: start, pose: last.pose)) }
            body.append(Key(at: max(start + 0.45, t), pose: pose))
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

    static func read(_ keys: [Key], at t: TimeInterval) -> MotionPose {
        guard let first = keys.first, let last = keys.last else { return .zero }
        if t <= first.at { return first.pose }
        if t >= last.at { return last.pose }
        // The last key at or before `t`.
        var lo = 0, hi = keys.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if keys[mid].at <= t { lo = mid } else { hi = mid }
        }
        let a = keys[lo], b = keys[hi]
        return a.pose == b.pose ? a.pose : MotionPose.mix(a.pose, b.pose, motionEase2((t - a.at) / max(1e-9, b.at - a.at)))
    }

    /// What her hands add to `base` (her stance with any gesture on it). A hand on her hip stays there and the other
    /// one does its strokes; an elbow already bent bends less.
    func handsPose(at t: TimeInterval, over base: MotionPose) -> MotionPose {
        let keyed = Self.read(hands, at: t)
        guard keyed != .zero else { return keyed }
        let twin = keyed.mirrored()
        func onHip(_ upper: MotionBone) -> Double { min(1, max(0, (base[upper].pitch - 10) / 25)) }
        let right = onHip(.rightUpperArm), left = onHip(.leftUpperArm)
        var p = MotionPose()
        for (bones, own, other) in [([MotionBone.rightShoulder, .rightUpperArm, .rightLowerArm, .rightHand], right, left),
                                    ([.leftShoulder, .leftUpperArm, .leftLowerArm, .leftHand], left, right)] {
            for bone in bones { p[bone] = keyed[bone] * (1 - own) + twin[bone] * other * (1 - own) }
            let lower = bones[2]
            p[lower].yaw *= 1 - min(0.8, max(0, abs(base[lower].yaw) - 15) / 90)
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

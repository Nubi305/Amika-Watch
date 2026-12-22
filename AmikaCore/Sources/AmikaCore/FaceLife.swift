import Foundation

// face-life (the person, 2026-12-22: "I need a real her to feel like a real person"). Her mind's tags reach her face
// (Feeling.swift); this is how the face plays them, as an animator would:
// - a feeling arrives eyes first, then brows, then mouth, then head and body, 60 to 100 ms apart (FeltFace.offsets);
// - it peaks while she says the sentence and 0.9 s after, then settles to a trace (a small smile, a softer lid)
//   that stays several seconds, never switching off; the next feeling starts from that trace (FaceLife);
// - a mood across minutes, from the last turns' feelings, picks her resting mouth, how often she smiles by herself
//   and how quick her face is (Mood);
// - a pack draws it with the states it has: every feeling has a look for a full set and one for the first schema's
//   set, and the second is what build 51 showed (FaceLook; FaceLifeTests holds it to that).
// Never in a care episode; never a smile for words that are sorry for them; one big expression every few seconds.
// Plain values and made-up times, tested on Linux.

/// The face states a pack draws by their own names (AliveManifest.faceSet).
public struct FaceSet: Sendable, Equatable {
    public var eyes: Set<AliveEyes>
    public var mouths: Set<AliveMouth>
    public var brows: Set<AliveBrows>
    public var blush: Bool

    public init(eyes: Set<AliveEyes>, mouths: Set<AliveMouth>, brows: Set<AliveBrows>, blush: Bool) {
        self.eyes = eyes
        self.mouths = mouths
        self.brows = brows
        self.blush = blush
    }

    /// The first schema's states (art/MANIFEST.md before face-life): the most a pack made until 2026-12-22 can have.
    /// The packs out that day have less (no brows or blush layer, `frown` with no picture): AliveManifest.faceSet says
    /// what one pack draws.
    public static let classic = FaceSet(eyes: [.open, .half, .closed, .happyClosed, .surprised, .lookUp],
                                        mouths: [.closed, .a, .i, .u, .e, .o, .smile, .frown],
                                        brows: [.worried, .focused, .sad, .raised], blush: true)
    /// Every state face-life asks for.
    public static let full = FaceSet(eyes: Set(AliveEyes.allCases), mouths: Set(AliveMouth.allCases),
                                     brows: Set(AliveBrows.allCases).subtracting([.none]), blush: true)
    /// The least a pack must have (AliveManifest.validate): a blink and one open mouth.
    public static let bare = FaceSet(eyes: [.open, .closed], mouths: [.closed, .a], brows: [], blush: false)
}

/// What one feeling shows at one instant, a channel each. nil: that channel is the director's.
struct FaceLook: Equatable {
    var eyes: AliveEyes?
    var brows: AliveBrows?
    var mouth: AliveMouth?
    var mouthOpen = 0.0
    var blush: Bool?
}

/// A feeling over time, laid over the director's frame (as TouchReply lays its answer).
public struct FeltFace: Sendable, Equatable {
    /// How long each channel takes to come in.
    public static let rise: TimeInterval = 0.3
    /// When each channel starts after the feeling does: her eyes lead, her body is last (40 to 120 ms apart).
    public static let offsets = (eyes: 0.0, brows: 0.06, mouth: 0.14, body: 0.24)
    /// A channel's picture changes this far into its rise.
    static let shows = 0.35
    /// She keeps the whole of it this long after the sentence, then settles to the trace over `settle`: her head and
    /// body ease down first, and her face's pictures change to the trace's once they have.
    public static let holds: TimeInterval = 0.9
    public static let settle: TimeInterval = 0.9
    /// How much of her head and body's part stays in the trace.
    public static let traceLevel = 0.4
    /// How long the trace stays, and how long it takes to go.
    public static let traceLasts: TimeInterval = 9
    public static let fall: TimeInterval = 1.5
    /// The softer lid of a trace is let go before its small smile is.
    static let traceLid: TimeInterval = 2.5
    /// A mouth picture fades in over the one before (the peak's over the director's, the trace's over the peak's).
    static let mouthFade: TimeInterval = 0.14
    /// Her lids pass half shut on the way to smiling shut and back, as a blink does.
    static let lid: TimeInterval = 0.07
    /// How long it stays after the sentence, all told.
    public static var lingers: TimeInterval { holds + settle + traceLasts }

    public let feeling: Feeling
    public let start: TimeInterval
    /// When the sentence ends.
    public let saidBy: TimeInterval
    /// How quick her face is, 0.85...1.25 (Mood.tempo): the rise and the offsets are divided by it, so the channels
    /// stay 48 to 118 ms apart.
    public let tempo: Double
    /// When she starts to settle to the trace.
    public private(set) var peakEnd: TimeInterval
    public private(set) var end: TimeInterval
    /// How long the last of it takes to go (`fall`; shorter when the next feeling takes over).
    private var fades: TimeInterval = FeltFace.fall

    public init(_ feeling: Feeling, at start: TimeInterval, for seconds: TimeInterval, tempo: Double = 1) {
        self.feeling = feeling
        self.start = start
        self.tempo = min(1.25, max(0.85, tempo.isFinite ? tempo : 1))
        saidBy = start + max(0, seconds)
        peakEnd = saidBy + Self.holds
        end = peakEnd + Self.settle + Self.traceLasts
    }

    /// The next sentence is neutral, or she was stopped: she settles to the trace now.
    public mutating func letGo(at t: TimeInterval) {
        let at = max(t, start)
        guard at < peakEnd else { return }
        peakEnd = at
        end = min(end, at + Self.settle + Self.traceLasts)
    }

    /// The next feeling starts at `t`: this one is gone once that one's last channel is in.
    mutating func handOver(at t: TimeInterval, tempo: Double) {
        let gone = max(t, start) + (Self.offsets.body + Self.rise) / tempo
        guard gone < end else { return }
        end = gone
        fades = Self.rise / tempo
    }

    /// A care episode shows no feeling: one that began before the flag ends at once.
    public func kept(care: Bool) -> Bool { !care }

    public func done(at t: TimeInterval) -> Bool { t >= end }

    private static func smooth(_ x: Double) -> Double {
        let k = min(1, max(0, x))
        return k * k * (3 - 2 * k)
    }

    /// How much of a channel that starts `offset` after the feeling shows at `t`, 0...1: in over `rise`, whole until
    /// `peakEnd`, down to `traceLevel` over `settle`, out over the last `fall`.
    func level(at t: TimeInterval, offset: TimeInterval = 0) -> Double {
        let from = start + offset / tempo
        guard t >= from, t < end else { return 0 }
        let rising = Self.smooth((t - from) / (Self.rise / tempo))
        let settled = 1 - (1 - Self.traceLevel) * Self.smooth((t - peakEnd) / Self.settle)
        return rising * settled * Self.smooth((end - t) / fades)
    }

    /// How much of it shows at `t`, 0...1 (her eyes' channel, the first).
    public func strength(at t: TimeInterval) -> Double { level(at: t) }

    /// When a channel's picture comes in, and when the feeling's pictures go.
    func shownFrom(_ offset: TimeInterval) -> TimeInterval { start + (offset + Self.shows * Self.rise) / tempo }
    var shownUntil: TimeInterval { end - fades / 2 }
    /// The trace's pictures replace the peak's once she has settled.
    var traceFrom: TimeInterval { peakEnd + Self.settle }

    func on(_ offset: TimeInterval, at t: TimeInterval) -> Bool { t >= shownFrom(offset) && t < shownUntil }

    /// How far into a `length`-long moment `u` is; nil between them. None starts that could not end before she settles.
    private func window(_ u: TimeInterval, first: TimeInterval, length: TimeInterval, every: TimeInterval?) -> TimeInterval? {
        guard u >= first else { return nil }
        let turn = every.map { ((u - first) / $0).rounded(.down) * $0 } ?? 0
        let into = u - first - turn
        guard into < length, start + (u - into) + length <= max(traceFrom, start + first + length) else { return nil }
        return into
    }

    /// Her eyes smile shut for a moment; `open` is what they are on the way in and out and between (nil: the director's).
    private func smiling(_ u: TimeInterval, first: TimeInterval, length: TimeInterval, every: TimeInterval?) -> AliveEyes? {
        guard let into = window(u, first: first, length: length, every: every) else { return nil }
        return into < Self.lid || into > length - Self.lid ? .half : .happyClosed
    }

    /// What build 51 showed for a feeling with the first schema's states, at its peak: the look a pack without
    /// face-life's pictures keeps. (Its eyes come and go: nobody holds one face.)
    private func classicLook(_ feeling: Feeling, at t: TimeInterval) -> FaceLook {
        let u = t - start
        var look = FaceLook()
        switch feeling.classic {
        case .laughing: look.eyes = smiling(u, first: 0.1, length: 1.8, every: 3.3)
        case .happy: look.eyes = smiling(u, first: 0.25, length: 1.1, every: 4.4)
        case .smile: look.eyes = smiling(t - saidBy + 0.15, first: 0, length: 0.9, every: nil)
        case .tender: look.eyes = window(u, first: 0.2, length: 2.2, every: 5) == nil ? nil : .half
        case .shy: look.eyes = window(u, first: 0.1, length: 1.7, every: 5) == nil ? nil : .half
        // Open: her brows, mouth and lowered head are sad. Half shut she looked smug on a person's own art.
        case .sad: look.eyes = nil
        case .surprised: look.eyes = u < 1.1 ? .surprised : nil
        default: break
        }
        switch feeling.classic {
        case .smile, .happy, .laughing, .tender, .shy: (look.mouth, look.mouthOpen) = (.smile, 0.15)
        case .sad: look.mouth = .frown
        case .surprised: (look.mouth, look.mouthOpen) = u < 1.1 ? (.o, 0.35) : (.smile, 0)
        default: look.mouth = .closed
        }
        switch feeling.classic {
        case .shy, .tender, .laughing: look.blush = true
        case .sad: (look.blush, look.brows) = (false, .worried)
        case .cross: (look.blush, look.brows) = (false, .focused)
        default: break
        }
        return look
    }

    /// What a full set shows for the feeling at its peak.
    private func fullLook(at t: TimeInterval) -> FaceLook {
        let u = t - start
        var look = FaceLook()
        switch feeling {
        case .smile:
            look.eyes = smiling(t - saidBy + 0.15, first: 0, length: 0.9, every: nil) ?? .soft
            look.mouth = .smile
        case .happy:
            look.eyes = smiling(u, first: 0.25, length: 1.1, every: 4.4) ?? .soft
            look.mouth = .smile
        case .laughing:
            look.eyes = smiling(u, first: 0.1, length: 1.8, every: 3.3) ?? .soft
            (look.brows, look.mouth, look.mouthOpen, look.blush) = (.raised, .laugh, 0.5, true)
        case .delighted:
            // Her eyes go wide and her brows up, then she laughs and it becomes a smile.
            look.eyes = u < 0.55 ? .wide : (smiling(u, first: 0.62, length: 1.3, every: 3.8) ?? .soft)
            look.brows = u < 0.55 ? .raised : nil
            (look.mouth, look.mouthOpen) = u < 1.2 ? (.laugh, 0.5) : (.smile, 0)
            look.blush = true
        case .teasing:
            (look.eyes, look.brows, look.mouth, look.blush) = (.soft, .oneUp, .smirk, true)
        case .tender:
            (look.eyes, look.mouth, look.blush) = (.soft, .smallSmile, true)
        case .shy:
            // A look aside, then back at them, then aside again (TouchReply.shyGlance is to her right on screen).
            look.eyes = window(u, first: 0.1, length: 1.7, every: 5) == nil ? nil : .lookRight
            (look.mouth, look.blush) = (.smallSmile, true)
        case .sad:
            look.eyes = u >= 0.2 ? .lookDown : nil
            (look.brows, look.mouth, look.blush) = (.sad, .frown, false)
        case .tearful:
            look.eyes = u >= 0.2 ? .tears : nil
            (look.brows, look.mouth, look.blush) = (.sad, .frown, false)
        case .surprised:
            look.eyes = u < 1.1 ? .surprised : nil
            look.brows = u < 1.1 ? .raised : nil
            (look.mouth, look.mouthOpen) = u < 1.1 ? (.o, 0.35) : (.smallSmile, 0)
        case .cross:
            (look.brows, look.mouth, look.blush) = (.cross, .closed, false)
        case .sulky:
            look.eyes = window(u, first: 0.2, length: 1.6, every: 4.5) == nil ? nil : .lookLeft
            (look.brows, look.mouth, look.blush) = (.cross, .pout, false)
        }
        return look
    }

    /// What stays once she has settled: a small smile and, for a while, a softer lid; after a sad word her mouth at
    /// rest and her brows a while; never a smile after a sad or cross one.
    private func traceLook(at t: TimeInterval) -> FaceLook {
        let early = t - traceFrom < Self.traceLid
        var look = FaceLook()
        if feeling.smiles {
            (look.eyes, look.mouth) = (early ? .soft : nil, .smallSmile)
        } else if feeling != .surprised {
            look.mouth = .closed
            if early, feeling == .sad || feeling == .tearful { look.brows = .sad }
        }
        return look
    }

    /// Whether a pack draws what the feeling's fuller look stands on. Without it the feeling keeps build 51's look
    /// whole (a look is never half one and half the other in time).
    func fuller(_ face: FaceSet) -> Bool {
        switch feeling {
        case .smile, .happy: face.eyes.contains(.soft)
        case .laughing: face.mouths.contains(.laugh)
        case .delighted: face.eyes.contains(.wide) && face.mouths.contains(.laugh)
        case .teasing: face.mouths.contains(.smirk)
        case .tender: face.eyes.contains(.soft) && face.mouths.contains(.smallSmile)
        case .shy: face.eyes.contains(.lookRight) && face.mouths.contains(.smallSmile)
        case .sad: face.eyes.contains(.lookDown)
        case .tearful: face.eyes.contains(.tears)
        case .surprised: face.mouths.contains(.smallSmile)
        case .cross: face.brows.contains(.cross)
        case .sulky: face.mouths.contains(.pout)
        }
    }

    /// The look at `t` with what `face` draws: the fuller look when the pack has its pictures (`fuller`), else build
    /// 51's; then the trace. Within the fuller look a picture the pack lacks is left out, each channel by itself.
    func look(at t: TimeInterval, face: FaceSet) -> FaceLook {
        let trace = t >= traceFrom
        guard trace || fuller(face) else { return classicLook(feeling, at: t) }
        var look = trace ? traceLook(at: t) : fullLook(at: t)
        if let eyes = look.eyes, !face.eyes.contains(eyes), eyes != .half, eyes != .happyClosed { look.eyes = nil }
        if let brows = look.brows, !face.brows.contains(brows) { look.brows = trace ? nil : classicLook(feeling, at: t).brows }
        // A small smile is drawn as her smile; a smirk or a laugh is the feeling's own and was checked above.
        if let mouth = look.mouth, !face.mouths.contains(mouth), mouth.smiles { (look.mouth, look.mouthOpen) = (.smile, 0) }
        return look
    }

    /// What her eyes do for it at `t`; nil: they are the director's (open, a glance, a blink).
    public func eyes(at t: TimeInterval, face: FaceSet = .classic) -> AliveEyes? {
        guard on(Self.offsets.eyes, at: t) else { return nil }
        return look(at: t, face: face).eyes
    }

    /// The frame with the feeling on it. `calm` (Reduce Motion, Low Power): her face only, nothing moves for it.
    /// `turnLimit`: how far the art lets her head turn, degrees. `face`: what the pack draws (AliveManifest.faceSet).
    /// Her voice keeps her mouth while she speaks.
    public func apply(to frame: AliveFrame, at t: TimeInterval, calm: Bool = false,
                      turnLimit: Double = HeadMotion.rollLimit, face: FaceSet = .classic) -> AliveFrame {
        guard t >= start, t < end, frame.state != .sleeping else { return frame }
        var out = frame
        let look = look(at: t, face: face)
        let blinking = frame.eyes == .closed || frame.eyes == .half
        if on(Self.offsets.eyes, at: t), let eyes = look.eyes {
            if eyes == .happyClosed || !blinking { out.eyes = eyes }
        }
        // Her brows follow her eyes in, and leave with them.
        if on(Self.offsets.brows, at: t) {
            if let brows = look.brows { out.brows = brows }
            if let blush = look.blush { out.blush = blush }
        }
        if on(Self.offsets.mouth, at: t), frame.state != .talking, let mouth = look.mouth {
            let open = look.mouthOpen * min(1, level(at: t, offset: Self.offsets.mouth) / Self.traceLevel)
            // It fades in over the mouth before it: the director's as it arrives, the peak's as it settles.
            let arrived = shownFrom(Self.offsets.mouth)
            let (since, before): (TimeInterval, AliveMouth?) = t >= traceFrom && arrived < traceFrom
                ? (traceFrom, self.look(at: traceFrom - 0.001, face: face).mouth) : (arrived, frame.mouth)
            let mix = min(1, max(0, (t - since) / Self.mouthFade))
            (out.mouth, out.mouthOpen) = (mouth, open)
            (out.mouthFrom, out.mouthMix) = mix < 1 && before != mouth ? (before, mix) : (nil, 1)
            out.jaw = AliveDirector.jaw(mouth, open: open)
        }
        if feeling == .sad || feeling == .tearful, frame.state == .talking, t < traceFrom {
            // Her open mouths are drawn as smiles: sad words are said small from the first, and her mouth rests turned
            // down.
            out.mouth = Self.saidSadly(frame.mouth)
            out.mouthFrom = frame.mouthFrom.map(Self.saidSadly)
            out.jaw = AliveDirector.jaw(out.mouth, open: out.mouthOpen)
        }
        guard !calm, !frame.still else { return out }
        // Her head goes with it, last: tilted as she is tender, down as she is sad, aside as she is shy, up in surprise.
        let e = level(at: t, offset: Self.offsets.body)
        guard e > 0 else { return out }
        let u = t - start
        var roll = 0.0, x = 0.0, y = 0.0
        switch feeling {
        case .smile: roll = 0.6
        case .happy: roll = 1.2
        case .laughing: roll = 0.9
        case .delighted: (roll, y) = (0.9, -0.9 * exp(-u / 0.6))
        case .teasing: (roll, x) = (1.4, 0.3)
        case .tender: (roll, y) = (1.6, 0.4)
        case .shy:
            (roll, x, y) = (-1.4, 0.7, 0.6)
            out.gazeX = frame.gazeX + (TouchReply.shyGlance - frame.gazeX) * e
        case .sad, .tearful:
            (roll, y) = (-0.9, feeling == .tearful ? 1.5 : 1.3)
            out.gazeY = frame.gazeY + (0.3 - frame.gazeY) * e
        case .surprised: y = -1.3 * exp(-u / 0.7)
        case .cross: (roll, y) = (-0.5, 0.3)
        case .sulky:
            (roll, x, y) = (-0.8, -0.6, 0.3)
            out.gazeX = frame.gazeX + (-0.4 - frame.gazeX) * e
        }
        out.headRoll = Self.clamp(frame.headRoll + roll * e, min(turnLimit, HeadMotion.rollLimit))
        out.headX = Self.clamp(frame.headX + x * e, HeadMotion.xLimit)
        out.headY = Self.clamp(frame.headY + y * e, HeadMotion.yLimit)
        // A laugh shakes her a little, and dies down.
        if feeling == .laughing || feeling == .delighted {
            out.bobY -= abs(sin(2 * .pi * 2.1 * u)) * 1.6 * exp(-u / 1.1) * e
        }
        return out
    }

    /// The mouth for a sound said sadly: the round shapes in place of the wide ones.
    static func saidSadly(_ mouth: AliveMouth) -> AliveMouth {
        switch mouth {
        case .a, .o, .laugh: .o
        case .i, .e, .u: .u
        case .closed, .smile, .frown, .pout, .smirk, .smallSmile: .frown
        }
    }

    private static func clamp(_ x: Double, _ limit: Double) -> Double { min(limit, max(-limit, x)) }
}

/// Her mood across minutes: the last turns' feelings, each fading to nothing over ten minutes. It picks her resting
/// mouth, how often she smiles by herself, and how quick her face is. A care episode clears it.
public struct Mood: Sendable, Equatable {
    /// A feeling counts for this long, less each minute.
    public static let lasts: TimeInterval = 600
    public static let glad = 0.3
    public static let low = -0.25
    /// After a sad or cross word she does not smile by herself for this long, whatever came before it.
    public static let noSmileAfterHurt: TimeInterval = 120
    static let kept = 24

    struct Felt: Sendable, Equatable {
        var feeling: Feeling
        var at: TimeInterval
    }

    private var felt: [Felt] = []

    public init() {}

    public mutating func note(_ feeling: Feeling, at t: TimeInterval) {
        felt.removeAll { t - $0.at >= Self.lasts || $0.at > t }
        felt.append(Felt(feeling: feeling, at: t))
        if felt.count > Self.kept { felt.removeFirst(felt.count - Self.kept) }
    }

    public mutating func clear() { felt.removeAll() }

    /// -1 (low) ... 1 (glad) at `t`; 0 with nothing felt in the last ten minutes. The mean of what she felt, each
    /// counting less by the minute and for nothing after ten.
    public func valence(at t: TimeInterval) -> Double {
        var sum = 0.0, count = 0.0
        for one in felt where one.at <= t && t - one.at < Self.lasts {
            sum += (1 - (t - one.at) / Self.lasts) * one.feeling.valence
            count += 1
        }
        return min(1, max(-1, sum / max(1.5, count)))
    }

    /// How quick her face is: 0.85 when she is low, 1.15 when she is glad.
    public func tempo(at t: TimeInterval) -> Double { 1 + 0.15 * valence(at: t) }

    /// A sad or cross word within `noSmileAfterHurt`.
    func hurt(at t: TimeInterval) -> Bool {
        felt.contains { !$0.feeling.smiles && $0.feeling != .surprised && $0.at <= t && t - $0.at < Self.noSmileAfterHurt }
    }

    /// Her mouth at rest in a state whose own is a smile: closed when she is low or was just hurt, else her small smile.
    public func restingMouth(at t: TimeInterval) -> AliveMouth {
        hurt(at: t) || valence(at: t) <= Self.low ? .closed : .smallSmile
    }

    /// How long she waits between smiles of her own, seconds; nil: she does not smile by herself now.
    public func smilesEvery(at t: TimeInterval) -> ClosedRange<Double>? {
        if hurt(at: t) { return nil }
        let v = valence(at: t)
        if v <= Self.low { return nil }
        return v >= Self.glad ? 14...30 : 35...70
    }
}

/// One face's feelings over time: the one she has now, the one it grew from, her smiles of her own, and her mouth at
/// rest. Hold one per visible face; the mood is shared by all of them and handed in.
public struct FaceLife: Sendable, Equatable {
    /// The least time between two big expressions (Feeling.isBig); a second one sooner is shown smaller, or not at all.
    public static let bigGap: TimeInterval = 4
    /// A smile of her own: this long at its peak.
    public static let ownSmile: TimeInterval = 0.7

    /// What the pack draws (AliveManifest.faceSet).
    public var face: FaceSet
    public private(set) var now: FeltFace?
    /// The one being left: it shows until the new one's channels are in.
    public private(set) var before: FeltFace?
    public private(set) var lastBig: TimeInterval = -.infinity
    private var random: AliveRandom
    private var nextOwn: TimeInterval?
    /// Whether the one she has now is a smile of her own (a feeling of a sentence replaces it at once).
    private var own = false

    public init(seed: UInt64 = UInt64.random(in: 0...UInt64.max), face: FaceSet = .classic) {
        random = AliveRandom(seed: seed ^ 0xFACE)
        self.face = face
    }

    /// A sentence of hers starts at `t`, heard for `seconds`, and she feels this about it. nil: a neutral sentence, or
    /// she was stopped: she settles to the trace of the one before. Returns what she shows (a big one too soon after
    /// another is its milder kind, or nothing new).
    @discardableResult
    public mutating func feel(_ feeling: Feeling?, for seconds: TimeInterval, at t: TimeInterval, mood: Mood = Mood()) -> Feeling? {
        guard var feeling else {
            now?.letGo(at: t)
            return nil
        }
        if feeling.isBig {
            if t - lastBig < Self.bigGap, t >= lastBig {
                guard let milder = feeling.milder else { return now?.feeling }
                feeling = milder
            } else {
                lastBig = t
            }
        }
        start(FeltFace(feeling, at: t, for: seconds, tempo: mood.tempo(at: t)), own: false)
        return feeling
    }

    private mutating func start(_ new: FeltFace, own: Bool) {
        before = nil
        // A smile never stays into words that do not smile (sorry ones above all): her face falls at once.
        if var old = now, !old.done(at: new.start), new.feeling.smiles || !old.feeling.smiles {
            old.handOver(at: new.start, tempo: new.tempo)
            before = old
        }
        now = new
        self.own = own
        nextOwn = nil
    }

    /// Nothing of a feeling is left (a care episode, or the face was hidden a long time).
    public mutating func clear() {
        now = nil
        before = nil
        nextOwn = nil
        own = false
    }

    /// Whether a state leaves her face free for a smile of her own and a mouth at rest by her mood.
    static func atRest(_ state: PetState) -> Bool { state == .idle || state == .listeningForWakeWord }

    /// The director's frame with her feelings on it. In care there is none, and what there was is dropped; on the
    /// dimmed Always On still nothing is laid over. `calm` conditions: her face only.
    public mutating func apply(to frame: AliveFrame, at t: TimeInterval, conditions: AliveConditions = AliveConditions(),
                               mood: Mood = Mood(), turnLimit: Double = HeadMotion.rollLimit) -> AliveFrame {
        if conditions.care {
            clear()
            return frame
        }
        if let one = before, one.done(at: t) { before = nil }
        if let one = now, one.done(at: t) { (now, own) = (nil, false) }
        guard !conditions.luminanceReduced, frame.state != .sleeping else { return frame }
        var out = frame
        let resting = Self.atRest(frame.state)
        // Her mouth at rest follows her mood: closed when she is low, a small smile otherwise (a pack without one
        // draws her smile, as before).
        if resting, frame.mouth == .smile {
            let mouth = mood.restingMouth(at: t)
            if mouth == .closed || face.mouths.contains(mouth) {
                (out.mouth, out.mouthOpen, out.mouthFrom, out.mouthMix, out.jaw) = (mouth, 0, nil, 1, 0)
            }
        }
        // A smile of her own, now and then, while nothing else is on her face. Never as a calm still.
        if resting, !conditions.calm, !frame.still, now == nil || (now.map { t >= $0.traceFrom + FeltFace.traceLid } ?? false) {
            if let every = mood.smilesEvery(at: t) {
                if let due = nextOwn, t >= due, t - due < 5 {
                    start(FeltFace(.smile, at: t, for: Self.ownSmile, tempo: mood.tempo(at: t)), own: true)
                } else if nextOwn.map({ t >= $0 || $0 - t > every.upperBound }) ?? true {
                    nextOwn = t + random.uniform(every)
                }
            } else {
                nextOwn = nil
            }
        } else if !resting {
            nextOwn = nil
            // A turn began: a smile of her own gives way to it.
            if own, frame.state != .talking { now?.letGo(at: t) }
        }
        if let before { out = before.apply(to: out, at: t, calm: conditions.calm, turnLimit: turnLimit, face: face) }
        if let now { out = now.apply(to: out, at: t, calm: conditions.calm, turnLimit: turnLimit, face: face) }
        return out
    }
}

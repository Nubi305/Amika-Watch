import Foundation

// While she speaks (MOTION_SPEC "Conversation", rules 3 and 4): the mouth runs ahead of the voice, small beats land
// on stressed syllables, and one gesture, chosen by rule from her reply's intent, starts before the word it goes with.

/// The gestures her replies can carry.
public enum MotionGesture: String, Sendable, CaseIterable {
    case wave, shrug, openPalms, nod, hairTouch
    /// From her mind's tags (GestureTags): a hand raised high, a point forward, a sweep out to the side.
    case handUp, index, side

    public var clip: MotionClip {
        switch self {
        case .handUp: .handUp
        case .index: .index
        case .side: .side
        case .wave: .wave
        case .shrug: .shrug
        case .openPalms: .openPalms
        case .nod: .nod
        case .hairTouch: .hairTouch
        }
    }
}

/// What a reply (or one sentence of it) does, as far as her body goes (BEAT, Cassell 2001: intent picks the gesture).
public enum ReplyIntent: String, Sendable, CaseIterable {
    case greeting, farewell, unsure, agreeing, explaining, shy, plain

    public var gesture: MotionGesture? {
        switch self {
        case .greeting, .farewell: .wave
        case .unsure: .shrug
        case .agreeing: .nod
        case .explaining: .openPalms
        case .shy: .hairTouch
        case .plain: nil
        }
    }
}

/// The rule that reads a reply's words for its intent, and the word its gesture goes with.
public enum GestureRules {
    static let greeting: Set<String> = ["hi", "hello", "hey", "morning", "hiya"]
    static let farewell: Set<String> = ["bye", "goodbye", "goodnight", "night", "later"]
    static let agreeing: Set<String> = ["yes", "yeah", "yep", "exactly", "absolutely", "sure", "agreed", "right"]
    static let unsure: Set<String> = ["maybe", "perhaps", "dunno", "hmm", "guess", "unsure"]
    static let shy: Set<String> = ["aw", "aww", "thanks", "thank", "sweet", "blush"]
    static let explaining: Set<String> = ["because", "so", "first", "means", "here's", "actually", "basically"]

    /// The words of a reply, lowercased, punctuation dropped (an apostrophe kept: "here's").
    public static func words(_ text: String) -> [String] {
        text.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .split(whereSeparator: { !($0.isLetter || $0 == "'") })
            .map(String.init)
    }

    /// The reply's intent and the index of the word that shows it, or (plain, nil). A greeting or a farewell counts
    /// only among the first three words, agreement only as the first; "not sure" is unsure.
    public static func intent(of words: [String]) -> (intent: ReplyIntent, word: Int?) {
        for (i, w) in words.prefix(3).enumerated() {
            if greeting.contains(w) { return (.greeting, i) }
            if farewell.contains(w) { return (.farewell, i) }
        }
        if let first = words.first, agreeing.contains(first) { return (.agreeing, 0) }
        for (i, w) in words.enumerated() {
            if unsure.contains(w) { return (.unsure, i) }
            if w == "sure", i > 0, words[i - 1] == "not" { return (.unsure, i - 1) }
        }
        if let i = words.firstIndex(where: shy.contains) { return (.shy, i) }
        if let i = words.firstIndex(where: explaining.contains) { return (.explaining, i) }
        return (.plain, nil)
    }
}

/// How far her 3D mouth opens (docs/briefs/live-3d.md round 4, item 2). A VRM model's "aa" or "oh" at full weight is
/// the jaw wide open: on the VRoid sample a flat red hole, no teeth or tongue, as the lead saw at 7.97 s of the clip.
/// Real speech rarely opens that far, so each shape is capped near 0.65 and mixed with a neighbour that shapes the lips
/// (aa with ih, oh with ou, ee with ih), and no single weight ever passes `cap`.
public enum MotionMouth {
    /// No mouth weight is ever above this.
    public static let cap = 0.72
    /// Each shape at full strength as the weights it becomes (VRM order: aa ih ou ee oh).
    static let mix: [[Double]] = [
        [0.66, 0.22, 0, 0, 0],     // aa: open, the lips a little wide
        [0, 0.60, 0, 0, 0],        // ih
        [0, 0, 0.62, 0, 0.12],     // ou: rounded, the jaw a little down
        [0, 0.18, 0, 0.60, 0],     // ee: wide, a little open
        [0, 0, 0.18, 0, 0.66],     // oh: open and rounded
    ]

    /// The five weights a plan or a voice asks for (0-1 each, VRM order) as the weights to set: each shape's mix,
    /// the largest contribution to each weight kept, each capped at `cap`.
    public static func blend(_ raw: [Double]) -> [Double] {
        var out = [Double](repeating: 0, count: MotionExpression.mouth.count)
        for (i, w) in raw.enumerated() where i < mix.count && w > 0 {
            for (k, g) in mix[i].enumerated() { out[k] = max(out[k], min(1, w) * g) }
        }
        return out.map { min(cap, $0) }
    }
}

/// One mouth shape over a stretch of her audio (seconds on the same clock as the frames).
public struct VisemeSpan: Sendable, Equatable {
    public var start: TimeInterval
    public var end: TimeInterval
    public var shape: MotionExpression
    /// How open, 0...1.
    public var weight: Double

    public init(start: TimeInterval, end: TimeInterval, shape: MotionExpression, weight: Double = 1) {
        self.start = start
        self.end = end
        self.shape = shape
        self.weight = weight
    }
}

/// A gesture tied to a word: the stroke lands on `wordTime`.
public struct GestureCue: Sendable, Equatable {
    public var gesture: MotionGesture
    public var wordTime: TimeInterval

    public init(gesture: MotionGesture, wordTime: TimeInterval) {
        self.gesture = gesture
        self.wordTime = wordTime
    }
}

/// One turn of her speech, known before it plays (her voice gives every token's time): when the audio starts and
/// ends, its stressed syllables, its mouth shapes, and its gesture.
public struct SpeechPlan: Sendable, Equatable {
    public var start: TimeInterval
    public var end: TimeInterval
    public var stresses: [TimeInterval]
    public var visemes: [VisemeSpan]
    public var gestures: [GestureCue]
    /// The face her mind asked for with a tag (GestureTags), held while she speaks; nil: her state's own.
    public var face: MotionExpression?

    public init(start: TimeInterval, end: TimeInterval, stresses: [TimeInterval] = [], visemes: [VisemeSpan] = [],
                gestures: [GestureCue] = [], face: MotionExpression? = nil) {
        self.start = start
        self.end = end
        self.face = face
        self.stresses = stresses.sorted()
        self.visemes = visemes.sorted { $0.start < $1.start }
        self.gestures = gestures
    }
}

/// The plan as it plays.
struct SpeechLayer: Sendable, Equatable {
    /// The mouth moves this long before the voice (Chandrasekaran 2009: 100-300 ms).
    static let mouthLead: TimeInterval = 0.18
    static let mouthRamp: TimeInterval = 0.06
    /// A gesture starts this long before its word (Morrel-Samuels & Krauss 1992: median 0.75 s, never after).
    static let gestureLead: ClosedRange<Double> = 0.5...1.0
    /// A beat rises over this long to its peak on the stressed syllable, then falls.
    static let beatRise: TimeInterval = 0.2
    static let beatFall: TimeInterval = 0.32

    struct Playing: Sendable, Equatable {
        var clip: MotionClip
        var start: TimeInterval
        var word: TimeInterval
    }

    private var random: AliveRandom
    private(set) var plan: SpeechPlan?
    private(set) var gestures: [Playing] = []
    private var beatSizes: [Double] = []

    init(seed: UInt64) {
        random = motionStream(seed, 8)
    }

    /// Takes a new plan at `now`. A gesture whose word is less than a quarter second away could only start late, so
    /// its stroke moves to the first stressed syllable at least half a second ahead ("Hi!" opens most greetings, and
    /// the wave lands on the next stress instead); with no such stress it is dropped.
    mutating func set(_ plan: SpeechPlan, now: TimeInterval) {
        self.plan = plan
        gestures = plan.gestures.compactMap { cue in
            let lead = random.uniform(Self.gestureLead)
            var word = cue.wordTime
            if word - now < 0.25 {
                guard let later = plan.stresses.first(where: { $0 - now >= Self.gestureLead.lowerBound }) else { return nil }
                word = later
            }
            let start = max(now, word - lead)
            return Playing(clip: cue.gesture.clip, start: start, word: word)
        }
        beatSizes = plan.stresses.map { _ in random.uniform(0.6...1) }
    }

    mutating func clear() {
        plan = nil
        gestures = []
        beatSizes = []
    }

    func speaking(at t: TimeInterval) -> Bool {
        guard let plan else { return false }
        return t >= plan.start - Self.mouthLead - Self.mouthRamp && t < plan.end
    }

    /// The five mouth weights (aa ih ou ee oh) at `t`: each viseme as it will sound `mouthLead` from now.
    func mouth(at t: TimeInterval) -> [Double] {
        var out = [Double](repeating: 0, count: MotionExpression.mouth.count)
        guard let plan else { return out }
        let heard = t + Self.mouthLead
        for span in plan.visemes where span.start - Self.mouthRamp <= heard && span.end + Self.mouthRamp >= heard {
            guard let k = MotionExpression.mouth.firstIndex(of: span.shape) else { continue }
            let w = span.weight * motionEase((heard - span.start + Self.mouthRamp) / Self.mouthRamp)
                * motionEase((span.end + Self.mouthRamp - heard) / Self.mouthRamp)
            out[k] = max(out[k], w)
        }
        return MotionMouth.blend(out)
    }

    /// The beat gestures at `t`: the right forearm lifts and drops with the upper arm a little forward, the hand
    /// flicks, the head dips a little, peaking on each stress (a beat moves the wrist about 5-8 cm).
    func beats(at t: TimeInterval) -> MotionPose {
        var p = MotionPose()
        guard let plan else { return p }
        var b = 0.0
        for (i, s) in plan.stresses.enumerated() where t > s - Self.beatRise && t < s + Self.beatFall {
            let shape = t <= s ? motionEase((t - (s - Self.beatRise)) / Self.beatRise)
                               : 1 - motionEase((t - s) / Self.beatFall)
            b = max(b, shape * beatSizes[i])
        }
        guard b > 0 else { return p }
        p[.rightUpperArm] = BoneAngles(pitch: -5 * b)
        p[.rightLowerArm] = BoneAngles(pitch: 3 * b, yaw: 18 * b)
        p[.rightHand] = BoneAngles(pitch: 10 * b)
        p[.leftLowerArm] = BoneAngles(yaw: -5 * b)
        p[.head] = BoneAngles(pitch: 1.2 * b)
        return p
    }

    /// The gesture playing at `t`: its clip, the clip's own time (the run-up stretched or squeezed so the stroke meets
    /// the word), and its envelope.
    func gesture(at t: TimeInterval) -> (clip: MotionClip, at: TimeInterval, weight: Double)? {
        for g in gestures.reversed() where t >= g.start {
            let lead = g.word - g.start
            let into = t < g.word ? (t - g.start) * g.clip.stroke / lead : g.clip.stroke + (t - g.word)
            let total = lead + (g.clip.length - g.clip.stroke)
            let w = motionEnvelope(t - g.start, length: total, attack: lead * 0.8, release: 0.55)
            if w > 0 { return (g.clip, into, w) }
        }
        return nil
    }
}

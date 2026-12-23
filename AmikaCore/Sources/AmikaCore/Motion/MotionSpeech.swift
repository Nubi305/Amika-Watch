import Foundation

// While she speaks (MOTION_SPEC "Conversation", rules 3 and 4): the mouth runs ahead of the voice, small beats land
// on stressed syllables, and one gesture, chosen by rule from her reply's intent, starts before the word it goes with.

/// The gestures her replies can carry.
public enum MotionGesture: String, Sendable, CaseIterable {
    case wave, shrug, openPalms, nod, hairTouch
    /// From her mind's tags (GestureTags): a hand raised high, a point forward, a sweep out to the side.
    case handUp, index, side
    /// A small laugh, her fingers before her mouth, and a big one.
    case giggle, laugh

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
        case .giggle: .giggle
        case .laugh: .laugh
        }
    }
}

/// What a reply (or one sentence of it) does, as far as her body goes (BEAT, Cassell 2001: intent picks the gesture).
public enum ReplyIntent: String, Sendable, CaseIterable {
    case greeting, farewell, laughing, unsure, agreeing, explaining, shy, plain

    public var gesture: MotionGesture? {
        switch self {
        case .greeting, .farewell: .wave
        case .laughing: .giggle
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
    /// Only written laughter: "that's funny" is no laugh.
    static let laughing: Set<String> = ["haha", "hahaha", "hehe", "heh", "ha"]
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
        if let i = words.firstIndex(where: laughing.contains) { return (.laughing, i) }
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

/// A gesture tied to a word: the stroke lands on `wordTime`, and the hands hold it to `holdUntil` (the end of its
/// phrase) before they drop (take sheet live-3d take 7; TalkingHead's stretched hold, MIT, idea only).
public struct GestureCue: Sendable, Equatable {
    public var gesture: MotionGesture
    public var wordTime: TimeInterval
    /// Nil: the clip's own length after the stroke.
    public var holdUntil: TimeInterval?

    public init(gesture: MotionGesture, wordTime: TimeInterval, holdUntil: TimeInterval? = nil) {
        self.gesture = gesture
        self.wordTime = wordTime
        self.holdUntil = holdUntil
    }
}

/// A word her hands may take up, and when she says it.
public struct WordCue: Sendable, Equatable {
    public enum Word: Sendable, CaseIterable { case herself, you, count, no, unsure }

    public var time: TimeInterval
    public var word: Word

    public init(time: TimeInterval, word: Word) {
        self.time = time
        self.word = word
    }

    private static let words: [String: Word] = {
        var out: [String: Word] = [:]
        for (word, all) in [(Word.herself, ["i", "i'd", "i'll", "i'm", "i've", "me", "my", "mine", "myself"]),
                            (.you, ["you", "you'd", "you'll", "you're", "you've", "your", "yours"]),
                            (.count, ["one", "two", "three", "first", "second", "third", "then", "next", "finally", "lastly", "also"]),
                            (.no, ["no", "not", "never", "nothing", "none", "nobody", "anyway", "don't", "won't", "can't", "isn't"]),
                            (.unsure, ["maybe", "perhaps", "guess", "somehow", "whatever", "whether"])] {
            for w in all { out[w] = word }
        }
        return out
    }()

    /// A word as it is written, its marks taken off.
    static func of(_ written: some StringProtocol) -> Word? {
        let plain = written.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").trimmingCharacters(in: .punctuationCharacters)
        return !plain.isEmpty && plain.allSatisfy(\.isNumber) ? .count : words[plain]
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
    /// Where her lips close for m, b or p: the mouth shut over the open shapes around them.
    public var lips: [ClosedRange<TimeInterval>]
    /// Its phrases, in order; empty: read from the mouth shapes' gaps (VoicePerformance).
    public var phrases: [SpeechPhrase]
    /// Its sentences and what each does (LineMeaning), in order; empty: nothing known of its words.
    public var sentences: [SpokenSentence]
    /// The words her hands may take up, in order.
    public var cues: [WordCue]
    /// The words of it her head goes with (HeadWords), in order: a nod on her yes, a shake on her no.
    public var headWords: [HeadWord]
    /// How her voice moves over it, when its audio was measured (`voiced(by:)`); nil: from the words' timing alone.
    public private(set) var voice: VoiceProsody?

    public init(start: TimeInterval, end: TimeInterval, stresses: [TimeInterval] = [], visemes: [VisemeSpan] = [],
                gestures: [GestureCue] = [], face: MotionExpression? = nil, lips: [ClosedRange<TimeInterval>] = [],
                phrases: [SpeechPhrase] = [], sentences: [SpokenSentence] = [], cues: [WordCue] = [],
                headWords: [HeadWord] = []) {
        self.cues = cues.sorted { $0.time < $1.time }
        self.headWords = headWords.sorted { $0.at < $1.at }
        self.sentences = sentences.sorted { $0.start < $1.start }
        self.phrases = phrases.sorted { $0.start < $1.start }
        self.start = start
        self.end = end
        self.face = face
        self.lips = lips.sorted { $0.lowerBound < $1.lowerBound }
        self.stresses = stresses.sorted()
        self.visemes = visemes.sorted { $0.start < $1.start }
        self.gestures = gestures
    }

    /// The same plan with its audio's measure, moved to where the audio starts.
    public func voiced(by voice: VoiceProsody?) -> SpeechPlan {
        var plan = self
        plan.voice = voice
        plan.voice?.start = start
        return plan
    }

    /// The same plan, its measured voice too, with its audio starting at `t`.
    public func moved(to t: TimeInterval) -> SpeechPlan {
        let d = t - start
        return SpeechPlan(start: t, end: end + d, stresses: stresses.map { $0 + d },
                          visemes: visemes.map { VisemeSpan(start: $0.start + d, end: $0.end + d, shape: $0.shape, weight: $0.weight) },
                          gestures: gestures.map { GestureCue(gesture: $0.gesture, wordTime: $0.wordTime + d, holdUntil: $0.holdUntil.map { $0 + d }) },
                          face: face, lips: lips.map { $0.lowerBound + d...$0.upperBound + d },
                          phrases: phrases.map { SpeechPhrase(start: $0.start + d, end: $0.end + d, asks: $0.asks) },
                          sentences: sentences.map { SpokenSentence(start: $0.start + d, end: $0.end + d, meaning: $0.meaning) },
                          cues: cues.map { WordCue(time: $0.time + d, word: $0.word) },
                          headWords: headWords.map { HeadWord(at: $0.at + d, reason: $0.reason) })
            .voiced(by: voice)
    }
}

/// The plan as it plays.
struct SpeechLayer: Sendable, Equatable {
    /// The mouth's first opening in a plan comes this long before the voice (Chandrasekaran 2009: 100-300 ms).
    static let mouthLead: TimeInterval = 0.18
    static let mouthRamp: TimeInterval = 0.06
    /// Each shape after the first has its own envelope, keyed to its own length d (take sheet live-3d take 2;
    /// TalkingHead, MIT, numbers only): it rises from 2d/3 before its sound, peaks d/2 into it and is gone 3d/2 after
    /// its start, so neighbours overlap. The lips close for m, b and p the same way, to this much of the way shut.
    static let rise = 2.0 / 3, peakAt = 0.5, gone = 1.5
    static let lipsShut = 0.9
    static let longPart: TimeInterval = 0.1
    static let tailMost: TimeInterval = 0.06
    /// A gesture starts this long before its word (Morrel-Samuels & Krauss 1992: median 0.75 s, never after).
    static let gestureLead: ClosedRange<Double> = 0.5...1.0
    /// A gesture's hands drop over this long.
    static let gestureRelease: TimeInterval = 0.55
    /// The longest a gesture's stroke is held to its phrase's end.
    static let longestHold: TimeInterval = 3

    struct Playing: Sendable, Equatable {
        var clip: MotionClip
        var start: TimeInterval
        var word: TimeInterval
        /// After the stroke: how long until the hands are down (the clip's own rest of it, or stretched to the
        /// phrase's end plus the release).
        var after: TimeInterval
        var lead: TimeInterval { word - start }
        var end: TimeInterval { word + after }
        /// The weight rises over this long: a newer gesture fades the one before out over the same time.
        var attack: TimeInterval { lead * 0.8 }
    }

    private var random: AliveRandom
    private(set) var plan: SpeechPlan?
    private(set) var gestures: [Playing] = []
    /// Her hands, head, brows, breath and blinks with the line.
    private(set) var performance: VoicePerformance

    init(seed: UInt64) {
        random = motionStream(seed, 8)
        performance = VoicePerformance(seed: seed)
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
            let own = cue.gesture.clip.length - cue.gesture.clip.stroke
            // A phrase's end before the word (the stroke moved to a later stress) keeps the clip's own length; a hold
            // stretches at most `longestHold` past the word, so a long sentence doesn't freeze her hands.
            let after = cue.holdUntil.flatMap { $0 > word ? min($0, word + Self.longestHold) : nil }
                .map { $0 + Self.gestureRelease - word } ?? own
            return Playing(clip: cue.gesture.clip, start: start, word: word, after: after)
        }
        performance.set(plan, now: now, busy: gestures.map { $0.start - 0.2...max($0.end, $0.start) + 0.2 })
    }

    /// The turn stops at `t`: the mouth closes, her hands and head ease back.
    mutating func clear(at t: TimeInterval) {
        plan = nil
        gestures = []
        performance.stop(at: t)
    }

    mutating func blinksDue(at t: TimeInterval) -> [TimeInterval] { performance.blinksDue(at: t) }

    func speaking(at t: TimeInterval) -> Bool {
        guard let plan else { return false }
        return t >= plan.start - Self.mouthLead - Self.mouthRamp && t < plan.end
    }

    /// How far one sound's envelope is in at `t` (0...1): rising from `start - 2d/3` (or from `opening` when given) to
    /// its peak at `start + d/2`, then falling to 0 at `start + 3d/2`. A sound longer than `longPart` (a held vowel,
    /// a sentence's last) rises over at most `longPart`, holds while it sounds, and is gone `tailMost` after it ends,
    /// so its mouth is not open in the silence after it.
    static func envelope(start: TimeInterval, end: TimeInterval, at t: TimeInterval, opening: TimeInterval? = nil) -> Double {
        let d = max(1e-3, end - start)
        let from = opening ?? start - min(rise * d, longPart)
        let peak = start + min(peakAt * d, longPart), hold = max(peak, end - min(peakAt * d, longPart))
        let to = end + min((gone - 1) * d, tailMost)
        guard t > from, t < to else { return 0 }
        if t <= peak { return motionEase((t - from) / (peak - from)) }
        return t <= hold ? 1 : 1 - motionEase((t - hold) / (to - hold))
    }

    /// How shut the lips are for one m, b or p at `t`: closing from 2d/3 before it, shut at its middle, open again
    /// by its end, so the vowel after it opens on time.
    static func lipsEnvelope(_ lips: ClosedRange<TimeInterval>, at t: TimeInterval) -> Double {
        let d = max(1e-3, lips.upperBound - lips.lowerBound)
        let from = lips.lowerBound - rise * d, peak = lips.lowerBound + peakAt * d
        guard t > from, t < lips.upperBound else { return 0 }
        return t <= peak ? motionEase((t - from) / (peak - from)) : 1 - motionEase((t - peak) / (lips.upperBound - peak))
    }

    private static let shut = [Double](repeating: 0, count: MotionExpression.mouth.count)

    /// The five mouth weights (aa ih ou ee oh) at `t`: each sound's shape on its own envelope, the first opening
    /// `mouthLead` ahead of the voice, and shut where the lips close.
    func mouth(at t: TimeInterval) -> [Double] {
        guard let plan else { return Self.shut }
        var out = Self.shut
        let first = plan.visemes.first
        for span in plan.visemes {
            let d = span.end - span.start
            guard t > span.start - max(Self.rise * d, Self.mouthLead), t < span.end + Self.tailMost,
                  let k = MotionExpression.mouth.firstIndex(of: span.shape) else { continue }
            let opening = span == first ? span.start - Self.mouthLead : nil
            out[k] = max(out[k], span.weight * Self.envelope(start: span.start, end: span.end, at: t, opening: opening))
        }
        var shut = 0.0
        for lips in plan.lips where t > lips.lowerBound - Self.rise * (lips.upperBound - lips.lowerBound) {
            if lips.lowerBound > t + 1 { break }
            shut = max(shut, Self.lipsEnvelope(lips, at: t))
        }
        if shut > 0 { out = out.map { $0 * (1 - Self.lipsShut * shut) } }
        return MotionMouth.blend(out)
    }

    /// The gesture in front at `t`: the newest one showing.
    func gesture(at t: TimeInterval) -> (clip: MotionClip, at: TimeInterval, weight: Double)? {
        gestureLayers(at: t).last
    }

    /// The gestures showing at `t`, oldest first: each clip, its own time (the run-up stretched or squeezed so the
    /// stroke meets the word; after it, the clip's hold stretched to the phrase's end, or the whole rest squeezed
    /// evenly when the phrase is shorter than the clip), and its weight. A newer gesture fades the one before it out
    /// over its own rise, so the newest wins.
    func gestureLayers(at t: TimeInterval) -> [(clip: MotionClip, at: TimeInterval, weight: Double)] {
        var out: [(clip: MotionClip, at: TimeInterval, weight: Double)] = []
        for (i, g) in gestures.enumerated() where t >= g.start && t < g.end {
            let own = g.clip.length - g.clip.stroke
            var into: TimeInterval
            if t < g.word {
                into = (t - g.start) * g.clip.stroke / g.lead
            } else if g.after >= own {
                // Longer than the clip: the extra goes into the hold, before the release.
                let holdEnd = g.end - Self.gestureRelease, clipHoldEnd = g.clip.length - Self.gestureRelease
                into = t < holdEnd
                    ? g.clip.stroke + (t - g.word) * max(0, clipHoldEnd - g.clip.stroke) / max(1e-9, holdEnd - g.word)
                    : clipHoldEnd + (t - holdEnd)
            } else {
                into = g.clip.stroke + (t - g.word) * own / g.after
            }
            var w = motionEnvelope(t - g.start, length: g.lead + g.after, attack: g.attack, release: Self.gestureRelease)
            // Faded out by every newer gesture that has started.
            for newer in gestures[(i + 1)...] where t >= newer.start {
                w *= 1 - motionEase(min(1, (t - newer.start) / max(1e-9, newer.attack)))
            }
            if w > 0 { out.append((g.clip, min(into, g.clip.length), w)) }
        }
        return out
    }
}

import Foundation

// What she feels as she says a sentence, on her drawn face (the person, 2026-12-22, with her art in the app: "she is
// not really moving or showing real emotions"). Her mind tags every sentence with how she says it (BrainSegment.tone:
// `[casual_happy]`). On the iPhone the tag was dropped before it reached her face, so she looked the same whatever she
// said. The tag now travels with the sentence (PhoneBrainTurn, StreamSentence.emotion) and her face shows it as that
// sentence is heard, then lets it go over a few seconds. In a care episode none of this shows (kept(care:)).

/// A feeling her drawn face can show with the eyes and mouths her art has.
public enum Feeling: String, Sendable, CaseIterable, Codable {
    case smile, happy, laughing, tender, shy, sad, surprised, cross

    /// The feeling of a sentence: her mind's tag for it (one of the 69 keys), unless its words are sorry for them,
    /// where a smile would hurt whatever the tag says. nil: neutral.
    public static func of(tone: String, text: String) -> Feeling? {
        if isSorry(text) { return .sad }
        let feeling = byEmotion[emotion(tone)] ?? nil
        // A plain smile is also what her mind guesses for any "!" or "?" it left untagged: never over bad news.
        if feeling == .smile || feeling == .happy, isDismayed(text) { return .sad }
        return feeling
    }

    /// No tag at all, whatever the words: a sentence said plainly (a flagged turn's, and any in care: her face stays
    /// calm, also at "I'm sorry").
    public static let neutralTone = ""

    /// The tag's emotion without how close she speaks: "intimate_very_happy" -> "very_happy".
    static func emotion(_ tone: String) -> String {
        guard !tone.isEmpty else { return "neutral" }
        return BrainReply.resolveEmotion(tone).split(separator: "_", maxSplits: 1).dropFirst().first.map(String.init) ?? "neutral"
    }

    private static let byEmotion: [String: Feeling?] = [
        "neutral": nil, "mumbling": nil,
        "smile": .smile, "happy": .happy, "relieved": .happy,
        "very_happy": .laughing, "playful": .laughing, "laughing": .laughing,
        "caring": .tender, "very_caring": .tender, "protective": .tender,
        "shy": .shy, "very_shy": .shy, "embarrassed": .shy,
        "sad": .sad, "very_sad": .sad, "tearful": .sad, "disappointed": .sad, "tired": .sad, "sleepy": .sad,
        "worried": .sad, "fear": .sad, "anxious": .sad,
        "angry": .cross, "very_angry": .cross, "frustrated": .cross, "cold": .cross, "jealous": .cross,
        "surprise": .surprised,
    ]

    private static let sorry = ["i'm sorry", "im sorry", "i am sorry", "so sorry", "sorry to hear", "sorry you", "sorry about",
                                "that sounds hard", "that sounds rough", "that sounds painful", "must hurt", "must be hard",
                                "rough day", "hard day", "passed away", "your loss", "heartbroken"]

    /// Whether its words are sorry for them (English words only).
    static func isSorry(_ text: String) -> Bool {
        let words = BodyCue.words(text)
        return sorry.contains { words.contains(" \($0) ") }
    }

    private static let dismay = ["oh no", "ouch", "that's awful", "that's terrible", "that's horrible", "that sucks",
                                 "how awful", "poor thing"]

    static func isDismayed(_ text: String) -> Bool {
        let words = BodyCue.words(text)
        return dismay.contains { words.contains(" \($0) ") }
    }

    /// The Bridge's avatar_state for a tag (bridge/emotion.py `avatar_state_for`), so the Watch and the widgets get
    /// from the iPhone's own mind what they get from the Mac's.
    public static func avatarState(tone: String) -> String {
        switch emotion(tone) {
        case "smile", "happy", "very_happy", "playful", "laughing", "relieved", "caring", "very_caring", "shy", "very_shy": "happy"
        case "sad", "very_sad", "tearful", "disappointed", "tired", "sleepy", "worried": "sad"
        case "angry", "very_angry", "frustrated", "cold", "jealous", "protective", "fear", "anxious": "alert"
        case "surprise": "surprised"
        default: "talking"
        }
    }

    /// The gesture that goes with it (BodyClip.swift), if the pack draws one: her hips as she laughs, her hair as she
    /// is shy, a hand on her chest as she cares. The others are her face alone.
    public var cue: BodyCue? {
        switch self {
        case .laughing: .playful
        case .shy: .shy
        case .tender: .thanked
        case .smile, .happy, .sad, .surprised, .cross: nil
        }
    }

    var smiles: Bool {
        switch self {
        case .smile, .happy, .laughing, .tender, .shy: true
        case .sad, .surprised, .cross: false
        }
    }
}

/// How one reply feels as it goes: the tone each sentence goes out with, and how the reply ends. Once she has said she
/// is sorry for them, nothing after it in the same reply smiles ("Oh no, I'm sorry. Want to tell me about it?" ended in
/// ten seconds of a happy bounce: the review of 2026-12-22); being tender is still allowed.
struct ReplyFeeling {
    /// The last sentence that was not neutral.
    private(set) var last = ""
    private var sorry = false

    /// The tone `text` goes out with; "" when neutral.
    mutating func takes(_ text: String, tone: String) -> String {
        guard tone != Feeling.neutralTone else { return "" }
        var said = tone == BrainRules.defaultEmotion ? "" : tone
        let feeling = Feeling.of(tone: tone, text: text)
        if feeling == .sad, Feeling.of(tone: tone, text: "") != .sad { said = "casual_sad" }
        if Feeling.isSorry(text) || Feeling.isDismayed(text) && feeling == .sad {
            sorry = true
        } else if sorry, feeling?.smiles == true, feeling != .tender {
            said = ""
        }
        if !said.isEmpty { last = said }
        return said
    }

    /// Her avatar_state as the reply is over. Tender is no ten seconds of a happy bounce: she stays as she is, and the
    /// tender look her last sentence left fades by itself.
    var ending: String {
        Feeling.of(tone: last, text: "") == .tender ? "talking" : Feeling.avatarState(tone: last)
    }
}

/// How her mind said each sentence of a reply, for the player that gets only its text. Written as her mind gives a
/// segment, read as a sentence goes out.
public final class LineTones: @unchecked Sendable {
    private let lock = NSLock()
    private var lines: [(words: String, tone: String)] = []

    public init() {}

    public func note(_ text: String, _ tone: String) {
        let words = Self.flat(text)
        guard !words.isEmpty else { return }
        lock.withLock { lines.append((words, tone)) }
    }

    /// The tag of the segment this sentence is part of; nil when none of them holds it.
    public func tone(of sentence: String) -> String? {
        let words = Self.flat(sentence)
        guard !words.isEmpty else { return nil }
        return lock.withLock { lines.last { $0.words.contains(words) || words.contains($0.words) }?.tone }
    }

    private static func flat(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

/// A feeling over time, laid over the director's frame (as TouchReply lays its answer): it comes with the sentence,
/// comes and goes in her eyes while she speaks (nobody holds one face), stays a moment after her last word and lets go.
public struct FeltFace: Sendable, Equatable {
    /// How long it stays after the sentence.
    public static let lingers: TimeInterval = 3.2
    public static let rise: TimeInterval = 0.3
    public static let fall: TimeInterval = 0.6
    /// Her lids pass half shut on the way to smiling shut and back, as a blink does.
    static let lid: TimeInterval = 0.07

    public let feeling: Feeling
    public let start: TimeInterval
    /// When the sentence ends.
    public let saidBy: TimeInterval
    public private(set) var end: TimeInterval

    public init(_ feeling: Feeling, at start: TimeInterval, for seconds: TimeInterval) {
        self.feeling = feeling
        self.start = start
        saidBy = start + max(0, seconds)
        end = saidBy + Self.lingers
    }

    /// The next sentence is neutral, or she was stopped: it goes now.
    public mutating func letGo(at t: TimeInterval) { end = min(end, max(t, start) + Self.fall) }

    /// A care episode shows no feeling: one that began before the flag ends at once.
    public func kept(care: Bool) -> Bool { !care }

    public func done(at t: TimeInterval) -> Bool { t >= end }

    /// How much of it shows at `t`, 0...1.
    public func strength(at t: TimeInterval) -> Double {
        guard t >= start, t < end else { return 0 }
        let x = min(1, min((t - start) / Self.rise, (end - t) / Self.fall))
        return x * x * (3 - 2 * x)
    }

    /// What her eyes do for it at `t`; nil: they are the director's (open, a glance, a blink).
    public func eyes(at t: TimeInterval) -> AliveEyes? {
        guard t >= start, t < end else { return nil }
        let u = t - start
        switch feeling {
        case .laughing: return smiling(u, first: 0.1, length: 1.8, every: 3.3)
        case .happy: return smiling(u, first: 0.25, length: 1.1, every: 4.4)
        case .smile: return smiling(t - saidBy + 0.15, first: 0, length: 0.9, every: nil)
        case .tender: return window(u, first: 0.2, length: 2.2, every: 5) == nil ? nil : .half
        case .shy: return window(u, first: 0.1, length: 1.7, every: 5) == nil ? nil : .half
        // Open: her brows, mouth and lowered head are sad. Half shut she looked smug on a person's own art.
        case .sad: return nil
        case .surprised: return u < 1.1 ? .surprised : nil
        case .cross: return nil
        }
    }

    /// How far into a `length`-long moment `u` is; nil between them. None starts that could not end in time.
    private func window(_ u: TimeInterval, first: TimeInterval, length: TimeInterval, every: TimeInterval?) -> TimeInterval? {
        guard u >= first else { return nil }
        let turn = every.map { ((u - first) / $0).rounded(.down) * $0 } ?? 0
        let into = u - first - turn
        guard into < length, start + (u - into) + length <= max(end, start + first + length) else { return nil }
        return into
    }

    private func smiling(_ u: TimeInterval, first: TimeInterval, length: TimeInterval, every: TimeInterval?) -> AliveEyes? {
        guard let into = window(u, first: first, length: length, every: every) else { return nil }
        return into < Self.lid || into > length - Self.lid ? .half : .happyClosed
    }

    /// The frame with the feeling on it. `calm` (Reduce Motion, Low Power): her face only, nothing moves for it.
    /// `turnLimit`: how far the art lets her head turn, degrees. Her voice keeps her mouth while she speaks.
    public func apply(to frame: AliveFrame, at t: TimeInterval, calm: Bool = false,
                      turnLimit: Double = HeadMotion.rollLimit) -> AliveFrame {
        let e = strength(at: t)
        guard e > 0, frame.state != .sleeping else { return frame }
        var out = frame
        let blinking = frame.eyes == .closed || frame.eyes == .half
        if e >= 0.3, let eyes = eyes(at: t) {
            if eyes == .happyClosed || !blinking { out.eyes = eyes }
        }
        if e >= 0.3, frame.state != .talking {
            switch feeling {
            case .smile, .happy, .laughing, .tender, .shy: (out.mouth, out.mouthOpen) = (.smile, 0.15 * e)
            case .sad: (out.mouth, out.mouthOpen) = (.frown, 0)
            case .surprised: (out.mouth, out.mouthOpen) = t - start < 1.1 ? (.o, 0.35) : (.smile, 0)
            case .cross: (out.mouth, out.mouthOpen) = (.closed, 0)
            }
            out.mouthFrom = nil
            out.mouthMix = 1
            out.jaw = AliveDirector.jaw(out.mouth, open: out.mouthOpen)
        }
        if feeling == .sad, frame.state == .talking {
            // Her open mouths are drawn as smiles: sad words are said small from the first, and her mouth rests turned
            // down.
            out.mouth = Self.saidSadly(frame.mouth)
            out.mouthFrom = frame.mouthFrom.map(Self.saidSadly)
            out.jaw = AliveDirector.jaw(out.mouth, open: out.mouthOpen)
        }
        if e >= 0.3 {
            switch feeling {
            case .shy, .tender, .laughing: out.blush = true
            case .sad: (out.blush, out.brows) = (false, .worried)
            case .cross: (out.blush, out.brows) = (false, .focused)
            case .smile, .happy, .surprised: break
            }
        }
        guard !calm, !frame.still else { return out }
        // Her head goes with it: tilted as she is tender, down as she is sad, aside as she is shy, up in surprise.
        let u = t - start
        var roll = 0.0, x = 0.0, y = 0.0
        switch feeling {
        case .smile: roll = 0.6
        case .happy: roll = 1.2
        case .laughing: roll = 0.9
        case .tender: (roll, y) = (1.6, 0.4)
        case .shy:
            (roll, x, y) = (-1.4, 0.7, 0.6)
            out.gazeX = frame.gazeX + (TouchReply.shyGlance - frame.gazeX) * e
        case .sad:
            (roll, y) = (-0.9, 1.3)
            out.gazeY = frame.gazeY + (0.3 - frame.gazeY) * e
        case .surprised: y = -1.3 * exp(-u / 0.7)
        case .cross: (roll, y) = (-0.5, 0.3)
        }
        out.headRoll = Self.clamp(frame.headRoll + roll * e, min(turnLimit, HeadMotion.rollLimit))
        out.headX = Self.clamp(frame.headX + x * e, HeadMotion.xLimit)
        out.headY = Self.clamp(frame.headY + y * e, HeadMotion.yLimit)
        // A laugh shakes her a little, and dies down.
        if feeling == .laughing { out.bobY -= abs(sin(2 * .pi * 2.1 * u)) * 1.6 * exp(-u / 1.1) * e }
        return out
    }

    /// The mouth for a sound said sadly: the round shapes in place of the wide ones.
    static func saidSadly(_ mouth: AliveMouth) -> AliveMouth {
        switch mouth {
        case .a, .o: .o
        case .i, .e, .u: .u
        case .closed, .smile, .frown: .frown
        }
    }

    private static func clamp(_ x: Double, _ limit: Double) -> Double { min(limit, max(-limit, x)) }
}

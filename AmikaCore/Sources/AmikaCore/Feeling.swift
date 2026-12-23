import Foundation

// What she feels as she says a sentence, on her drawn face (the person, 2026-12-22, with her art in the app: "she is
// not really moving or showing real emotions"). Her mind tags every sentence with how she says it (BrainSegment.tone:
// `[casual_happy]`). On the iPhone the tag was dropped before it reached her face, so she looked the same whatever she
// said. The tag now travels with the sentence (PhoneBrainTurn, StreamSentence.emotion) and her face shows it as that
// sentence is heard, then lets it go over a few seconds. In a care episode none of this shows (kept(care:)).

/// A feeling her drawn face can show with the eyes and mouths her art has.
public enum Feeling: String, Sendable, CaseIterable, Codable {
    /// `thinking` comes with her state while she thinks, never with a sentence's tag.
    case smile, happy, laughing, tender, shy, sad, surprised, cross, thinking

    /// Its name in a pack's `feelings` (art/MANIFEST.md "Feelings").
    public var packName: String { self == .laughing ? "laugh" : rawValue }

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
        case .smile, .happy, .sad, .surprised, .cross, .thinking: nil
        }
    }

    var smiles: Bool {
        switch self {
        case .smile, .happy, .laughing, .tender, .shy: true
        case .sad, .surprised, .cross, .thinking: false
        }
    }

    /// Its drawn mouth is open: only before and after her words, and for a moment (FeltFace.openMouth).
    var opensMouth: Bool { self == .laughing || self == .surprised }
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
    /// How long a mouth drawn open (a laugh, surprise) stays open after her last word.
    static let openMouth: TimeInterval = 1.4
    /// Her lids pass half shut on the way to smiling shut and back, as a blink does.
    static let lid: TimeInterval = 0.07

    public let feeling: Feeling
    public private(set) var start: TimeInterval
    /// When the sentence ends.
    public private(set) var saidBy: TimeInterval
    /// When it first came, and how much of it showed as `start` came: the same feeling felt again goes on from there.
    fileprivate var born: TimeInterval
    private var from = 0.0
    public private(set) var end: TimeInterval

    public init(_ feeling: Feeling, at start: TimeInterval, for seconds: TimeInterval) {
        self.feeling = feeling
        self.start = start
        born = start
        saidBy = start + max(0, seconds)
        end = saidBy + Self.lingers
    }

    /// The next sentence is neutral, or she was stopped: it goes now.
    public mutating func letGo(at t: TimeInterval) { end = min(end, max(t, start) + Self.fall) }

    /// The next sentence feels the same: it stays, or comes back from where it was.
    public mutating func goOn(from t: TimeInterval, for seconds: TimeInterval) {
        let now = strength(at: t)
        if now < 1 { (from, start) = (now, t) }
        saidBy = max(saidBy, t + max(0, seconds))
        end = saidBy + Self.lingers
    }

    /// A care episode shows no feeling: one that began before the flag ends at once.
    public func kept(care: Bool) -> Bool { !care }

    public func done(at t: TimeInterval) -> Bool { t >= end }

    /// How much of it shows at `t`, 0...1.
    public func strength(at t: TimeInterval) -> Double {
        guard t >= start, t < end else { return 0 }
        func eased(_ x: Double) -> Double { let k = min(1, max(0, x)); return k * k * (3 - 2 * k) }
        return min(from + (1 - from) * eased((t - start) / Self.rise), eased((end - t) / Self.fall))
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
        case .cross, .thinking: return nil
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

    /// The frame with the feeling on it: what of it shows (`felt`), which the pack's own drawing of it is drawn from
    /// (AliveManifest.drawnPatches), and her head. `calm` (Reduce Motion, Low Power): her face only, nothing moves for
    /// it. `turnLimit`: how far the art lets her head turn, degrees. Her voice keeps her mouth while she speaks: `free`
    /// (0...1) is how much of a mouth drawn open may show; nil: none while she talks, else all.
    public func apply(to frame: AliveFrame, at t: TimeInterval, calm: Bool = false,
                      turnLimit: Double = HeadMotion.rollLimit, free: Double? = nil) -> AliveFrame {
        let e = strength(at: t)
        guard e > 0, frame.state != .sleeping else { return frame }
        var out = frame
        out.feltBefore = frame.felt
        out.felt = FeltShow(feeling: feeling, strength: e, free: free ?? (frame.state == .talking ? 0 : 1),
                            lids: frame.felt?.lids ?? frame.eyes)
        let blinking = frame.eyes == .closed || frame.eyes == .half
        if e >= 0.3, let eyes = eyes(at: t) {
            if eyes == .happyClosed || !blinking { out.eyes = eyes }
        }
        if feeling == .sad, frame.state == .talking {
            // Her open mouths are drawn as smiles: sad words are said small from the first.
            out.mouth = Self.saidSadly(frame.mouth)
            out.mouthFrom = frame.mouthFrom.map(Self.saidSadly)
        }
        guard !calm, !frame.still else { return out }
        // Her head goes with it: tilted as she is tender, down as she is sad, aside as she is shy, up in surprise.
        let u = t - born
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
        case .thinking: break   // her state's own: she looks up (AliveDirector)
        }
        out.headRoll = Self.clamp(frame.headRoll + roll * e, min(turnLimit, HeadMotion.rollLimit))
        out.headX = Self.clamp(frame.headX + x * e, HeadMotion.xLimit)
        out.headY = Self.clamp(frame.headY + y * e, HeadMotion.yLimit)
        // A laugh shakes her a little, and dies down.
        if feeling == .laughing { out.bobY -= abs(sin(2 * .pi * 2.1 * u)) * 1.6 * exp(-u / 1.1) * e }
        return out
    }

    /// The mouth for a sound said sadly: the round shapes in place of the wide ones. At rest it is the feeling's own.
    static func saidSadly(_ mouth: AliveMouth) -> AliveMouth {
        switch mouth {
        case .a, .o: .o
        case .i, .e, .u: .u
        case .closed, .smile, .frown: mouth
        }
    }

    private static func clamp(_ x: Double, _ limit: Double) -> Double { min(limit, max(-limit, x)) }
}

/// How much of a feeling a frame shows (AliveFrame.felt): the pack draws it (AliveManifest.drawnPatches).
public struct FeltShow: Sendable, Equatable {
    public var feeling: Feeling
    /// 0...1, eased in and out.
    public var strength: Double
    /// How much of a mouth drawn open may show, 0...1: none while her voice has her mouth.
    public var free: Double
    /// Her eyes without the feeling, blinks and all.
    public var lids: AliveEyes

    public init(feeling: Feeling, strength: Double, free: Double = 1, lids: AliveEyes = .open) {
        (self.feeling, self.strength, self.free, self.lids) = (feeling, strength, free, lids)
    }
}

/// What she feels from sentence to sentence: one feeling comes as the one before it goes, the same one simply stays, so
/// nothing on her face jumps between two sentences. While she thinks, thinking is what shows. None of it in care.
public struct FeltFaces: Sendable, Equatable {
    public private(set) var now: FeltFace?
    public private(set) var before: FeltFace?
    private var thinking = false
    private var free = 1.0
    private var last: TimeInterval?
    /// How long a mouth drawn open takes to give way to her voice, and to come back.
    static let mouthTime: TimeInterval = 0.18

    public init() {}

    /// A sentence said with `feeling`, heard for `seconds` from `t`; nil: a neutral one, or she was stopped.
    public mutating func feel(_ feeling: Feeling?, for seconds: TimeInterval = 0, at t: TimeInterval) {
        guard let feeling else {
            now?.letGo(at: t)
            return
        }
        if now?.feeling == feeling, now?.done(at: t) == false {
            now?.goOn(from: t, for: seconds)
            return
        }
        // The one that was just going is felt again: it turns back from where it is.
        if var back = before, back.feeling == feeling, !back.done(at: t) {
            back.goOn(from: t, for: seconds)
            (now, before) = (back, now)
            before?.letGo(at: t)
            return
        }
        // Of two still going, the one that shows more is the one seen to go.
        if let leaving = now, leaving.strength(at: t) >= before?.strength(at: t) ?? 0 { before = leaving }
        before?.letGo(at: t)
        now = FeltFace(feeling, at: t, for: seconds)
    }

    /// The frame with what she feels on it. Nothing in care (one that was showing ends at once), nor on the dimmed
    /// Always On still.
    public mutating func apply(to frame: AliveFrame, at t: TimeInterval, conditions: AliveConditions,
                               turnLimit: Double = HeadMotion.rollLimit) -> AliveFrame {
        if conditions.care {
            if now != nil || before != nil || thinking { self = FeltFaces() }
            return frame
        }
        let thinks = frame.state == .thinking
        if thinks, !thinking || now == nil {
            feel(.thinking, for: .infinity, at: t)
        } else if !thinks, now?.feeling == .thinking {
            now?.letGo(at: t)
        }
        thinking = thinks
        if now?.done(at: t) == true { now = nil }
        if before?.done(at: t) == true { before = nil }
        guard now != nil || before != nil else {
            (free, last) = (frame.state == .talking ? 0 : 1, t)
            return frame
        }
        let over = now.map { t > $0.saidBy + FeltFace.openMouth } ?? true
        let step = min(1, max(0, t - (last ?? t)) / Self.mouthTime)
        free = frame.state == .talking || over ? max(0, free - step) : min(1, free + step)
        last = t
        guard !conditions.luminanceReduced else { return frame }
        var out = frame
        // The one that came last is drawn over the other, whichever of them is going: a swap would jump.
        let faces = [before, now].compactMap { $0 }
        for face in faces.count == 2 && faces[0].born > faces[1].born ? faces.reversed() : faces {
            out = face.apply(to: out, at: t, calm: conditions.calm, turnLimit: turnLimit, free: free)
        }
        return out
    }
}

import Foundation

// What she feels as she says a sentence, on her drawn face (the person, 2026-12-22, with her art in the app: "she is
// not really moving or showing real emotions"). Her mind tags every sentence with how she says it (BrainSegment.tone:
// `[casual_happy]`). On the iPhone the tag was dropped before it reached her face, so she looked the same whatever she
// said. The tag now travels with the sentence (PhoneBrainTurn, StreamSentence.emotion) and her face shows it as that
// sentence is heard, then lets it go over a few seconds. In a care episode none of this shows (kept(care:)).

/// A feeling her drawn face can show with the eyes and mouths her art has.
public enum Feeling: String, Sendable, CaseIterable, Codable {
    case smile, happy, laughing, tender, shy, sad, surprised, cross
    /// face-life: feelings a fuller face can tell apart. A pack without the pictures shows `teasing` and `delighted`
    /// as `laughing`, `tearful` as `sad` and `sulky` as `cross`, which is what their tags showed before (FaceLook).
    case teasing, delighted, tearful, sulky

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
        "very_happy": .delighted, "playful": .teasing, "laughing": .laughing,
        "caring": .tender, "very_caring": .tender, "protective": .tender,
        "shy": .shy, "very_shy": .shy, "embarrassed": .shy,
        "sad": .sad, "very_sad": .tearful, "tearful": .tearful, "disappointed": .sad, "tired": .sad, "sleepy": .sad,
        "worried": .sad, "fear": .sad, "anxious": .sad,
        "angry": .cross, "very_angry": .cross, "frustrated": .cross, "cold": .cross, "jealous": .sulky,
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
        case .laughing, .teasing, .delighted: .playful
        case .shy: .shy
        case .tender: .thanked
        case .smile, .happy, .sad, .surprised, .cross, .tearful, .sulky: nil
        }
    }

    var smiles: Bool {
        switch self {
        case .smile, .happy, .laughing, .tender, .shy, .teasing, .delighted: true
        case .sad, .surprised, .cross, .tearful, .sulky: false
        }
    }

    /// What a pack without face-life's pictures shows for it: the feeling its tags had before them.
    var classic: Feeling {
        switch self {
        case .teasing, .delighted: .laughing
        case .tearful: .sad
        case .sulky: .cross
        default: self
        }
    }

    /// A big expression: her whole face changes at once. No more than one every few seconds (FaceLife.bigGap).
    public var isBig: Bool { self == .laughing || self == .delighted || self == .surprised || self == .tearful }

    /// What she shows in place of a big one that comes too soon after another; nil: she stays as she is.
    var milder: Feeling? {
        switch self {
        case .laughing, .delighted: .happy
        case .tearful: .sad
        default: nil
        }
    }

    /// How glad (1) or low (-1) it leaves her, for her mood across minutes (Mood).
    var valence: Double {
        switch self {
        case .laughing, .delighted: 1
        case .happy: 0.8
        case .teasing: 0.7
        case .smile, .tender: 0.5
        case .shy: 0.3
        case .surprised: 0.1
        case .sad: -0.7
        case .tearful: -0.9
        case .cross, .sulky: -0.8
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


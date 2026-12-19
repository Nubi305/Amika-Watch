import Foundation

// Her reply's tone on her 3D face (take sheet live-3d take 3; AIRI's emotion controller, MIT, ideas and numbers only,
// no code): each tone is a set of VRM expressions at full weight and a blend time. A new tone eases every expression
// it or the last one owns from what shows now to its targets (easeInOutCubic), holds 3 s, then eases back to neutral
// and lets go. While it shows, blinks wait, and the mouth belongs to her speech: the tone's mouth part comes back after
// she stops talking.

/// The tone of what she says, as her face shows it.
public enum MotionTone: String, Sendable, CaseIterable {
    case happy, sad, angry, surprised, neutral, think, relaxed

    /// A reply segment's tone key (BrainSegment.tone: the 69 register_emotion keys, "very_" and "casual_" variants
    /// included) as a face and how strong, or nil for a key that shows nothing on the face (whisper, formal, ...).
    public static func of(_ key: String) -> (tone: MotionTone, intensity: Double)? {
        var k = key.lowercased()
        var intensity = 0.8
        if k.hasPrefix("very_") { k.removeFirst(5); intensity = 1 }
        if k.hasPrefix("casual_") { k.removeFirst(7); intensity = 0.6 }
        let words: [(MotionTone, [String])] = [
            (.happy, ["happy", "happiness", "joy", "joyful", "delighted", "excited", "smile", "smiling", "laugh", "laughing",
                      "giggle", "giggling", "amused", "playful", "proud", "grateful", "thankful", "friendly", "warm",
                      "tease", "teasing", "mischievous"]),
            (.sad, ["sad", "sadness", "cry", "crying", "tearful", "hurt", "lonely", "disappointed", "disapointed",
                    "disappoint", "upset", "tired", "sigh", "sulky", "pout", "worried", "worry", "anxious", "anxiety",
                    "afraid", "fear", "fearful", "scared", "nervous"]),
            (.angry, ["angry", "anger", "mad", "furious", "annoyed", "irritated", "frustrated", "grumpy", "jealous",
                      "jealousy", "stern"]),
            (.surprised, ["surprised", "surprise", "suprise", "surprize", "shocked", "alert"]),
            (.think, ["thinking", "thoughtful", "curious", "confused"]),
            (.relaxed, ["relaxed", "calm", "relief", "relieved", "gentle", "soft", "tender", "caring", "sleepy",
                        "intimate", "close", "protective", "protect"]),
            (.neutral, ["neutral", "normal", "serious", "firm", "polite", "formal", "bored", "cold"]),
        ]
        for (tone, list) in words where list.contains(k) { return (tone, intensity) }
        return nil
    }

    /// A face her mind tagged (`[face:]`, GestureTags) as a tone, so the tag gets the tone's blend, hold and paused
    /// blinks; nil for a face that is no tone (the mouth shapes, blink).
    public static func of(face: MotionExpression) -> MotionTone? {
        switch face {
        case .happy: .happy
        case .sad: .sad
        case .angry: .angry
        case .surprised: .surprised
        case .relaxed: .relaxed
        default: nil
        }
    }

    /// AIRI's table: what each tone shows at full strength, and how long it takes to blend in.
    var targets: [(MotionExpression, Double)] {
        switch self {
        case .happy: [(.happy, 0.7), (.aa, 0.2)]
        case .sad: [(.sad, 0.7), (.oh, 0.15)]
        case .angry: [(.angry, 0.7), (.ee, 0.3)]
        case .surprised: [(.surprised, 0.8), (.oh, 0.4)]
        case .relaxed: [(.relaxed, 0.7)]
        // VRM's neutral is the face at rest; "think" is not a VRM 1.0 preset: both show nothing of their own.
        case .neutral, .think: []
        }
    }

    var blendTime: TimeInterval {
        switch self {
        case .happy, .sad, .relaxed: 0.4
        case .angry: 0.3
        case .surprised: 0.15
        case .neutral: 0.6
        case .think: 0.5
        }
    }
}

/// A tone to show from `at` on (a sentence starting): MotionInput.tone. A new value starts a new blend.
public struct MotionToneCue: Sendable, Equatable {
    public var tone: MotionTone
    public var intensity: Double
    public var at: TimeInterval

    public init(tone: MotionTone, intensity: Double = 1, at: TimeInterval) {
        self.tone = tone
        self.intensity = intensity
        self.at = at
    }
}

/// The tone as it shows.
struct EmoteLayer: Sendable, Equatable {
    /// A tone holds this long from when it was set, then eases back to neutral.
    static let hold: TimeInterval = 3
    /// The expressions a tone can own: its face and its mouth part.
    static let owned: [MotionExpression] = [.happy, .sad, .angry, .surprised, .relaxed, .aa, .ee, .oh]
    static let threshold = 0.001

    private(set) var tone: MotionTone?
    private var setAt: TimeInterval = 0
    private var began: TimeInterval = 0
    private var blend: TimeInterval = 1
    private var from = [Double](repeating: 0, count: MotionExpression.allCases.count)
    private var target = [Double](repeating: 0, count: MotionExpression.allCases.count)
    private(set) var value = [Double](repeating: 0, count: MotionExpression.allCases.count)

    /// Showing a tone (or easing back from one).
    var active: Bool { tone != nil }

    /// Whether the face part (not the mouth) shows or is still moving: blinks wait while it is.
    var faceActive: Bool {
        guard active else { return false }
        return Self.owned.filter { !MotionExpression.mouth.contains($0) }.contains {
            target[$0.rawValue] > Self.threshold || abs(value[$0.rawValue] - target[$0.rawValue]) > Self.threshold
        }
    }

    /// Starts `tone` at `t`, from what shows now (`shown`). An intensity of 0 or less changes nothing.
    mutating func set(_ tone: MotionTone, intensity: Double, at t: TimeInterval, shown: [Double]) {
        guard intensity > 0 else { return }
        let k = min(1, intensity)
        from = value
        if !active { for e in Self.owned { from[e.rawValue] = shown[e.rawValue] } }
        target = [Double](repeating: 0, count: MotionExpression.allCases.count)
        for (e, w) in tone.targets { target[e.rawValue] = w * k }
        self.tone = tone
        setAt = t
        began = t
        blend = tone.blendTime
    }

    /// The owned weights at `t`, or nil once neutral has settled and the tone has let go.
    mutating func update(at t: TimeInterval) -> [Double]? {
        guard let tone else { return nil }
        if tone != .neutral, t >= setAt + Self.hold { set(.neutral, intensity: 1, at: setAt + Self.hold, shown: value) }
        let p = min(1, max(0, (t - began) / blend))
        let e = easeInOutCubic(p)
        for o in Self.owned { value[o.rawValue] = from[o.rawValue] + (target[o.rawValue] - from[o.rawValue]) * e }
        if self.tone == .neutral, p >= 1 {
            self.tone = nil
            value = [Double](repeating: 0, count: MotionExpression.allCases.count)
            return nil
        }
        return value
    }

    /// The blend time of the tone showing (the mouth part comes back over it after speech).
    var blendTime: TimeInterval { tone?.blendTime ?? MotionTone.neutral.blendTime }
}

func easeInOutCubic(_ x: Double) -> Double {
    let p = min(1, max(0, x))
    return p < 0.5 ? 4 * p * p * p : 1 - pow(-2 * p + 2, 3) / 2
}

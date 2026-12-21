import Foundation

// She answers touch (docs/briefs/alive-phone.md, step 4; D-27810 being visibly alive). A tap on her: she looks up at
// the person and smiles, or waves. A long press: she comes close (leans in and grows a little) for as long as it is
// held, and walks home if she was out (HomeWander.callHome). A tap in a care episode gets calm, not play: she looks
// at them softly, with no smile and no wave (R-2200: nothing animates in care but calm breathing).
//
// Drawn on the drawn body as much as on a pack: it moves the gaze, the mouth, her right hand and her scale on the
// frame the director made, so it needs no clip. Pure: the face passes the time, and reads the frame back.
//
// Rules, each tested in TouchReplyTests:
// - A tap's answer lasts `tapLength`; a hold's lasts while held and eases out over `release` after.
// - Taps take turns: smile, then wave, then smile (the first tap smiles).
// - A call for attention (alive-phone step 3) lasts `callLength`: she comes close, smiles and waves at once.
// - Care: every touch is `.calm`: eyes on them, nothing else changes (no smile, no hand, no scale).
// - A calm still (Reduce Motion, Always On, Low Power) keeps the smile and the look and drops the moves: a wave
//   becomes a smile, coming close is half as big.
// - While she talks her mouth is her voice's: a touch never takes it.

public enum TouchKind: String, Sendable, Equatable {
    case tap, hold
    /// Not a touch: she calls for their attention (AttentionCall: something of hers rang with the app open).
    case call
}

public enum TouchAnswer: String, Sendable, Equatable, CaseIterable {
    /// She looks up at them and smiles.
    case smile
    /// She looks up, smiles and waves her right hand.
    case wave
    /// She comes close while they hold her.
    case comeClose
    /// She calls for their attention: she comes to the front, close, smiles and waves.
    case callOut
    /// A care episode: her eyes on them, nothing else.
    case calm
}

public struct TouchReply: Sendable, Equatable {
    /// How long a tap's answer shows.
    public static let tapLength: TimeInterval = 1.8
    /// How long her call for attention shows (she walks home first: HomeWander.callHome).
    public static let callLength: TimeInterval = 4
    /// Easing in, and out (a tap's last part; a hold's after it is let go).
    public static let rise: TimeInterval = 0.25
    public static let release: TimeInterval = 0.45
    /// Coming close: she grows this much (half on a calm still).
    public static let closeScale = 0.08
    /// Waves a second, and how far her hand swings (body units).
    public static let waveRate = 2.2
    public static let waveSwing = 10.0
    /// Where she looks when a touch draws her eyes up to them (y up is negative).
    public static let lookUp = -0.25

    public let kind: TouchKind
    public let answer: TouchAnswer
    public let start: TimeInterval
    /// When a hold was let go (nil: still held, or a tap).
    public private(set) var releasedAt: TimeInterval?

    /// `taps`: how many taps came before this one (they take turns: smile, wave, smile...).
    public init(kind: TouchKind, at t: TimeInterval, care: Bool, still: Bool, taps: Int = 0) {
        self.kind = kind
        start = t
        if care {
            answer = .calm
        } else if kind == .hold {
            answer = .comeClose
        } else if kind == .call {
            answer = .callOut
        } else {
            answer = taps % 2 == 1 && !still ? .wave : .smile
        }
    }

    public mutating func letGo(at t: TimeInterval) {
        if kind == .hold, releasedAt == nil { releasedAt = max(t, start) }
    }

    /// How strong the answer is at `t`, 0...1 (0: over, or not yet).
    public func strength(at t: TimeInterval) -> Double {
        guard t >= start else { return 0 }
        let rising = min(1, (t - start) / Self.rise)
        let end: TimeInterval?
        switch kind {
        case .tap: end = start + Self.tapLength
        case .call: end = start + Self.callLength
        case .hold: end = releasedAt.map { $0 + Self.release }
        }
        guard let end else { return smooth(rising) }
        let falling = min(1, max(0, (end - t) / Self.release))
        return smooth(min(rising, falling))
    }

    /// Over: nothing more to draw.
    public func done(at t: TimeInterval) -> Bool {
        switch kind {
        case .tap: return t >= start + Self.tapLength
        case .call: return t >= start + Self.callLength
        case .hold: return releasedAt.map { t >= $0 + Self.release } ?? false
        }
    }

    /// The director's frame with the answer laid over it.
    public func apply(to frame: AliveFrame, at t: TimeInterval) -> AliveFrame {
        let e = strength(at: t)
        guard e > 0 else { return frame }
        var out = frame
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * e }
        // Her eyes come to them: up a little for a smile or a wave, level when she is close or calls, straight on in care.
        let lookY = answer == .smile || answer == .wave ? Self.lookUp : 0
        out.gazeX = mix(frame.gazeX, 0)
        out.gazeY = mix(frame.gazeY, lookY)
        guard answer != .calm else { return out }
        // Her voice owns her mouth while she talks.
        if frame.state != .talking, e >= 0.3 {
            out.mouth = .smile
            out.mouthOpen = 0.15 * e
            out.mouthFrom = nil
            out.mouthMix = 1
            out.jaw = 0
        }
        if answer == .callOut {
            out = Self.comeClose(out, from: frame, e)
        }
        switch answer {
        case .wave where !frame.still && frame.body.clip == nil, .callOut where !frame.still && frame.body.clip == nil:
            let target = ArmPose.raise.targets.right
            let swing = Self.waveSwing * sin(2 * Double.pi * Self.waveRate * (t - start))
            out.body.handRight = VPoint(mix(frame.body.handRight.x, target.x + swing), mix(frame.body.handRight.y, target.y))
            if e >= 0.5 { out.body.handShapeRight = .wave }
            out.body.sleeveSwingRight += 6 * e * sin(2 * Double.pi * Self.waveRate * (t - start))
            out.body.fidget = nil
        case .comeClose:
            out = Self.comeClose(out, from: frame, e)
        default:
            break
        }
        return out
    }

    private static func comeClose(_ out: AliveFrame, from frame: AliveFrame, _ e: Double) -> AliveFrame {
        var close = out
        close.scale = frame.scale * (1 + closeScale * (frame.still ? 0.5 : 1) * e)
        close.body.leanIn = max(frame.body.leanIn, e)
        return close
    }

    private func smooth(_ x: Double) -> Double {
        let c = max(0, min(1, x))
        return c * c * (3 - 2 * c)
    }
}

/// She calls for attention (docs/briefs/alive-phone.md, step 3): with the app open, a line of hers that rings (a
/// speaks-first line within the budget, D-27809, or a reminder that comes due) brings her to the front: she walks home,
/// comes close and waves (TouchReply `.call`) while Home's bubble says it. With the app closed it stays the
/// notification it is (everywhere's work gives it her face). Her other notifications (the hourly, alerts, bedtime,
/// the summary) do not call her.
public enum AttentionCall {
    public static func calls(identifier: String, thread: String) -> Bool {
        identifier.hasPrefix(SpeaksFirstPlan.identifierPrefix)
            || identifier.hasPrefix(ReminderPlan.prefix) || thread == ReminderPlan.threadIdentifier
    }
}

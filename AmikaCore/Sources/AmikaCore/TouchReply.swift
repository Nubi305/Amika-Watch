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
// - Where she is touched (steal sweep #17, idea only): a pat on her head closes her eyes happily once she knows them
//   (`TouchFamiliarity.knows`); before that it makes her shy. Her face: shy (she glances aside and blushes). Her hand:
//   she waves. Elsewhere the taps take turns as above. Care is calm wherever she is touched.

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
    /// A pat on her head from someone she knows: happy closed eyes and a smile.
    case pat
    /// Her face, or her head before she knows them: she glances aside, blushes and smiles a little.
    case shy
}

/// Where on her a touch lands, from its point in her view (-1...1 across it, y down).
public enum TouchArea: String, Sendable, Equatable, CaseIterable {
    case head, face, hand, body

    /// `fullBody`: her whole figure is drawn (head about the top fifth), else her bust (her face about the top 40%).
    public static func at(x: Double, y: Double, fullBody: Bool) -> TouchArea {
        let down = (min(1, max(-1, y)) + 1) / 2   // 0 top ... 1 bottom
        let side = abs(min(1, max(-1, x)))
        if fullBody {
            if down < 0.08 { return .head }
            if down < 0.2 { return .face }
            if down > 0.38, down < 0.6, side > 0.3 { return .hand }
            return .body
        }
        if down < 0.18 { return .head }
        if down < 0.4 { return .face }
        return .body
    }
}

/// How used to their touch she is: touches counted, at most `perDay` a day (a burst of taps is not familiarity).
/// Kept on the phone (key), swept by Delete All. It only grows warmer: it never cools for their being away.
public struct TouchFamiliarity: Codable, Sendable, Equatable {
    public static let key = "amika.touchFamiliarity"
    public static let perDay = 10
    /// She knows them after this many counted touches.
    public static let knowsAfter = 12

    public private(set) var count = 0
    private var day = ""
    private var today = 0

    public init() {}

    public var knows: Bool { count >= Self.knowsAfter }

    /// A touch on `dayKey` (the local day, "yyyy-mm-dd", from the caller).
    public mutating func touched(dayKey: String) {
        if day != dayKey { day = dayKey; today = 0 }
        guard today < Self.perDay else { return }
        today += 1
        count += 1
    }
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
    /// A shy glance aside (gaze x).
    public static let shyGlance = 0.45

    public let kind: TouchKind
    public let answer: TouchAnswer
    public let start: TimeInterval
    /// When a hold was let go (nil: still held, or a tap).
    public private(set) var releasedAt: TimeInterval?

    /// `taps`: how many taps came before this one (they take turns: smile, wave, smile...). `area`: where a tap
    /// landed (nil: anywhere, the turns as before); `knows`: TouchFamiliarity.knows.
    public init(kind: TouchKind, at t: TimeInterval, care: Bool, still: Bool, taps: Int = 0, area: TouchArea? = nil,
                knows: Bool = false) {
        self.kind = kind
        start = t
        if care {
            answer = .calm
        } else if kind == .hold {
            answer = .comeClose
        } else if kind == .call {
            answer = .callOut
        } else {
            switch area {
            case .head: answer = knows ? .pat : .shy
            case .face: answer = .shy
            case .hand: answer = still ? .smile : .wave
            case .body, nil: answer = taps % 2 == 1 && !still ? .wave : .smile
            }
        }
    }

    /// Whether this answer may still show when `care` holds. In care only the calm answer is kept: a smile, wave, pat or
    /// call begun before a flag landed ends at once, so the next frame shows her calm (review-64 MUST 2).
    public func kept(care: Bool) -> Bool { !care || answer == .calm }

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

    /// The director's frame with the answer laid over it. `calm`: Reduce Motion, Low Power or Always On
    /// (AliveConditions.calm). Her frame is not `still` while her mouth follows her voice under them, but she still
    /// makes no wave and comes only half as close (review-64 nit).
    public func apply(to frame: AliveFrame, at t: TimeInterval, calm: Bool = false) -> AliveFrame {
        let still = frame.still || calm
        let e = strength(at: t)
        guard e > 0 else { return frame }
        var out = frame
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * e }
        // Her eyes come to them: up a little for a smile or a wave, level when she is close or calls, straight on in care.
        let lookY = answer == .smile || answer == .wave || answer == .pat ? Self.lookUp : 0
        out.gazeX = mix(frame.gazeX, answer == .shy ? Self.shyGlance : 0)   // shy: she glances aside
        out.gazeY = mix(frame.gazeY, answer == .shy ? 0.15 : lookY)
        guard answer != .calm else { return out }
        if answer == .pat, e >= 0.4 { out.eyes = .happyClosed }
        if answer == .shy, e >= 0.3 { out.blush = true }
        // Her voice owns her mouth while she talks.
        if frame.state != .talking, e >= 0.3 {
            out.mouth = .smile
            out.mouthOpen = 0.15 * e
            out.mouthFrom = nil
            out.mouthMix = 1
            out.jaw = 0
        }
        if answer == .callOut {
            out = Self.comeClose(out, from: frame, e, still: still)
        }
        switch answer {
        case .wave where !still && frame.body.clip == nil, .callOut where !still && frame.body.clip == nil:
            let target = ArmPose.raise.targets.right
            let swing = Self.waveSwing * sin(2 * Double.pi * Self.waveRate * (t - start))
            out.body.handRight = VPoint(mix(frame.body.handRight.x, target.x + swing), mix(frame.body.handRight.y, target.y))
            if e >= 0.5 { out.body.handShapeRight = .wave }
            out.body.sleeveSwingRight += 6 * e * sin(2 * Double.pi * Self.waveRate * (t - start))
            out.body.fidget = nil
        case .comeClose:
            out = Self.comeClose(out, from: frame, e, still: still)
        default:
            break
        }
        return out
    }

    private static func comeClose(_ out: AliveFrame, from frame: AliveFrame, _ e: Double, still: Bool) -> AliveFrame {
        var close = out
        close.scale = frame.scale * (1 + closeScale * (still ? 0.5 : 1) * e)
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

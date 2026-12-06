import Foundation

// Her reply survives a lowered wrist (watch-real, docs/COMPANION_NEXT.md problem 2).
// Every talk_reply message of a turn is a numbered part, text and voice alike. The iPhone keeps the turn's parts
// (ReplyLedger) until the Watch confirms the last one. A part the iPhone could not send because the Watch was not
// reachable is kept; once her text is complete, the whole text goes by transferUserInfo (queued, delivered when the
// Watch app runs) and arrives as a notification. When the Watch app comes back inside a turn, it asks for what it
// missed from the last number it saw (ReplyReceiver). A part seen before is never shown twice.

/// Watch <-> iPhone messages about a reply's parts.
public enum ReplyLinkMessage: Sendable, Equatable {
    /// Watch -> iPhone: send turn `id`'s parts after `after` again (-1: all of them).
    case resume(id: String, after: Int, timestamp: TimeInterval)
    /// Watch -> iPhone: the Watch has every part of turn `id` through `through` (its last part). The iPhone lets go.
    case confirm(id: String, through: Int, timestamp: TimeInterval)

    public static let types: Set<String> = ["reply_resume", "reply_confirm"]

    public var type: String {
        switch self {
        case .resume: "reply_resume"
        case .confirm: "reply_confirm"
        }
    }

    var fields: [String: Any] {
        switch self {
        case .resume(let id, let after, let timestamp): ["id": id, "after": after, "timestamp": timestamp]
        case .confirm(let id, let through, let timestamp): ["id": id, "through": through, "timestamp": timestamp]
        }
    }

    init?(type: String, dictionary d: [String: Any]) {
        let id = d["id"] as? String ?? ""
        guard !id.isEmpty else { return nil }
        let ts = (d["timestamp"] as? NSNumber)?.doubleValue ?? 0
        switch type {
        case "reply_resume":
            guard let after = (d["after"] as? NSNumber)?.intValue else { return nil }
            self = .resume(id: id, after: max(-1, after), timestamp: ts)
        case "reply_confirm":
            guard let through = (d["through"] as? NSNumber)?.intValue, through >= 0 else { return nil }
            self = .confirm(id: id, through: through, timestamp: ts)
        default:
            return nil
        }
    }
}

/// The iPhone's side: numbers each reply part of the current turn and keeps them until the Watch confirms.
public struct ReplyLedger: Sendable {
    /// The turn being kept, nil when none (confirmed, or nothing sent yet).
    public private(set) var turnId: String?
    /// The turn's parts in order, each with its `part` set.
    public private(set) var parts: [TalkReplyChunk] = []
    /// Her text so far, from the parts in order.
    public private(set) var text = ""
    public private(set) var textFinal = false
    /// A part of this turn could not be sent: the Watch was not reachable.
    public private(set) var missedSend = false
    /// The whole text went by transferUserInfo for this turn.
    public private(set) var wholeTextSent = false
    /// The Watch confirmed this turn's last part.
    public private(set) var confirmed = false
    /// The number the whole text went with.
    private var wholePart: Int?
    /// Audio index -> part, so the resend of a lost voice chunk (chunk_missing) keeps its number.
    private var audioParts: [Int: Int] = [:]

    public init() {}

    /// What the iPhone should do with a talk_reply it is about to send.
    public struct Stamped: Sendable, Equatable {
        /// The message to send, numbered.
        public var chunk: TalkReplyChunk
        /// True: the same part went before (a resend); it keeps its number.
        public var resend: Bool
    }

    /// Numbers `chunk` as the next part of its turn. A new turn id forgets the last turn (only one is kept).
    public mutating func stamp(_ chunk: TalkReplyChunk) -> Stamped {
        if chunk.id != turnId { start(chunk.id) }
        if chunk.audioChunk != nil, let part = audioParts[chunk.audioChunkIndex], part < parts.count {
            var again = chunk
            again.part = part
            again.lastPart = parts[part].lastPart
            return Stamped(chunk: again, resend: true)
        }
        var numbered = chunk
        numbered.part = parts.count
        numbered.lastPart = PocketWake.isLast(chunk)
        numbered.wholeText = false
        if chunk.audioChunk != nil { audioParts[chunk.audioChunkIndex] = parts.count }
        parts.append(numbered)
        if !textFinal {
            text += chunk.textChunk
            textFinal = chunk.textIsFinal
        }
        return Stamped(chunk: numbered, resend: false)
    }

    /// The part `part` of turn `id` could not be sent (the Watch was not reachable). Returns the whole-text message
    /// to send by transferUserInfo when it is due now: her text is complete and it has not gone yet. Otherwise nil
    /// (a later drop, once her text is complete, sends it).
    public mutating func dropped(id: String) -> TalkReplyChunk? {
        guard id == turnId, !confirmed else { return nil }
        missedSend = true
        return wholeTextIfDue()
    }

    /// The whole text, once, when a part of the turn was missed while the Watch was away and her text is complete.
    /// Only on a drop: a Watch that is reachable again asks for what it missed itself (ReplyReceiver.resumeAsk).
    private mutating func wholeTextIfDue() -> TalkReplyChunk? {
        guard missedSend, textFinal, !wholeTextSent, !confirmed, let id = turnId, let last = parts.last else { return nil }
        wholeTextSent = true
        let finalPart = parts.first(where: \.textIsFinal) ?? last
        var whole = TalkReplyChunk(id: id, sessionId: finalPart.sessionId, textChunk: text, textIsFinal: true, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true,
                                   avatarState: finalPart.avatarState, fallback: finalPart.fallback, error: finalPart.error,
                                   timestamp: finalPart.timestamp)
        whole.mode = finalPart.mode
        whole.care = finalPart.care
        whole.spokenOnPhone = finalPart.spokenOnPhone
        whole.part = finalPart.part  // the part that completed her text: the whole text stands for every part through it
        wholePart = finalPart.part
        whole.lastPart = true
        whole.wholeText = true
        return whole
    }

    /// The Watch asked for turn `id`'s parts after `after`. Nil when the turn is not kept (another turn, or none).
    public func resend(id: String, after: Int) -> [TalkReplyChunk]? {
        guard id == turnId, !confirmed else { return nil }
        return parts.filter { ($0.part ?? -1) > after }
    }

    /// The Watch has every part through `through`. The kept parts go once that is the last.
    public mutating func confirm(id: String, through: Int) {
        guard id == turnId, let last = parts.last else { return }
        let lastConfirmed = last.lastPart && through >= last.part ?? .max
        let wholeConfirmed = wholeTextSent && through >= wholePart ?? .max
        guard lastConfirmed || wholeConfirmed else { return }
        confirmed = true
        parts = []
        audioParts = [:]
        text = ""
    }

    private mutating func start(_ id: String) {
        self = ReplyLedger()
        turnId = id
    }
}

/// The Watch's side: which parts of the current turn came, which are duplicates, what to ask for, when to confirm.
public struct ReplyReceiver: Sendable, Equatable {
    public private(set) var turnId = ""
    /// Parts seen in this turn.
    public private(set) var seen: Set<Int> = []
    /// The number of the last part, once it came.
    public private(set) var lastPart: Int?
    /// The whole text came: the turn's reply is complete whatever parts were missed.
    public private(set) var wholeTextCame = false
    /// The last confirm sent, so it goes once.
    public private(set) var confirmedThrough: Int?

    public init() {}

    public enum Decision: Sendable, Equatable {
        /// New: show or play it.
        case take
        /// Seen before (a resend, or the whole text after the parts): not shown again.
        case duplicate
        /// For another turn.
        case otherTurn
    }

    /// A new turn begins on the Watch.
    public mutating func begin(_ id: String) {
        self = ReplyReceiver()
        turnId = id
    }

    public mutating func receive(_ chunk: TalkReplyChunk) -> Decision {
        guard chunk.id == turnId, !turnId.isEmpty else { return .otherTurn }
        if complete { return .duplicate }
        guard let part = chunk.part else { return .take }  // an older iPhone: no numbers, taken as before
        if chunk.wholeText {
            wholeTextCame = true
            lastPart = part
            return .take
        }
        guard seen.insert(part).inserted else { return .duplicate }
        if chunk.lastPart { lastPart = part }
        return .take
    }

    /// Every part through the last came (or the whole text did).
    public var complete: Bool {
        if wholeTextCame { return true }
        guard let lastPart else { return false }
        return (0...lastPart).allSatisfy(seen.contains)
    }

    /// The highest number with every part before it seen; -1 when part 0 is missing.
    public var contiguousThrough: Int {
        var n = -1
        while seen.contains(n + 1) { n += 1 }
        return n
    }

    /// The ask when the Watch app comes back inside a turn: parts after the last contiguous one. Nil when nothing is
    /// missing or there is no turn.
    public func resumeAsk(at now: TimeInterval) -> ReplyLinkMessage? {
        guard !turnId.isEmpty, !complete else { return nil }
        return .resume(id: turnId, after: contiguousThrough, timestamp: now)
    }

    /// The confirm to send once the turn is complete; once.
    public mutating func confirmIfComplete(at now: TimeInterval) -> ReplyLinkMessage? {
        guard complete, let last = lastPart, confirmedThrough != last else { return nil }
        confirmedThrough = last
        return .confirm(id: turnId, through: last, timestamp: now)
    }
}

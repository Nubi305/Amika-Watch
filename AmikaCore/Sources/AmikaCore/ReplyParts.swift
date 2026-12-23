import Foundation

// Her reply survives a lowered wrist, a dropped send and a relaunch (watch-real, docs/COMPANION_NEXT.md problem 2).
// Every talk_reply message of a turn is a numbered part, text and voice alike. The iPhone keeps the turn's parts
// (ReplyLedger) until the Watch confirms the last one. The Watch (ReplyReceiver) assembles her text by number, asks
// for what it is missing as soon as a number is skipped or the parts stall, and never shows or plays a part twice.
// When a part could not be sent because the Watch was not reachable, the whole text goes by transferUserInfo
// (queued, delivered when the Watch app runs) once her text is complete. The rules that keep the two in order:
//  - The whole text never ends a turn while a part can still come: only when the iPhone says it has nothing more
//    (reply_gone), or the Watch's ask went unanswered for `ReplyReceiver.answerWait`.
//  - Voice older than `ReplyLedger.voiceMaxAge` is never resent: its part comes with an empty voice that only holds
//    its place (`voiceDropped`), so the Watch's voice queue moves on and her text still arrives.
//  - A new turn forgets the last one on both sides: its unplayed voice is dropped.
//  - The Watch keeps the open turn's id and how far it got (numbers, never words) across a relaunch; the iPhone keeps
//    the turn's text (never voice) across its own.
//  - The crisis card is part of the reply, not of one chunk (Round 34, 34-1/34-2/34-4): care, mode and fallback go
//    on every part once known, on every resend, with the whole text and with the kept text; the Watch shows the
//    card when any part or the whole text carried it (`ReplyReceiver.care`). The stream puts the turn's verdict on
//    its first part already (37-1, StreamRelay), so a reply cut before its last part keeps its card too.

/// Watch <-> iPhone messages about a reply's parts.
public enum ReplyLinkMessage: Sendable, Equatable {
    /// Watch -> iPhone: send turn `id`'s parts after `after` again (-1: all of them). Voice chunks up to index
    /// `voiceAfter` come without their voice: the Watch had handed them to its player before a relaunch (-1: none).
    case resume(id: String, after: Int, voiceAfter: Int, timestamp: TimeInterval)
    /// Watch -> iPhone: the Watch has every part of turn `id` through `through` (its last part). The iPhone lets go.
    case confirm(id: String, through: Int, timestamp: TimeInterval)
    /// iPhone -> Watch: the iPhone keeps nothing more of turn `id` (another turn began, it was confirmed, or the
    /// iPhone app was relaunched with nothing kept). No part will come.
    case gone(id: String, timestamp: TimeInterval)

    public static let types: Set<String> = ["reply_resume", "reply_confirm", "reply_gone"]

    public var type: String {
        switch self {
        case .resume: "reply_resume"
        case .confirm: "reply_confirm"
        case .gone: "reply_gone"
        }
    }

    var fields: [String: Any] {
        switch self {
        case .resume(let id, let after, let voiceAfter, let timestamp):
            var d: [String: Any] = ["id": id, "after": after, "timestamp": timestamp]
            if voiceAfter >= 0 { d["voice_after"] = voiceAfter }
            return d
        case .confirm(let id, let through, let timestamp): return ["id": id, "through": through, "timestamp": timestamp]
        case .gone(let id, let timestamp): return ["id": id, "timestamp": timestamp]
        }
    }

    init?(type: String, dictionary d: [String: Any]) {
        let id = d["id"] as? String ?? ""
        guard !id.isEmpty else { return nil }
        let ts = (d["timestamp"] as? NSNumber)?.doubleValue ?? 0
        switch type {
        case "reply_resume":
            guard let after = (d["after"] as? NSNumber)?.intValue else { return nil }
            let voiceAfter = (d["voice_after"] as? NSNumber)?.intValue ?? -1
            self = .resume(id: id, after: max(-1, after), voiceAfter: max(-1, voiceAfter), timestamp: ts)
        case "reply_confirm":
            guard let through = (d["through"] as? NSNumber)?.intValue, through >= 0 else { return nil }
            self = .confirm(id: id, through: through, timestamp: ts)
        case "reply_gone":
            self = .gone(id: id, timestamp: ts)
        default:
            return nil
        }
    }
}

/// The iPhone's side: numbers each reply part of the current turn and keeps them until the Watch confirms.
public struct ReplyLedger: Sendable {
    /// Voice older than this never plays (a relaunched or long-away Watch must not play stale voice).
    public static let voiceMaxAge: TimeInterval = 60
    /// Voice is resent only while younger than this, so it has played before `voiceMaxAge`; the Watch also silences
    /// voice it held through a suspension this long.
    public static let voiceServeWithin: TimeInterval = 50
    /// The kept voice is bounded: past this, the oldest voice is let go first (its part keeps its place).
    public static let maxVoiceBytes = 2_000_000

    /// The turn being kept, nil when none (confirmed, or nothing sent yet).
    public private(set) var turnId: String?
    /// The turn's parts in order, each with its `part` set.
    public private(set) var parts: [TalkReplyChunk] = []
    /// When each part was stamped (the iPhone's clock).
    private var stampedAt: [TimeInterval] = []
    /// Her text so far, from the parts in order.
    public private(set) var text = ""
    public private(set) var textFinal = false
    /// A part of this turn could not be sent while the Watch was not reachable.
    public private(set) var missedSend = false
    /// The whole text went by transferUserInfo for this turn.
    public private(set) var wholeTextSent = false
    /// The Watch confirmed this turn's last part.
    public private(set) var confirmed = false
    /// Rebuilt from `Kept` after the iPhone app was relaunched: text only, nothing more will be stamped.
    public private(set) var restored = false
    /// The voice bytes kept now.
    public private(set) var voiceBytes = 0
    /// The number the whole text went with.
    private var wholePart: Int?
    /// Audio index -> part, so the resend of a lost voice chunk (chunk_missing) keeps its number.
    private var audioParts: [Int: Int] = [:]
    /// The reply's own marks, from whichever part carried them (care rides on the last chunk, StreamRelay): they go
    /// on every part sent or resent after, and with the whole text and the kept text.
    public private(set) var care: CareNotice?
    public private(set) var mode: ReplyMode = .full
    public private(set) var fallback = false
    /// The reply's error ("interrupted", ...), for the whole text and the kept text.
    public private(set) var error = ""
    /// The stop phrase that took the turn (a StopEnding), for the whole text and the kept text: the Watch tells "stop"
    /// from "that's all" by it, after a lost send or an iPhone relaunch too.
    public private(set) var stopPhrase: StopPhrase.Outcome?

    /// Reviewer 51-4: a part of this turn was stamped `onDisk: false` (Delete All's fixed line): the turn is kept in
    /// memory only, for the Watch's resend, and `kept` is nil, so nothing of it is written to the iPhone's disk.
    public private(set) var memoryOnly = false

    /// Message E (care-after): a late flag took this turn's words back: its fixed line is all that is kept of it, and
    /// anything of the reply that still comes goes out as that line again, so the mind's words are never sent, resent,
    /// put in the whole text or kept on disk after it.
    private var late: TalkReplyChunk?

    public init() {}

    /// Takes the reply's marks from a part.
    private mutating func note(_ chunk: TalkReplyChunk) {
        if let c = chunk.care { care = TurnVerdicts.stronger(care, c) }  // a card once known is never taken back
        if chunk.mode != .full { mode = chunk.mode }
        fallback = fallback || chunk.fallback
        if !chunk.error.isEmpty { error = chunk.error }
        if let stop = chunk.stopPhrase { stopPhrase = stop }
    }

    /// A part as it goes out: with the reply's care, mode and fallback, whichever part brought them.
    private func dressed(_ chunk: TalkReplyChunk) -> TalkReplyChunk {
        var out = chunk
        out.care = TurnVerdicts.stronger(out.care, care)
        if out.mode == .full { out.mode = mode }
        out.fallback = out.fallback || fallback
        return out
    }

    /// What the iPhone should do with a talk_reply it is about to send.
    public struct Stamped: Sendable, Equatable {
        /// The message to send, numbered.
        public var chunk: TalkReplyChunk
        /// True: the same part went before (a resend); it keeps its number.
        public var resend: Bool
    }

    /// Numbers `chunk` as the next part of its turn. A new turn id forgets the last turn (only one is kept): its
    /// unsent and unconfirmed voice is dropped.
    /// `onDisk: false` makes the whole turn memory-only (`memoryOnly`) until the next turn.
    public mutating func stamp(_ chunk: TalkReplyChunk, at now: TimeInterval = Date().timeIntervalSince1970,
                               onDisk: Bool = true) -> Stamped {
        if chunk.lateFlag, let turnId, chunk.id != turnId, !confirmed, !parts.isEmpty {
            return Stamped(chunk: chunk, resend: false)  // an older turn's: the running turn's parts stay kept
        }
        if chunk.id != turnId { start(chunk.id) }
        if !onDisk { memoryOnly = true }
        prune(at: now)
        note(chunk)
        if chunk.lateFlag { return Stamped(chunk: takenBack(chunk, at: now), resend: false) }
        if late != nil, let line = parts.last { return Stamped(chunk: dressed(line), resend: true) }
        if chunk.audioChunk != nil, let part = audioParts[chunk.audioChunkIndex], part < parts.count {
            var again = chunk
            again.part = part
            again.lastPart = parts[part].lastPart
            if parts[part].voiceDropped {  // its voice was let go (too old, or over the bound): only its place
                again.audioChunk = Data()
                again.voiceDropped = true
            }
            return Stamped(chunk: dressed(again), resend: true)
        }
        var numbered = chunk
        numbered.part = parts.count
        numbered.lastPart = PocketWake.isLast(chunk)
        numbered.wholeText = false
        if chunk.audioChunk != nil { audioParts[chunk.audioChunkIndex] = parts.count }
        parts.append(numbered)
        stampedAt.append(now)
        voiceBytes += chunk.audioChunk?.count ?? 0
        if !textFinal {
            text += chunk.textChunk
            textFinal = chunk.textIsFinal
        }
        boundVoice()
        return Stamped(chunk: dressed(numbered), resend: false)
    }

    /// The one part that stands for the turn from now on: the fixed line, last and whole.
    private mutating func takenBack(_ chunk: TalkReplyChunk, at now: TimeInterval) -> TalkReplyChunk {
        var line = chunk
        line.part = max(parts.last?.part ?? -1, wholePart ?? -1) + 1
        line.lastPart = true
        line.wholeText = false
        late = line
        parts = [line]
        stampedAt = [now]
        audioParts = [:]
        voiceBytes = 0
        (text, textFinal) = (line.textChunk, true)
        (wholeTextSent, wholePart, confirmed) = (false, nil, false)
        return dressed(line)
    }

    /// A part of turn `id` could not be sent. `reachable`: whether the Watch counted as reachable then. Returns the
    /// whole-text message to send by transferUserInfo when it is due now: the Watch is away, her text is complete and
    /// it has not gone yet. With the Watch reachable (one failed send while it is awake) nothing goes by
    /// transferUserInfo: the Watch sees the skipped number and asks for it, and her voice is not cut. Except when
    /// the failed part was the turn's last (`lastPart`, Round 34-3): no later part shows the Watch a gap, so a
    /// one-part reply would never be asked for; the whole text goes, and the Watch asks for whatever it still lacks.
    public mutating func dropped(id: String, lastPart: Bool = false, reachable: Bool = false) -> TalkReplyChunk? {
        guard id == turnId, !confirmed, !reachable || lastPart else { return nil }
        missedSend = true
        return wholeTextIfDue()
    }

    /// The whole text, once, when a part of the turn was missed while the Watch was away and her text is complete.
    private mutating func wholeTextIfDue() -> TalkReplyChunk? {
        guard missedSend, textFinal, !wholeTextSent, !confirmed, let id = turnId, let last = parts.last else { return nil }
        wholeTextSent = true
        let finalPart = parts.first(where: \.textIsFinal) ?? last
        var whole = TalkReplyChunk(id: id, sessionId: finalPart.sessionId, textChunk: text, textIsFinal: true, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true,
                                   avatarState: finalPart.avatarState, fallback: fallback, error: error,
                                   timestamp: finalPart.timestamp)
        whole.mode = mode
        whole.care = care
        whole.spokenOnPhone = finalPart.spokenOnPhone
        whole.stopPhrase = finalPart.stopPhrase ?? stopPhrase  // a stop ending sent whole still says which phrase took the turn
        whole.part = finalPart.part  // the part that completed her text: the whole text stands for every part through it
        wholePart = finalPart.part
        whole.lastPart = false
        whole.wholeText = true
        whole.lateFlag = late != nil  // taken after her text was final too
        return whole
    }

    /// The iPhone's answer to an ask.
    public enum Resend: Sendable, Equatable {
        case parts([TalkReplyChunk])
        /// Nothing kept for that turn: send `ReplyLinkMessage.gone`.
        case gone
    }

    /// The Watch asked for turn `id`'s parts after `after`. Voice up to index `voiceAfter`, and voice older than
    /// `voiceServeWithin`, comes empty, holding its place. A ledger restored after a relaunch sends her kept text as
    /// the whole text first. `underWay`: the iPhone is still at work on that turn. With no part of it yet there is
    /// nothing to send, and "gone" would end a turn whose answer is coming.
    public mutating func resend(id: String, after: Int, voiceAfter: Int = -1, underWay: Bool = false,
                                at now: TimeInterval = Date().timeIntervalSince1970) -> Resend {
        if underWay, id != turnId { return .parts([]) }
        guard id == turnId, !confirmed else { return .gone }
        prune(at: now)
        var out: [TalkReplyChunk] = []
        if restored, let whole = restoredWholeText() { out.append(whole) }
        return .parts(out + parts.filter { ($0.part ?? -1) > after }.map { kept in
            let part = dressed(kept)
            guard part.audioChunkIndex <= voiceAfter, part.audioChunk != nil, !part.voiceDropped else { return part }
            var placeOnly = part
            placeOnly.audioChunk = Data()
            placeOnly.voiceDropped = true
            return placeOnly
        })
    }

    /// The Watch has every part through `through`. The kept parts go once that is the last.
    public mutating func confirm(id: String, through: Int) {
        guard id == turnId, let last = parts.last else { return }
        let lastConfirmed = last.lastPart && through >= last.part ?? .max
        let wholeConfirmed = wholeTextSent && through >= wholePart ?? .max
        guard lastConfirmed || wholeConfirmed else { return }
        confirmed = true
        parts = []
        stampedAt = []
        audioParts = [:]
        text = ""
        voiceBytes = 0
    }

    // MARK: - across an iPhone relaunch: her text, never her voice

    /// What the iPhone keeps on disk for an unconfirmed turn: its id and her text by part. No voice.
    public struct Kept: Codable, Sendable, Equatable {
        public struct Entry: Codable, Sendable, Equatable {
            public var text: String
            public var textIsFinal: Bool
            /// The voice index this part carried, nil for a text part.
            public var audioIndex: Int?
            public var audioIsFinal: Bool
            public var lastPart: Bool
        }
        public var id: String
        public var sessionId: String
        public var avatarState: String
        public var entries: [Entry]
        /// The reply's marks (Round 34-2): the crisis card survives an iPhone relaunch with her text. Absent in what
        /// an older build kept.
        public var care: CareNotice?
        public var mode: ReplyMode?
        public var fallback: Bool?
        public var error: String?
        /// The stop phrase's raw value (StopPhrase.Outcome), when a stop phrase took the turn. Absent before 38-9.
        public var stopPhrase: String?
        /// Message E: the text is the fixed line that took her words back. Absent before it.
        public var late: Bool?
    }

    /// The turn to keep across a relaunch; nil when there is none (confirmed, or nothing sent).
    public var kept: Kept? {
        guard let turnId, !confirmed, !memoryOnly, let first = parts.first else { return nil }
        return Kept(id: turnId, sessionId: first.sessionId, avatarState: parts.last?.avatarState ?? first.avatarState,
                    entries: parts.map {
                        Kept.Entry(text: $0.textChunk, textIsFinal: $0.textIsFinal, audioIndex: $0.audioChunk == nil ? nil : $0.audioChunkIndex,
                                   audioIsFinal: $0.audioIsFinal, lastPart: $0.lastPart)
                    }, care: care, mode: mode, fallback: fallback, error: error, stopPhrase: stopPhrase?.rawValue, late: late == nil ? nil : true)
    }

    /// The iPhone app was relaunched inside a turn: her text as it was kept, every voice only holding its place, and,
    /// when the last part had not gone, a closing part that ends the turn with the text kept (the reply that was
    /// being made is gone with the old app; nothing more is said than what was kept).
    public init(restoring kept: Kept, at now: TimeInterval = Date().timeIntervalSince1970) {
        turnId = kept.id
        restored = true
        care = kept.care
        mode = kept.mode ?? .full
        fallback = kept.fallback ?? false
        error = kept.error ?? ""
        stopPhrase = kept.stopPhrase.flatMap(StopPhrase.Outcome.init(rawValue:))
        var nextAudio = 0
        for (i, entry) in kept.entries.enumerated() {
            var part = TalkReplyChunk(id: kept.id, sessionId: kept.sessionId, textChunk: entry.text, textIsFinal: entry.textIsFinal,
                                      audioChunk: entry.audioIndex == nil ? nil : Data(), audioChunkIndex: entry.audioIndex ?? 0,
                                      audioTotalChunks: -1, audioIsFinal: entry.audioIsFinal, avatarState: kept.avatarState,
                                      fallback: false, error: "", timestamp: now)
            part.part = i
            part.lastPart = entry.lastPart
            part.voiceDropped = entry.audioIndex != nil
            if kept.late == true {
                part.lateFlag = true
                late = part
            }
            // A stopped turn's end, resent as it went: "interrupted" and its phrase (a copy kept before 38-9 has no
            // phrase: the Watch takes it as a Stop tap).
            if stopPhrase != nil || error == "interrupted", entry.textIsFinal {
                part.error = error
                part.stopPhrase = stopPhrase
            }
            if let index = entry.audioIndex {
                audioParts[index] = i
                nextAudio = max(nextAudio, index + 1)
            }
            parts.append(part)
            stampedAt.append(now)
            if !textFinal {
                text += entry.text
                textFinal = entry.textIsFinal
            }
        }
        if !(parts.last?.lastPart ?? false) {
            var closing = TalkReplyChunk(id: kept.id, sessionId: kept.sessionId, textChunk: "", textIsFinal: true, audioChunk: Data(),
                                         audioChunkIndex: nextAudio, audioTotalChunks: nextAudio + 1, audioIsFinal: true,
                                         avatarState: kept.avatarState, fallback: false, error: "", timestamp: now)
            closing.part = parts.count
            closing.lastPart = true
            closing.voiceDropped = true
            audioParts[nextAudio] = parts.count
            parts.append(closing)
            stampedAt.append(now)
            textFinal = true
        }
    }

    /// After a relaunch: her kept text as the whole text, numbered with the part that completed it.
    private func restoredWholeText() -> TalkReplyChunk? {
        guard let id = turnId, let final = parts.first(where: \.textIsFinal), !text.isEmpty else { return nil }
        var whole = TalkReplyChunk(id: id, sessionId: final.sessionId, textChunk: text, textIsFinal: true, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: final.avatarState,
                                   fallback: fallback, error: error, timestamp: final.timestamp)
        whole.mode = mode
        whole.care = care
        whole.stopPhrase = stopPhrase
        whole.part = final.part
        whole.wholeText = true
        whole.lateFlag = late != nil
        return whole
    }

    // MARK: -

    private mutating func start(_ id: String) {
        self = ReplyLedger()
        turnId = id
    }

    /// Lets go of voice older than `voiceMaxAge`: its part keeps its place, with an empty voice.
    private mutating func prune(at now: TimeInterval) {
        for i in parts.indices where now - stampedAt[i] >= Self.voiceServeWithin {
            dropVoice(at: i)
        }
    }

    /// Keeps the voice under `maxVoiceBytes`, letting go of the oldest first.
    private mutating func boundVoice() {
        var i = 0
        while voiceBytes > Self.maxVoiceBytes, i < parts.count {
            dropVoice(at: i)
            i += 1
        }
    }

    private mutating func dropVoice(at i: Int) {
        guard let audio = parts[i].audioChunk, !audio.isEmpty else { return }
        voiceBytes -= audio.count
        parts[i].audioChunk = Data()
        parts[i].voiceDropped = true
    }
}

/// The Watch's side: which parts of the current turn came, her text by number, what to ask for, when to confirm, and
/// when the whole text may end the turn. WatchViewModel and the link simulation in the tests call exactly this.
public struct ReplyReceiver: Sendable, Equatable {
    /// After the last part (or the last ask), how long before the Watch asks for what is missing. Under her voice's
    /// gap skip (PlaybackBuffer.gapSkipAfter) plus the speaking grace, so a lost part is back before the turn ends.
    public static let askAfter: TimeInterval = 1
    /// The longest wait between asks while nothing new comes (doubling from `askAfter`).
    public static let askAtMost: TimeInterval = 4
    /// With the whole text here: an ask unanswered this long means no part can come, and the turn ends with it.
    public static let answerWait: TimeInterval = 5
    /// A relaunched Watch reopens a turn only this young.
    public static let reopenWithin: TimeInterval = 600

    public private(set) var turnId = ""
    public private(set) var startedAt: TimeInterval = 0
    /// Parts seen in this turn.
    public private(set) var seen: Set<Int> = []
    /// The number of the last part, once it came.
    public private(set) var lastPart: Int?
    /// Her text by part number.
    private var textPieces: [Int: String] = [:]
    /// The part that completed her text.
    private var textFinalPart: Int?
    /// Her text as shown so far: the pieces through the last contiguous part (or the whole text).
    public private(set) var shownText = ""
    /// Her text is complete on the Watch (by parts, or the whole text came).
    public private(set) var textDone = false
    /// The whole text, once it came.
    public private(set) var wholeText: String?
    private var wholePart: Int?
    /// The iPhone said it keeps nothing more of this turn.
    public private(set) var gone = false
    /// The turn's reply is over on the Watch: complete, or ended with the whole text.
    public private(set) var settled = false
    /// Voice chunks up to this index were handed to the player (before a relaunch, too): never played again.
    public private(set) var voiceAfter = -1
    /// The first ask not answered yet (by any part of this turn).
    private var unansweredSince: TimeInterval?
    private var lastArrivalAt: TimeInterval?
    private var lastAskAt: TimeInterval?
    private var askWait = ReplyReceiver.askAfter
    private var askedThrough: Int?
    /// The last confirm sent, so it goes once.
    public private(set) var confirmedThrough: Int?
    /// A part with no number came (an older iPhone): text in arrival order, no asks.
    private var unnumbered = false
    /// The reply's crisis care, from any part or the whole text (Round 34): the card shows when any of them had it,
    /// whichever part completed her text or ended the turn.
    public private(set) var care: CareNotice?
    /// The reply's mode (lite, on iPhone), from any part; full when none said otherwise.
    public private(set) var mode: ReplyMode = .full
    /// Any part said she fell back.
    public private(set) var fallback = false

    public init() {}

    /// What the Watch does after a part, a tick, or the iPhone's answer.
    public struct Step: Sendable, Equatable {
        /// For another turn (or none): ignore it.
        public var otherTurn = false
        /// Seen before: not shown or played again.
        public var duplicate = false
        /// A new part: its voice (if any) goes to the voice queue.
        public var take = false
        /// Text to append to what is shown.
        public var textDelta = ""
        /// The whole text came before the parts made her text complete: show this in place of what was shown.
        public var textReplaced: String?
        /// Her text became complete with this step (once per turn).
        public var textNowFinal = false
        /// Send this to the iPhone.
        public var ask: ReplyLinkMessage?
        public var confirm: ReplyLinkMessage?
        /// No part can come any more: end the turn showing this text (nothing more is spoken).
        public var endWithText: String?
        /// The iPhone keeps nothing of this turn and nothing of it came: no answer to wait for (TalkEvent.nothingKept).
        public var nothingKept = false
        /// The reply's care came, or grew stronger, with this step (a part after her text was already complete may
        /// bring it, even one seen before): show the card now if her text is already shown.
        public var careArrived: CareNotice?
        /// crisis-late (D-67001): a late crisis flag for this turn or a recent one: show `line` in place of what she
        /// said for `turnId` (`current`: the turn on screen) and the card on whatever screen is up.
        public var late: Late?

        public struct Late: Sendable, Equatable {
            public var turnId: String
            public var line: String
            public var care: CareNotice?
            public var current: Bool
        }

        public init() {}
    }

    /// A new turn begins on the Watch: the last turn's parts are forgotten (its id is kept among the recent ones).
    public mutating func begin(_ id: String, at now: TimeInterval = 0) {
        let recent = Array((recentTurns + (turnId.isEmpty ? [] : [turnId])).suffix(Self.recentKept))
        self = ReplyReceiver()
        turnId = id
        startedAt = now
        recentTurns = recent
    }

    /// crisis-late: the turns before this one whose late crisis flag still reaches the Watch (Step.late).
    public private(set) var recentTurns: [String] = []
    public static let recentKept = 8

    /// Message E: a late flag took this turn's words back: nothing of the reply counts after its line.
    private var takenBack: TalkReplyChunk?

    /// crisis-late (D-67001): a late flag's message, taken whatever state the turn is in (its text final, settled,
    /// or another turn begun), for this turn or a recent one. Nothing more is asked for: the turn ends with its line,
    /// once (the same line again changes nothing), and is confirmed when it came numbered.
    private mutating func receiveLate(_ chunk: TalkReplyChunk) -> Step {
        var step = Step()
        let current = !turnId.isEmpty && chunk.id == turnId
        guard current || recentTurns.contains(chunk.id) else {
            step.otherTurn = true
            return step
        }
        if current {
            let again = takenBack.map { $0.textChunk == chunk.textChunk && $0.care == chunk.care } ?? false
            takenBack = chunk
            settled = true
            if let part = chunk.part {
                confirmedThrough = part
                step.confirm = .confirm(id: turnId, through: part, timestamp: chunk.timestamp)
            }
            guard !again else {
                step.duplicate = true
                return step
            }
            step.careArrived = note(chunk)
            shownText = chunk.textChunk
            textDone = true
        } else {
            step.otherTurn = true  // not a part of the turn on screen; only its line and card are taken
        }
        step.late = Step.Late(turnId: chunk.id, line: chunk.textChunk, care: chunk.care, current: current)
        return step
    }

    // MARK: - across a Watch relaunch: the turn's id and numbers, never words

    public struct OpenTurn: Codable, Sendable, Equatable {
        public var id: String
        public var startedAt: TimeInterval
        /// The voice chunks handed to the player, by index (-1: none).
        public var voiceThrough: Int
        /// Closed (`close`): never waited for again, only known, so a late crisis flag of it still shows its card.
        public var closed: Bool?
    }

    /// Closed by the person or by a microphone that failed (TalkMachine.closesTurn): no relaunch waits for it again.
    public private(set) var closed = false

    /// Nothing more is waited for: Stop, a microphone that failed, no words heard, or an iPhone that keeps nothing of it.
    /// What still comes (the words said before a Stop, the card theirs are due) is taken as before.
    public mutating func close() { closed = true }

    /// The turn to keep across a relaunch while it is open; nil once it is settled (or none).
    public var openTurn: OpenTurn? {
        guard !turnId.isEmpty, !settled else { return nil }
        return OpenTurn(id: turnId, startedAt: startedAt, voiceThrough: voiceAfter, closed: closed ? true : nil)
    }

    /// The Watch app was relaunched with `turn` open: wait for it again and ask for all of it, her voice only after
    /// what was played. Nil when the turn is too old to reopen, or was closed.
    public mutating func reopen(_ turn: OpenTurn, at now: TimeInterval) -> ReplyLinkMessage? {
        guard now - turn.startedAt < Self.reopenWithin, !turn.id.isEmpty else { return nil }
        if turn.closed == true {
            recentTurns = Array((recentTurns + [turn.id]).suffix(Self.recentKept))
            return nil
        }
        begin(turn.id, at: turn.startedAt)
        voiceAfter = turn.voiceThrough
        lastAskAt = now
        unansweredSince = now
        return .resume(id: turnId, after: -1, voiceAfter: voiceAfter, timestamp: now)
    }

    // MARK: - parts

    public mutating func receive(_ chunk: TalkReplyChunk, at now: TimeInterval) -> Step {
        if chunk.lateFlag { return receiveLate(chunk) }
        var step = Step()
        guard chunk.id == turnId, !turnId.isEmpty else {
            step.otherTurn = true
            return step
        }
        step.careArrived = note(chunk)
        if takenBack != nil {
            step.duplicate = true
            return step
        }
        guard let part = chunk.part else { return receiveUnnumbered(chunk, step) }
        if settled || complete {
            step.duplicate = true
            return step
        }
        if chunk.wholeText == false { unansweredSince = nil }
        lastArrivalAt = now
        unansweredSince = nil
        askWait = Self.askAfter
        if chunk.wholeText {
            wholePart = part
            guard wholeText == nil else {
                step.duplicate = true
                return step
            }
            wholeText = chunk.textChunk
            if !textDone {
                textDone = true
                shownText = chunk.textChunk
                step.textReplaced = chunk.textChunk
                step.textNowFinal = true
            }
            // Parts may still be missing: ask now; the whole text ends the turn only when none can come (tick, gone).
            step.ask = ask(at: now, force: true)
            return step
        }
        guard seen.insert(part).inserted else {
            step.duplicate = true
            return step
        }
        step.take = true
        if !chunk.textChunk.isEmpty { textPieces[part] = chunk.textChunk }
        if chunk.textIsFinal, textFinalPart == nil { textFinalPart = part }
        if chunk.lastPart { lastPart = part }
        if !textDone {
            let through = contiguousThrough
            let assembled = through < 0 ? "" : (0...through).compactMap { textPieces[$0] }.joined()
            if assembled.count > shownText.count, assembled.hasPrefix(shownText) {
                step.textDelta = String(assembled.dropFirst(shownText.count))
                shownText = assembled
            }
            if let final = textFinalPart, through >= final {
                textDone = true
                step.textNowFinal = true
            }
        }
        if part > contiguousThrough {  // a number below this one was skipped: ask for it now
            step.ask = ask(at: now, force: askedThrough != contiguousThrough)
        }
        step.confirm = confirmIfComplete(at: now)
        if complete { settled = true }
        return step
    }

    /// The Watch's tick: an ask when the parts stalled, and the end with the whole text when no part can come.
    public mutating func tick(at now: TimeInterval) -> Step {
        var step = Step()
        guard !turnId.isEmpty, !settled, !complete, !unnumbered else { return step }
        if let whole = wholeText, let since = unansweredSince, now - since >= Self.answerWait {
            return settle(with: whole, at: now)
        }
        guard !seen.isEmpty || wholeText != nil || voiceAfter >= 0 else { return step }
        let since = max(lastArrivalAt ?? 0, lastAskAt ?? 0)
        if now - since >= askWait {
            step.ask = ask(at: now, force: true)
            askWait = min(askWait * 2, Self.askAtMost)
        }
        return step
    }

    /// The Watch app ran again (wrist up, the link came back): ask now for what is missing.
    public mutating func resumed(at now: TimeInterval) -> ReplyLinkMessage? {
        guard !turnId.isEmpty, !settled, !complete, !unnumbered else { return nil }
        return ask(at: now, force: true)
    }

    /// The iPhone keeps nothing more of this turn: end with the whole text, or with the text that came. With no text,
    /// `nothingKept`: the wait is over (TalkMachine), and an answer that comes after all is still taken.
    public mutating func phoneGone(id: String, at now: TimeInterval) -> Step {
        guard id == turnId, !settled, !complete else { return Step() }
        gone = true
        if let whole = wholeText { return settle(with: whole, at: now) }
        if !shownText.isEmpty { return settle(with: shownText, at: now) }
        var step = Step()
        step.nothingKept = true
        return step
    }

    /// Every part through the last came.
    public var complete: Bool {
        guard let lastPart else { return false }
        return (0...lastPart).allSatisfy(seen.contains)
    }

    /// The highest number with every part before it seen; -1 when part 0 is missing.
    public var contiguousThrough: Int {
        var n = -1
        while seen.contains(n + 1) { n += 1 }
        return n
    }

    /// Whether a part's voice may play: never one handed to the player before (a relaunch, a resend).
    public func playsVoice(of chunk: TalkReplyChunk) -> Bool {
        guard chunk.part != nil else { return true }
        return chunk.audioChunkIndex > voiceAfter && !chunk.voiceDropped
    }

    /// The Watch handed voice through `index` to its player (ReplyVoiceQueue.playedThrough): kept for a relaunch.
    public mutating func voicePlayed(through index: Int) {
        voiceAfter = max(voiceAfter, index)
    }

    // MARK: -

    /// Takes the reply's marks from a part of this turn; the care when it is new.
    private mutating func note(_ chunk: TalkReplyChunk) -> CareNotice? {
        if chunk.mode != .full { mode = chunk.mode }
        fallback = fallback || chunk.fallback
        // The stronger of what came and what this part says (a card is never taken back by a later part, 37-1).
        guard let c = chunk.care else { return nil }
        let next = TurnVerdicts.stronger(care, c)
        guard next != care else { return nil }
        care = next
        return next
    }

    private mutating func receiveUnnumbered(_ chunk: TalkReplyChunk, _ first: Step) -> Step {
        var step = first
        unnumbered = true
        step.take = true
        guard !textDone else { return step }
        step.textDelta = chunk.textChunk
        shownText += chunk.textChunk
        if chunk.textIsFinal {
            textDone = true
            step.textNowFinal = true
        }
        return step
    }

    private mutating func ask(at now: TimeInterval, force: Bool) -> ReplyLinkMessage? {
        if !force, let last = lastAskAt, now - last < Self.askAfter { return nil }
        lastAskAt = now
        if unansweredSince == nil { unansweredSince = now }
        askedThrough = contiguousThrough
        return .resume(id: turnId, after: contiguousThrough, voiceAfter: voiceAfter, timestamp: now)
    }

    private mutating func settle(with text: String, at now: TimeInterval) -> Step {
        var step = Step()
        settled = true
        if !textDone {
            textDone = true
            step.textNowFinal = true
        }
        shownText = text
        step.endWithText = text
        if let wholePart, confirmedThrough == nil {
            confirmedThrough = wholePart
            step.confirm = .confirm(id: turnId, through: wholePart, timestamp: now)
        }
        return step
    }

    /// The confirm to send once the turn is complete; once.
    private mutating func confirmIfComplete(at now: TimeInterval) -> ReplyLinkMessage? {
        guard complete, let last = lastPart, confirmedThrough != last else { return nil }
        confirmedThrough = last
        return .confirm(id: turnId, through: last, timestamp: now)
    }
}

/// watch-real, moved here from PhoneConnectivityManager (lead after round 51, no change of behaviour): the reply
/// ledger and its one file, the kept-reply file (PrivateFiles.replyKept), so a Linux test runs the manager's own
/// reads and writes of it against a folder of its own. The manager changes `ledger` and calls `keep()` after, as it
/// called keepLedger(): the file holds `ledger.kept`, and nothing (the file removed) when that is nil.
public struct ReplyKeeper {
    public var ledger: ReplyLedger
    public let file: PrivateFile
    private let files: any ProtectedFolders

    /// The ledger as it was kept before a relaunch, after moving what an older build left in `defaults` under `key`
    /// (once); an empty ledger when nothing (or nothing readable) was kept.
    public init(file: PrivateFile, files: any ProtectedFolders, migrating defaults: UserDefaults, key: String) {
        self.file = file
        self.files = files
        if let data = file.migrate(from: defaults, key: key, files: files),
           let kept = try? JSONDecoder().decode(ReplyLedger.Kept.self, from: data) {
            ledger = ReplyLedger(restoring: kept)
        } else {
            ledger = ReplyLedger()
        }
    }

    /// The ledger's text, saved after every change (nothing once the turn is let go, or for a memory-only turn).
    public func keep() {
        file.write(ledger.kept.flatMap { try? JSONEncoder().encode($0) }, files: files)
    }

    /// Delete All: no kept part of her reply survives it.
    public mutating func wipe() {
        ledger = ReplyLedger()
        fixed = nil  // 53-C
        keep()
    }

    // MARK: - 53-C: Delete All's fixed line, again on request

    /// The turn that got Delete All's fixed line, and which line: what a resend of that turn may carry.
    private var fixed: (id: String, line: DeleteAll.FixedLine)?

    /// The fixed line for turn `id`, numbered memory-only (51-4: nothing of it on disk), as the parts to deliver.
    public mutating func stampFixedLine(_ line: DeleteAll.FixedLine, id: String, sessionId: String,
                                        at now: TimeInterval = Date().timeIntervalSince1970) -> [TalkReplyChunk] {
        let parts = line.messages(id: id, sessionId: sessionId, timestamp: now).map { ledger.stamp($0, at: now, onDisk: false).chunk }
        fixed = (id, line)
        return parts
    }

    /// True for a part (or the whole text) that is turn `fixed.id`'s fixed line and nothing else: its text is the
    /// line's own, with no voice.
    public func isFixedLine(_ chunk: TalkReplyChunk) -> Bool {
        guard let fixed, chunk.id == fixed.id, ledger.turnId == fixed.id, ledger.memoryOnly,
              chunk.audioChunk == nil else { return false }
        return chunk.textChunk == fixed.line.reply.text
    }

    /// The Watch asked for turn `id` again (reply_resume): for the turn that got the fixed line, that line's parts
    /// after `after` (a turn fenced by the wipe gets them too: they can be nothing else); nil for any other turn, which
    /// goes the usual way, through the fence. 54-1: nil too once the Watch has confirmed the line (the ledger says
    /// gone), so the manager answers `reply_gone`, never silence.
    public mutating func fixedLineAgain(id: String, after: Int,
                                        at now: TimeInterval = Date().timeIntervalSince1970) -> [TalkReplyChunk]? {
        guard let fixed, fixed.id == id, ledger.turnId == id, ledger.memoryOnly else { return nil }
        guard case .parts(let parts) = ledger.resend(id: id, after: after, at: now) else { return nil }
        return parts.filter(isFixedLine)
    }
}

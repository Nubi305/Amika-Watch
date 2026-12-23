import Foundation

// The iPhone's side of streamed talk (docs/V15_DESIGN.md section 1): turns the Bridge's stream events into the
// `talk_reply` messages of spec 22.2 for the Watch, and into what the iPhone's Chat shows while she works
// (status bar, queued typed messages: steal list #31). Plain logic; AmikaPhone/Services/StreamingRelay.swift runs it.

// MARK: - stream events -> talk_reply chunks

/// One streamed turn on its way to the Watch.
///
/// - `text` events go out at once as `text_chunk`s with `text_is_final` false.
/// - A sentence's voice goes out as 9,600-byte audio chunks, numbered across the whole reply, `audio_total_chunks`
///   -1 (not known yet). The last chunk of each sentence is held back until the next event, so the very last chunk
///   of the reply can carry `audio_is_final` and `text_is_final` (the Watch must never wait for an end that was lost
///   in a message of its own).
/// - `done` ends the turn; `error` after something went out ends it with what was shown.
/// - `error` (or a broken stream) before anything went out sends nothing: `outcome` is `.nothingSent` and the
///   caller answers the old way (whole reply, Lite Amika, or the error line).
public struct StreamRelay: Sendable {
    public enum Outcome: Sendable, Equatable {
        case running
        case finished(StreamDone)
        /// Cut off by Stop or a newer turn.
        case interrupted(StreamDone)
        /// The Bridge had nothing of hers: `fallbackText` is its line for the Watch.
        case nothingSent(StreamFailure)
        /// The stream broke after part of her reply went out; the Watch keeps what it has.
        case brokeOff
    }

    public let id: String
    public let sessionId: String
    public var mode: ReplyMode = .full
    /// D-57: the iPhone says this reply and the Watch only shows it. Rides on every message and every resend.
    public var spokenOnPhone = false
    /// Her words so far, as the Watch has them.
    public private(set) var text = ""
    /// What speech to text heard (spoken turns).
    public private(set) var transcript = ""
    public private(set) var phase: ChatPhase = .thinking
    public private(set) var outcome: Outcome = .running
    public private(set) var avatarState = "talking"
    /// Audio chunks handed out so far (the held one not counted).
    public private(set) var audioChunksSent = 0
    /// Bytes of her voice received from the Bridge, for "how long is she speaking".
    public private(set) var audioBytes = 0
    public private(set) var approvals: [Approval] = []
    /// Crisis care: what the turn's last event carried, for the crisis card beside this reply (nil: none).
    public private(set) var care: StreamCare?
    /// What he typed, for a typed turn (a spoken turn's words are `transcript`). Read only by the phrase backstop on
    /// this iPhone, and only when the Bridge's verdict did not come (`careNotice`).
    public var userText: String?
    /// The user's switch (AmikaSettings.crisisCard). Off: his words are not read here.
    public var crisisCard = true
    /// The turn's one crisis verdict on this iPhone (PhoneModel.turnVerdict: the ML screen once loaded), read with the
    /// card on. With the switch on, its card is shown however the turn ends (`careNotice`).
    public var screened: CareNotice?
    /// The turn's verdict read again as the turn ends with no care from the stream (a Stop, a broken stream, a
    /// barge-in): one that came after the first wait gives its card too (the lead, fable-review-app round 7), and a
    /// card already given is never taken back (TurnVerdicts.stronger).
    public mutating func rescreened(_ later: CareNotice?) {
        screened = TurnVerdicts.stronger(screened, later)
        cardDue = true
    }

    // MARK: message E: no words of a mind's on a care turn without the care check (CareReply)

    /// Set by the caller on a care turn whose words nothing has checked (the Mac's, Apple's model, a Look): her words and
    /// her voice are held until the reply is whole, and only what CareReply says goes out. A flag that lands before any
    /// of her words sets it too (`flagged`).
    public var careCheck: CareReply.Check?
    /// Her own mind knew of the flag before she began: BrainSession.turn checked every word, so a flag that is told
    /// again changes nothing here.
    public var tendedByHer = false
    /// The help card's emergency number in their country (CareReply.emergency), "" where it has none: the one number her
    /// words on a flagged turn may hold.
    public var emergency = ""
    /// What went out is not what the mind wrote: whoever keeps the turn keeps `text`.
    public private(set) var careReplaced = false
    private var heldText = ""
    private var heldSentences: [StreamSentence] = []
    private var speech: [StreamSentence] = []

    /// The sentences to say now, once each: what this iPhone speaks (a held one is not here until it is let go).
    public mutating func takeSpeech() -> [StreamSentence] {
        defer { speech = [] }
        return speech
    }

    /// What her face shows as `sentence` is said: its feeling, but nothing on a turn any care stands on, and nothing
    /// on the card's fixed line, whose words alone ("I'm sorry") would make her look sad.
    public func feeling(of sentence: StreamSentence) -> Feeling? {
        let words = userText ?? transcript
        // Whatever the card's switch says: with it off she is as calm.
        guard !careReplaced, care == nil, screened == nil,
              words.isEmpty || CrisisBackstop.care(forUserText: words, cardEnabled: true) == nil else { return nil }
        return Feeling.of(tone: sentence.emotion, text: sentence.text)
    }

    /// Her words so far may stay beside a crisis card.
    public var wordsMayStay: Bool { tendedByHer || careReplaced || text.isEmpty || CareReply.passes(text, emergency: emergency) }

    private var his: String { userText ?? transcript }

    /// Do her words give way to the fixed line for this flag? A phrase's always (CareNotice.answersWithTheFixedLine); one only
    /// a model gave on a turn of the care episode alone (`careCheck` is on). Else the card and her own reply.
    private func fixes(_ care: CareNotice?) -> Bool {
        care?.answersWithTheFixedLine == true || care?.showsCard == true && careCheck != nil
    }

    private var lookedBefore = false

    /// A turn flagged before her stream began (their typed words, the iPhone's own verdict) holds her words from the first
    /// one on, whatever the caller asked for and with the card switched off too.
    private mutating func holdWhenFlagged() {
        guard !lookedBefore else { return }
        lookedBefore = true
        guard !tendedByHer, careCheck?.flagged != true, fixes(screened)
                || userText.flatMap({ CrisisBackstop.care(forUserText: $0, cardEnabled: true) })?.showsCard == true else { return }
        careCheck = CareReply.Check(flagged: true, n: careCheck?.n ?? 0, context: careCheck?.context ?? "", emergency: emergency)
    }

    /// A flag for this turn, now. No words of hers out yet, or only kind ones: the rest is held for the check. Words out
    /// that a mind wrote freely: they are taken back, on the Watch too (LateFlag.watchCare), and the turn ends with the
    /// fixed line. Also after the turn has ended, while its words are not in Chat yet.
    public mutating func flagged(now: TimeInterval) -> [TalkReplyChunk] {
        guard !wordsMayStay else {
            if isRunning, !tendedByHer { careCheck = CareReply.Check(flagged: true, n: careCheck?.n ?? 0, context: careCheck?.context ?? "", emergency: emergency) }
            return []
        }
        return replace(with: CareReply.line, now: now)
    }

    private mutating func replace(with line: String, now: TimeInterval) -> [TalkReplyChunk] {
        text = line
        careReplaced = true
        held = nil
        heldWords = nil
        (heldText, heldSentences, sentAudio) = ("", [], [:])
        speech = [StreamSentence(index: 0, text: line, avatarState: "idle")]
        avatarState = "idle"
        phase = .idle
        sentSomething = true
        var done = StreamDone(text: line, avatarState: "idle")
        done.care = care
        outcome = .finished(done)
        let notice = careNotice
        var chunk = LateFlag.watchCare(id: id, sessionId: sessionId, care: notice ?? CareNotice(categories: []), timestamp: now, undone: false)
        chunk.textChunk = line
        chunk.care = notice  // the card's switch is off: the line alone
        chunk.mode = mode
        chunk.spokenOnPhone = spokenOnPhone
        return [chunk]
    }

    /// The held reply is whole: what the check says of it goes out, with her voice for it when nothing was changed.
    private mutating func letGo(_ done: StreamDone, check: CareReply.Check, now: TimeInterval) -> [TalkReplyChunk] {
        var done = done
        guard !done.interrupted else {  // stopped: nothing more of hers is shown than what was
            done.text = text
            outcome = .interrupted(done)
            return [last(fallback: done.fallback, error: done.error, now: now)]
        }
        let raw = (done.text.isEmpty ? text + heldText : done.text).trimmingCharacters(in: .whitespacesAndNewlines)
        // a reminder the Bridge set (never on a flagged turn): the app says when, not the words it was given
        let set = check.flagged ? nil : done.reminder.flatMap { HandsCare.line($0, now: Date(timeIntervalSince1970: now)) }
        let said = set ?? CareReply.said(raw, his: his, check: check)
        guard said.hasPrefix(text) else { return replace(with: said, now: now) }
        var out: [TalkReplyChunk] = []
        let rest = String(said.dropFirst(text.count))
        text = said
        careReplaced = said != raw
        if !rest.isEmpty {
            out.append(chunk(text: rest, audio: nil, now: now))
            sentSomething = true
        }
        if careReplaced {
            speech.append(StreamSentence(index: 0, text: rest.trimmingCharacters(in: .whitespaces), avatarState: "idle"))
            done.avatarState = "idle"
            if set == nil { done.reminder = nil }
        } else {
            for sentence in heldSentences { out += voiced(sentence, now: now) }
        }
        (heldText, heldSentences) = ("", [])
        done.text = said
        avatarState = done.avatarState
        outcome = .finished(done)
        out.append(last(fallback: done.fallback, error: done.error, now: now))
        sentSomething = true
        return out
    }

    /// Something that may flag the turn came since `takeCard` last looked (their words, a verdict, the turn's start).
    private var cardDue = true
    private var cardTaken = false

    /// care-after M5: the turn's card, once, as soon as anything flags it: asked before the first event (typed words, a
    /// verdict that was there), and after each event before any of it is shown, sent or spoken. Never her reply's end.
    public mutating func takeCard() -> CareNotice? {
        guard cardDue, !cardTaken else { return nil }
        cardDue = false
        guard let care = careNotice, care.showsCard else { return nil }
        cardTaken = true
        return care
    }

    /// A crisis care event came and its hold was not taken yet (`takeCareHold`).
    private var holdDue = false
    private var holdTaken = false

    /// True once, when the stream's care event flags a crisis: the app sets her care hold then (her face and body calm
    /// from that frame), not at the stream's end (crisis audit 2026-12-20, hole 13). A medical note holds nothing.
    public mutating func takeCareHold() -> Bool {
        guard holdDue else { return false }
        holdDue = false
        holdTaken = true
        return true
    }

    /// The turn ends with no care event from the stream: what `rescreened` is for.
    public var endsWithoutCare: Bool { care == nil }

    /// The line Chat shows when he stopped her before she said anything and a card is due (a card sits beside a line).
    public static let stoppedLine = "Stopped before I answered."
    private var held: Data?
    /// The held chunk begins a sentence of this many words (round 10, `sentence_words`).
    private var heldWords: Int?
    /// The audio messages handed out, by chunk index, for `chunk_missing` (spec 22.3 TTS step 4).
    private var sentAudio: [Int: TalkReplyChunk] = [:]
    private var resent: Set<Int> = []
    private var sentSomething = false
    private var gotTextEvents = false

    public init(id: String, sessionId: String) {
        self.id = id
        self.sessionId = sessionId
    }

    public var isRunning: Bool { outcome == .running }
    /// The crisis card or medical note for this turn, as the apps show it (D-31, D-60): the Bridge's verdict when its
    /// last event carried one. Without one, the phrase backstop reads his words here, so a turn that was stopped, broke
    /// off, or ran on a Bridge that does not screen still gets the card. On the turn's closing message to the Watch.
    public var careNotice: CareNotice? {
        let words = userText ?? (transcript.isEmpty ? nil : transcript)
        return CrisisBackstop.care(forUserText: words, bridge: care?.notice, screened: screened, cardEnabled: crisisCard)
    }
    /// Her line in Chat for a turn that ended, and the care beside it; nil: the turn adds no line of hers. What he
    /// heard of her reply when she said anything (after a Stop, only the part he heard). When she said nothing, the
    /// `stoppedLine`, and only when the crisis card will show beside it: not for a medical note alone and not with
    /// the card switched off (`crisisCard`), where the line would stand there with nothing to carry.
    public var chatLine: (text: String, care: CareNotice?)? {
        var said = text
        if case .interrupted(let done) = outcome { said = done.text }
        let care = careNotice
        if !said.isEmpty { return (said, care) }
        if let care, care.showsCard, crisisCard { return (Self.stoppedLine, care) }
        return nil
    }
    /// True once the Watch got any part of her reply (after that there is no going back to the whole-reply path).
    public var hasSentAnything: Bool { sentSomething }
    public var spokenSeconds: TimeInterval { TimeInterval(audioBytes) / TimeInterval(AudioFormat.bytesPerSecond) }

    /// The messages to send to the Watch for this event, in order.
    public mutating func consume(_ event: StreamEvent, now: TimeInterval) -> [TalkReplyChunk] {
        holdWhenFlagged()
        guard isRunning else { return [] }
        switch event {
        case .transcript(let heard):
            transcript = heard
            cardDue = true
            // M5: the care hold starts as the words are heard, whatever the card's switch says.
            guard CrisisBackstop.care(forUserText: heard, cardEnabled: true)?.showsCard == true else { return [] }
            if !holdTaken { holdDue = true }
            return flagged(now: now)
        case .status(let status):
            phase = ChatPhase(status)
            return []
        case .tool(let tool):
            phase = .tool(tool.line)
            return []
        case .approval(let approval):
            approvals.append(approval)
            return []
        case .care(let care):
            self.care = care
            cardDue = true
            guard care.notice.showsCard else { return [] }
            if !holdTaken { holdDue = true }
            return fixes(care.notice) ? flagged(now: now) : []
        case .text(let delta):
            guard !delta.isEmpty else { return [] }
            guard careCheck == nil else {
                heldText += delta
                gotTextEvents = true
                return []
            }
            text += delta
            sentSomething = true
            gotTextEvents = true
            return [chunk(text: delta, audio: nil, now: now)]
        case .sentence(let sentence):
            guard careCheck == nil else {
                if !gotTextEvents { heldText += (heldText.isEmpty && text.isEmpty ? "" : " ") + sentence.text }
                heldSentences.append(sentence)
                return []
            }
            phase = .speaking
            avatarState = sentence.avatarState
            var out: [TalkReplyChunk] = []
            if !gotTextEvents, !sentence.text.isEmpty {
                // The Bridge sent no `text` events: the sentences are her words.
                let delta = text.isEmpty ? sentence.text : " " + sentence.text
                text += delta
                out.append(chunk(text: delta, audio: nil, now: now))
            }
            out += voiced(sentence, now: now)
            if !out.isEmpty { sentSomething = true }
            return out
        case .done(let done):
            care = done.care ?? care  // one that came while she spoke stands (M5)
            cardDue = true
            if let said = done.transcript, !said.isEmpty { transcript = said }
            if fixes(care?.notice) || fixes(screened) {  // the last thing told: a flag still counts
                let taken = flagged(now: now)
                guard isRunning else { return taken }
            }
            if let careCheck { return letGo(done, check: careCheck, now: now) }
            var out: [TalkReplyChunk] = []
            if done.interrupted {
                // He stopped her: the rest of her voice is dropped, the Watch only needs the end of the turn.
                held = nil
                outcome = .interrupted(done)
            } else {
                if text.isEmpty, !done.text.isEmpty {
                    text = done.text
                    out.append(chunk(text: done.text, audio: nil, now: now))
                } else if done.text.hasPrefix(text), done.text.count > text.count {
                    let rest = String(done.text.dropFirst(text.count))
                    text = done.text
                    out.append(chunk(text: rest, audio: nil, now: now))
                }
                outcome = .finished(done)
            }
            avatarState = done.avatarState
            out.append(last(fallback: done.fallback, error: done.error, now: now))
            sentSomething = true
            return out
        case .error(let failure):
            care = failure.care ?? care
            cardDue = true
            if fixes(care?.notice) || fixes(screened) {
                let taken = flagged(now: now)
                guard isRunning else { return taken }
            }
            guard sentSomething else {
                outcome = .nothingSent(failure)
                return []
            }
            return breakOff(now: now)
        }
    }

    /// The stream ended without `done` or `error` (connection lost, timeout). Nothing sent yet: no messages, and
    /// `outcome` stays `.running` for the caller to answer the old way; otherwise the turn is closed for the Watch.
    public mutating func streamBroke(now: TimeInterval) -> [TalkReplyChunk] {
        if isRunning, let careCheck, !heldText.isEmpty || !heldSentences.isEmpty {
            // Message E: she had begun on a care turn and nothing of it was shown: what the check leaves of it ends the turn.
            return letGo(StreamDone(text: "", error: "stream_broke"), check: careCheck, now: now)
        }
        guard isRunning, sentSomething else { return [] }
        return breakOff(now: now)
    }

    /// He pressed Stop and the Bridge's own end of the turn never came (the stop call failed, the stream hangs): the
    /// turn is closed here. The rest of her voice is dropped and the Watch gets the end of the turn, also when
    /// nothing had gone out yet (he must not get the whole reply the old way after stopping it).
    public mutating func stoppedHere(now: TimeInterval) -> [TalkReplyChunk] {
        guard isRunning else { return [] }
        held = nil
        outcome = .interrupted(StreamDone(text: text, avatarState: avatarState, error: "interrupted"))
        sentSomething = true
        return [last(fallback: false, error: "interrupted", now: now)]
    }

    /// The message to send again for a `chunk_missing`, once per index; nil when that chunk has not gone out (yet) or
    /// was already resent. As ReplyRelay.retransmit for a whole reply.
    public mutating func retransmit(index: Int) -> TalkReplyChunk? {
        guard let message = sentAudio[index], !resent.contains(index) else { return nil }
        resent.insert(index)
        return message
    }

    /// A sentence's voice as chunks for the Watch (the last one held back), and the sentence for this iPhone's speaker.
    private mutating func voiced(_ sentence: StreamSentence, now: TimeInterval) -> [TalkReplyChunk] {
        speech.append(sentence)
        var out: [TalkReplyChunk] = []
        if let audio = sentence.audio {
            audioBytes += audio.count
            // Round 10: the sentence's first chunk carries its words, for the Watch's count at a Stop.
            let words = BrainHeard.words(sentence.text)
            var pieces = AudioChunker.split(audio)
            let last = pieces.removeLast()
            if let held { out.append(audioChunk(held, words: heldWords, now: now)) }
            out += pieces.enumerated().map { audioChunk($1, words: $0 == 0 ? words : nil, now: now) }
            held = last
            heldWords = pieces.isEmpty ? words : nil
        }
        return out
    }

    private mutating func breakOff(now: TimeInterval) -> [TalkReplyChunk] {
        outcome = .brokeOff
        phase = .idle
        return [last(fallback: false, error: "stream_broke", now: now)]
    }

    private mutating func last(fallback: Bool, error: String, now: TimeInterval) -> TalkReplyChunk {
        phase = .idle
        var final: TalkReplyChunk
        if let held {
            final = audioChunk(held, words: heldWords, now: now)
            self.held = nil
            heldWords = nil
            final.audioTotalChunks = audioChunksSent
        } else {
            // No voice at all (the Watch reads the text with the system voice), or it was dropped by a Stop.
            final = chunk(text: "", audio: nil, now: now)
            final.audioTotalChunks = audioChunksSent
        }
        final.textIsFinal = true
        final.audioIsFinal = true
        final.fallback = fallback
        final.error = error
        final.care = careNotice  // the Watch shows the card beside the finished reply (WatchViewModel.lastCare)
        if final.audioChunk != nil { sentAudio[final.audioChunkIndex] = final }  // a resend of the last chunk still ends the reply
        return final
    }

    private mutating func audioChunk(_ data: Data, words: Int? = nil, now: TimeInterval) -> TalkReplyChunk {
        var out = chunk(text: "", audio: data, now: now)
        out.sentenceWords = words
        out.audioChunkIndex = audioChunksSent
        audioChunksSent += 1
        sentAudio[out.audioChunkIndex] = out
        return out
    }

    private func chunk(text: String, audio: Data?, now: TimeInterval) -> TalkReplyChunk {
        var out = TalkReplyChunk(id: id, sessionId: sessionId, textChunk: text, textIsFinal: false, audioChunk: audio,
                                 audioChunkIndex: audioChunksSent, audioTotalChunks: -1, audioIsFinal: false,
                                 avatarState: avatarState, fallback: false, error: "", timestamp: now)
        out.mode = mode
        out.spokenOnPhone = spokenOnPhone
        // Round 37-1: the turn's verdict is known before her first word (the door screens first), so every part
        // carries the card as it stands, the first one too: a reply cut before its last chunk still shows it.
        out.care = careNotice
        return out
    }
}

// MARK: - status bar (#31)

/// What she is doing right now, for the iPhone's Chat status bar.
public enum ChatPhase: Sendable, Equatable {
    case idle
    case thinking
    /// A helper or tool is working; the line is a short safe one from the Bridge ("Reading reviews").
    case tool(String)
    case speaking

    public init(_ status: StreamStatus) {
        switch status.phase {
        case "speaking": self = .speaking
        case "tool": self = .tool(status.detail)
        default: self = .thinking  // "thinking" and any phase this build does not know
        }
    }
}

public struct ChatStatus: Sendable, Equatable {
    public static let toolLineMax = 60

    /// Leaving `.thinking` ends `stillThinking`.
    public var phase: ChatPhase { didSet { if phase != .thinking { stillThinking = false } } }
    public var queued: Int
    /// No words of hers have shown for StillThinking.after seconds (crash-hunt): "still thinking", never a cut.
    public var stillThinking = false

    public init(phase: ChatPhase = .idle, queued: Int = 0) {
        self.phase = phase
        self.queued = queued
    }

    /// Hidden while she is idle and nothing waits.
    public var isVisible: Bool { phase != .idle || queued > 0 }
    public var isBusy: Bool { phase != .idle }

    public var phaseLabel: String {
        switch phase {
        case .idle: return ""
        case .thinking: return stillThinking ? "Amika is still thinking..." : "Amika is thinking..."
        case .speaking: return "Amika is speaking"
        case .tool(let line):
            let clean = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.isEmpty { return "Amika is working on it..." }
            return clean.count > Self.toolLineMax ? String(clean.prefix(Self.toolLineMax - 1)) + "…" : clean
        }
    }

    public var queuedLabel: String {
        queued > 0 ? "\(queued) queued" : ""
    }

    /// "Amika is thinking... · 2 queued"
    public var label: String {
        [phaseLabel, queuedLabel].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    public var symbol: String {
        switch phase {
        case .idle: "tray.full"
        case .thinking: stillThinking ? "hourglass" : "ellipsis.bubble"
        case .tool: "wrench.and.screwdriver"
        case .speaking: "waveform"
        }
    }

    /// VoiceOver: whole words, no separator glyph.
    public var accessibilityLabel: String {
        let waiting = queued == 0 ? "" : (queued == 1 ? "1 message waiting" : "\(queued) messages waiting")
        return [phaseLabel.replacingOccurrences(of: "...", with: ""), waiting].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

// MARK: - typed messages sent while she is busy (#31)

public struct QueuedMessage: Sendable, Equatable, Identifiable {
    public let id: String
    public var text: String
    /// Round 42-2: the phrase backstop's flag on these words, read when they entered the queue (nil: not flagged).
    public var care: CareNotice?

    public init(id: String, text: String, care: CareNotice? = nil) {
        self.id = id
        self.text = text
        self.care = care
    }
}

/// Messages typed while a turn is running wait here, oldest first. Each can be sent now (her turn is stopped and
/// this one goes next) or cancelled.
public struct ChatQueue: Sendable, Equatable {
    public static let limit = 5
    public static let textMax = 2_000

    public private(set) var items: [QueuedMessage] = []
    /// Round 42-2: the crisis card for typed words read as they were sent while she was busy, shown at once (not
    /// when their turn starts). Also when the queue was full and the words stayed in the field. A tap on Cancel never
    /// takes it away: it goes only at `settle()`, once a waiting turn has ended (round 46-3: its line has the card by
    /// then) and no message still waiting is flagged, or when the queue is cleared (Delete All).
    public private(set) var care: CareNotice?

    public init() {}

    /// The phrase backstop on typed words as they enter the queue, with the user's Crisis card switch.
    public static func screen(_ text: String, cardEnabled: Bool) -> CareNotice? {
        guard let care = CrisisBackstop.care(forUserText: text, cardEnabled: cardEnabled), care.showsCard else { return nil }
        return care
    }

    public var count: Int { items.count }
    public var isFull: Bool { items.count >= Self.limit }

    /// What a typed line becomes: trimmed, nil when empty.
    public static func clean(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(textMax))
    }

    /// False when the text is empty or the queue is full (the field keeps the text).
    @discardableResult
    public mutating func add(_ text: String, id: String, care: CareNotice? = nil) -> Bool {
        guard let clean = Self.clean(text) else { return false }
        if let care { self.care = care }  // full or not: the card shows now
        guard !isFull else { return false }
        items.append(QueuedMessage(id: id, text: clean, care: care))
        return true
    }

    public mutating func next() -> QueuedMessage? {
        items.isEmpty ? nil : items.removeFirst()
    }

    /// A waiting turn has ended: the card goes unless a message still waiting is flagged.
    public mutating func settle() {
        if !items.contains(where: { $0.care != nil }) { care = nil }
    }

    public mutating func cancel(_ id: String) {
        items.removeAll { $0.id == id }
    }

    /// Send Now: this message goes to the front. False when it is no longer queued.
    @discardableResult
    public mutating func moveToFront(_ id: String) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
        items.insert(items.remove(at: index), at: 0)
        return true
    }

    public mutating func removeAll() {
        items.removeAll()
        care = nil
    }
}

// MARK: - audio interruptions during Talk (spec 16.4, 22.4)

/// A phone call, Siri or a timer took the audio while she was speaking or he was talking.
public struct TalkInterruption: Sendable, Equatable {
    public static let banner = "Call interrupted Amika"
    public static let resumeTitle = "Resume"

    public enum Was: Sendable, Equatable {
        case nothing
        case speaking
        case recording
    }

    public private(set) var interrupted: Was = .nothing

    public init() {}

    public var isInterrupted: Bool { interrupted != .nothing }
    public var message: String? { isInterrupted ? Self.banner : nil }

    /// The system took the audio. Returns true when something of Amika's was cut off (pause it, show the banner).
    @discardableResult
    public mutating func began(speaking: Bool, recording: Bool) -> Bool {
        guard !isInterrupted else { return true }
        if recording { interrupted = .recording } else if speaking { interrupted = .speaking }
        return isInterrupted
    }

    /// Resume tapped (or the system said the interruption ended and playback may go on). Returns what to resume:
    /// her voice goes on where it paused; a recording is not resumed (he starts the turn again).
    public mutating func resume() -> Was {
        defer { interrupted = .nothing }
        return interrupted
    }

    public mutating func dismiss() {
        interrupted = .nothing
    }
}

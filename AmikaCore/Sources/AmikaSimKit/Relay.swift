import AmikaCore
import Foundation

/// How the iPhone relays, so the lab can compare the code before and after a change.
public struct RelayPolicy: Codable, Sendable, Equatable {
    /// How often the iPhone re-checks a half-received utterance. nil = only when a chunk arrives (v1 PhoneModel).
    public var phoneTickSeconds: Double?
    /// Whether the iPhone answers the Watch's `chunk_missing` for her voice (v1 PhoneModel: no).
    public var phoneRetransmitsReply: Bool
    /// ChunkAssembler's quick gap request (nil = v1: ask only after 2 s with no chunk).
    public var gapRequestAfter: Double?

    /// The Watch skips a voice gap after this long (PlaybackBuffer.takePlayable(at:)); nil = waits forever (v1).
    public var watchGapSkip: Double?

    /// The Watch's own timer (WatchViewModel's 0.5 s ticker): plays, skips and asks for gaps on it, not only when a
    /// chunk arrives; nil = only on arrival (review B2).
    public var watchTickSeconds: Double?
    /// The Watch reads `audio_total_chunks`, asks for every missing chunk (a lost final too) and ends a reply whose
    /// end is lost (PlaybackBuffer.add(total:at:), missingChunks(at:); review B2). false = only the lowest hole.
    public var watchKnowsTotal: Bool
    /// The iPhone drops chunks for a talk id it already finished (FinishedTalks; review B1); the Watch's resend of
    /// its last chunk keeps `is_final` (SentVoiceChunks).
    public var phoneRemembersFinished: Bool
    /// The Watch sends `talk_start` as recording starts, so the iPhone's 5 s "no chunk" clock runs even when every
    /// chunk is lost; the Watch takes `talk_timeout` while still listening (spec 22.3; audit 22.3-u6).
    public var watchAnnouncesTurn: Bool
    /// How many times the iPhone asks for one upload gap, 2 s apart (ChunkAssembler maxRequests; spec 17.6 says 3).
    public var gapRequests: Int
    /// Seconds between those requests, and from the last one to going on without the chunk.
    public var gapRetryBackoff: Double = ChunkAssembler.gapWait
    /// ChunkAssembler probeEndAfter: ask for the next index once no chunk came this long and the end is unknown.
    public var endProbeAfter: Double?
    /// The Watch's skip clock starts only once her queued voice ran out (PlaybackBuffer.takePlayable(at:playsUntil:);
    /// re-review B1). false = it starts when the gap shows in the buffer, cutting resends that came in time.
    public var watchSkipsWhenDry: Bool = false

    public init(phoneTickSeconds: Double?, phoneRetransmitsReply: Bool, gapRequestAfter: Double? = nil, watchGapSkip: Double? = nil,
                watchTickSeconds: Double? = nil, watchKnowsTotal: Bool = false, phoneRemembersFinished: Bool = false,
                watchAnnouncesTurn: Bool = false, gapRequests: Int = 1, endProbeAfter: Double? = nil,
                watchSkipsWhenDry: Bool = false) {
        self.endProbeAfter = endProbeAfter
        self.watchSkipsWhenDry = watchSkipsWhenDry
        self.watchAnnouncesTurn = watchAnnouncesTurn
        self.gapRequests = gapRequests
        self.phoneTickSeconds = phoneTickSeconds
        self.phoneRetransmitsReply = phoneRetransmitsReply
        self.gapRequestAfter = gapRequestAfter
        self.watchGapSkip = watchGapSkip
        self.watchTickSeconds = watchTickSeconds
        self.watchKnowsTotal = watchKnowsTotal
        self.phoneRemembersFinished = phoneRemembersFinished
    }

    /// PhoneModel as of base commit 3084d24: a 0.5 s timer re-checks, `chunk_missing` from the Watch is ignored.
    /// The Watch side of this policy is the shipped loop, so the lab runs AmikaCore's ReplyVoiceQueue itself (the type
    /// WatchViewModel calls) instead of a model of it (review r3 B1).
    public var usesShippedWatchLoop: Bool {
        watchKnowsTotal && watchSkipsWhenDry && watchTickSeconds != nil && watchGapSkip == PlaybackBuffer.gapSkipAfter
    }

    public static let v1 = RelayPolicy(phoneTickSeconds: 0.5, phoneRetransmitsReply: false)
    /// After this piece's changes (docs/PERF.md), as PhoneModel and WatchViewModel now ship.
    public static let current = RelayPolicy(phoneTickSeconds: 0.5, phoneRetransmitsReply: true,
                                            gapRequestAfter: ChunkAssembler.quickGapRequest, watchGapSkip: PlaybackBuffer.gapSkipAfter,
                                            watchTickSeconds: 0.5, watchKnowsTotal: true, phoneRemembersFinished: true,
                                            watchAnnouncesTurn: true, gapRequests: 3, endProbeAfter: ChunkAssembler.quickEndProbe,
                                            watchSkipsWhenDry: true)
    /// `current` before the re-review fix: the skip clock starts when the gap shows (as shipped at 244c9a5).
    public static let skipOnGapSeen: RelayPolicy = { var p = RelayPolicy.current; p.watchSkipsWhenDry = false; return p }()
    /// `current` before the spec-audit change: one request per upload gap, and a lost final chunk waits out 5 s.
    public static let auditBaseline: RelayPolicy = { var p = RelayPolicy.current; p.gapRequests = 1; p.endProbeAfter = nil; return p }()
    /// The policy the review found at 8b52e1c (quick gap request, resend, skip on arrival only), to show B1 and B2.
    public static let reviewed = RelayPolicy(phoneTickSeconds: 0.5, phoneRetransmitsReply: true,
                                             gapRequestAfter: ChunkAssembler.quickGapRequest, watchGapSkip: PlaybackBuffer.gapSkipAfter)
    /// Only for tests: re-check on chunk arrival only.
    public static let arrivalOnly = RelayPolicy(phoneTickSeconds: nil, phoneRetransmitsReply: false)
}

/// A tiny time-ordered event queue (stable for equal times).
struct EventQueue<E> {
    private var items: [(t: Double, seq: Int, e: E)] = []
    private var seq = 0
    mutating func push(_ t: Double, _ e: E) {
        seq += 1
        let item = (t: t, seq: seq, e: e)
        let index = items.firstIndex { $0.t > t } ?? items.count
        items.insert(item, at: index)
    }
    mutating func pop() -> (Double, E)? {
        items.isEmpty ? nil : { let i = items.removeFirst(); return (i.t, i.e) }()
    }
}

/// The size a WatchConnectivity message costs on the link: its audio payload (the overhead is in LinkModel).
func payloadBytes(_ message: WCMessage) -> Int {
    switch message {
    case .talkRequest(let c): c.audioData.count
    case .talkReply(let r): (r.audioChunk?.count ?? 0) + r.textChunk.utf8.count
    default: 0
    }
}

public struct UplinkOutcome: Sendable {
    /// When the iPhone has the utterance and calls the Bridge (seconds from the start of recording); nil = it never does.
    public var phoneReadyAt: Double?
    public var pcm: Data
    public var retransmits: Int
    /// How many times the iPhone called the Bridge for this one utterance up to the horizon; above 1 is review B1.
    public var bridgeCalls: Int = 0
    /// Chunks the iPhone went on without (proceedWithGaps): her words the brain never hears.
    public var missingChunks: Int = 0
    /// When the Watch got `talk_timeout` ("Couldn't hear you"), seconds from the start of recording; nil = never.
    public var watchTimeoutAt: Double?
}

/// The Watch records `seconds` of speech, sending each 9,600-byte chunk as it fills (WatchViewModel), the rest as the
/// final chunk at stop. The iPhone reassembles with AmikaCore's ChunkAssembler (PhoneModel). Virtual time.
/// `dropAudio` (tests only): every voice chunk is lost on the way, `talk_start` is not.
public func simulateUplink(seconds: Double, profile: LinkProfile, policy: RelayPolicy, rng: inout SeededRandom,
                           horizon: Double = 30, dropAudio: Bool = false,
                           bytesPerSecond: Int = AudioFormat.uploadBytesPerSecond, chunkBytes: Int = AudioFormat.uploadChunkBytes,
                           encoderDelay: Double = 0) -> UplinkOutcome {
    enum Event { case watchSends(TalkChunk), phoneGets(TalkChunk), watchGetsMissing(Int), phoneTick
        case watchSendsStart, phoneGetsStart, watchGetsTimeout }
    let bytes = Int(seconds * Double(bytesPerSecond)) / 2 * 2
    let pcm = Data((0..<bytes).map { UInt8(truncatingIfNeeded: $0 &* 31) })
    var parts = AudioChunker.split(pcm, size: chunkBytes)
    var rest = Data()
    if let last = parts.last, last.count < chunkBytes { rest = last; parts.removeLast() }
    let id = "sim", session = "sim-session"
    var queue = EventQueue<Event>()
    if policy.watchAnnouncesTurn { queue.push(0, .watchSendsStart) }  // WatchViewModel.startListening
    for (index, data) in parts.enumerated() {
        let produced = Double(index + 1) * Double(chunkBytes) / Double(bytesPerSecond)
        queue.push(min(produced, seconds) + encoderDelay, .watchSends(TalkChunk(id: id, sessionId: session, audioData: data, chunkIndex: index,
                                                                 totalChunks: -1, isFinal: false, timestamp: produced, context: WatchContext())))
    }
    queue.push(seconds + encoderDelay, .watchSends(TalkChunk(id: id, sessionId: session, audioData: rest, chunkIndex: parts.count,
                                              totalChunks: parts.count + 1, isFinal: true, timestamp: seconds, context: WatchContext())))
    // Upload-format study (lead, 2026-12-02): a compressed source is modelled as `bytesPerSecond` of encoded bytes,
    // each chunk leaving `encoderDelay` after its audio was spoken. Defaults are the app's upload (D-47: 16 kHz PCM16), no encoder.
    var sent: [Int: Data] = [:]
    var up = SerialLink(model: profile.up), down = SerialLink(model: profile.down)
    var assembler: ChunkAssembler?
    var retransmits = 0
    var tickScheduled = false
    var finished = FinishedTalks()
    var sentFinal: Int?
    var outcome: UplinkOutcome?
    var rngAtReady: SeededRandom?
    /// The iPhone calls the Bridge (or gives up): PhoneModel sets assemblers[id] = nil. The run goes on to the
    /// horizon so a late resend that starts the turn again is counted (review B1).
    var missingChunks = 0
    var watchTimeoutAt: Double?
    var timedOut = false
    func finish(_ t: Double, _ rng: SeededRandom) {
        let pcm = assembler?.assemble() ?? Data()
        assembler = nil
        finished.insert(id)
        if outcome == nil {
            rngAtReady = rng
            outcome = UplinkOutcome(phoneReadyAt: t, pcm: pcm, retransmits: retransmits, bridgeCalls: 1, missingChunks: missingChunks)
        } else {
            outcome?.bridgeCalls += 1
        }
    }

    func evaluate(_ t: Double, _ queue: inout EventQueue<Event>, _ rng: inout SeededRandom) -> Bool {
        guard var a = assembler else { return false }
        let next = a.next(at: t)
        assembler = a
        switch next {
        case .wait: return false
        case .complete: return true
        case .proceedWithGaps(_, let missing):
            missingChunks = missing.count
            return true
        case .timedOut:
            // PhoneModel: talk_timeout to the Watch, the turn is over; no Bridge call.
            assembler = nil
            finished.insert(id)
            timedOut = true
            let message = WCMessage.talkTimeout(id: id, timestamp: t)
            if let arrival = down.send(at: t, bytes: payloadBytes(message), rng: &rng) { queue.push(arrival, .watchGetsTimeout) }
            return false
        case .requestRetransmit(let indices):
            for index in indices {
                let ask = WCMessage.chunkMissing(id: id, missingIndex: index, timestamp: t)
                if let arrival = down.send(at: t, bytes: payloadBytes(ask), rng: &rng) { queue.push(arrival, .watchGetsMissing(index)) }
            }
            return false
        }
    }

    while let (t, event) = queue.pop() {
        if t > horizon { break }
        switch event {
        case .watchSends(let chunk):
            sent[chunk.chunkIndex] = chunk.audioData
            if chunk.isFinal { sentFinal = chunk.chunkIndex }
            // Through the real dictionary encoding both ways, as WatchConnectivity would carry it.
            guard let carried = WCMessage(dictionary: WCMessage.talkRequest(chunk).dictionary()),
                  case .talkRequest(let decoded) = carried else { continue }
            if dropAudio { _ = up.send(at: t, bytes: payloadBytes(carried), rng: &rng); continue }
            if watchTimeoutAt != nil { continue }  // the Watch stopped recording on talk_timeout
            if let arrival = up.send(at: t, bytes: payloadBytes(carried), rng: &rng) { queue.push(arrival, .phoneGets(decoded)) }
        case .phoneGets(let chunk):
            // PhoneModel: a chunk for a turn it already finished is dropped (review B1); before, it started a new one.
            if policy.phoneRemembersFinished, finished.contains(chunk.id) { continue }
            if timedOut { continue }
            if assembler == nil {
                assembler = ChunkAssembler(startedAt: t, gapRequestAfter: policy.gapRequestAfter, maxRequests: policy.gapRequests,
                                           retryBackoff: policy.gapRetryBackoff, probeEndAfter: policy.endProbeAfter)
            }
            assembler?.add(index: chunk.chunkIndex, data: chunk.audioData, isFinal: chunk.isFinal, total: chunk.totalChunks, at: t)
            if let tick = policy.phoneTickSeconds, !tickScheduled { tickScheduled = true; queue.push(t + tick, .phoneTick) }
            if evaluate(t, &queue, &rng) { finish(t, rng) }
        case .phoneTick:
            if evaluate(t, &queue, &rng) { finish(t, rng) }
            if let tick = policy.phoneTickSeconds { queue.push(t + tick, .phoneTick) }
        case .watchGetsMissing(let index):
            // WatchViewModel resends the stored chunk; as shipped now its last chunk keeps is_final (SentVoiceChunks).
            guard let data = sent[index] else { continue }
            retransmits += 1
            let keepsFinal = policy.phoneRemembersFinished && index == sentFinal
            let again = TalkChunk(id: id, sessionId: session, audioData: data, chunkIndex: index,
                                  totalChunks: keepsFinal ? index + 1 : -1, isFinal: keepsFinal, timestamp: t, context: WatchContext())
            if let arrival = up.send(at: t, bytes: data.count, rng: &rng) { queue.push(arrival, .phoneGets(again)) }
        case .watchSendsStart:
            let message = WCMessage.talkStart(id: id, sessionId: session, timestamp: t)
            if let arrival = up.send(at: t, bytes: payloadBytes(message), rng: &rng) { queue.push(arrival, .phoneGetsStart) }
        case .phoneGetsStart:
            // PhoneModel: the 5 s clock starts here, not at the first chunk.
            guard !finished.contains(id), assembler == nil else { continue }
            assembler = ChunkAssembler(startedAt: t, gapRequestAfter: policy.gapRequestAfter, maxRequests: policy.gapRequests,
                                           retryBackoff: policy.gapRetryBackoff, probeEndAfter: policy.endProbeAfter)
            if let tick = policy.phoneTickSeconds, !tickScheduled { tickScheduled = true; queue.push(t + tick, .phoneTick) }
        case .watchGetsTimeout:
            if watchTimeoutAt == nil { watchTimeoutAt = t }
        }
        if timedOut && outcome == nil && watchTimeoutAt != nil { break }
    }
    guard let result = outcome else {
        return UplinkOutcome(phoneReadyAt: nil, pcm: Data(), retransmits: retransmits, watchTimeoutAt: watchTimeoutAt)
    }
    // The draws after the first call only look for a second one: the downlink gets the same draws as before.
    if let saved = rngAtReady { rng = saved }
    return result

}

public struct DownlinkOutcome: Sendable {
    /// When the Watch starts playing her first sample (seconds, same clock as `start`); nil = never.
    public var firstVoiceAt: Double?
    /// Times playback ran dry after starting (a chunk arrived after its turn to play).
    public var stalls: Int
    public var retransmits: Int
    /// Whether the Watch reached the end of her reply (PlaybackBuffer.isFinished -> the player's isLast ->
    /// audioFinished) within the horizon. false = "Speaking..." until Stop (review B2).
    public var finished: Bool = false
    /// Chunks of her voice the Watch skipped as lost (her speech cut there).
    public var voiceSkipped: Int = 0
    /// Skipped chunks that then arrived before the voice queued at the skip had finished playing: cut although
    /// they came in time (re-review B1). 0 when the skip waits for the player to run dry.
    public var skippedInTime: Int = 0
}

/// The iPhone relays her reply (AmikaCore ReplyRelay, as PhoneModel) at `start`; the Watch plays with AmikaCore's
/// PlaybackBuffer (starts once 2 chunks are in, spec 22.3) and asks for gaps like WatchViewModel.
public func simulateDownlink(reply: TalkResponse, start: Double, profile: LinkProfile, policy: RelayPolicy,
                             rng: inout SeededRandom, horizon: Double = 30) -> DownlinkOutcome {
    var relay = ReplyRelay(reply: reply, id: "sim", sessionId: "sim-session", timestamp: start)
    return runDownlink(batches: [(start, relay.messages)], profile: profile, policy: policy, rng: &rng, horizon: horizon) {
        relay.retransmit(index: $0)
    }
}

/// A streamed reply: each sentence's voice reaches the iPhone at its own time and is relayed at once, chunk indices
/// running on across sentences (the lab's model of docs/V15_DESIGN.md section 1 on the iPhone).
public func simulateStreamDownlink(sentences: [(arrival: Double, text: String, pcm: Data)], profile: LinkProfile,
                                   policy: RelayPolicy, rng: inout SeededRandom, horizon: Double = 30) -> DownlinkOutcome {
    var batches: [(Double, [TalkReplyChunk])] = []
    var all: [Int: TalkReplyChunk] = [:]
    var next = 0
    for (n, sentence) in sentences.enumerated() {
        let parts = AudioChunker.split(sentence.pcm)
        let messages = parts.enumerated().map { i, chunk in
            TalkReplyChunk(id: "sim", sessionId: "sim-session", textChunk: i == 0 ? sentence.text : "", textIsFinal: false,
                           audioChunk: chunk, audioChunkIndex: next + i, audioTotalChunks: -1,
                           audioIsFinal: n == sentences.count - 1 && i == parts.count - 1, avatarState: "talking",
                           fallback: false, error: "", timestamp: sentence.arrival)
        }
        for m in messages { all[m.audioChunkIndex] = m }
        next += parts.count
        batches.append((sentence.arrival, messages))
    }
    var resent: Set<Int> = []
    return runDownlink(batches: batches, profile: profile, policy: policy, rng: &rng, horizon: horizon) { index in
        guard !resent.contains(index), let m = all[index] else { return nil }
        resent.insert(index)
        return m
    }
}

func runDownlink(batches: [(Double, [TalkReplyChunk])], profile: LinkProfile, policy: RelayPolicy, rng: inout SeededRandom,
                 horizon: Double, retransmit: (Int) -> TalkReplyChunk?) -> DownlinkOutcome {
    enum Event { case phoneSends(TalkReplyChunk), watchGets(TalkReplyChunk), phoneGetsMissing(Int), watchTick }
    var queue = EventQueue<Event>()
    var up = SerialLink(model: profile.up), down = SerialLink(model: profile.down)
    let start = batches.first?.0 ?? 0
    for (at, messages) in batches { for m in messages { queue.push(at, .phoneSends(m)) } }
    var playback = PlaybackBuffer()
    // The shipped Watch: AmikaCore's ReplyVoiceQueue, the very type WatchViewModel calls on each chunk and on its
    // timer (review r3 B1). The inline `play` below remains only for the historical policies (v1, reviewed, ...).
    let shipped = policy.usesShippedWatchLoop
    var voice = ReplyVoiceQueue()
    var first: Double?
    var playheadFree = 0.0  // when the queued audio runs out
    var stalls = 0
    var retransmits = 0
    var ticking = false
    var skippedWhilePlaying: [Int: Double] = [:]  // skipped index -> when the voice queued at the skip ran out
    var skippedInTime = 0
    /// What WatchViewModel.playVoice does with a step, as far as the lab measures it.
    func note(_ step: ReplyVoiceQueue.Step, _ t: Double, queuedUntil: Double, skippedBefore: Int) {
        for index in voice.buffer.skipped.dropFirst(skippedBefore) { skippedWhilePlaying[index] = max(queuedUntil, t) }
        guard !step.play.isEmpty else { return }
        if step.isFirstVoice { first = t } else if t > queuedUntil + 0.001 { stalls += 1 }
    }
    func ask(_ t: Double, _ queue: inout EventQueue<Event>, _ rng: inout SeededRandom, shippedAsks: [Int]? = nil) {
        // As shipped (watchKnowsTotal): every missing chunk once, a lost final too. Before: the lowest hole only.
        let indices = shippedAsks ?? (policy.watchKnowsTotal ? playback.missingChunks(at: t) : playback.gap.map { [$0] } ?? [])
        for index in indices {
            let message = WCMessage.chunkMissing(id: "sim", missingIndex: index, timestamp: t)
            if let arrival = up.send(at: t, bytes: payloadBytes(message), rng: &rng) { queue.push(arrival, .phoneGetsMissing(index)) }
        }
    }
    func play(_ t: Double) {
        let skippedBefore = playback.skipped.count
        let ready: [Data]
        if let skip = policy.watchGapSkip {
            ready = policy.watchSkipsWhenDry
                ? playback.takePlayable(at: t, playsUntil: first == nil ? nil : playheadFree, skipAfter: skip)
                : playback.takePlayable(at: t, skipAfter: skip)
        } else {
            ready = playback.takePlayable()
        }
        for index in playback.skipped.dropFirst(skippedBefore) { skippedWhilePlaying[index] = max(playheadFree, t) }
        guard !ready.isEmpty else { return }
        if first == nil { first = t; playheadFree = t } else if t > playheadFree + 0.001 { stalls += 1 }
        playheadFree = max(playheadFree, t) + ready.reduce(0) { $0 + WAV.duration(ofPCMBytes: $1.count) }
    }
    while let (t, event) = queue.pop() {
        if t > start + horizon { break }
        switch event {
        case .phoneSends(let message):
            // Through the real dictionary encoding both ways, as WatchConnectivity would carry it.
            guard let carried = WCMessage(dictionary: WCMessage.talkReply(message).dictionary()),
                  case .talkReply(let decoded) = carried else { continue }
            if let arrival = down.send(at: t, bytes: payloadBytes(carried), rng: &rng) { queue.push(arrival, .watchGets(decoded)) }
        case .watchGets(let r):
            guard let chunk = r.audioChunk else { continue }  // text only: the system voice, not modelled
            if let dryAt = skippedWhilePlaying.removeValue(forKey: r.audioChunkIndex), t < dryAt { skippedInTime += 1 }
            if shipped {
                let queuedUntil = voice.playsUntil, skippedBefore = voice.buffer.skipped.count
                voice.receive(index: r.audioChunkIndex, data: chunk, isFinal: r.audioIsFinal, total: r.audioTotalChunks, at: t)
                let step = voice.drain(at: t)
                note(step, t, queuedUntil: queuedUntil, skippedBefore: skippedBefore)
                // WatchViewModel's ticker runs the whole turn; the lab starts it at the first chunk, on the same grid.
                if !ticking, let tick = policy.watchTickSeconds { ticking = true; queue.push(t + tick, .watchTick) }
                ask(t, &queue, &rng, shippedAsks: step.ask)
                continue
            }
            if policy.watchKnowsTotal {
                playback.add(index: r.audioChunkIndex, data: chunk, isFinal: r.audioIsFinal, total: r.audioTotalChunks, at: t)
            } else {
                playback.add(index: r.audioChunkIndex, data: chunk, isFinal: r.audioIsFinal)
            }
            play(t)
            if let tick = policy.watchTickSeconds {
                // WatchViewModel's ticker runs the whole turn; the lab starts it at the first chunk, on the same grid.
                if !ticking { ticking = true; queue.push(t + tick, .watchTick) }
                ask(t, &queue, &rng)
            } else if playback.gap != nil {
                if let skip = policy.watchGapSkip { queue.push(t + skip + 0.001, .watchTick) }
                ask(t, &queue, &rng)
            }
        case .phoneGetsMissing(let index):
            guard policy.phoneRetransmitsReply, let again = retransmit(index) else { continue }
            retransmits += 1
            if let arrival = down.send(at: t, bytes: payloadBytes(.talkReply(again)), rng: &rng) { queue.push(arrival, .watchGets(again)) }
        case .watchTick:
            if shipped {
                let queuedUntil = voice.playsUntil, skippedBefore = voice.buffer.skipped.count
                guard let step = voice.tick(at: t) else { continue }  // her reply is over: the timer has nothing to do
                note(step, t, queuedUntil: queuedUntil, skippedBefore: skippedBefore)
                ask(t, &queue, &rng, shippedAsks: step.ask)
                if let tick = policy.watchTickSeconds { queue.push(t + tick, .watchTick) }
                continue
            }
            play(t)
            if let tick = policy.watchTickSeconds, !playback.isFinished {
                ask(t, &queue, &rng)
                queue.push(t + tick, .watchTick)
            }
        }
    }
    return DownlinkOutcome(firstVoiceAt: first, stalls: stalls, retransmits: retransmits,
                           finished: shipped ? voice.isFinished : playback.isFinished,
                           voiceSkipped: shipped ? voice.buffer.skipped.count : playback.skipped.count, skippedInTime: skippedInTime)
}

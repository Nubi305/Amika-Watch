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

    public init(phoneTickSeconds: Double?, phoneRetransmitsReply: Bool, gapRequestAfter: Double? = nil, watchGapSkip: Double? = nil) {
        self.phoneTickSeconds = phoneTickSeconds
        self.phoneRetransmitsReply = phoneRetransmitsReply
        self.gapRequestAfter = gapRequestAfter
        self.watchGapSkip = watchGapSkip
    }

    /// PhoneModel as of base commit 3084d24: a 0.5 s timer re-checks, `chunk_missing` from the Watch is ignored.
    public static let v1 = RelayPolicy(phoneTickSeconds: 0.5, phoneRetransmitsReply: false)
    /// After this piece's changes (docs/PERF.md).
    public static let current = RelayPolicy(phoneTickSeconds: 0.5, phoneRetransmitsReply: true,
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
}

/// The Watch records `seconds` of speech, sending each 9,600-byte chunk as it fills (WatchViewModel), the rest as the
/// final chunk at stop. The iPhone reassembles with AmikaCore's ChunkAssembler (PhoneModel). Virtual time.
public func simulateUplink(seconds: Double, profile: LinkProfile, policy: RelayPolicy, rng: inout SeededRandom,
                           horizon: Double = 30) -> UplinkOutcome {
    enum Event { case watchSends(TalkChunk), phoneGets(TalkChunk), watchGetsMissing(Int), phoneTick }
    let bytes = Int(seconds * Double(AudioFormat.bytesPerSecond)) / 2 * 2
    let pcm = Data((0..<bytes).map { UInt8(truncatingIfNeeded: $0 &* 31) })
    var parts = AudioChunker.split(pcm)
    var rest = Data()
    if let last = parts.last, last.count < wcMaxChunkBytes { rest = last; parts.removeLast() }
    let id = "sim", session = "sim-session"
    var queue = EventQueue<Event>()
    for (index, data) in parts.enumerated() {
        let produced = Double(index + 1) * Double(wcMaxChunkBytes) / Double(AudioFormat.bytesPerSecond)
        queue.push(min(produced, seconds), .watchSends(TalkChunk(id: id, sessionId: session, audioData: data, chunkIndex: index,
                                                                 totalChunks: -1, isFinal: false, timestamp: produced, context: WatchContext())))
    }
    queue.push(seconds, .watchSends(TalkChunk(id: id, sessionId: session, audioData: rest, chunkIndex: parts.count,
                                              totalChunks: parts.count + 1, isFinal: true, timestamp: seconds, context: WatchContext())))
    var sent: [Int: Data] = [:]
    var up = SerialLink(model: profile.up), down = SerialLink(model: profile.down)
    var assembler: ChunkAssembler?
    var retransmits = 0
    var tickScheduled = false

    func evaluate(_ t: Double, _ queue: inout EventQueue<Event>, _ rng: inout SeededRandom) -> Bool {
        guard var a = assembler else { return false }
        let next = a.next(at: t)
        assembler = a
        switch next {
        case .wait: return false
        case .complete, .proceedWithGaps, .timedOut: return true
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
            // Through the real dictionary encoding both ways, as WatchConnectivity would carry it.
            guard let carried = WCMessage(dictionary: WCMessage.talkRequest(chunk).dictionary()),
                  case .talkRequest(let decoded) = carried else { continue }
            if let arrival = up.send(at: t, bytes: payloadBytes(carried), rng: &rng) { queue.push(arrival, .phoneGets(decoded)) }
        case .phoneGets(let chunk):
            if assembler == nil { assembler = ChunkAssembler(startedAt: t, gapRequestAfter: policy.gapRequestAfter) }
            assembler?.add(index: chunk.chunkIndex, data: chunk.audioData, isFinal: chunk.isFinal, total: chunk.totalChunks, at: t)
            if let tick = policy.phoneTickSeconds, !tickScheduled { tickScheduled = true; queue.push(t + tick, .phoneTick) }
            if evaluate(t, &queue, &rng) {
                return UplinkOutcome(phoneReadyAt: t, pcm: assembler?.assemble() ?? Data(), retransmits: retransmits)
            }
        case .phoneTick:
            if evaluate(t, &queue, &rng) {
                return UplinkOutcome(phoneReadyAt: t, pcm: assembler?.assemble() ?? Data(), retransmits: retransmits)
            }
            if let tick = policy.phoneTickSeconds { queue.push(t + tick, .phoneTick) }
        case .watchGetsMissing(let index):
            // WatchViewModel resends the stored chunk once, as not-final.
            guard let data = sent[index] else { continue }
            retransmits += 1
            let again = TalkChunk(id: id, sessionId: session, audioData: data, chunkIndex: index, totalChunks: -1, isFinal: false,
                                  timestamp: t, context: WatchContext())
            if let arrival = up.send(at: t, bytes: data.count, rng: &rng) { queue.push(arrival, .phoneGets(again)) }
        }
    }
    return UplinkOutcome(phoneReadyAt: nil, pcm: Data(), retransmits: retransmits)
}

public struct DownlinkOutcome: Sendable {
    /// When the Watch starts playing her first sample (seconds, same clock as `start`); nil = never.
    public var firstVoiceAt: Double?
    /// Times playback ran dry after starting (a chunk arrived after its turn to play).
    public var stalls: Int
    public var retransmits: Int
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
    var first: Double?
    var playheadFree = 0.0  // when the queued audio runs out
    var stalls = 0
    var retransmits = 0
    func play(_ t: Double) {
        let ready = policy.watchGapSkip.map { playback.takePlayable(at: t, skipAfter: $0) } ?? playback.takePlayable()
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
            playback.add(index: r.audioChunkIndex, data: chunk, isFinal: r.audioIsFinal)
            play(t)
            if let gap = playback.gap {
                if let skip = policy.watchGapSkip { queue.push(t + skip + 0.001, .watchTick) }
                let ask = WCMessage.chunkMissing(id: "sim", missingIndex: gap, timestamp: t)
                if let arrival = up.send(at: t, bytes: payloadBytes(ask), rng: &rng) { queue.push(arrival, .phoneGetsMissing(gap)) }
            }
        case .phoneGetsMissing(let index):
            guard policy.phoneRetransmitsReply, let again = retransmit(index) else { continue }
            retransmits += 1
            if let arrival = down.send(at: t, bytes: payloadBytes(.talkReply(again)), rng: &rng) { queue.push(arrival, .watchGets(again)) }
        case .watchTick:
            play(t)
        }
    }
    return DownlinkOutcome(firstVoiceAt: first, stalls: stalls, retransmits: retransmits)
}

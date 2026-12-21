import Foundation

// Audio chunking and reassembly (spec 22.3), plus a WAV wrapper so AVAudioPlayer can play raw PCM.
// Formats: signed 16-bit little-endian mono PCM. Her replies are 24 kHz (spec 4.6, 18.8); the mic upload is 16 kHz
// (D-47, docs/DECISIONS.md): OpenAmika's speech to text resamples to 16 kHz anyway, and 24 kHz needs more than a slow
// Watch link carries (docs/PERF.md, upload format study).

public enum AudioFormat {
    /// Her voice (Bridge -> iPhone -> Watch speaker). Kept under this name for older callers; new code says `reply...`.
    public static let sampleRate = 24_000
    public static let bytesPerSecond = sampleRate * 2
    public static let replySampleRate = sampleRate
    public static let replyBytesPerSecond = bytesPerSecond
    /// The mic upload (Watch -> iPhone -> Bridge /audio, and the iPhone's own wake-phrase requests), D-47.
    public static let uploadSampleRate = 16_000
    public static let uploadBytesPerSecond = uploadSampleRate * 2
    /// 0.2 s of upload audio per `talk_request` (6,400 B). Spec 22.3's 9,600 B (`wcMaxChunkBytes`) was 0.2 s at 24 kHz
    /// and still sizes her reply chunks.
    public static let uploadChunkBytes = uploadBytesPerSecond / 5
    /// Spec 4.6 / 2.6: at most 15 seconds of mic per turn.
    public static let maxRecordSeconds: TimeInterval = 15
    /// The 15 s cap in upload bytes (480,000 at 16 kHz).
    public static let maxUploadBytes = Int(maxRecordSeconds) * uploadBytesPerSecond

    /// The `audio_format` name for mono PCM16 at `sampleRate` ("pcm16_16k_mono", "pcm16_24k_mono").
    public static func pcmFormatName(sampleRate: Int) -> String { "pcm16_\(sampleRate / 1_000)k_mono" }

    /// The rate an `audio_format` name says; nil for a name this build does not know.
    /// An allow-list of the two rates the apps send (review r4): no arithmetic on a number from the wire, so a huge
    /// one cannot overflow, and a rate no build records (8k, 48k) is not taken at its word.
    public static func sampleRate(ofFormatName name: String) -> Int? {
        [uploadSampleRate, replySampleRate].first { pcmFormatName(sampleRate: $0) == name }
    }

    /// Seconds of upload audio in this many bytes.
    public static func uploadSeconds(ofBytes count: Int, sampleRate: Int = uploadSampleRate) -> TimeInterval {
        TimeInterval(count) / TimeInterval(sampleRate * 2)
    }
}

public enum AudioChunker {
    /// The most chunks one utterance or reply can have: 6,000 chunks of 9,600 bytes is 57 MB, past ten minutes of
    /// either voice. A chunk index or `total_chunks` from the other device beyond it is a damaged or foreign message:
    /// it is dropped, so `0..<total` never loops (or allocates) billions of times and `index + 1` never overflows
    /// (crash-proof: a wire value of Int.max trapped in `max() + 1`).
    public static let maxChunks = 6_000

    /// `index` is one a chunk of this utterance can have.
    public static func validIndex(_ index: Int) -> Bool { (0..<maxChunks).contains(index) }

    /// `total`, when it is a count a message can carry; nil for unknown (-1 or 0) and for one past `maxChunks`.
    public static func validTotal(_ total: Int) -> Int? { (1...maxChunks).contains(total) ? total : nil }

    /// Splits PCM into chunks of at most `size` bytes (default 9,600 = 0.2 s), in order.
    public static func split(_ data: Data, size: Int = wcMaxChunkBytes) -> [Data] {
        precondition(size > 0)
        guard !data.isEmpty else { return [] }
        return stride(from: 0, to: data.count, by: size).map { start in
            data.subdata(in: (data.startIndex + start)..<(data.startIndex + min(start + size, data.count)))
        }
    }
}

/// Collects chunks of one utterance and decides when to ask for a missing one (spec 22.3 steps 4-5).
public struct ChunkAssembler: Sendable {
    public enum Next: Equatable, Sendable {
        /// Keep waiting for chunks.
        case wait
        /// Ask the sender for these indices again (once each).
        case requestRetransmit([Int])
        /// All here: send the whole thing on.
        case complete(Data)
        /// Gaps remain after the one retry: go on without them (log it, do not hang).
        case proceedWithGaps(Data, missing: [Int])
        /// Nothing arrived at all within the start timeout: "Couldn't hear you".
        case timedOut
    }

    public static let gapWait: TimeInterval = 2
    public static let startTimeout: TimeInterval = 5

    private var chunks: [Int: Data] = [:]
    private var total: Int?
    private var finalIndex: Int?
    private var requested: [Int: TimeInterval] = [:]
    private let startedAt: TimeInterval
    private var lastChunkAt: TimeInterval?
    /// nil: spec 22.3 as written, a gap is asked for once no chunk came for `gapWait`. Set: a gap (an index missing
    /// below one that arrived) is asked for once it has stayed open this long, even while the Watch is still
    /// recording, so it is back before the user stops. The iPhone uses `quickGapRequest` (docs/PERF.md).
    private let gapRequestAfter: TimeInterval?
    private var gapSeenAt: [Int: TimeInterval] = [:]

    public static let quickGapRequest: TimeInterval = 0.3

    /// How many times a gap is asked for (spec 17.6: "max 3 retries, 2s backoff"), `gapWait` apart; 1 by default.
    /// Only with `gapRequestAfter`.
    private let maxRequests: Int
    private var requestCount: [Int: Int] = [:]
    /// Time between requests for one gap, and from the last request to giving up (spec 17.6: 2 s).
    private let retryBackoff: TimeInterval

    /// With the end unknown and no chunk for this long, ask for the next index: if the Watch already sent it (a lost
    /// final chunk) it resends it with `is_final`; if not, it ignores the ask (SentVoiceChunks). nil = wait out
    /// `startTimeout` (5 s) as before. Only with `gapRequestAfter`. docs/PERF.md.
    private let probeEndAfter: TimeInterval?
    public static let quickEndProbe: TimeInterval = 0.6
    /// How many times the iPhone asks for one upload gap (spec 17.6: "max 3 retries, 2s backoff").
    public static let iPhoneGapRequests = 3

    /// The iPhone's assembler (PhoneModel; the lab's "current" policy): a gap asked for 0.3 s after it opens, up to
    /// 3 times 2 s apart, and a lost final chunk asked for after 0.6 s with no chunk (docs/PERF.md).
    public static func iPhone(startedAt: TimeInterval) -> ChunkAssembler {
        ChunkAssembler(startedAt: startedAt, gapRequestAfter: quickGapRequest, maxRequests: iPhoneGapRequests,
                       retryBackoff: gapWait, probeEndAfter: quickEndProbe)
    }

    public init(startedAt: TimeInterval, gapRequestAfter: TimeInterval? = nil, maxRequests: Int = 1,
                retryBackoff: TimeInterval = ChunkAssembler.gapWait, probeEndAfter: TimeInterval? = nil) {
        self.probeEndAfter = probeEndAfter
        self.startedAt = startedAt
        self.gapRequestAfter = gapRequestAfter
        self.maxRequests = max(1, maxRequests)
        self.retryBackoff = retryBackoff
    }

    public mutating func add(index: Int, data: Data, isFinal: Bool, total: Int, at now: TimeInterval) {
        guard AudioChunker.validIndex(index) else { return }
        chunks[index] = data
        if let total = AudioChunker.validTotal(total) { self.total = total }
        if isFinal { finalIndex = index }
        lastChunkAt = now
    }

    /// How many chunks there should be, once known (from `total_chunks` or the final chunk's index).
    public var expectedCount: Int? {
        total ?? finalIndex.map { $0 + 1 }
    }

    public var missing: [Int] {
        let upper = expectedCount ?? ((chunks.keys.max() ?? -1) + 1)
        return (0..<upper).filter { chunks[$0] == nil }
    }

    public var receivedCount: Int { chunks.count }

    public mutating func next(at now: TimeInterval) -> Next {
        guard let last = lastChunkAt else {
            return now - startedAt >= Self.startTimeout ? .timedOut : .wait
        }
        let gaps = missing
        if expectedCount != nil, gaps.isEmpty { return .complete(assemble()) }
        if gapRequestAfter != nil, let probe = probeEndAfter, expectedCount == nil, now - last >= probe {
            let next = (chunks.keys.max() ?? -1) + 1
            let count = requestCount[next, default: 0]
            if count < maxRequests, count == 0 || now - requested[next]! >= retryBackoff {
                requested[next] = now
                requestCount[next, default: 0] += 1
                return .requestRetransmit([next])
            }
        }
        if let quick = gapRequestAfter, !gaps.isEmpty {
            for index in gaps where gapSeenAt[index] == nil { gapSeenAt[index] = now }
            let due = gaps.filter { index in
                let count = requestCount[index, default: 0]
                guard count < maxRequests else { return false }
                return count == 0 ? now - gapSeenAt[index]! >= quick : now - requested[index]! >= retryBackoff
            }
            if !due.isEmpty {
                for index in due { requested[index] = now; requestCount[index, default: 0] += 1 }
                return .requestRetransmit(due)
            }
            // Every gap was asked for once, gapWait ago, and the end is known or nothing came for gapWait
            // (the final chunk may be lost too): go on without them, never hang.
            let givenUp = (expectedCount != nil || now - last >= Self.gapWait)
                && gaps.allSatisfy { requestCount[$0, default: 0] >= maxRequests && requested[$0].map { now - $0 >= retryBackoff } ?? false }
            return givenUp ? .proceedWithGaps(assemble(), missing: gaps) : .wait
        }
        guard now - last >= Self.gapWait else { return .wait }
        if expectedCount == nil && gaps.isEmpty {
            // No gap, but the final chunk never came (lost, or the Watch stopped). Don't hang: go on with what arrived.
            return now - last >= Self.startTimeout ? .proceedWithGaps(assemble(), missing: []) : .wait
        }
        let fresh = gaps.filter { requested[$0] == nil }
        if !fresh.isEmpty {
            for index in fresh { requested[index] = now }
            return .requestRetransmit(fresh)
        }
        let waitedEnough = gaps.allSatisfy { now - (requested[$0] ?? now) >= Self.gapWait }
        return waitedEnough ? .proceedWithGaps(assemble(), missing: gaps) : .wait
    }

    /// The chunks received, in index order; gaps are skipped.
    public func assemble() -> Data {
        chunks.keys.sorted().reduce(into: Data()) { $0.append(chunks[$1]!) }
    }
}

/// Watch playback queue: start after 2 chunks are buffered (or the final one arrived), then play in order.
public struct PlaybackBuffer: Sendable {
    private var chunks: [Int: Data] = [:]
    private var nextIndex = 0
    private var finalIndex: Int?
    private var started = false
    /// The last index, known from `audio_total_chunks` before the final chunk arrives (review B2).
    private var expectedLast: Int?
    private var lastArrivalAt: TimeInterval?
    private var asked: Set<Int> = []
    /// Chunks skipped as lost, in the order they were skipped: her voice cut there (re-review B1: the lab counts them).
    public private(set) var skipped: [Int] = []
    /// Skipped chunks that arrived afterwards anyway (too late to play).
    public private(set) var skippedThenArrived = 0
    private var skippedPending: Set<Int> = []

    public init() {}

    /// watch-real: voice that waited in the buffer while the Watch was suspended too long is not played: each chunk
    /// held keeps its place with nothing in it, so the order and the end still hold.
    public mutating func silenceBuffered() {
        for key in chunks.keys { chunks[key] = Data() }
    }

    public mutating func add(index: Int, data: Data, isFinal: Bool) {
        guard AudioChunker.validIndex(index) else { return }
        guard index >= nextIndex else {  // already played (a duplicate), or skipped
            if skippedPending.remove(index) != nil { skippedThenArrived += 1 }
            return
        }
        chunks[index] = data
        if isFinal { finalIndex = index }
    }

    /// Like `add(index:data:isFinal:)`, also taking the message's `audio_total_chunks` (-1 or 0 when unknown) and the
    /// arrival time, so a lost final chunk is a gap that is asked for and skipped (docs/PERF.md, review B2).
    public mutating func add(index: Int, data: Data, isFinal: Bool, total: Int, at now: TimeInterval) {
        guard AudioChunker.validIndex(index) else { return }
        if let total = AudioChunker.validTotal(total) { expectedLast = total - 1 }
        if isFinal { expectedLast = index }
        lastArrivalAt = now
        add(index: index, data: data, isFinal: isFinal)
    }

    /// How long after the last chunk arrived a chunk still missing at the end counts as lost (chunks of one reply
    /// arrive about 0.1 s apart on the assumed link; docs/PERF.md).
    public static let tailWait: TimeInterval = 0.5

    /// The end of her reply: the final chunk that arrived, else the one `audio_total_chunks` announced.
    private var lastIndex: Int? { finalIndex ?? expectedLast }

    /// The first missing chunk holding playback at `now`: a hole below a chunk that arrived (`gap`), or, with the end
    /// known, a chunk at the end that has not come within `tailWait` of the last arrival.
    private func holdingGap(at now: TimeInterval) -> Int? {
        if let gap { return gap }
        guard let end = lastIndex, nextIndex <= end, let last = lastArrivalAt, now - last >= Self.tailWait else { return nil }
        return (nextIndex...end).first { chunks[$0] == nil }
    }

    /// Chunks to ask the iPhone for at `now` (`chunk_missing`, spec 22.3 TTS step 4), each index once: every hole
    /// below a chunk that arrived, and with the end known, every chunk at the end not come within `tailWait`.
    public mutating func missingChunks(at now: TimeInterval) -> [Int] {
        var out: [Int] = []
        if let highest = chunks.keys.max(), highest > nextIndex {
            out += (nextIndex..<highest).filter { chunks[$0] == nil }
        }
        if let end = lastIndex, let last = lastArrivalAt, now - last >= Self.tailWait {
            let from = max(nextIndex, (chunks.keys.max() ?? (nextIndex - 1)) + 1)
            if from <= end { out += Array(from...end) }
        }
        let due = out.filter { !asked.contains($0) }
        asked.formUnion(due)
        return due
    }

    /// Chunks ready to play now, in order. Empty while buffering or waiting for the next index.
    /// The index of the next chunk to hand to the player.
    public var next: Int { nextIndex }

    public mutating func takePlayable() -> [Data] {
        if !started {
            let buffered = (nextIndex..<(nextIndex + 2)).allSatisfy { chunks[$0] != nil }
            guard buffered || (finalIndex != nil && chunks[nextIndex] != nil) else { return [] }
            started = true
        }
        var out: [Data] = []
        while let chunk = chunks.removeValue(forKey: nextIndex) {
            out.append(chunk)
            nextIndex += 1
        }
        return out
    }

    public var isFinished: Bool {
        guard let end = lastIndex else { return false }
        return nextIndex > end
    }

    /// Spec 18.8: "requests retransmit (max 1 retry), else plays with gap". How long a gap may hold playback before
    /// it is skipped.
    public static let gapSkipAfter: TimeInterval = 1.0
    private var gapSeenAt: (index: Int, at: TimeInterval)?

    /// Like `takePlayable()`, but a gap is skipped `skipAfter` seconds after it first shows in the buffer, so her
    /// voice can never stall forever on a chunk that is not coming. That clock starts even while seconds of her voice
    /// are still queued, which cuts resends that would have come in time (re-review B1): the Watch now calls
    /// `takePlayable(at:playsUntil:)`; this one stays for the lab's `reviewed` policy.
    public mutating func takePlayable(at now: TimeInterval, skipAfter: TimeInterval = PlaybackBuffer.gapSkipAfter) -> [Data] {
        var out = takePlayable()
        guard let missing = holdingGap(at: now) else {
            gapSeenAt = nil
            return out
        }
        if gapSeenAt?.index != missing { gapSeenAt = (missing, now) }
        // Resume at the next chunk that came; with none after a missing end, the reply is over (review B2).
        guard let seen = gapSeenAt, now - seen.at >= skipAfter, let before = skip(missing) else { return out }
        out += before
        out += takePlayable(at: now, skipAfter: skipAfter)
        return out
    }

    /// Like `takePlayable(at:skipAfter:)`, but the skip clock starts only once her voice has run dry: `playsUntil` is
    /// when the voice already handed to the player ends (nil or past = nothing playing). A gap behind seconds of
    /// queued voice holds nothing yet, so its resend still has that long to come (re-review B1: the clock used to
    /// start when the gap showed in the buffer, and in-time resends were cut). `bytesPerSecond`: her voice's rate.
    public mutating func takePlayable(at now: TimeInterval, playsUntil: TimeInterval?, skipAfter: TimeInterval = PlaybackBuffer.gapSkipAfter,
                                      bytesPerSecond: Int = AudioFormat.replyBytesPerSecond) -> [Data] {
        var out = takePlayable()
        let queuedUntil = max(playsUntil ?? now, now) + Double(out.reduce(0) { $0 + $1.count }) / Double(bytesPerSecond)
        guard let missing = holdingGap(at: now) else {
            gapSeenAt = nil
            return out
        }
        if gapSeenAt?.index != missing { gapSeenAt = (missing, now) }
        guard now >= queuedUntil, let seen = gapSeenAt else { return out }  // still playing: the gap holds nothing yet
        let clock = max(seen.at, playsUntil ?? seen.at)  // held since it showed or since the voice ran out, the later
        guard now - clock >= skipAfter, let before = skip(missing) else { return out }
        out += before
        let until = queuedUntil + Double(before.reduce(0) { $0 + $1.count }) / Double(bytesPerSecond)
        out += takePlayable(at: now, playsUntil: until, skipAfter: skipAfter, bytesPerSecond: bytesPerSecond)
        return out
    }

    /// Skips the gap at `missing`: returns what came before it (not started yet) and resumes at the next chunk that
    /// came; with none after a missing end, the reply is over (review B2). nil = nothing to resume at.
    private mutating func skip(_ missing: Int) -> [Data]? {
        guard let resume = chunks.keys.filter({ $0 > missing }).min() ?? lastIndex.map({ $0 + 1 }) else { return nil }
        var out: [Data] = []
        while let before = chunks.removeValue(forKey: nextIndex) {  // not started yet: play what came before the gap
            out.append(before)
            nextIndex += 1
        }
        for index in nextIndex..<max(nextIndex, resume) where chunks[index] == nil {
            skipped.append(index)
            skippedPending.insert(index)
        }
        nextIndex = resume
        started = true
        gapSeenAt = nil
        return out
    }

    /// The first index not yet received while later ones are, i.e. a gap to ask for (spec 22.3 TTS step 4).
    /// Before playback starts this also finds a missing second chunk (0 here, 1 lost, 2 here), which would
    /// otherwise hold the start until the final chunk came (docs/PERF.md).
    public var gap: Int? {
        guard let highest = chunks.keys.max(), highest > nextIndex else { return nil }
        return (nextIndex..<highest).first { chunks[$0] == nil }
    }
}

public enum WAV {
    /// A 44-byte RIFF header in front of 16-bit PCM, so AVAudioPlayer can play it from memory (never from disk).
    public static func wrap(pcm: Data, sampleRate: Int = AudioFormat.sampleRate, channels: Int = 1) -> Data {
        let bitsPerSample = 16
        let byteRate = sampleRate * channels * bitsPerSample / 8
        let blockAlign = channels * bitsPerSample / 8
        var header = Data()
        header.append(contentsOf: Array("RIFF".utf8))
        header.append(le32(UInt32(36 + pcm.count)))
        header.append(contentsOf: Array("WAVEfmt ".utf8))
        header.append(le32(16))
        header.append(le16(1))  // PCM
        header.append(le16(UInt16(channels)))
        header.append(le32(UInt32(sampleRate)))
        header.append(le32(UInt32(byteRate)))
        header.append(le16(UInt16(blockAlign)))
        header.append(le16(UInt16(bitsPerSample)))
        header.append(contentsOf: Array("data".utf8))
        header.append(le32(UInt32(pcm.count)))
        return header + pcm
    }

    /// Seconds of audio in a PCM buffer of this format.
    public static func duration(ofPCMBytes count: Int, sampleRate: Int = AudioFormat.sampleRate) -> TimeInterval {
        TimeInterval(count) / TimeInterval(sampleRate * 2)
    }

    private static func le32(_ v: UInt32) -> Data { withUnsafeBytes(of: v.littleEndian) { Data($0) } }
    private static func le16(_ v: UInt16) -> Data { withUnsafeBytes(of: v.littleEndian) { Data($0) } }
}

/// The Watch's copy of the voice chunks it sent this turn, so a `chunk_missing` from the iPhone is answered with
/// the same chunk. The last chunk keeps `is_final` and its total when resent; without them the iPhone waits its
/// 5 s for an end it already had (docs/PERF.md).
public struct SentVoiceChunks: Sendable {
    private var chunks: [Int: Data] = [:]
    public private(set) var finalIndex: Int?

    public init() {}

    public mutating func record(index: Int, data: Data, isFinal: Bool) {
        chunks[index] = data
        if isFinal { finalIndex = index }
    }

    /// The chunk to send again for `index`, or nil when it was never sent.
    public func resend(index: Int, id: String, sessionId: String, timestamp: TimeInterval, context: WatchContext) -> TalkChunk? {
        guard let data = chunks[index] else { return nil }
        let isFinal = index == finalIndex
        return TalkChunk(id: id, sessionId: sessionId, audioData: data, chunkIndex: index, totalChunks: isFinal ? index + 1 : -1,
                         isFinal: isFinal, timestamp: timestamp, context: context)
    }
}

/// The talk ids the iPhone has finished (sent to the Bridge, or timed out), so a resend that arrives late never
/// starts the same utterance again (review B1). Bounded: the oldest is forgotten first.
public struct FinishedTalks: Sendable {
    public let capacity: Int
    private var ids: [String] = []

    public init(capacity: Int = 64) { self.capacity = max(1, capacity) }

    public var count: Int { ids.count }
    public func contains(_ id: String) -> Bool { ids.contains(id) }

    public mutating func insert(_ id: String) {
        guard !ids.contains(id) else { return }
        ids.append(id)
        if ids.count > capacity { ids.removeFirst(ids.count - capacity) }
    }
}

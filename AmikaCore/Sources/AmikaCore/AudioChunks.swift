import Foundation

// Audio chunking and reassembly (spec 22.3), plus a WAV wrapper so AVAudioPlayer can play raw PCM.
// Format: 24 kHz, mono, signed 16-bit little-endian PCM (spec 4.6, 18.8).

public enum AudioFormat {
    public static let sampleRate = 24_000
    public static let bytesPerSecond = sampleRate * 2
    /// Spec 4.6 / 2.6: at most 15 seconds of mic per turn.
    public static let maxRecordSeconds: TimeInterval = 15
}

public enum AudioChunker {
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

    public init(startedAt: TimeInterval, gapRequestAfter: TimeInterval? = nil) {
        self.startedAt = startedAt
        self.gapRequestAfter = gapRequestAfter
    }

    public mutating func add(index: Int, data: Data, isFinal: Bool, total: Int, at now: TimeInterval) {
        guard index >= 0 else { return }
        chunks[index] = data
        if total > 0 { self.total = total }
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
        if let quick = gapRequestAfter, !gaps.isEmpty {
            for index in gaps where gapSeenAt[index] == nil { gapSeenAt[index] = now }
            let due = gaps.filter { requested[$0] == nil && now - gapSeenAt[$0]! >= quick }
            if !due.isEmpty {
                for index in due { requested[index] = now }
                return .requestRetransmit(due)
            }
            // Every gap was asked for once, gapWait ago, and the end is known or nothing came for gapWait
            // (the final chunk may be lost too): go on without them, never hang.
            let givenUp = (expectedCount != nil || now - last >= Self.gapWait)
                && gaps.allSatisfy { requested[$0].map { now - $0 >= Self.gapWait } ?? false }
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

    public init() {}

    public mutating func add(index: Int, data: Data, isFinal: Bool) {
        guard index >= nextIndex else { return }  // already played: a duplicate
        chunks[index] = data
        if isFinal { finalIndex = index }
    }

    /// Chunks ready to play now, in order. Empty while buffering or waiting for the next index.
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
        guard let finalIndex else { return false }
        return nextIndex > finalIndex
    }

    /// Spec 22.3: "if chunk missing ... else plays with gap". How long a gap may hold playback before it is skipped.
    public static let gapSkipAfter: TimeInterval = 1.0
    private var gapSeenAt: (index: Int, at: TimeInterval)?

    /// Like `takePlayable()`, but a gap that has held playback for `skipAfter` seconds is skipped, so her voice
    /// can never stall forever on a chunk that is not coming (docs/PERF.md). Call it on every chunk and on a timer.
    public mutating func takePlayable(at now: TimeInterval, skipAfter: TimeInterval = PlaybackBuffer.gapSkipAfter) -> [Data] {
        var out = takePlayable()
        guard let missing = gap else {
            gapSeenAt = nil
            return out
        }
        if gapSeenAt?.index != missing { gapSeenAt = (missing, now) }
        guard let seen = gapSeenAt, now - seen.at >= skipAfter, let resume = chunks.keys.filter({ $0 > missing }).min() else {
            return out
        }
        while let before = chunks.removeValue(forKey: nextIndex) {  // not started yet: play what came before the gap
            out.append(before)
            nextIndex += 1
        }
        nextIndex = resume
        started = true
        gapSeenAt = nil
        out += takePlayable(at: now, skipAfter: skipAfter)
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

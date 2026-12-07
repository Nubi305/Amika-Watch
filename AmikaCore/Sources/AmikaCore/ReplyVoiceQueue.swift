import Foundation

/// The Watch's handling of her reply voice for one Talk turn: what to hand to the player, when a chunk that is not
/// coming is skipped, what to ask the iPhone for again, and when the reply is over. WatchViewModel calls exactly
/// this on every reply chunk and on its 0.5 s timer, and the latency lab (AmikaSimKit) calls the same type, so the
/// tests, the lab and the CI gate judge the loop that ships (docs/reviews/v15-perf-r3.md B1; docs/PERF.md).
public struct ReplyVoiceQueue: Sendable {
    /// What one call asks the Watch to do.
    public struct Step: Sendable, Equatable {
        /// Her voice to hand to the player now, in order.
        public var play: [Data] = []
        /// Chunks to ask the iPhone for again (`chunk_missing`), each index once per reply.
        public var ask: [Int] = []
        /// `play` is the first voice of this reply.
        public var isFirstVoice = false
        /// The reply has reached its end: `play` holds its last voice (the player's `isLast`).
        public var finished = false
        /// The end was reached in this call. With `play` empty, a lost end was skipped: nothing more will play.
        public var endedNow = false
        /// When the voice handed to the player so far runs out.
        public var playsUntil: TimeInterval = 0

        public init() {}
    }

    public private(set) var buffer = PlaybackBuffer()
    /// When the voice handed to the player so far runs out; 0 before any. It moves only when voice is handed over:
    /// PlaybackBuffer's skip clock counts from it, so a call that takes nothing must leave it alone (r3 B1).
    public private(set) var playsUntil: TimeInterval = 0
    /// A chunk of her voice came for this reply.
    public private(set) var hasAudio = false
    private var playedAny = false
    /// Round 10: the `sentence_words` that came on each chunk, by index, until it is handed to the player.
    private var marks: [Int: Int] = [:]
    /// Her voice handed to the player, with where its sentences begin, for `heard_words` at a Stop.
    public private(set) var heard = WatchHeardWords()
    private let bytesPerSecond: Int

    public init(bytesPerSecond: Int = AudioFormat.replyBytesPerSecond) {
        self.bytesPerSecond = bytesPerSecond
    }

    public var isFinished: Bool { buffer.isFinished }

    /// The highest voice index handed to the player so far; -1 before any.
    public var playedThrough: Int { buffer.next - 1 }

    /// watch-real: the Watch was suspended for `ReplyLedger.voiceServeWithin` or more: the voice still waiting here is
    /// too old to play (her text still shows).
    public mutating func silenceBuffered() { buffer.silenceBuffered() }

    /// A chunk of her voice arrived (`talk_reply`). `total`: the message's `audio_total_chunks` (-1 or 0 = unknown).
    /// `sentenceWords`: its `sentence_words` (round 10), on the chunk that begins one of her sentences.
    public mutating func receive(index: Int, data: Data, isFinal: Bool, sentenceWords: Int? = nil, total: Int,
                                 at now: TimeInterval) {
        hasAudio = true
        if let sentenceWords, index >= buffer.next { marks[index] = sentenceWords }
        buffer.add(index: index, data: data, isFinal: isFinal, total: total, at: now)
    }

    /// Call after `receive` and from the timer (`tick`): takes what is ready, skips a gap that has held her voice for
    /// `PlaybackBuffer.gapSkipAfter` since the voice queued so far ran out, and lists the chunks to ask for.
    public mutating func drain(at now: TimeInterval) -> Step {
        var step = Step()
        let wasFinished = buffer.isFinished
        let from = buffer.next
        let skippedBefore = buffer.skipped.count
        step.play = buffer.takePlayable(at: now, playsUntil: playsUntil, bytesPerSecond: bytesPerSecond)
        // The chunks handed over, by index: from where the buffer stood to where it stands now, less those it skipped.
        let skippedNow = Set(buffer.skipped.dropFirst(skippedBefore))
        let indices = (from..<max(from, buffer.next)).filter { !skippedNow.contains($0) }
        for (i, chunk) in step.play.enumerated() {
            let index = i < indices.count ? indices[i] : nil
            heard.played(chunk, sentenceWords: index.flatMap { marks.removeValue(forKey: $0) })
        }
        if !step.play.isEmpty {
            playsUntil = max(playsUntil, now) + Double(step.play.reduce(0) { $0 + $1.count }) / Double(bytesPerSecond)
            step.isFirstVoice = !playedAny
            playedAny = true
        }
        step.finished = buffer.isFinished
        step.endedNow = !wasFinished && step.finished
        step.ask = buffer.missingChunks(at: now)
        step.playsUntil = playsUntil
        return step
    }

    /// The Watch's timer: nil while there is nothing to do (no voice came yet, or the reply is over).
    public mutating func tick(at now: TimeInterval) -> Step? {
        guard hasAudio, !buffer.isFinished else { return nil }
        return drain(at: now)
    }
}

/// What the Watch does with the mic when `TalkMachine.handle` returned true ("the recorder must stop").
public enum RecorderStop: Sendable, Equatable {
    /// Leave it.
    case no
    /// The turn goes on to Thinking (the 15 s cap): stop, and send what is left as the final chunk.
    case sendTheRest
    /// The turn is over (Stop, or the iPhone's `talk_timeout` while still listening): stop, send nothing more.
    case discard
}

extension TalkMachine {
    /// Maps `handle`'s result to the recorder (r3 B2: a `talk_timeout` while listening left the mic running).
    public func recorderStop(mustStop: Bool) -> RecorderStop {
        guard mustStop else { return .no }
        if case .thinking = state { return .sendTheRest }
        return .discard
    }
}

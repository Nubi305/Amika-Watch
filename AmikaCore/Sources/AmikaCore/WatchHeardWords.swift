import Foundation

/// Round 10: how many of her words had begun to play on the Watch when he pressed Stop, for `talk_interrupted`'s
/// `heard_words`. The iPhone counts the same way for its own voice (PhoneStreamVoice.startedWords): a sentence counts
/// once its first sample has played, and BrainHeard.cut keeps every word of it.
///
/// The Watch records each chunk of her voice as it hands it to the player, in play order, with the `sentence_words`
/// the iPhone put on the chunk that begins a sentence. At Stop it reads how many samples the player had played
/// (VoicePlayer.playedFrames, before the player is reset) and asks `heard(playedFrames:)`.
public struct WatchHeardWords: Sendable, Equatable {
    /// Where each sentence begins in her voice (in samples, 16-bit mono), and its words.
    private var starts: [(frame: Int64, words: Int)] = []
    /// Samples handed to the player so far. Int64: `Int` is 32 bits on the Watch (arm64_32, F-build-105).
    public private(set) var frames: Int64 = 0

    public init() {}

    public static func == (a: WatchHeardWords, b: WatchHeardWords) -> Bool {
        a.frames == b.frames && a.starts.elementsEqual(b.starts) { $0 == $1 }
    }

    /// A chunk of her voice handed to the player; `sentenceWords` from its `sentence_words` key.
    public mutating func played(_ chunk: Data, sentenceWords: Int?) {
        if let words = sentenceWords { starts.append((frames, max(0, words))) }
        frames += Int64(chunk.count / 2)
    }

    /// The words of every sentence whose first sample had played (`playedFrames`: samples the player had played).
    /// Nil when it cannot be told: voice played and none of it was marked (an iPhone older than round 10 marks
    /// nothing). 0 when none of her voice had been handed over, or none had played.
    public func heard(playedFrames: Int64) -> Int? {
        if frames == 0 || playedFrames <= 0 { return 0 }
        if starts.isEmpty { return nil }
        let played = max(Int64(0), playedFrames)
        return starts.reduce(0) { $0 + ($1.frame < played ? $1.words : 0) }
    }

    /// `heard_words` for a Stop on the Watch. `playedFrames`: samples the player had played (read before it is
    /// reset). `replyOver`: her reply had already played to its end (TalkMachine back to idle): he heard all of it,
    /// the words of `replyText` or of every sentence handed over, the more. `systemVoice`: the system voice was
    /// reading her text, which keeps no count: nil, as from an older Watch.
    public func atStop(playedFrames: Int64, replyOver: Bool, systemVoice: Bool, replyText: String) -> Int? {
        if replyOver { return max(starts.reduce(0) { $0 + $1.words }, BrainHeard.words(replyText)) }
        if systemVoice { return nil }
        return heard(playedFrames: playedFrames)
    }
}

/// Round 10, the iPhone's side: her turns the Watch speaks (her mind's, the iPhone silent), and the Watch's Stop for
/// each. A Stop while the turn runs is kept for the turn's end, where her turn is cut before her learn call
/// (`ended`); a Stop after it ended (the Watch was still playing) is a cut to make then (`stopped`). The newest few
/// turns only. `heard_words` counts every sentence the Watch began, the Mac's fixed line said first (MacAway.withHer)
/// included: that line is not hers, so its words come off. A Watch that sends no count keeps her first sentence; with
/// that line said first, her first sentence may not have played, and she keeps none.
public struct WatchStops: Sendable {
    /// What a Stop from the Watch leaves of her turn: `words` of hers (nil: her first sentence).
    public struct Heard: Sendable, Equatable {
        public var words: Int?
        public init(words: Int?) { self.words = words }
    }

    /// What `stopped` asks the app to do.
    public enum Late: Sendable, Equatable {
        /// Nothing now: not one of these turns, or it still runs (the cut comes at its end).
        case none
        /// The turn had ended: cut her kept turn to `words` (BrainPhoneTurn.heardKept) and tell her learner.
        case cut(words: Int?)
    }

    private enum State: Sendable {
        case running(Heard?)
        case ended(away: Int)
    }

    private var turns: [String: State] = [:]
    private var order: [String] = []
    public static let kept = 8

    public init() {}

    /// A turn the Watch will speak began (her mind may answer it).
    public mutating func began(_ id: String) {
        if turns[id] == nil { order.append(id) }
        turns[id] = .running(nil)
        while order.count > Self.kept { turns[order.removeFirst()] = nil }
    }

    /// The Watch's `talk_interrupted` for `id`, with its `heard_words`.
    public mutating func stopped(_ id: String, heardWords: Int?) -> Late {
        switch turns[id] {
        case .running(nil):
            turns[id] = .running(Heard(words: heardWords))
            return .none
        case .ended(let away):
            turns[id] = nil
            order.removeAll { $0 == id }
            return .cut(words: Self.hers(heardWords, away: away))
        default:
            return .none  // not one of these, or a second Stop: the first one counts
        }
    }

    /// The turn ended. `awayWords`: the words of the Mac's line said before her reply (0 without one). `herTurn`:
    /// her mind kept a turn (else nothing is kept here). Returns the Stop that came while it ran, as her words.
    public mutating func ended(_ id: String, awayWords: Int, herTurn: Bool) -> Heard? {
        guard case .running(let stop) = turns[id] else { return nil }
        if let stop {
            turns[id] = nil
            order.removeAll { $0 == id }
            return herTurn ? Heard(words: Self.hers(stop.words, away: awayWords)) : nil
        }
        if herTurn {
            turns[id] = .ended(away: max(0, awayWords))
        } else {
            turns[id] = nil
            order.removeAll { $0 == id }
        }
        return nil
    }

    static func hers(_ heard: Int?, away: Int) -> Int? {
        guard let heard else { return away > 0 ? 0 : nil }
        return max(0, heard - away)
    }
}

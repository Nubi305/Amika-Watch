import Foundation

// Two-threshold voice activity (docs/briefs/voice-turns.md, take 3 of docs/research/TAKE_SHEETS_2026-12.md). The idea
// is speech-core's streaming VAD (Apache-2.0): speech starts only when a speech probability stays at or above `onset`
// for `minSpeech`, and a pause opens only when it falls below `offset`. Values between the two keep the current state,
// so a soft trailing word does not open a pause and a click cannot start speech. No code was copied. Pure: the caller
// gives each chunk's probability (Silero's, one per 32 ms window) and its audio time.

/// Speech or not, chunk by chunk, with hysteresis. `voiced` after each `feed` is what the turn's end reads: true while
/// speech holds, false in silence, in a pause, and while a start is still unconfirmed.
public struct SpeechHysteresis: Sendable, Equatable {
    public struct Config: Sendable, Equatable {
        /// Silero's preset in speech-core (vad_config.h): onset 0.5, offset 0.35, 0.25 s to confirm speech, 0.1 s of
        /// quiet to end it.
        public var onset: Float = 0.5
        public var offset: Float = 0.35
        public var minSpeech: TimeInterval = 0.25
        /// Quiet this long ends speech (`.ended`); nil: a pause never ends here, the turn's end decides (TurnEnd).
        public var minSilence: TimeInterval? = 0.1

        public init(onset: Float = 0.5, offset: Float = 0.35, minSpeech: TimeInterval = 0.25,
                    minSilence: TimeInterval? = 0.1) {
            self.onset = onset
            self.offset = offset
            self.minSpeech = minSpeech
            self.minSilence = minSilence
        }
    }

    public enum Event: Sendable, Equatable {
        /// Speech confirmed; `at` is the start of its first chunk at or above onset.
        case started(at: TimeInterval)
        /// The probability fell below offset; `at` is that chunk's start.
        case paused(at: TimeInterval)
        /// Back at or above onset inside a pause.
        case resumed(at: TimeInterval)
        /// The pause reached `minSilence`; `at` is where the quiet began.
        case ended(at: TimeInterval)
    }

    enum State: Sendable, Equatable {
        case silence
        case pendingSpeech(since: TimeInterval)
        case speech
        case pendingSilence(since: TimeInterval)
    }

    public let config: Config
    private(set) var state: State = .silence

    public init(config: Config = Config()) {
        self.config = config
    }

    /// True while speech holds (confirmed and not in a pause).
    public var voiced: Bool { state == .speech }

    /// One chunk from `start` to `end` (audio time) with speech probability `probability`. A value that is not finite
    /// reads as quiet: a broken model answer never starts or holds speech.
    public mutating func feed(probability: Float, start: TimeInterval, end: TimeInterval) -> Event? {
        let p = probability.isFinite ? probability : 0
        switch state {
        case .silence:
            guard p >= config.onset else { return nil }
            state = .pendingSpeech(since: start)
            return confirm(since: start, end: end)
        case .pendingSpeech(let since):
            guard p >= config.offset else {
                state = .silence  // a false alarm: too short to be speech
                return nil
            }
            return confirm(since: since, end: end)
        case .speech:
            guard p < config.offset else { return nil }
            state = .pendingSilence(since: start)
            return .paused(at: start)
        case .pendingSilence(let since):
            if p >= config.onset {
                state = .speech
                return .resumed(at: start)
            }
            if let minSilence = config.minSilence, end - since >= minSilence - 1e-9 {  // audio time adds up in floats
                state = .silence
                return .ended(at: since)
            }
            return nil
        }
    }

    private mutating func confirm(since: TimeInterval, end: TimeInterval) -> Event? {
        guard end - since >= config.minSpeech - 1e-9 else { return nil }
        state = .speech
        return .started(at: since)
    }
}

import Foundation

// End of turn by meaning (docs/briefs/voice-turns.md item 1). The idea is pipecat's Smart Turn (BSD-2-Clause) and
// speech-core's turn detector (Apache-2.0): ask an end-of-turn model at each short pause, end the turn when it says
// the speaker is done, and otherwise wait for a silence cap. No code was copied. Pure: audio time comes in, nothing is
// read from the system; the model is the caller's (`ask` out, `verdict` in), so tests and the pause set's replay give
// its answers without it.

/// When a spoken turn ends, from voice and pauses in audio time. With a judge (`judged`): at each pause of
/// `askAfter` it asks once whether the speaker sounds done, and ends the turn on a yes; a pause that reaches
/// `silenceCap` ends it whatever was answered. Without one, it ends after `VoiceActivity.silenceToEnd` of quiet, as
/// before. Never asks while her own voice plays (`herVoicePlaying`): the model would hear her, not them.
public struct TurnEnd: Sendable, Equatable {
    /// A pause this long is asked about (speech-core and pipecat stop their VAD at 0.2 s for Smart Turn).
    public static let askAfter: TimeInterval = 0.2
    /// The longest pause a turn can hold when the judge keeps saying "not done" (the brief: about 2 s). The Watch's own
    /// VoiceActivity ends at this too, so the iPhone, which judges, decides the end.
    public static let silenceCap: TimeInterval = 2.0
    /// P(done) above this ends the turn at once. Chosen on two of the pause set's four voices (am_michael, am_adam:
    /// the lowest that cuts at most 2 of their 112 Talks) and judged on the other two (docs/research/
    /// VOICE_TURNS_2026-12.md). pipecat's own default, 0.5, cut 42 of 224: Kokoro speaks each half of a mid-thought
    /// Talk as a whole sentence, so an audio-only model often hears its first half as done.
    public static let doneAbove: Double = 0.982

    public enum Action: Sendable, Equatable {
        /// Ask the judge about the turn's audio up to `upTo` (audio time); answer with `verdict(pause:probability:)`.
        case ask(pause: Int, upTo: TimeInterval)
        /// The turn is over: `byMeaning` when the judge said so, false at the cap (or the old rule's 1.5 s).
        case ended(byMeaning: Bool)
        /// review-53 option (c), unjudged turns that hear words: transcribe the turn's audio up to `upTo` (the 0.5 s
        /// guess) and answer with `words(pause:heard:)`; words that stop mid-thought hold this pause to 2.0 s.
        case hear(pause: Int, upTo: TimeInterval)
    }

    public let judged: Bool
    public let doneAbove: Double
    /// The pause asked about; `askAfter` unless a measurement sets another.
    public let asksAfter: TimeInterval
    public private(set) var heardVoice = false
    public private(set) var ended = false
    /// The pause last asked about, while its answer is still wanted (voice since makes it stale).
    public private(set) var pending: Int?
    public private(set) var asks = 0
    private var lastVoiceAt: TimeInterval = 0
    private var askedThisPause = false
    /// review-53 option (c): unjudged, the words heard at each pause guess set that pause's end (ThoughtEnd).
    public let hearsWords: Bool
    /// The pause whose words are awaited (voice since makes it stale).
    public private(set) var hearing: Int?
    public private(set) var hears = 0
    private var heardThisPause = false
    /// This pause's end, when its words stopped mid-thought (voice since clears it).
    public private(set) var pauseCap: TimeInterval?

    public init(judged: Bool, doneAbove: Double = TurnEnd.doneAbove, asksAfter: TimeInterval = TurnEnd.askAfter,
                hearsWords: Bool = false) {
        self.judged = judged
        self.doneAbove = doneAbove
        self.asksAfter = asksAfter
        self.hearsWords = hearsWords && !judged
    }

    /// The silence that ends a turn with no answer from the judge: the cap when judged; else 1.5 s, or this pause's
    /// end when its words stopped mid-thought.
    public var cap: TimeInterval { judged ? Self.silenceCap : (pauseCap ?? VoiceActivity.silenceToEnd) }

    /// One slice of audio ending at `time`: voice or not. Returns what to do now.
    public mutating func feed(voiced: Bool, at time: TimeInterval, herVoicePlaying: Bool = false) -> [Action] {
        guard !ended else { return [] }
        if voiced {
            heardVoice = true
            lastVoiceAt = time
            askedThisPause = false
            pending = nil  // they went on: an answer about the pause before is about a turn that is not over
            heardThisPause = false
            hearing = nil
            pauseCap = nil
            return []
        }
        guard heardVoice else { return [] }
        var actions: [Action] = []
        let quiet = time - lastVoiceAt
        if judged, !askedThisPause, !herVoicePlaying, quiet >= asksAfter - 1e-9 {  // audio time adds up in floats
            askedThisPause = true
            asks += 1
            pending = asks
            actions.append(.ask(pause: asks, upTo: time))
        }
        if hearsWords, !heardThisPause, !herVoicePlaying, quiet >= VoiceActivity.pauseToGuess - 1e-9 {
            heardThisPause = true
            hears += 1
            hearing = hears
            actions.append(.hear(pause: hears, upTo: time))
        }
        if quiet >= cap - 1e-9 {
            ended = true
            pending = nil
            hearing = nil
            actions.append(.ended(byMeaning: false))
        }
        return actions
    }

    /// The judge's answer about pause `pause`: P(done). A stale answer (voice since, another pause asked, the turn
    /// already over) does nothing.
    public mutating func verdict(pause: Int, probability: Double) -> [Action] {
        guard !ended, pending == pause else { return [] }
        pending = nil
        guard probability > doneAbove else { return [] }
        ended = true
        return [.ended(byMeaning: true)]
    }

    /// review-53 option (c): the words heard up to pause `pause`. True when they stopped mid-thought and this pause now
    /// ends at ThoughtEnd.midThoughtAfter. A stale answer (voice since, the turn over) does nothing.
    @discardableResult
    public mutating func words(pause: Int, heard: String?) -> Bool {
        guard !ended, hearing == pause else { return false }
        hearing = nil
        let after = ThoughtEnd.endAfter(heard: heard)
        guard after > VoiceActivity.silenceToEnd else { return false }
        pauseCap = after
        return true
    }

    /// The judge could not answer (no model, an error): the pause waits for the cap, as if it said "not done".
    public mutating func noVerdict(pause: Int) {
        if pending == pause { pending = nil }
    }
}

import Foundation

/// Crash-hunt (release probe 50860889840): a sentence of her voice that never says it has finished must not hold her
/// turn open. Her turn waits for her voice to go quiet before it ends (StreamingRelay.run: `untilIdle`), and the
/// sentence's end comes from AVAudioPlayer or AVSpeechSynthesizer calling back. In that probe, her mind finished
/// (mind-done) and the turn never reached its end: Stop stayed up for 600 s and her line was never put in Chat, while
/// the main thread was free. Each sentence now has a bound: past it the voice stops for the turn, her words stay on
/// screen, and the turn ends. These are the bounds; PhoneStreamVoice keeps them (VoiceWatch).
public enum VoiceBound {
    /// Seconds past a sentence's own length before it counts as stuck.
    public static let slack: TimeInterval = 5
    /// Seconds the system voice's lookup (SystemVoice.withEnglish, off main) may take on top.
    public static let lookup: TimeInterval = 5

    /// Her recorded voice for one sentence: its length, and slack.
    public static func played(_ duration: TimeInterval) -> TimeInterval {
        max(0, duration.isFinite ? duration : 0) + slack
    }

    /// A sentence the system voice reads at `rate` (AVSpeechUtterance; Settings use 0.42 to 0.58): twice its
    /// syllables' time at that rate (WordMouth.syllable is one at the default rate), the voice lookup, and slack.
    public static func read(_ text: String, rate: Float) -> TimeInterval {
        let syllables = text.split(whereSeparator: \.isWhitespace).reduce(0) { $0 + max(1, WordMouth.syllables(of: String($1)).count) }
        let speed = max(0.25, Double(rate) / WordMouth.defaultRate)
        return 2 * Double(syllables) * WordMouth.syllable / speed + lookup + slack
    }
}

/// One sentence's bound at a time: `start` arms it, `ended` (the sentence ended, or the voice stopped or paused)
/// disarms it, and `stuck` runs only when the sentence that armed it is still the one playing. Used on the main
/// actor; the clock is given, so the tests run on a fake one.
@MainActor
public final class VoiceWatch {
    public typealias Schedule = (_ seconds: TimeInterval, _ fire: @escaping @MainActor () -> Void) -> Void
    private let schedule: Schedule
    private var armed = 0
    private var current = 0

    public init(schedule: @escaping Schedule) { self.schedule = schedule }

    /// Arms the bound for the sentence that starts now.
    public func start(_ seconds: TimeInterval, stuck: @escaping @MainActor () -> Void) {
        armed += 1
        let mine = armed
        current = mine
        schedule(seconds) { [weak self] in
            guard let self, self.current == mine else { return }
            self.current = 0
            stuck()
        }
    }

    /// The sentence ended (or the voice stopped or paused): its bound no longer fires.
    public func ended() { current = 0 }

    public var isArmed: Bool { current != 0 }
}

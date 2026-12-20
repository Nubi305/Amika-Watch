import Foundation

// Barge-in by voice (docs/briefs/voice-turns.md item 2): they can cut her off by talking over her. The rules are
// speech-core's (Apache-2.0, docs/pipeline.md "Interruption handling"), taken as ideas, no code copied:
// - a barge-in is confirmed only after `confirmAfter` (1.0 s) of continuous speech, which filters her own voice's
//   echo and a cough;
// - once confirmed she pauses; if they stop within `recoverWithin` (0.4 s) of the confirmation it was not for her, and
//   she resumes where she paused; otherwise her reply is stopped for good, the existing interrupt event goes to the
//   iPhone (TalkAction.interruptAndListen: `talk_interrupted`) and their words become the next turn;
// - for `guardAfterHer` (0.3 s) after her voice stops playing the mic's voice is ignored: it is her echo settling;
// - an empty transcript of their words resets to Idle (nothing is said, nothing hangs).
// Pure: every time comes from the caller's clock (an injected clock in the app, audio time in tests).

public struct BargeIn: Sendable, Equatable {
    public static let confirmAfter: TimeInterval = 1.0
    public static let recoverWithin: TimeInterval = 0.4
    public static let guardAfterHer: TimeInterval = 0.3

    public enum State: Sendable, Equatable {
        /// She is not speaking. The turn logic owns the mic.
        case idle
        /// Her voice is playing; nobody is talking over her.
        case herTurn
        /// They started talking over her at `since`; she plays on until it is confirmed.
        case heardThem(since: TimeInterval)
        /// Confirmed at `at` (they started at `since`): she is paused, waiting to see if they go on.
        case herPaused(since: TimeInterval, at: TimeInterval)
        /// The barge-in held: her reply is stopped, their turn (from `since`) is being heard and transcribed.
        case theirTurn(since: TimeInterval)
        /// Her voice stopped at `at`: voice before `at + guardAfterHer` is her echo.
        case guarded(at: TimeInterval)
    }

    public enum Action: Sendable, Equatable {
        /// Pause her voice where it is (a barge-in is confirmed but may still recover).
        case pauseHer
        /// They stopped within 0.4 s: resume her where she paused, nothing of theirs is kept.
        case resumeHer
        /// Stop her reply for good and send the interrupt event; their turn's audio starts at `from` (their onset, so
        /// the first second is not lost).
        case interrupt(from: TimeInterval)
    }

    public private(set) var state: State = .idle

    public init() {}

    /// Whether voice heard now may start a turn of theirs (false while she plays or her echo settles).
    public func voiceCounts(at now: TimeInterval) -> Bool {
        switch state {
        case .idle, .theirTurn: true
        case .guarded(let at): now >= at + Self.guardAfterHer
        case .herTurn, .heardThem, .herPaused: false
        }
    }

    /// Her voice started playing (a reply, or a resumed one).
    public mutating func herVoiceStarted(at now: TimeInterval) {
        switch state {
        case .idle, .guarded, .herTurn: state = .herTurn
        case .heardThem, .herPaused, .theirTurn: break  // a reply arriving while they talk does not reset them
        }
    }

    /// Her voice stopped playing (her reply ended, or the app stopped it).
    public mutating func herVoiceStopped(at now: TimeInterval) {
        switch state {
        case .herTurn, .heardThem: state = .guarded(at: now)
        case .herPaused, .theirTurn, .idle, .guarded: break
        }
    }

    /// One reading of the mic at `now`: voice or not, from the caller's VAD (Silero's smoothed speech flag, after echo
    /// cancellation: a single quiet reading breaks "continuous"). Returns what to do.
    public mutating func mic(voiced: Bool, at now: TimeInterval) -> [Action] {
        if case .guarded(let at) = state, now >= at + Self.guardAfterHer { state = .idle }
        switch state {
        case .idle, .guarded, .theirTurn:
            return []
        case .herTurn:
            if voiced { state = .heardThem(since: now) }
            return []
        case .heardThem(let since):
            guard voiced else {
                state = .herTurn  // too short: an echo, a cough; she never stopped
                return []
            }
            guard now - since >= Self.confirmAfter - 1e-9 else { return [] }
            state = .herPaused(since: since, at: now)
            return [.pauseHer]
        case .herPaused(let since, let at):
            if !voiced, now - at < Self.recoverWithin - 1e-9 {
                state = .herTurn
                return [.resumeHer]
            }
            guard now - at >= Self.recoverWithin - 1e-9 else { return [] }
            state = .theirTurn(since: since)
            return [.interrupt(from: since)]
        }
    }

    /// Their turn's words came back from her ears. Returns true when they make a turn (the caller sends it). Empty
    /// (only spaces): false, and back to Idle with nothing said, so nothing hangs. Either way the barge-in is over.
    @discardableResult
    public mutating func transcript(_ text: String) -> Bool {
        guard case .theirTurn = state else { return false }
        state = .idle
        return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Stop, a new turn by touch, a closed talk: forget everything.
    public mutating func reset() { state = .idle }
}

import Foundation

// watch-real: when a Talk turn ends, once. Before watch-real the Watch let go of its audio session whenever Talk was
// idle or failed, so its 0.5 s tick deactivated the session twice a second and moved the turn's end time each time
// (docs/COMPANION_NEXT.md problem 1). Now a turn ends on the change from a turn state to a resting one, never on a
// tick that finds it resting.

public struct TurnEndWatch: Sendable, Equatable {
    /// Turns ended so far (for the Lab and the tests).
    public private(set) var count = 0

    public init() {}

    /// True exactly when `before` -> `after` ends a turn: Listening, Thinking, Speaking or Paused gave way to Idle,
    /// a failure, or "Tap to replay audio".
    public mutating func ended(from before: TalkState, to after: TalkState) -> Bool {
        guard Self.inTurn(before), !Self.inTurn(after) else { return false }
        count += 1
        return true
    }

    public static func inTurn(_ state: TalkState) -> Bool {
        switch state {
        case .listening, .thinking, .speaking, .paused: true
        case .idle, .replayOffered, .failed: false
        }
    }
}

/// The Watch's 0.5 s tick, used to see that the app was suspended (wrist down): a gap longer than this between two
/// ticks. The turn then resumes (TalkEvent.linkResumed) and the Watch asks for the parts it missed.
public enum WatchTickGap {
    public static let suspended: TimeInterval = 2

    public static func wasSuspended(lastTick: TimeInterval?, now: TimeInterval) -> Bool {
        guard let lastTick else { return false }
        return now - lastTick > suspended
    }
}

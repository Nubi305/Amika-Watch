import Foundation

/// everywhere step 5: her Home body is never frozen while she is awake (breath, sway and blinks always run), and it
/// spends fewer frames when only those move. While a gesture, a clip, an emotion change or her mouth moves: 60 frames
/// a second, as before (AliveDirector.bodyFrameInterval). While only her breath, sway and blinks move: 20 (a blink
/// still spans three frames). Every pause the body already had stays: Always On, asleep, Reduce Motion, Low Power.
/// Frames only while visible: SwiftUI stops a TimelineView that is off screen or in the background.
public enum AlivePace {
    /// Her body's frame interval while only her breath, sway and blinks move.
    public static let stillInterval: TimeInterval = 1.0 / 20

    /// Whether more than her breath, sway and blinks move in this frame.
    public static func moving(_ frame: AliveFrame) -> Bool {
        frame.state == .talking || frame.fromState != nil || frame.mouthOpen > 0.01 || frame.mouthFrom != nil
            || frame.body.fidget != nil || frame.body.clip != nil
    }

    /// The body's frame interval: bodyFrameInterval, lowered to `stillInterval` while nothing but her idle moves.
    /// `moving`: the last drawn frame's `moving`; the first frame of a new gesture draws at the still rate, then fast.
    public static func bodyInterval(state: PetState, speaking: Bool, conditions: AliveConditions, moving: Bool) -> TimeInterval? {
        paced(AliveDirector.bodyFrameInterval(state: state, speaking: speaking, conditions: conditions), state: state,
              speaking: speaking, moving: moving)
    }

    /// The same for a rate the app already read (AliveEnvironment.bodyFrameInterval: on the Watch, nil with the wrist down).
    /// A walk or a touch she answers counts as `moving`.
    public static func paced(_ full: TimeInterval?, state: PetState, speaking: Bool, moving: Bool) -> TimeInterval? {
        guard let full else { return nil }
        guard !moving, !speaking, state != .talking, full < stillInterval else { return full }
        return stillInterval
    }

    /// Frames a second, for the Home energy probe's report.
    public static func framesPerSecond(_ interval: TimeInterval?) -> Double { interval.map { 1 / $0 } ?? 0 }
}

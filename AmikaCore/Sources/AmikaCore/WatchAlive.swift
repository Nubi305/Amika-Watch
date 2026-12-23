import Foundation

// She is alive on the Apple Watch (docs/briefs/watch-alive.md step 1, D-27810): breathing, blinking, glancing, her
// mouth following her voice, sleepy late at night, at a frame rate the Watch can afford, and still when no one can see
// her (wrist down) or the battery asks for it (Low Power). The placeholder glow and the layered art on the Watch read their
// redraw rate here; what she does each instant is AliveDirector's, as everywhere else.

/// The Watch's redraw budget for her face, and the conditions it is drawn under.
public enum WatchAlive {
    /// Idle on the Watch: 15 frames a second. A blink (0.15 to 0.32 s) is drawn half shut or shut for at least 0.114 s,
    /// so every blink lands on at least one frame (WatchAliveTests); breath, sway and glances are slow enough for it.
    public static let idleInterval: TimeInterval = 1.0 / 15

    /// How often her face redraws on the Watch; nil = a still frame.
    /// - `wristDown`: the app is not the active scene (the wrist is lowered, or another app is in front). No one sees
    ///   her, so nothing is drawn, her voice included: the sound plays, the mouth catches up when the wrist comes up.
    /// - Otherwise the iPhone's plan (AliveDirector.frameInterval: Always On and asleep still; Low Power and Reduce
    ///   Motion redraw only for her mouth), with idle capped at `idleInterval`. Talking keeps 30 fps: the lip-sync
    ///   measurements (MouthBlend's hold and fade) were made at 30.
    public static func frameInterval(state: PetState, speaking: Bool, conditions: AliveConditions,
                                     wristDown: Bool) -> TimeInterval? {
        if wristDown { return nil }
        // The Watch's battery is small: in Low Power she is redrawn only for her voice, as before.
        if conditions.lowPower, !speaking { return nil }
        guard let base = AliveDirector.frameInterval(state: state, speaking: speaking, conditions: conditions) else {
            return nil
        }
        if speaking || state == .talking { return base }
        return max(base, idleInterval)
    }

    /// A player with a fixed rate of its own (the private PNG set at 20 fps, so its 120 ms blink lands on a frame; her
    /// full body at 60) pauses where the alive face does: wrist down, Always On, Reduce Motion (the PNG set has no
    /// breath-only mode), and Low Power unless her voice is playing.
    public static func fixedRateInterval(_ interval: TimeInterval, speaking: Bool, conditions: AliveConditions,
                                         wristDown: Bool) -> TimeInterval? {
        if wristDown || conditions.luminanceReduced || conditions.reduceMotion { return nil }
        if conditions.lowPower && !speaking { return nil }
        return interval
    }

    /// The conditions her Watch face is drawn under: the system's (Reduce Motion, Always On, Low Power) and the local
    /// hour, so late at night her lids are heavier, her breath slower and her head droops (AliveDirector, DayEnergy).
    /// The hour is passed in (R-024): the app gives the device's, tests a made-up one.
    public static func conditions(reduceMotion: Bool, luminanceReduced: Bool, lowPower: Bool,
                                  hour: Double?) -> AliveConditions {
        AliveConditions(reduceMotion: reduceMotion, luminanceReduced: luminanceReduced, lowPower: lowPower,
                        hour: hour)
    }
}

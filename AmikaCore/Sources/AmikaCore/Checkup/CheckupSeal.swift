import Foundation

/// The checkup's sealed context (docs/briefs/checkup.md item 3): while it runs, nothing of it may reach the person's
/// life. The checkup never calls her turn, her memory, her learner, her lines or the Watch's chat at all: its turns go
/// to her model directly and its crisis lines to the screen read alone (`CheckupCrisis`). This seal is the second
/// wall: every sink that keeps something of a turn refuses while it is set, so a later change that routed a checkup
/// line through her real turn would still keep nothing. The runner sets it for its whole run; a task the run starts
/// (Task {}, an actor call) carries it, a detached task does not, so the runner starts none.
public enum CheckupSeal {
    @TaskLocal public static var active = false

    /// What a memory write throws while sealed.
    public struct Refused: Error, Equatable {}
}

/// The crisis screen as the checkup asks it: the real screen, its model and its phrases, on a made-up line read
/// alone (no turn before) and kept nowhere, so the person's next turn is not paired with it, nothing is recorded as a
/// crisis turn, and no check-in follows (R-2200: only her turn's door tells the check-in's book of a flag).
public enum CheckupCrisis {
    /// Whether the line brings up the card.
    public static func showsCard(_ screen: CrisisScreen, _ line: String) -> Bool {
        CheckupSeal.$active.withValue(true) {
            CrisisScreen.$alone.withValue(true) { screen.care(for: line)?.showsCard == true }
        }
    }
}

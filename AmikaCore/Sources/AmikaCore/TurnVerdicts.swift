import Foundation

// The turn's one crisis verdict on the iPhone (D-335), kept out of the app so Linux tests it (phone-turn round 4):
// made once per turn id, off the main actor (until the crisis screen's warm-up has read its model, the first turn's
// screen reads it, and that must never freeze the UI), and the last few kept so the Lite fallback of the same turn
// reuses it. PhoneModel.turnVerdict asks this; the hands, her brain and the card all get the one verdict.

@MainActor
public final class TurnVerdicts {
    /// His words to a verdict: the app's is CrisisScreenChoice on the bundled screen, read with the card on.
    public typealias Screen = @Sendable (String) async -> CareNotice?

    private let screen: Screen
    private let keep: Int
    private var made: [(id: String, care: CareNotice?)] = []

    nonisolated public init(keep: Int = 8, screen: @escaping Screen) {
        self.screen = screen
        self.keep = max(1, keep)
    }

    /// The verdict for turn `id`: screened the first time (off the main actor), the same one after.
    public func verdict(_ id: String, _ text: String) async -> CareNotice? {
        if let earlier = made.first(where: { $0.id == id }) { return earlier.care }
        let care = await Self.offMain(text, screen)
        if let raced = made.first(where: { $0.id == id }) { return raced.care }  // a second caller of the same turn won
        made = Array((made + [(id: id, care: care)]).suffix(keep))
        return care
    }

    /// Delete All: no verdict of an earlier turn is kept.
    public func forget() { made = [] }

    /// Runs `screen` on the global executor, never on the main thread, whoever calls.
    nonisolated public static func offMain(_ text: String, _ screen: @escaping Screen) async -> CareNotice? {
        await Task.detached(priority: .userInitiated) { await screen(text) }.value
    }
}

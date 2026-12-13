import Foundation

/// When the app puts the crisis card on screen by itself, over everything (ways-in, reviewer round 42-3), from the
/// door's global hook (PhoneModel.onScreened, every person's turn). A flagged turn normally shows its card where its
/// words went: beside her line in Chat, or over Send's queue in the status bar while it is queued.
///
/// What the code covers (round 51-2): a flagged tell for a turn the door no longer holds one step later, with no card
/// beside a line of it in Chat. That is a turn dropped at its entry: Send's queue full (its tell comes with no turn
/// opened), and a turn that enters the door (PhoneModel.turn) while Delete All already runs (told, then closed at
/// once; today only intents, left to their own path, and Wake, whose recording is not read before the queue, enter it).
/// Not covered: a turn told while it waits its place or sits in Send's queue is open at its tell; when Delete All or its
/// time drops it later, no tell comes, so no cover (docs/KNOWN_ISSUES.md). Typed words refused during Delete All make
/// no tell: their card is the notice's, in Chat's composer. An intent's flagged turn is left out: its own path sets the
/// card (AppNavigator.open with its verdict), and the same card twice would only replace itself.
public enum CrisisSheetRule {
    /// The care to show in the sheet, or nil. Read just after the tell (one step later on the main actor), when a
    /// dropped turn is already closed. `turnOpen`: the door still holds the turn (running, waiting its place or queued);
    /// `cardShown`: this turn's card is already beside her line in Chat. Delete All's notice does not count (round
    /// 49-4): its card is drawn only in Chat's composer, which may not be the screen in front.
    public static func sheet(for screened: TurnDoor.Screened, source: TurnDoor.Source, turnOpen: Bool,
                             cardShown: Bool) -> CareNotice? {
        guard case .flagged(let care) = screened, care.showsCard, source != .intent else { return nil }
        return turnOpen || cardShown ? nil : care
    }
}

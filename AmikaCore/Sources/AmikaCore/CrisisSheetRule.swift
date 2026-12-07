import Foundation

/// When the app puts the crisis card on screen by itself, as a sheet over everything (ways-in, reviewer round 42-3),
/// from the door's global hook (PhoneModel.onScreened, every person's turn). A flagged turn normally shows its card
/// where its words went: beside her line in Chat, over Send's queue in the status bar, or in the line Delete All shows.
/// A flagged turn the door drops before any of that (Send's queue full, Delete All while it waited, a turn that gave up
/// its place) would show nothing; the sheet is for that turn. An intent's flagged turn is left out: its own path sets
/// the sheet (AppNavigator.open with its verdict), and the same card twice would only replace itself.
public enum CrisisSheetRule {
    /// The care to show in the sheet, or nil. Read just after the tell (one step later on the main actor), when a
    /// dropped turn is already closed. `turnOpen`: the door still holds the turn (running, waiting its place or queued);
    /// `cardShown`: a card for this turn is already on screen (her line in Chat with it, or Delete All's line).
    public static func sheet(for screened: TurnDoor.Screened, source: TurnDoor.Source, turnOpen: Bool,
                             cardShown: Bool) -> CareNotice? {
        guard case .flagged(let care) = screened, care.showsCard, source != .intent else { return nil }
        return turnOpen || cardShown ? nil : care
    }
}

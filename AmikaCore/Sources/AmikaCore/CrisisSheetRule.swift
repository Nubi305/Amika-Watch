import Foundation

/// When the app puts the crisis card on screen by itself, over everything (ways-in, reviewer round 42-3),
/// from the door's global hook (PhoneModel.onScreened, every person's turn). A flagged turn normally shows its card
/// where its words went: beside her line in Chat, or over Send's queue in the status bar while it is queued. A flagged
/// turn the door drops before that (Send's queue full, Delete All while it waited, a turn that gave up its place) would
/// show its card nowhere, or only in Chat's composer (Delete All's notice); the cover is for that turn. An intent's flagged turn is left out: its own path sets
/// the sheet (AppNavigator.open with its verdict), and the same card twice would only replace itself.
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

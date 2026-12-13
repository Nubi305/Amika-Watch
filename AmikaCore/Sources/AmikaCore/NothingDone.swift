import Foundation

/// The lead's context note (D-437 ask 2): on a turn her mind answers and the hands did nothing, her context line says
/// nothing acted, so she never says she set, sent, checked or saw something nothing did. Behind a switch, off by default:
/// the app's `inApp`, the eval's mind setting `nothing_done_note`, amika-brain's `nothing_done_note` (one wording:
/// amika_brain/nothing_done.py, whose test reads this file). It goes in his newest message's context line only (the
/// BrainContextLine `extra`, as MacAway's note): her system prompt and history, the cached prefix, do not change.
public enum NothingDone {
    /// Off until phone-eval has measured it on and off (missed set, held-out, first sound).
    public static let inApp = false

    public static let note = "nothing was set, sent, changed or looked up this turn: unless this context shows it, you can't set, book or "
        + "message anything, check mail, the weather or opening hours, or see through the camera, so never say you did "
        + "or will"

    /// Whether a turn carries it: her mind answers it (her own, or after MacAway's line) and nothing acted.
    public static func applies(_ path: PhoneTurnRoute.Path, acted: Bool) -> Bool {
        !acted && (path == .her || path == .macAwayWithHer)
    }

    /// The app's `extra` for her context line: the note when the switch is on and the turn carries it, else none.
    public static func extra(_ path: PhoneTurnRoute.Path, acted: Bool, on: Bool = inApp) -> [String] {
        on && applies(path, acted: acted) ? [note] : []
    }
}

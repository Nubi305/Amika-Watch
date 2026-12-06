import Foundation

/// The iPhone's one door for a turn (PhoneModel `turn(text:pcm:source:)`): the Talk button, Send and App Intents
/// (ways-in) go through the same steps (crisis screen, hands, her mind, care rules); this is the part that hands back
/// what she said for the turn, read from Chat as it went there, care and all.
public enum TurnDoor {
    /// Where a turn came from. Only the caller differs: every source takes the same steps.
    public enum Source: String, Sendable, CaseIterable {
        case talk, typed, intent
    }

    /// Her last line added after `mark` (the id of Chat's last line before the turn; nil when Chat was empty). Nil when
    /// she said nothing, or when `mark` is gone (Delete All emptied Chat during the turn: nothing of it is handed back).
    public static func reply<Line, ID: Equatable>(_ lines: [Line], after mark: ID?, id: (Line) -> ID,
                                                  hers: (Line) -> Bool) -> Line? {
        var start = lines.startIndex
        if let mark {
            guard let at = lines.lastIndex(where: { id($0) == mark }) else { return nil }
            start = lines.index(after: at)
        }
        return lines[start...].last(where: hers)
    }
}

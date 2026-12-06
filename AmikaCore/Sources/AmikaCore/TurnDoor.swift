import Foundation

/// The iPhone's one door for a turn (PhoneModel `turn(text:pcm:source:onVerdict:)`): the Talk button, Send and App
/// Intents (ways-in) go through the same steps (crisis screen, hands, her mind, care rules); this is the part that
/// hands back, for that one turn, its crisis verdict as soon as the screen has run, then her line as it went to Chat
/// and what kind of turn it was.
public enum TurnDoor {
    /// Where a turn came from. Only the caller differs: every source takes the same steps.
    public enum Source: String, Sendable, CaseIterable {
        case talk, typed, intent
    }

    /// What answered the turn. `kept`: a plain turn (her mind, Lite or the Mac answered and it was filed); `hands`: her
    /// hands took it (booked, not booked, or a question back); `macAway`: MacAway's fixed line (alone or before hers);
    /// `fallback`: an error or fallback line, and any turn nothing marked (a caller never says "Got it." on a guess).
    public enum Kind: String, Sendable, CaseIterable {
        case kept, hands, macAway = "mac_away", fallback
    }

    /// The kind of a turn the iPhone answered on `path` (PhoneTurnRoute).
    public static func kind(_ path: PhoneTurnRoute.Path) -> Kind {
        switch path {
        case .hands: .hands
        case .macAwayLine, .macAwayWithHer: .macAway
        case .her, .lite, .mac: .kept
        }
    }

    /// Her last line in Chat for turn `id` (lines of other turns, speaks-first or the hands' own, are not it). Nil when
    /// she said nothing for it, or Delete All emptied Chat during the turn.
    public static func reply<Line>(_ lines: [Line], turn id: String, turnId: (Line) -> String?,
                                   hers: (Line) -> Bool) -> Line? {
        lines.last { turnId($0) == id && hers($0) }
    }
}

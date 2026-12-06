import Foundation

/// The iPhone's one door for a turn (PhoneModel `turn(text:pcm:source:onVerdict:)`): the Talk button, Send and App
/// Intents (ways-in) go through the same steps (crisis screen, hands, her mind, care rules); this is the part that
/// hands back, for that one turn, its crisis verdict as soon as the screen has run, then her line as it went to Chat
/// and what kind of turn it was.
public enum TurnDoor {
    /// Where a turn came from (the log and the tests tell callers apart by it). Only the caller differs: every source
    /// takes the same steps. `reply`: his answer to a line she said first (speaks-first's notification Reply).
    public enum Source: String, Sendable, CaseIterable {
        case talk, typed, wake, watch, intent, reply
    }

    /// The turn's crisis screen, as the care holds read it: once per turn, before her mind answers. A screen that did
    /// not finish in time never reads as clear: `unknown`, unless the phrase backstop flags his words.
    public enum Screened: Sendable, Equatable {
        case flagged(CareNotice)
        case clear
        case unknown

        /// `screen`: the screen's own verdict (`.some(nil)`: it ran and flagged nothing), or nil when it did not finish
        /// in time (or could not run); `backstop`: the phrase backstop on his words.
        public static func of(screen: CareNotice??, backstop: CareNotice?) -> Screened {
            if case .some(let care) = screen {
                if let care, care.showsCard { return .flagged(care) }
                if let backstop, backstop.showsCard { return .flagged(backstop) }
                return .clear
            }
            if let backstop, backstop.showsCard { return .flagged(backstop) }
            return .unknown
        }

        /// From a line's care alone (a spoken turn, screened inside the turn): a card is flagged, anything else unknown.
        public static func of(line care: CareNotice?) -> Screened {
            if let care, care.showsCard { return .flagged(care) }
            return .unknown
        }

        public var flagged: Bool { if case .flagged = self { true } else { false } }
        public var care: CareNotice? { if case .flagged(let care) = self { care } else { nil } }
    }

    /// What answered the turn. `kept`: a plain turn (her mind, Lite or the Mac answered and it was filed); `hands`: her
    /// hands took it (booked, not booked, refused, or a question back: PhoneHands does not yet say which); `macAway`: MacAway's fixed line (alone or before hers);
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

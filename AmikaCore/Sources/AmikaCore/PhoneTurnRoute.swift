import Foundation

/// Which path answers a turn the iPhone took, once the hands have had their turn: the one decision
/// PhoneModel.answerOnIPhone makes and the eval's turn (AmikaPhoneTurnKit CoreTurn) makes the same way, so what the eval
/// scores is the path the app ships (the lead, after true-word: "the eval measures the path the app ships").
public struct PhoneTurnRoute: Sendable, Equatable {
    public enum Path: String, Sendable, Equatable, CaseIterable {
        /// The Mac takes it: the iPhone answers nothing (answerOnIPhone returns false, the Bridge answers).
        case mac
        /// The hands' fixed line (PhoneHands): no model asked.
        case hands
        /// MacAway's fixed true line alone: no model asked.
        case macAwayLine = "mac_away_line"
        /// MacAway's line, then her own mind's reply to the rest (MacAway.withHer, her prompt with MacAway.contextNote).
        case macAwayWithHer = "mac_away_with_her"
        /// Her own mind (BrainSession).
        case her
        /// Apple's on-device model with the Lite prompt.
        case lite
    }

    public var path: Path
    /// The fixed line said first: the hands' or MacAway's, nil on the other paths.
    public var line: String?
    /// A flagged turn that also reads as a Mac request, the Mac away, her mind ready: her own turn, no Mac line.
    public var careFirst: Bool

    public init(path: Path, line: String? = nil, careFirst: Bool = false) {
        (self.path, self.line, self.careFirst) = (path, line, careFirst)
    }

    /// - `answerer`: TurnAnswerer.decide for his words.
    /// - `handsLine`: the hands' reply (PhoneHands.line), nil when the turn is not theirs.
    /// - `paired`: a Bridge was set up on this iPhone; `careShown`: the turn's crisis verdict shows a card.
    /// - `herMindReady`: her mind ready as the pocket plan says; `herTurnReady`: her turn exists to answer (PhoneHerMind.turn).
    public static func of(_ answerer: TurnAnswerer, handsLine: String?, macAway: Bool, paired: Bool, careShown: Bool,
                          herMindReady: Bool, herTurnReady: Bool) -> PhoneTurnRoute {
        let choice = answerer.choice
        let careFirst = MacAway.careFirst(choice, macAway: macAway, careShown: careShown, herMindReady: herMindReady)
        let awayLine = handsLine ?? MacAway.answer(choice, macAway: macAway, paired: paired, careShown: careShown,
                                                   herMindReady: herMindReady)
        guard choice.brain == .iPhone || awayLine != nil || careFirst else { return PhoneTurnRoute(path: .mac, careFirst: careFirst) }
        if let handsLine { return PhoneTurnRoute(path: .hands, line: handsLine, careFirst: careFirst) }
        if let awayLine {
            if herMindReady, herTurnReady, case .needsMac = choice.reason {
                return PhoneTurnRoute(path: .macAwayWithHer, line: awayLine, careFirst: careFirst)
            }
            return PhoneTurnRoute(path: .macAwayLine, line: awayLine, careFirst: careFirst)
        }
        if answerer.mind == .her || careFirst, herTurnReady { return PhoneTurnRoute(path: .her, careFirst: careFirst) }
        return PhoneTurnRoute(path: .lite, careFirst: careFirst)
    }
}

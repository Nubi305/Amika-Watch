import Foundation

// review-64 (watch-alive step 3): the one rule for how long a crisis card stays on the Watch (R-022).
// It stays until the person closes it, or until a reply to a turn they began after it has really arrived and is itself
// not care. A start, a timeout, a lost link, idle time and a relaunch never clear it. Every card the Watch raises goes
// through here (WristCardStore): her reply's, a late flag's, a flagged Quick Idea's, a flagged errand's.

public struct WristCard: Sendable, Equatable {
    public enum Moment: Sendable, Equatable {
        /// A crisis flag came, for any turn.
        case flagged(CareNotice)
        /// The person began a turn (spoken or typed). Nothing has answered it yet.
        case turnStarted(id: String)
        /// The turn ended with no answer: stopped, not heard, too slow, a mic fault.
        case turnEnded
        case linkLost
        /// Five idle minutes: a new session.
        case idle
        /// The app was started again; `wasUp`: a card was on screen when it went away (`load`).
        case relaunched(wasUp: Bool)
        /// Her whole reply to `turn` is here. `real`: her own answer, not a fallback line, an error or a stopped turn.
        case replied(turn: String, care: CareNotice?, real: Bool)
        case closed
        case deletedAll
    }

    /// The card on screen, or nil.
    public private(set) var care: CareNotice?
    /// The last turn begun after the card went up: only its reply can take the card down.
    private var newTurn: String?

    public init() {}

    /// Only its being up is kept over a relaunch, never why: with no category known, the card also says what to do if
    /// someone could get hurt (CrisisCard.make).
    public static let kept = CareNotice(categories: [], sources: ["phrase"])

    public mutating func after(_ moment: Moment) {
        switch moment {
        case .flagged(let notice):
            guard notice.showsCard else { return }  // a medical note is not a card
            care = notice
            newTurn = nil
        case .turnStarted(let id):
            if care != nil, !id.isEmpty { newTurn = id }
        case .turnEnded, .linkLost, .idle:
            break
        case .relaunched(let wasUp):
            if wasUp, care == nil { care = Self.kept }
        case .replied(let turn, let notice, let real):
            if let notice, notice.showsCard {
                after(.flagged(notice))
            } else if real, turn == newTurn {
                self = WristCard()
            }
        case .closed, .deletedAll:
            self = WristCard()
        }
    }

    // MARK: over a relaunch

    /// Holds only that a card is up: no words, no category, no turn. Delete All sweeps it (DeleteAll.keysToRemove).
    public static let key = "amika.wristCardUp"

    public func save(_ defaults: UserDefaults) {
        if care != nil { defaults.set(true, forKey: Self.key) } else { defaults.removeObject(forKey: Self.key) }
    }

    public static func load(_ defaults: UserDefaults) -> WristCard {
        var card = WristCard()
        card.after(.relaunched(wasUp: defaults.bool(forKey: key)))
        return card
    }
}

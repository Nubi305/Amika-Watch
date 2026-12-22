import Foundation

/// Whether Chat follows its newest line (crash-hunt step 3 and first-run step 8, combined by the lead's decision):
/// - at the newest line it follows each new line and her words as they stream;
/// - once they scroll up it stays exactly where they are, until they come back or tap the way back;
/// - their own Send always goes to the newest line;
/// - a crisis card is brought into view and held there: nothing scrolls away from its numbers.
///
/// Her words are followed by the conversation's height, which changes once per wrapped line, never by reading the draft
/// (freeze-root: ChatView.body evaluated per token is a suspect for the main thread's gaps). AmikaPhone's ChatFollow
/// feeds it and scrolls when told to.
public struct ChatFollowing: Sendable, Equatable {
    /// What the scroll view shows, in whole points so a layout's rounding is no change.
    public struct Spot: Sendable, Equatable {
        /// The newest line's end is in view, above what covers the bottom.
        public var near: Bool
        /// How far down the conversation is seen.
        public var visibleBottom: Int
        public var contentHeight: Int
        /// The height the conversation has on screen: the keyboard and the composer change it.
        public var room: Int

        /// From what the scroll view reports. Its own visible rect reaches under the composer, the tab bar and the
        /// keyboard (offset plus the whole container), so what those cover is taken off here: counted as seen, a line
        /// 60 pt under the keyboard was "at the newest line" and Chat did not follow it, and a scroll up shorter than
        /// the cover was no scroll up (Compile 51057614925).
        public init(offset: Double, containerHeight: Double, coveredBottom: Double, contentHeight: Double) {
            let room = containerHeight - coveredBottom
            self.init(visibleBottom: offset + room, contentHeight: contentHeight, room: room)
        }

        public init(visibleBottom: Double, contentHeight: Double, room: Double) {
            near = visibleBottom >= contentHeight - ChatFollowing.slack
            self.visibleBottom = Int(visibleBottom.rounded())
            self.contentHeight = Int(contentHeight.rounded())
            self.room = Int(room.rounded())
        }
    }

    /// How far from the end still counts as at it, in points: less than a line, so any real scroll up is kept.
    public static let slack = 16.0

    public private(set) var following = true
    private var spot: Spot?
    private var mover = Mover.none

    /// Who moves the conversation, when it is not Chat following.
    public enum Mover: Sendable, Equatable {
        case none
        /// Their finger, or its glide.
        case finger
        /// An animated scroll Chat did not start: a tap on the status bar, VoiceOver, or iOS making room for the
        /// keyboard (which changes the room, and is no move of theirs).
        case other
    }
    private var holdingCard = false

    public init() {}

    /// The layout or the offset changed. True: scroll to the newest line.
    public mutating func saw(_ new: Spot) -> Bool {
        let resized = spot.map { $0.contentHeight != new.contentHeight || $0.room != new.room } ?? false
        let wentUp = spot.map { new.visibleBottom < $0.visibleBottom } ?? false
        if mover == .other, let spot, spot.room != new.room { mover = .none }
        spot = new
        if holdingCard { return false }
        if mover == .finger { following = new.near; return false }
        // An animated scroll lets go only by going up: her words landing under it are no scroll away.
        if mover == .other, wentUp, !new.near { following = false }
        if new.near { following = true; return false }
        return following && resized
    }

    /// A scroll that is not Chat's own began (`finger`, `other`) or came to rest (`none`).
    public mutating func moved(by mover: Mover) {
        if mover == .none {
            if self.mover == .finger { following = spot?.near ?? true }
        } else if mover == .finger {
            holdingCard = false
        }
        self.mover = mover
    }

    /// A line landed. True: scroll to it. One of theirs (they just sent it) always is.
    public mutating func newLine(fromThem: Bool) -> Bool {
        if fromThem { goToNewest() }
        return following
    }

    /// The way back, tapped.
    public mutating func goToNewest() {
        following = true
        mover = .none
        holdingCard = false
    }

    /// A crisis card is being brought into view; then `cardIsShown`.
    public mutating func showCard() {
        following = false
        mover = .none
        holdingCard = true
    }

    public mutating func cardIsShown() {
        guard holdingCard else { return }
        holdingCard = false
        following = spot?.near ?? true
    }
}

/// Whether the way back (`chatNewest`) shows. It floats over the conversation and takes no room from it, so it must not
/// lie over a crisis card: its numbers stay readable and tappable (Compile 51057614925: its strip covered a row).
public struct ChatWayBack: Sendable, Equatable {
    /// Where something is on screen, top to bottom, in whole points.
    public struct Band: Sendable, Equatable {
        public var top: Int
        public var bottom: Int

        public init(top: Double, bottom: Double) {
            self.top = Int(top.rounded(.down))
            self.bottom = Int(bottom.rounded(.up))
        }
    }

    /// The space kept between the button and a card, in points.
    public static let gap = 8

    /// The button's place, known also while it is hidden.
    public var place: Band?
    /// The crisis cards laid out now, by the card's own key (TurnCards.key).
    public var cards: [String: Band] = [:]

    public init() {}

    public func shows(following: Bool) -> Bool {
        guard !following else { return false }
        guard !cards.isEmpty else { return true }
        guard let place else { return false }  // a card and no known place: never risk its numbers
        return cards.values.allSatisfy { $0.bottom + Self.gap <= place.top || $0.top >= place.bottom + Self.gap }
    }
}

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
        /// The newest line's end is in view.
        public var near: Bool
        public var contentHeight: Int
        /// The height the conversation has on screen: the keyboard and the composer change it.
        public var room: Int

        public init(visibleBottom: Double, contentHeight: Double, room: Double) {
            near = visibleBottom >= contentHeight - ChatFollowing.slack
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
        if mover == .other, let spot, spot.room != new.room { mover = .none }
        spot = new
        if holdingCard { return false }
        if mover != .none { following = new.near; return false }
        if new.near { following = true; return false }
        return following && resized
    }

    /// A scroll that is not Chat's own began (`finger`, `other`) or came to rest (`none`).
    public mutating func moved(by mover: Mover) {
        if mover == .none {
            if self.mover != .none { following = spot?.near ?? true }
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

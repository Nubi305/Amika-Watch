import Foundation

// crisis-late (docs/briefs/crisis-late.md; the lead's ruling D-67001, saved in the notes as D-27801): a crisis flag
// that lands after the turn's 2 s wait (TurnVerdicts.replyWait) undoes what that turn did. Before this, the late
// verdict reached only needs-you, the door's caller and `onScreened` (docs/research/CRISIS_AUDIT_2026-12-20.md, root
// cause A, hole 1): "set an alarm for 3am so nobody finds me before morning" stayed set.
//
// What is decided here (tested on Linux, LateFlagTests): which of the turn's bookings and place reminders go, what the
// Watch is sent, and which deeds may never run before the model's own verdict. PhoneHands.undo(turn:) carries it out
// on the iPhone (the notifications, AlarmKit, the countdown, the place watch, her recap), forgets everything that
// waits for the person's next turn, and PhoneModel tells her learner and the Watch.

public enum LateFlag {
    /// What a late flag takes back from turn `turn`.
    public struct Undo: Sendable, Equatable {
        /// Booked by the turn and still pending: cancelled, with their follow-ups and their Lock Screen countdown.
        public var bookings: [HandsBooking]
        /// Place reminders the turn set: no longer watched.
        public var placeReminders: [String]

        public var isEmpty: Bool { bookings.isEmpty && placeReminders.isEmpty }
    }

    /// What turn `turn` booked, read from the ledger and the place watches by the turn id each one carries.
    public static func undo(turn: String, ledger: HandsLedger, places: [PlaceRemindOrder]) -> Undo {
        Undo(bookings: ledger.items.filter { $0.turnId == turn },
             placeReminders: places.filter { $0.turnId == turn }.map(\.id))
    }

    /// The reply with every booking and place reminder it makes marked as turn `turn`'s, before anything is booked.
    public static func stamped(_ reply: HandsReply, turn: String?) -> HandsReply {
        guard let turn else { return reply }
        var reply = reply
        reply.actions = reply.actions.map { action in
            switch action {
            case .book(var booking):
                if booking.turnId == nil { booking.turnId = turn }
                return .book(booking)
            case .placeRemind(var order):
                if order.turnId == nil { order.turnId = turn }
                return .placeRemind(order)
            default:
                return action
            }
        }
        return reply
    }

    /// Deeds that cannot be taken back once done: they wait for the model's own verdict, with no time limit, as
    /// Lite's turn already does (PhoneModel.liteText). Opening the message sheet or the call prompt (their words go
    /// to someone), cancelling bookings (a cancelled alarm does not come back by itself), clearing or taking items off
    /// a list (the items are gone from her memory). HomeKit writes belong here too; the lead has none yet.
    public static func waitsForVerdict(_ reply: HandsReply) -> Bool {
        reply.actions.contains { action in
            switch action {
            case .compose, .cancel, .listRemove, .listClear: true
            default: false
            }
        }
    }

    /// The Watch's second result for a turn it sent, once the late flag came: her fixed crisis line with the card,
    /// never her model's words (R-2200). The same id: the Watch shows the card on the turn it began.
    public static func watchCare(id: String, sessionId: String, care: CareNotice, timestamp: TimeInterval) -> TalkReplyChunk {
        var chunk = TalkReplyChunk(id: id, sessionId: sessionId, textChunk: line, textIsFinal: true, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: "idle",
                                   fallback: false, error: "", timestamp: timestamp)
        chunk.care = care
        chunk.wholeText = true
        return chunk
    }

    /// Her line when a late flag took back what she had just done for them: fixed, never her model's.
    public static let line = "I've stopped what I set up just now. I'm here with you. " + CrisisCard.line
}

/// The turns a late flag has reached, newest last (a few): a booking that iOS confirms after its turn was flagged
/// (PhoneHands.book waits up to 10 s for iOS) is cancelled as soon as it lands, and nothing of the turn waits.
public struct LateFlagged: Sendable, Equatable {
    public static let keep = 16
    public private(set) var turns: [String] = []

    public init() {}

    public mutating func flag(_ turn: String) {
        turns = Array((turns.filter { $0 != turn } + [turn]).suffix(Self.keep))
    }

    public func contains(_ turn: String?) -> Bool { turn.map(turns.contains) ?? false }

    public mutating func forget() { turns = [] }
}

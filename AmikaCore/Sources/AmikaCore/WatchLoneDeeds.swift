import Foundation

// Small deeds with no iPhone in reach (docs/briefs/watch-alone.md steps 3 and 4). The Watch starts a timer by itself and
// nothing else: a late crisis flag takes a timer back whole (LateFlag), an alarm or a reminder it may not. Every other
// turn is kept for the iPhone (WatchLoneOutbox).
//
// The timer is read by the iPhone's own rules (Hands.reply), so the Watch does what the iPhone would do for the same
// words, or it does nothing. The turn still goes to the iPhone, marked as done (WatchDone): the iPhone files it, reads
// it again with its full screen, and never runs it.

/// The mark on a turn the Watch handled: what it did, with the deed's own id and her line.
public struct WatchDone: Codable, Sendable, Equatable {
    public var deedId: String
    public var kind: HandsBooking.Kind
    public var fireAt: TimeInterval
    /// Her fixed line on the Watch, filed as hers.
    public var line: String

    public init(deedId: String, kind: HandsBooking.Kind, fireAt: TimeInterval, line: String) {
        (self.deedId, self.kind, self.fireAt, self.line) = (deedId, kind, fireAt, line)
    }

    public func wire() -> [String: Any] { ["deed_id": deedId, "kind": kind.rawValue, "fire_at": fireAt, "line": line] }

    /// What is filed when the mark has no line.
    public static let plainLine = "I did this on your Watch."

    /// A mark that cannot be read whole is still a mark: the turn was done, so it is never run.
    public init(wire: [String: Any]) {
        self.init(deedId: wire["deed_id"] as? String ?? "", kind: (wire["kind"] as? String).flatMap(HandsBooking.Kind.init) ?? .timer,
                  fireAt: (wire["fire_at"] as? NSNumber)?.doubleValue ?? wire["fire_at"] as? Double ?? 0,
                  line: wire["line"] as? String ?? Self.plainLine)
    }
}

public enum WatchLoneDeeds {
    /// What the Watch knows when a turn is read alone.
    public struct Situation: Sendable, Equatable {
        /// The link has been down past its grace (LinkGrace `.notReachable`), and still is.
        public var iPhoneAway: Bool
        /// The iPhone said that it files a marked turn and never runs it, and that AGENT.md lets a timer run unasked.
        public var iPhoneFilesDeeds: Bool
        /// The last turn of theirs whose words the Watch never had (a spoken Talk, answered by the iPhone).
        public var unreadTurnAt: TimeInterval?
        /// iOS on the Watch may show the timer's notification.
        public var mayNotify: Bool

        public init(iPhoneAway: Bool, iPhoneFilesDeeds: Bool, unreadTurnAt: TimeInterval?, mayNotify: Bool) {
            (self.iPhoneAway, self.iPhoneFilesDeeds, self.unreadTurnAt, self.mayNotify) = (iPhoneAway, iPhoneFilesDeeds, unreadTurnAt, mayNotify)
        }
    }

    public struct Deed: Sendable, Equatable {
        public var booking: HandsBooking
        /// Hers, fixed (HandsTimer.timer's).
        public var line: String
        public var mark: WatchDone { WatchDone(deedId: booking.id, kind: booking.kind, fireAt: booking.fireAt, line: line) }
    }

    /// The timer to start now, or nil: the turn waits for the iPhone. Only for words the full screen read and cleared,
    /// with the turn before them read here too: a turn within the pair's window that only the iPhone heard may be the
    /// first half of what these words mean.
    public static func timer(for text: String, reading: WatchLone.Reading, turnId: String, in here: Situation,
                             clock: HandsClock, id: String = UUID().uuidString) -> Deed? {
        guard reading.reader == .full, reading.care == nil else { return nil }
        guard here.iPhoneAway, here.iPhoneFilesDeeds, here.mayNotify else { return nil }
        let now = clock.now.timeIntervalSince1970
        if let at = here.unreadTurnAt, now - at < CrisisScreen.pairWindow { return nil }
        guard Hands.intent(text) == .timer, Hands.twoParts(text) == nil,
              let reply = Hands.reply(to: text, intent: .timer, clock: clock, ledger: HandsLedger(), id: id),
              reply.actions.count == 1, case .book(var booking) = reply.actions[0], booking.kind == .timer else { return nil }
        booking.turnId = turnId
        return Deed(booking: booking, line: reply.text)
    }

    /// Kept for the iPhone, and what they asked is not set: never a line that sounds as if it were.
    public static let notSetLine = "Your iPhone isn't connected, so this isn't set yet. I'll do it when it's back, unless its time has passed."

    /// Her line for a kept, unflagged turn: `notSetLine` when it asks for something at a time.
    public static func keptLine(for text: String) -> String {
        switch Hands.intent(text) {
        case .timer?, .alarm?, .reminder?: notSetLine
        default: WatchLone.heldLine
        }
    }
}

/// What the Watch started by itself, by turn (on disk; a timer's name is their words: Delete All removes it). A late
/// flag on a turn takes back what it started (`undo`).
public struct WatchDeedLedger: Codable, Sendable, Equatable {
    public static let storageKey = "amika.watchLone.deeds"
    /// After its time a deed stays this long, so a flag that comes with the iPhone still finds its notification.
    public static let keptFor: TimeInterval = 7 * 86_400

    public private(set) var items: [HandsBooking] = []
    /// The turns that started one, each with its deed's time: a late flag shows its card for these, cancelled deed or not.
    public private(set) var turns: [String: TimeInterval] = [:]

    public init() {}

    public mutating func add(_ booking: HandsBooking, now: TimeInterval) {
        items.removeAll { $0.id == booking.id || now - $0.fireAt > Self.keptFor }
        items.append(booking)
        turns = turns.filter { now - $0.value <= Self.keptFor }
        if let turn = booking.turnId { turns[turn] = booking.fireAt }
    }

    /// Still to ring, soonest first.
    public func running(now: TimeInterval) -> [HandsBooking] { items.filter { $0.fireAt > now }.sorted { $0.fireAt < $1.fireAt } }

    public func started(turn: String) -> Bool { turns[turn] != nil }

    /// The iPhone's flag for a turn the Watch did alone. Any care for it is one: such a turn gets no answer, and the copy
    /// that goes when the Watch was out of reach (ReplyLedger's whole text) has no late mark.
    public func flag(in reply: TalkReplyChunk) -> CareNotice? {
        guard started(turn: reply.id), let care = reply.care, care.showsCard else { return nil }
        return care
    }

    /// What turn `turn` started, taken out: its notifications go, waiting or shown.
    public mutating func undo(turn: String) -> [HandsBooking] {
        let gone = items.filter { $0.isTurn(turn) }
        items.removeAll { $0.isTurn(turn) }
        turns[turn] = nil
        return gone
    }

    /// They cancelled it on the Watch.
    @discardableResult
    public mutating func remove(_ id: String) -> HandsBooking? { items.firstIndex { $0.id == id }.map { items.remove(at: $0) } }

    public mutating func removeAll() { (items, turns) = ([], [:]) }
}

/// A turn that reaches the iPhone long after it was said (kept on the Watch): "in 20 minutes" is from when they said
/// it, and what is already past is not set.
public enum HandsLate {
    /// Younger than this, a turn is read by the clock as any turn is.
    public static let late: TimeInterval = 90

    public static func isLate(_ askedAt: Date, now: Date) -> Bool { now.timeIntervalSince(askedAt) > late }

    /// An order for a time, said long ago: the iPhone's own hands take it, never the Bridge's, whose clock is now.
    public static func takes(_ text: String, askedAt: Date, now: Date) -> Bool {
        guard isLate(askedAt, now: now) else { return false }
        switch Hands.intent(text) {
        case .timer?, .alarm?, .reminder?: return true
        default: return false
        }
    }

    /// `reply` was made with the clock at `askedAt`. Late: nothing past is booked, and her line is true now.
    public static func settled(_ reply: HandsReply, askedAt: Date, now: Date, timeZone: TimeZone) -> HandsReply {
        guard isLate(askedAt, now: now) else { return reply }
        let bookings = reply.actions.compactMap { if case .book(let b) = $0 { b } else { nil } }
        guard !bookings.isEmpty else { return reply }
        let here = HandsClock(now: now, timeZone: timeZone)
        func when(_ at: TimeInterval) -> String { HandsTimer.spokenWhen(Date(timeIntervalSince1970: at), clock: here) }
        if bookings.contains(where: { $0.fireAt <= now.timeIntervalSince1970 }) {
            return HandsReply(text: "Your message reached me late, and the time you asked for has passed, so I didn't set it.")
        }
        var late = reply
        late.history = nil
        let times = bookings.map { "\($0.kind == .alarm ? "an" : "a") \($0.kind.rawValue) \(when($0.fireAt))" }.joined(separator: " and ")
        late.text = "Your message reached me late. I've set \(times)."
        return late
    }
}

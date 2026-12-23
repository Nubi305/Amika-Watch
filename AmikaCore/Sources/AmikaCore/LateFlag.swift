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
    /// The Fable re-audit, item 7: also what another turn booked from an order turn `turn` started (`startedBy`).
    public static func undo(turn: String, ledger: HandsLedger, places: [PlaceRemindOrder]) -> Undo {
        Undo(bookings: ledger.items.filter { $0.isTurn(turn) },
             placeReminders: places.filter { $0.turnId == turn || $0.startedBy == turn }.map(\.id))
    }

    /// The Fable re-audit, item 7: the turn that started the order the slot composed this turn's order from, when it
    /// did ("set an alarm", then "7am": the alarm is the first turn's too), else nil. `previous`: the turn the hands
    /// read before this one (the slot lives one turn, so the order is that turn's).
    public static func startedBy(heard: String, said: String?, previous: String?, turn: String?) -> String? {
        guard let said, HandsFullScreen.composed(heard: heard, said: said) != nil, previous != turn else { return nil }
        return previous
    }

    /// The reply with every booking and place reminder it makes marked as turn `turn`'s, before anything is booked.
    /// `startedBy`: the turn that started the order, when the slot composed it (`startedBy(heard:said:previous:turn:)`):
    /// a late flag on either turn takes it back.
    public static func stamped(_ reply: HandsReply, turn: String?, startedBy: String? = nil) -> HandsReply {
        guard turn != nil || startedBy != nil else { return reply }
        var reply = reply
        reply.actions = reply.actions.map { action in
            switch action {
            case .book(var booking):
                if booking.turnId == nil { booking.turnId = turn }
                if booking.startedBy == nil, startedBy != booking.turnId { booking.startedBy = startedBy }
                return .book(booking)
            case .placeRemind(var order):
                if order.turnId == nil { order.turnId = turn }
                if order.startedBy == nil, startedBy != order.turnId { order.startedBy = startedBy }
                return .placeRemind(order)
            default:
                return action
            }
        }
        return reply
    }

    /// Deeds that cannot be taken back once done: they wait for the model's own verdict (bounded by `verdictBound`;
    /// past it nothing runs). The one list of them (the lead's ruling D-67002: `PhoneHands.waitsCleared` is the only
    /// gate, so nothing that cannot be undone may be missing here):
    /// - the message sheet or the call prompt (their words go to someone);
    /// - cancelling bookings (a cancelled alarm does not come back by itself);
    /// - a list: adding, taking off or clearing (her memory store keeps no undo of it);
    /// - a calendar event added on their yes (EventKit's, not hers to take back);
    /// - a Shortcut run (it does whatever it was built to do);
    /// - a place lookup, and the ask-back for a place reminder's address (Maps is asked, and their next turn is
    ///   read as the answer);
    /// - a plain place search ("where is the nearest bridge"; the Fable re-audit, item 6): Maps is asked, and her
    ///   line reads back where it is.
    /// Bookings and place reminders are not here: LateFlag.undo takes them back. Music neither: Stop ends it.
    /// HomeKit writes belong here too; the lead has none yet.
    public static func waitsForVerdict(_ reply: HandsReply) -> Bool {
        if reply.placeWaits != nil { return true }
        return reply.actions.contains { action in
            switch action {
            case .compose, .cancel, .listAdd, .listRemove, .listClear, .addEvent, .shortcut, .placeLookup, .places: true
            default: false
            }
        }
    }

    /// The reminder they opened from its notification: "done" closes it in needs-you (nothing books it again), so it
    /// waits for the verdict; "push it to 8" is a booking, stamped with its turn (`stamped(_:turn:)`) and undone.
    public static func waitsForVerdict(_ move: RemindMeMove) -> Bool {
        if case .done = move { return true }
        return false
    }

    /// A single booking marked as turn `turn`'s (the opened reminder moved: "push it to 8").
    public static func stamped(_ booking: HandsBooking, turn: String?) -> HandsBooking {
        var booking = booking
        if booking.turnId == nil { booking.turnId = turn }
        return booking
    }

    /// How long a deed waits for the model's verdict at most (the Fable audit, item 9): past it the deed is not done
    /// and she says so plainly (`couldNotFinish`). Never the phrase backstop's verdict in its place.
    public static let verdictBound: TimeInterval = 30

    /// Her fixed line when the verdict did not come within `verdictBound`: nothing was done.
    public static let couldNotFinish = "I couldn't finish that just now, so I haven't done it. Could you ask me again in a moment?"

    /// Told a crisis that a screen read after its wait was given up (review-62 MUST 3): she has said `couldNotFinish`
    /// by then, and the card must still come.
    public typealias PastBound = @Sendable (CareNotice) async -> Void

    struct Found<Value: Sendable>: Sendable {
        let value: Value
        init(_ value: Value) { self.value = value }
    }

    /// `work` for at most `seconds`, else nil. It runs on; what `flag` finds in a late answer goes to `pastBound`.
    static func bounded<T: Sendable>(_ seconds: TimeInterval, pastBound: PastBound?, flag: @escaping @Sendable (T) -> CareNotice?,
                                     _ work: @escaping @Sendable () async -> Found<T>) async -> Found<T>? {
        let slot = Slot<Found<T>>()
        let found = await Deadline.value(within: seconds) { () async -> Found<T>? in
            let found = await work()
            if slot.put(found) { return found }
            if let care = flag(found.value), care.showsCard { await pastBound?(care) }
            return nil
        }
        return found ?? slot.giveUp()
    }

    /// One answer, taken by the caller or, once it gave up, by nobody: never both, never lost between the two.
    private final class Slot<Value: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var value: Value?
        private var over = false
        /// False when the caller has given up.
        func put(_ found: Value) -> Bool {
            lock.withLock {
                guard !over else { return false }
                value = found
                return true
            }
        }
        /// The answer that came just as the wait ended, if one did.
        func giveUp() -> Value? { lock.withLock { over = true; return value } }
    }

    /// What a deed that waits for the verdict may do.
    public enum Cleared: Sendable, Equatable {
        /// The model saw no crisis: the deed runs.
        case go
        /// The model flagged the turn: nothing runs, and the turn is her brain's with the card.
        case flagged
        /// No verdict within the bound: nothing runs, and she says `couldNotFinish` (fails closed).
        case unfinished
    }

    /// The Fable re-audit, item 1: a deed that waits, with no turn to read it by (no turn id) or no model's verdict
    /// wired, is not cleared (`.unfinished`): it fails closed. One that does not wait goes.
    public static func verdictClears(waits: Bool, turnId: String?, words: [String], within seconds: TimeInterval = verdictBound,
                                     pastBound: PastBound? = nil,
                                     verdict: (@Sendable (_ turnId: String, _ text: String) async -> CareNotice?)?) async -> Cleared {
        guard waits else { return .go }
        guard let turnId, let verdict else { return .unfinished }
        return await cleared(words, within: seconds, pastBound: pastBound) { await verdict(turnId, $0) }
    }

    /// A screen's reading within the bound (the Fable re-audit, item 2: the screens before a Siri ask-back, a memory
    /// Fix and a share): what it read (nil care: clear), or `unfinished` when it did not answer in time.
    public enum Screened: Sendable, Equatable {
        case read(CareNotice?)
        case unfinished
    }

    public static func screened(within seconds: TimeInterval = verdictBound,
                                _ screen: @escaping @Sendable () async -> CareNotice?) async -> Screened {
        struct Found: Sendable { let care: CareNotice? }
        guard let found = await Deadline.value(within: seconds, { Found(care: await screen()) }) else { return .unfinished }
        return .read(found.care)
    }

    /// Her fixed line when the screen of what they shared did not answer in time: nothing of it reaches her.
    public static let couldNotRead = "I couldn't read what you shared just now, so I've left it out. Could you share it again in a moment?"

    /// The model's verdict for the turn, awaited at most `seconds` (`verdictBound` in the app).
    public static func cleared(within seconds: TimeInterval = verdictBound, pastBound: PastBound? = nil,
                               _ verdict: @escaping @Sendable () async -> CareNotice?) async -> Cleared {
        guard let found = await bounded(seconds, pastBound: pastBound, flag: { $0 }, { Found(await verdict()) }) else { return .unfinished }
        return HandsVet.care(bridge: nil, screened: found.value) == nil ? .go : .flagged
    }

    /// The turn's words and, when the slot composed the order from an earlier turn, that order too (real-tasks' hole
    /// 3, HandsFullScreen.composed): every one is read by the model before a deed runs.
    public static func words(heard: String, said: String?) -> [String] {
        [heard] + (said.flatMap { HandsFullScreen.composed(heard: heard, said: $0) }.map { [$0] } ?? [])
    }

    /// `cleared` on several words of the turn, within one bound: flagged when any of them is.
    public static func cleared(_ words: [String], within seconds: TimeInterval = verdictBound, pastBound: PastBound? = nil,
                               _ verdict: @escaping @Sendable (String) async -> CareNotice?) async -> Cleared {
        await cleared(within: seconds, pastBound: pastBound) {
            for word in words {
                if let care = await verdict(word), HandsVet.care(bridge: nil, screened: care) != nil { return care }
            }
            return nil
        }
    }

    /// smart-home (the lead, D-67002): a home turn that may change their home waits for the model's own verdict,
    /// never the 2 s fallback: a control ask (lights, plugs, the thermostat, scenes, locks, doors, the alarm), or their
    /// answer to a question of hers (their yes writes). A read does not wait.
    /// The Fable delta audit, SHOULD 3: while her question waits, only a turn that is their yes to it waits (`answersYes`,
    /// `answersYes(_:pending:)`); other words do not wait on it, and never get her "couldn't finish" line for it.
    public static func homeWaits(ask: HomeAsk?, answersYes: Bool) -> Bool {
        answersYes || (ask.map { !$0.isRead } ?? false)
    }

    /// Whether `text` is their closed yes to her home question `pending` (HomeHands.isYes: what makes it write). No
    /// question waiting: false.
    public static func answersYes(_ text: String, pending: HomePending?) -> Bool {
        pending.map { HomeHands.isYes(text, to: $0) } ?? false
    }

    /// The home turn's verdict: flagged by the turn's 2 s verdict already, or, for a turn that may write, by the model
    /// within `verdictBound` (past it, nothing is written: `.unfinished`).
    /// `verdict` nil (no turn id, or no model's verdict wired): a turn that may write is not cleared (the Fable
    /// re-audit, item 1: it fails closed).
    public static func homeFlag(flagged: Bool, waits: Bool, within seconds: TimeInterval = verdictBound,
                                _ verdict: (@Sendable () async -> CareNotice?)?) async -> Cleared {
        if flagged { return .flagged }
        guard waits else { return .go }
        guard let verdict else { return .unfinished }
        return await cleared(within: seconds, verdict)
    }

    /// The notification ids of everything turn `turn` booked (pending or already delivered): the undo takes them off
    /// the Lock Screen and Notification Centre too (the Fable audit, item 8). Read before the ledger forgets the turn.
    /// The Fable re-audit, item 3: the ones that already rang too (`firedItems`), whose words are on the Lock Screen.
    public static func notificationIds(turn: String, ledger: HandsLedger) -> [String] {
        (ledger.items + ledger.firedItems).filter { $0.isTurn(turn) }.flatMap(\.allNotificationIds)
    }

    /// A place reminder's notification, by its id (PhonePlaceReminders posts it under this; a late flag takes it off).
    public static func placeNotificationId(_ id: String) -> String { "amika.place.\(id)" }

    /// The key a notification of a turn's deed carries its turns under (userInfo, the turn ids): a late flag takes
    /// off every delivered one of the turn, whatever its id (the Fable re-audit, item 3).
    public static let turnKey = "amika.turns"

    /// What a notification of a deed carries in its userInfo under `turnKey`: the turn and the one that started it.
    public static func turns(turnId: String?, startedBy: String?) -> [String] { [turnId, startedBy].compactMap { $0 } }

    /// The delivered notifications of turn `turn`, from each one's identifier and the turns in its userInfo.
    public static func delivered(turn: String, _ notes: [(id: String, turns: [String])]) -> [String] {
        notes.filter { $0.turns.contains(turn) }.map(\.id)
    }

    /// The Watch's second result for a turn it sent, once the late flag came: her fixed crisis line with the card,
    /// never her model's words (R-2200). The same id: the Watch shows the card on the turn it began.
    public static func watchCare(id: String, sessionId: String, care: CareNotice, timestamp: TimeInterval,
                                 undone: Bool = true, refused: [HandsBooking.Kind] = []) -> TalkReplyChunk {
        var chunk = TalkReplyChunk(id: id, sessionId: sessionId, textChunk: line(undone: undone, refused: refused), textIsFinal: true, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: "idle",
                                   fallback: false, error: "", timestamp: timestamp)
        chunk.care = care
        chunk.lateFlag = true  // ReplyReceiver takes it after her text was final, and for a recent turn (Step.late)
        return chunk
    }

    /// Her line when a late flag took back what she had just done for them: fixed, never her model's.
    public static let line = "I've stopped what I set up just now. I'm here with you. " + CrisisCard.line
    /// Her line when a late flag found nothing to take back (the Fable audit, item 6: every late flag gets one).
    public static let lineNothingUndone = "I'm here with you. " + CrisisCard.line

    public static func line(undone: Bool) -> String { undone ? line : lineNothingUndone }

    /// The Fable re-audit, item 4: iOS refused to cancel some of what the turn set (an alarm AlarmKit kept): she never
    /// says she stopped it; she says what is still set, by its kind (fixed, never their words), and how to stop it.
    public static func line(undone: Bool, refused: [HandsBooking.Kind]) -> String {
        guard let first = refused.first else { return line(undone: undone) }
        let kinds = Set(refused)
        let what: String
        if kinds.count > 1 { what = "some of what I set just now" }
        else {
            let noun = first.rawValue
            what = refused.count > 1 ? "the \(noun)s I set just now" : "the \(noun) I set just now"
        }
        let stop = kinds == [.reminder] ? "You can clear it in Notification Centre." : "You can turn it off in the Clock app."
        return "I couldn't stop \(what). \(stop) I'm here with you. " + CrisisCard.line
    }

    /// How long the card waits for the undo before it (iOS cancels, delivered notifications read): the undo goes on
    /// behind it, and her line then claims nothing about it (chosen, not measured; review-62).
    public static let undoWait: TimeInterval = 5

    /// A late flag is one the turn's reply did not carry: told after the first tell, or one that found a deed to
    /// take back (a booking that landed after an in-time flag). An in-time flag's reply already was the crisis reply.
    public static func isLate(first: Bool, undone: Bool) -> Bool { !first || undone }

    /// The notification that brings a late card to a turn that had no screen of the app's (Siri, Shortcuts): the
    /// card's own fixed words, never theirs (the Fable audit, item 7).
    public static let notificationId = "amika.lateCard"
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

    /// card and do (CardAndDo): the flag told before her hands ran was one only the model gave, and the turn's order
    /// is done beside the card: what the turn books now is not cancelled as it lands.
    public mutating func clear(_ turn: String) { turns.removeAll { $0 == turn } }

    public mutating func forget() { turns = [] }
}

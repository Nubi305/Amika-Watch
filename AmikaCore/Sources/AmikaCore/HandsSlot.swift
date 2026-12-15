import Foundation

// D-422, round 3: a bare order ("set a timer", "set an alarm", "remind me") is a clear order with nothing yet to book.
// It still reaches her hands, which ask for what is missing ("Tell me how long, like 10 minutes."), and the one-turn
// slot lets a duration or a time on the next turn, within 2 minutes, book it. The slot holds the kind asked for and
// when, never their words (round 40: after "Morning or evening?" it also holds the pending order and when it was said, in
// memory only, never written to disk, the store or a log, for that one turn; nil for every other kind; forget(), Delete
// All and the 2-minute expiry clear it); anything else they say, Delete All (PhoneHands.wipe), or a turn the crisis screening flags
// empties it. The turn that books goes through the same vet as any other (Hands.reply).

/// What the hands asked for on the last turn: the kind and when. No words of theirs, but for round 40's pending order.
/// Not Codable on purpose: the slot lives in memory only and is never written to disk, the store or a log (D-422).
public struct HandsAsked: Sendable, Equatable {
    /// A bare order's missing time, or (round 6) which of their alarms, timers or reminders to cancel.
    /// `part` (round 40): she asked "Morning or evening?" about a reminder's bare 6 or 7 o'clock (round 39).
    public enum Kind: String, Sendable, Equatable { case timer, alarm, reminder, cancelTimer, cancelAlarm, cancelReminder, part }
    public let kind: Kind
    /// When she first asked: a re-ask does not move it (round 22), so the slot never outlives 2 minutes from there.
    public let at: Date
    /// For "Which one should I cancel?": the ids of the bookings she listed (round 18-a). Ids, never their words.
    public var among: [String] = []
    /// She has asked again once already (round 22): she asks again at most once per question.
    public var askedAgain = false
    /// Round 26: their answer picked nothing and went to her mind; the question waits one more turn (inside the same 2
    /// minutes), and on that turn only a whole selection or "never mind" acts. Kept once only.
    public var kept = false
    /// Round 40 (`part` only): the order she asked about, for one turn and 2 minutes, in memory only; their answer
    /// completes it (HandsReminder.withPart) and nothing is booked until then.
    public var order: String?
    /// How long the slot waits for their answer.
    public static let lasts: TimeInterval = 120
}

/// The bookings she listed when she asked "Which one should I cancel?", in her order (round 18-a), and whether she may
/// ask once more (round 22). Ids, never their words.
public struct HandsListed: Sendable, Equatable, ExpressibleByArrayLiteral {
    public let ids: [String]
    public let mayAskAgain: Bool
    /// Round 26: the question was kept a turn after an answer that picked nothing: only a whole selection or "never
    /// mind" acts; anything else is her mind's, with no question back.
    public let onlyPick: Bool
    public init(ids: [String], mayAskAgain: Bool = true, onlyPick: Bool = false) {
        self.ids = ids
        self.mayAskAgain = mayAskAgain && !onlyPick
        self.onlyPick = onlyPick
    }
    public init(arrayLiteral ids: String...) { self.init(ids: ids) }
}

public struct HandsSlot: Sendable, Equatable {
    public private(set) var asked: HandsAsked?
    /// Turns begun since the hands asked (`began`): the answer is the very next turn, whichever path took the turns
    /// between (round 4: a turn the Mac's path takes never reaches `turn`).
    public private(set) var begun = 0
    /// The question their last turn answered, until she asks again (round 22: at most once, timed from the first).
    public private(set) var answered: HandsAsked?
    /// Round 24-c: this turn was their answer to "Which one should I cancel?", it picked nothing, and her mind answers
    /// it: what she asked about, for her context's note (HandsLine.notPickedNote). nil on every other turn.
    public private(set) var notPicked: HandsBooking.Kind?
    /// Round 40: this turn was their answer to "Morning or evening?" and completed the order: when that order was said,
    /// for the reminder's day words (HandsClock.dayFrom). nil on every other turn.
    public private(set) var dayFrom: Date?
    /// Round 40: this turn carried a part of the day or a clock but did not complete the order: she asks once more
    /// (HandsReminder.partAgain, through `line`). false on every other turn.
    public private(set) var partAgain = false
    /// Round 40: the question the re-ask would keep, armed only by `askAgain` once the turn's crisis screen is known.
    private var pendingAgain: HandsAsked?

    public init() {}

    /// The hands' reading of this turn, and the slot for the next one. Every turn passes here: what is not the answer
    /// the slot waits for empties it. `text`: what to give Hands.reply (for an answer, the order it completes).
    /// `among`: on the turn after "Which one should I cancel?", what she listed; Hands.reply must get it, so the
    /// answer reaches only those (round 18-a), and it reads the turn as an answer only when the whole of it is one
    /// (D-434). A question, or an order for anything else, is not an answer: it goes its own way. nil otherwise.
    public mutating func turn(_ said: String, now: Date) -> (intent: HandsIntent, text: String, among: HandsListed?)? {
        let waiting = asked.flatMap { now.timeIntervalSince($0.at) <= HandsAsked.lasts && now >= $0.at && begun <= 1 ? $0 : nil }
        asked = nil
        begun = 0
        answered = nil
        notPicked = nil
        dayFrom = nil
        partAgain = false
        pendingAgain = nil
        if let waiting, let cancel = Self.cancels(waiting.kind) {
            let intent = Hands.intent(said)
            if !HandsCancelParse.isQuestion(said), intent == nil || intent == cancel {
                answered = waiting
                return (cancel, said, HandsListed(ids: waiting.among, mayAskAgain: !waiting.askedAgain, onlyPick: waiting.kept))
            }
            if intent == nil {
                notPicked = Self.booked(waiting.kind)
                keep(waiting)
            }
            return intent.map { ($0, said, nil) }
        }
        // Round 40: their answer to "Morning or evening?": only a whole time of day or am/pm completes the order.
        if let waiting, waiting.kind == .part, let pending = waiting.order {
            if let order = HandsReminder.withPart(order: pending, said: said), Hands.intent(order) == .reminder {
                dayFrom = waiting.at
                return (.reminder, order, nil)
            }
            // The lead's ruling: a closed cancel phrase is honoured: the slot is already empty, nothing is booked, no
            // re-ask; their turn goes to her mind. A new order ("cancel my 7am alarm") goes its own way.
            if Hands.intent(said) == nil, HandsReminder.partCancels(said) { return nil }
            // A turn with a part of the day or a clock that does not parse gets ONE fixed re-ask and the slot one more
            // turn (timed from her first question); never twice. Only prepared here: `askAgain`, after the turn's
            // crisis screen, arms it or drops it (any flag, the screen's or the backstop's).
            if !waiting.askedAgain, Hands.intent(said) == nil, HandsReminder.partAsksAgain(said) {
                var again = waiting
                again.askedAgain = true
                pendingAgain = again
                partAgain = true
                dayFrom = waiting.at
                return (.reminder, pending, nil)
            }
        }
        if let waiting, let order = Self.answer(said, to: waiting.kind), let intent = Hands.intent(order) {
            return (intent, order, nil)
        }
        if let intent = Hands.intent(said) {
            // Round 40: a reminder she will answer "Morning or evening?": its order waits for their next turn.
            if intent == .reminder, HandsReminder.asksPart(said, now: now) {
                var question = HandsAsked(kind: .part, at: now)
                question.order = said
                asked = question
            }
            return (intent, said, nil)
        }
        guard let kind = Self.bareOrder(said) else { return nil }
        asked = HandsAsked(kind: kind, at: now)
        switch kind {
        case .timer: return (.timer, said, nil)
        case .alarm: return (.alarm, said, nil)
        case .reminder: return (.reminder, said, nil)
        case .cancelTimer, .cancelAlarm, .cancelReminder, .part: return nil
        }
    }

    static func booked(_ kind: HandsAsked.Kind) -> HandsBooking.Kind {
        switch kind {
        case .timer, .cancelTimer: .timer
        case .alarm, .cancelAlarm: .alarm
        case .reminder, .cancelReminder, .part: .reminder
        }
    }

    static func cancels(_ kind: HandsAsked.Kind) -> HandsIntent? {
        switch kind {
        case .cancelTimer: return .cancelTimer
        case .cancelAlarm: return .cancelAlarm
        case .cancelReminder: return .cancelReminders
        case .timer, .alarm, .reminder, .part: return nil
        }
    }

    /// She asked "Which one should I cancel?" (HandsReply.asksWhich): their next turn may name it ("the Tuesday one",
    /// "both", "the gym one"); "never mind" or anything else empties the slot and cancels nothing.
    /// `among`: the ids of the bookings she listed (HandsReply.listed); their answer reaches only those. With none
    /// listed, nothing waits.
    public mutating func askedWhich(_ kind: HandsBooking.Kind, among: [String], now: Date) {
        guard !among.isEmpty else { return }
        let k: HandsAsked.Kind
        switch kind {
        case .timer: k = .cancelTimer
        case .alarm: k = .cancelAlarm
        case .reminder: k = .cancelReminder
        }
        // Asked again about what their last turn answered: once only, timed from her first question (round 22).
        if let last = answered, last.kind == k, Set(among).isSubset(of: Set(last.among)) {
            answered = nil
            guard !last.askedAgain else { return }
            asked = HandsAsked(kind: k, at: last.at, among: among, askedAgain: true)
        } else {
            asked = HandsAsked(kind: k, at: now, among: among)
        }
        answered = nil
        begun = 0
    }

    /// The turn booked nothing because it was flagged, or the Mac does it, or Delete All: nothing waits. `keep`: the
    /// hands declined the turn and it was not flagged (PhoneHands passes `care == nil`): when it was their answer to "Which
    /// one should I cancel?" and her mind takes it (nothing picked), the question waits one more turn (round 26).
    public mutating func forget(keep: Bool = false) {
        let last = answered
        asked = nil
        answered = nil
        dayFrom = nil
        partAgain = false
        pendingAgain = nil
        begun = 0
        if let last {
            notPicked = Self.booked(last.kind)
            if keep { self.keep(last) }
        }
    }

    /// Round 40: the re-ask's turn, once its crisis screen is known (PhoneHands.line calls this after HandsVet.care, before
    /// Hands.reply). Not flagged: the question waits one more turn, and true. Flagged by the screen or the backstop: no
    /// re-ask, the slot empties, and false (the turn goes to her mind).
    public mutating func askAgain(flagged: Bool) -> Bool {
        guard partAgain, let again = pendingAgain else { return false }
        pendingAgain = nil
        guard !flagged else {
            forget()
            return false
        }
        asked = again
        begun = 0
        return true
    }

    /// Her line for this turn: round 40's re-ask in place of the pending order's "Morning or evening?".
    public func line(_ text: String) -> String {
        partAgain && text == HandsReminder.morningOrEvening ? HandsReminder.partAgain : text
    }

    /// Round 26: keep the question she asked for one more turn, timed from her first question, once only.
    mutating func keep(_ question: HandsAsked) {
        guard !question.kept, !question.among.isEmpty else { return }
        var kept = question
        kept.kept = true
        asked = kept
        begun = 0
    }

    /// Round 29 (talk-flow): her question waits for their next words ("Which one should I cancel?", or "For how long?").
    /// Called after the turn began and before PhoneHands.line reads it.
    /// Round 40: not for "Morning or evening?": a whole "cancel" or "never mind" then is her mind's, and the slot empties.
    public func awaitsAnswer(now: Date) -> Bool {
        guard let asked, asked.kind != .part else { return false }
        return now.timeIntervalSince(asked.at) <= HandsAsked.lasts && now >= asked.at && begun <= 1
    }

    /// A turn begins, whichever path will answer it (the app calls this at every turn's entry): the slot lives for one
    /// turn only. The first turn after the hands asked may be the answer; any turn after that finds it empty.
    public mutating func began() {
        // What the last turn answered, and its note, belong to that turn only.
        answered = nil
        notPicked = nil
        dayFrom = nil
        partAgain = false
        pendingAgain = nil
        guard asked != nil else { return }
        if begun >= 1 { forget() } else { begun += 1 }
    }

    static let patterns: [String] = [
        // The whole of what they said is the order, with nothing to book: "set a timer", "could you set an alarm
        // please", "remind me", "wake me up".
        #"^\W*(?:(?:hey|ok|okay|so|amika|please|can you|could you|would you|will you|just)\b\W*)*"#
            + #"(?:(?:set|start|make|put on|give me)\s+(?:a|an|me a|my|the)\s+(timer|alarm|reminder)|(remind) me|(wake) me(?: up)?)"#
            + #"(?:\s+(?:please|for me))*\W*$"#,
        // Their answer is only a time or a duration: "10 minutes", "for half an hour", "7am", "tomorrow at 6:30".
        #"^\W*(?:(?:ok|okay|um|uh|so|make it|let's say|for|at|in|on|by|about|please|thanks|a|an|half|and|hours?|hrs?|minutes?|mins?|seconds?|secs?|noon|midnight|midday|tomorrow|tonight|today|this|next|morning|afternoon|evening|monday|tuesday|wednesday|thursday|friday|saturday|sunday|a\.?m\.?|p\.?m\.?|o'?clock|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|forty-five|fifty|quarter|past|to|of|oh|\d[\w:.]*)\b\W*)+$"#,
    ]
    static let bare = HandsPattern(patterns[0])
    static let onlyTime = HandsPattern(patterns[1])

    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    static func bareOrder(_ said: String) -> HandsAsked.Kind? {
        let flat = MemoryRules.straight(said)
        guard let m = bare.search(flat) else { return nil }
        if m.group(2) != nil { return .reminder }
        if m.group(3) != nil { return .alarm }
        switch m.group(1)?.lowercased() {
        case "timer": return .timer
        case "alarm": return .alarm
        case "reminder": return .reminder
        default: return nil
        }
    }

    /// The order their answer completes, or nil when it is not only a time or a duration. A reminder may also say what
    /// ("to call the bank at 5"), read as "remind me to call the bank at 5".
    static func answer(_ said: String, to kind: HandsAsked.Kind) -> String? {
        let flat = MemoryRules.straight(said).trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .timer:
            return onlyTime.matches(flat) && HandsTimer.seconds(in: flat) != nil ? "set a timer for \(flat)" : nil
        case .alarm:
            // The answer to the slot, so a spelled-out hour is a clock time: "seven", "at eight".
            let order = "set an alarm for \(flat)"
            return onlyTime.matches(flat) && HandsReminder.hasTime(HandsReminder.clockWords(order)) ? order : nil
        case .cancelTimer, .cancelAlarm, .cancelReminder, .part: return nil  // read whole by HandsCancelParse.answer (D-434)
        case .reminder:
            // Books only with a time (rule 1): "at 5 to call the bank", "in 20 minutes"; not "about tonight, it was so bad".
            let order = "remind me \(flat)"
            guard onlyTime.matches(flat) || HandsReminder.toBook.matches(order) else { return nil }
            return HandsReminder.asks(order) ? order : nil
        }
    }
}

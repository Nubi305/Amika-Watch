import Foundation

// D-422, round 3: a bare order ("set a timer", "set an alarm", "remind me") is a clear order with nothing yet to book.
// It still reaches her hands, which ask for what is missing ("Tell me how long, like 10 minutes."), and the one-turn
// slot lets a duration or a time on the next turn, within 2 minutes, book it. The slot holds the kind asked for and
// when, never his words; anything else he says, Delete All (PhoneHands.wipe), or a turn the crisis screening flags
// empties it. The turn that books goes through the same vet as any other (Hands.reply).

/// What the hands asked for on the last turn: the kind and when. No words of his.
public struct HandsAsked: Sendable, Equatable {
    /// A bare order's missing time, or (round 6) which of his alarms, timers or reminders to cancel.
    public enum Kind: String, Sendable, Equatable { case timer, alarm, reminder, cancelTimer, cancelAlarm, cancelReminder }
    public let kind: Kind
    public let at: Date
    /// For "Which one should I cancel?": the ids of the bookings she listed (round 18-a). Ids, never his words.
    public var among: [String] = []
    /// How long the slot waits for his answer.
    public static let lasts: TimeInterval = 120
}

public struct HandsSlot: Sendable, Equatable {
    public private(set) var asked: HandsAsked?
    /// Turns begun since the hands asked (`began`): the answer is the very next turn, whichever path took the turns
    /// between (round 4: a turn the Mac's path takes never reaches `turn`).
    public private(set) var begun = 0

    public init() {}

    /// The hands' reading of this turn, and the slot for the next one. Every turn passes here: what is not the answer
    /// the slot waits for empties it. `text`: what to give Hands.reply (for an answer, the order it completes).
    /// `among`: for his answer to "Which one should I cancel?", the ids she listed; Hands.reply must get it, so the
    /// answer reaches only those (round 18-a). nil for any other turn.
    public mutating func turn(_ said: String, now: Date) -> (intent: HandsIntent, text: String, among: [String]?)? {
        let waiting = asked.flatMap { now.timeIntervalSince($0.at) <= HandsAsked.lasts && now >= $0.at && begun <= 1 ? $0 : nil }
        asked = nil
        begun = 0
        if let waiting, let order = Self.answer(said, to: waiting.kind) {
            switch waiting.kind {
            case .cancelTimer: return (.cancelTimer, order, waiting.among)
            case .cancelAlarm: return (.cancelAlarm, order, waiting.among)
            case .cancelReminder: return (.cancelReminders, order, waiting.among)
            case .timer, .alarm, .reminder: if let intent = Hands.intent(order) { return (intent, order, nil) }
            }
        }
        if let intent = Hands.intent(said) {
            // A cancel of the same kind on the answer turn ("cancel all my alarms") is still his answer: it reaches
            // only what she listed (round 18-a).
            if let waiting, Self.cancels(waiting.kind) == intent { return (intent, said, waiting.among) }
            return (intent, said, nil)
        }
        guard let kind = Self.bareOrder(said) else { return nil }
        asked = HandsAsked(kind: kind, at: now)
        switch kind {
        case .timer: return (.timer, said, nil)
        case .alarm: return (.alarm, said, nil)
        case .reminder: return (.reminder, said, nil)
        case .cancelTimer, .cancelAlarm, .cancelReminder: return nil
        }
    }

    static func cancels(_ kind: HandsAsked.Kind) -> HandsIntent? {
        switch kind {
        case .cancelTimer: return .cancelTimer
        case .cancelAlarm: return .cancelAlarm
        case .cancelReminder: return .cancelReminders
        case .timer, .alarm, .reminder: return nil
        }
    }

    /// She asked "Which one should I cancel?" (HandsReply.asksWhich): his next turn may name it ("the Tuesday one",
    /// "both", "the gym one"); "never mind" or anything else empties the slot and cancels nothing.
    /// `among`: the ids of the bookings she listed (HandsReply.listed); his answer reaches only those. With none
    /// listed, nothing waits.
    public mutating func askedWhich(_ kind: HandsBooking.Kind, among: [String], now: Date) {
        guard !among.isEmpty else { return }
        switch kind {
        case .timer: asked = HandsAsked(kind: .cancelTimer, at: now, among: among)
        case .alarm: asked = HandsAsked(kind: .cancelAlarm, at: now, among: among)
        case .reminder: asked = HandsAsked(kind: .cancelReminder, at: now, among: among)
        }
        begun = 0
    }

    /// The turn booked nothing because it was flagged, or the Mac does it: nothing waits.
    public mutating func forget() {
        asked = nil
        begun = 0
    }

    /// A turn begins, whichever path will answer it (the app calls this at every turn's entry): the slot lives for one
    /// turn only. The first turn after the hands asked may be the answer; any turn after that finds it empty.
    public mutating func began() {
        guard asked != nil else { return }
        if begun >= 1 { forget() } else { begun += 1 }
    }

    static let patterns: [String] = [
        // The whole of what he said is the order, with nothing to book: "set a timer", "could you set an alarm
        // please", "remind me", "wake me up".
        #"^\W*(?:(?:hey|ok|okay|so|amika|please|can you|could you|would you|will you|just)\b\W*)*"#
            + #"(?:(?:set|start|make|put on|give me)\s+(?:a|an|me a|my|the)\s+(timer|alarm|reminder)|(remind) me|(wake) me(?: up)?)"#
            + #"(?:\s+(?:please|for me))*\W*$"#,
        // His answer is only a time or a duration: "10 minutes", "for half an hour", "7am", "tomorrow at 6:30".
        #"^\W*(?:(?:ok|okay|um|uh|so|make it|let's say|for|at|in|on|by|about|please|thanks|a|an|half|and|hours?|hrs?|minutes?|mins?|seconds?|secs?|noon|midnight|midday|tomorrow|tonight|today|this|next|morning|afternoon|evening|monday|tuesday|wednesday|thursday|friday|saturday|sunday|a\.?m\.?|p\.?m\.?|o'?clock|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|forty-five|fifty|quarter|past|to|of|oh|\d[\w:.]*)\b\W*)+$"#,
    ]
    static let bare = HandsPattern(patterns[0])
    static let onlyTime = HandsPattern(patterns[1])

    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    static func bareOrder(_ said: String) -> HandsAsked.Kind? {
        let flat = said.replacingOccurrences(of: "\u{2019}", with: "'")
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

    /// The order his answer completes, or nil when it is not only a time or a duration. A reminder may also say what
    /// ("to call the bank at 5"), read as "remind me to call the bank at 5".
    static func answer(_ said: String, to kind: HandsAsked.Kind) -> String? {
        let flat = said.replacingOccurrences(of: "\u{2019}", with: "'").trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .timer:
            return onlyTime.matches(flat) && HandsTimer.seconds(in: flat) != nil ? "set a timer for \(flat)" : nil
        case .alarm:
            // The answer to the slot, so a spelled-out hour is a clock time: "seven", "at eight".
            let order = "set an alarm for \(flat)"
            return onlyTime.matches(flat) && HandsReminder.hasTime(HandsReminder.clockWords(order)) ? order : nil
        case .cancelTimer: return HandsNames.which(said, kind: .timer)
        case .cancelAlarm: return HandsNames.which(said, kind: .alarm)
        case .cancelReminder: return HandsNames.which(said, kind: .reminder)
        case .reminder:
            // Books only with a time (rule 1): "at 5 to call the bank", "in 20 minutes"; not "about tonight, it was so bad".
            let order = "remind me \(flat)"
            guard onlyTime.matches(flat) || HandsReminder.toBook.matches(order) else { return nil }
            return HandsReminder.asks(order) ? order : nil
        }
    }
}

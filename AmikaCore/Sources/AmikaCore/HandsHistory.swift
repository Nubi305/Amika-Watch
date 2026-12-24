// The hands' line for her history, by turn (round 26, 6a): a calendar read files its titles in quotation marks while
// the spoken line has none (HandsReply.historyLine). PhoneHands.line keeps returning the spoken String; the turn's
// filing asks for this by the turn's id. An entry is read once, at most the last 3 turns are kept, and Delete All
// empties it.

public struct HandsHistory: Sendable, Equatable {
    public static let kept = 3
    private var lines: [(turnId: String, line: String)] = []

    public init() {}

    /// The hands answered `turnId` with `reply`: keep its history line.
    public mutating func answered(_ turnId: String, _ reply: HandsReply) {
        lines.removeAll { $0.turnId == turnId }
        lines.append((turnId, reply.historyLine))
        if lines.count > Self.kept { lines.removeFirst(lines.count - Self.kept) }
    }

    /// crisis-late (the Fable audit, item 5): a late flag reached `turnId`: its line, if not read yet, is her fixed
    /// line now, never her earlier "Okay. I'll remind you …".
    public mutating func replace(_ turnId: String, with line: String) {
        guard let i = lines.firstIndex(where: { $0.turnId == turnId }) else { return }
        lines[i].line = line
    }

    /// The history line for `turnId`, once; nil when the hands did not answer that turn (or it was read already).
    public mutating func take(_ turnId: String) -> String? {
        guard let i = lines.firstIndex(where: { $0.turnId == turnId }) else { return nil }
        return lines.remove(at: i).line
    }

    public var count: Int { lines.count }

    public static func == (a: HandsHistory, b: HandsHistory) -> Bool {
        a.lines.map(\.turnId) == b.lines.map(\.turnId) && a.lines.map(\.line) == b.lines.map(\.line)
    }
}

/// What the hands did with a turn, for the turn door (phone-turn, round 30), read by the turn's id beside its history.
public enum HandsOutcome: String, Sendable, Equatable {
    /// A booking or a cancel went through (an undo too), or a read answered (their list, their calendar).
    case acted
    /// A question back: "Which one should I cancel?", or the confirm before a cancel of more than one.
    case asked
    /// iOS refused or did not answer: nothing was booked or cancelled that she said would be (notAllowed, notBooked,
    /// notConfirmed, notCancelled, ifBookingFails).
    case refused
    /// Her fixed line changed nothing and asks nothing: "There's no timer running", a time she can't read, "Okay, I
    /// cancelled nothing.", too late to undo.
    case nothing

    /// The outcome of a reply whose actions all went through. `intent`: the turn's, nil for an undo or a confirm.
    public static func of(_ reply: HandsReply, intent: HandsIntent?) -> HandsOutcome {
        if reply.asksWhich != nil || !reply.confirms.isEmpty || reply.proposes != nil || reply.proposesClear != nil || reply.proposesChange != nil
            || reply.placeWaits != nil { return .asked }
        // A weather read is said from its answer (errands step 3): acted, as a read of their calendar.
        let changed = reply.actions.contains { if case .askCalendar = $0 { return false }; return true }
        if changed { return .acted }
        switch intent {
        case .listReminders?, .listTimers?, .listAlarms?, .calendar?, .listRead?, .didToday?, .abilities?: return .acted
        default: return .nothing
        }
    }
}

/// The outcome by turn: read once, the last 3 kept, emptied by Delete All (as HandsHistory).
public struct HandsOutcomes: Sendable, Equatable {
    private var items: [String: HandsOutcome] = [:]
    private var order: [String] = []

    public init() {}

    public mutating func record(_ turnId: String?, _ outcome: HandsOutcome) {
        guard let turnId else { return }
        order.removeAll { $0 == turnId }
        order.append(turnId)
        items[turnId] = outcome
        while order.count > HandsHistory.kept { items[order.removeFirst()] = nil }
    }

    public mutating func take(_ turnId: String) -> HandsOutcome? {
        order.removeAll { $0 == turnId }
        return items.removeValue(forKey: turnId)
    }
}

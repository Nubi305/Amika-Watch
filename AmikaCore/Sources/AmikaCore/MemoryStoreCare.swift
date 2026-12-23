import Foundation

// Care-after (docs/briefs/care-after.md; memory.py `care_until`, `mark_care`, `flag_turn` hold the same): what they
// said in the hour before a turn the crisis screen flagged, and from it until the care episode ends, is kept in the
// transcript and is never an ordinary fact, moment, thread or promise. The tables hold turn ids and times only, never
// their words; they go with her memory file at Delete All.
extension MemoryStore {
    /// How far back a flagged turn reaches (memory.py CARE_BEFORE_S).
    public static let careBefore: TimeInterval = 3600
    /// The least time from a flagged turn to its check-in (memory.py CHECK_IN_AFTER_S; SpeaksFirstLedger).
    public static let checkInAfter: TimeInterval = 8 * 3600
    /// How long past it an episode they never answered lasts (memory.py CARE_UNANSWERED_S; SpeaksFirstCheckIn.unansweredFor).
    public static let careUnanswered: TimeInterval = 24 * 3600
    /// A second flagged turn this soon after an unconfirmed one confirms both (memory.py CARE_CONFIRM_S).
    public static let careConfirm: TimeInterval = 3600
    /// Her morning slot (memory.py CHECK_IN; SpeaksFirst.morning).
    static let checkInHour = 7, checkInMinute = 10
    /// How long the take-back record is kept: `careBefore`, and ten minutes for a verdict that comes late.
    static let takeBackKept: TimeInterval = 4200

    /// The morning a flagged turn's check-in is due, the soonest its care episode can end: her first morning slot at least
    /// `checkInAfter` after `flaggedAt`, in `calendar`'s zone.
    public static func careEnds(flaggedAt: Date, calendar: Calendar) -> Date {
        let ready = flaggedAt.addingTimeInterval(checkInAfter)
        let slot = DateComponents(hour: checkInHour, minute: checkInMinute, second: 0)
        if calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: ready)
            == DateComponents(hour: checkInHour, minute: checkInMinute, second: 0, nanosecond: 0) { return ready }
        return calendar.nextDate(after: ready, matching: slot, matchingPolicy: .nextTime) ?? ready.addingTimeInterval(86400)
    }

    /// While a care episode is on at `at` (now): the soonest it ends by time alone. nil: no episode, or a flag that is
    /// not confirmed (`flagTurn`): the turns after that one are ordinary. From the morning its
    /// check-in was due it goes on until she has asked how they are (the check-in rang, or a reply of hers said
    /// BrainRules.careAsk) and they have answered (their next kept turn, itself still care); unanswered, it ends
    /// `careUnanswered` after that morning.
    public func careUntil(at: Double? = nil) -> Double? {
        lock.lock(); defer { lock.unlock() }
        guard let (ends, asked, now) = careNow(at, confirmed: true) else { return nil }
        if now < ends { return ends }
        guard now < ends + Self.careUnanswered else { return nil }
        guard let asked else { return ends + Self.careUnanswered }
        let answered = !((try? read("SELECT 1 FROM turns WHERE kind = 'talk' AND id > ? AND at <= ? LIMIT 1", [.int(asked), .real(now)])) ?? []).isEmpty
        return answered ? nil : ends + Self.careUnanswered
    }

    /// Her reply now is the one that asks how they are (memory.py `care_asks`): the morning has come, and neither the
    /// check-in nor a reply of hers has asked since the newest flag. The iPhone's ledger knows whether a check-in is
    /// booked and is asked instead where there is one (SpeaksFirstLedger.askDue).
    public func careAsks(at: Double? = nil) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard let (ends, asked, now) = careNow(at) else { return false }
        return now >= ends && now < ends + Self.careUnanswered && asked == nil
    }

    /// The newest flag's (`confirmed`: the newest confirmed one's) due morning, and the turn that asked them since (its row; nil: not asked).
    private func careNow(_ at: Double?, confirmed: Bool = false) -> (ends: Double, asked: Int64?, now: Double)? {
        let now = at ?? clock()
        guard let flagged = ((try? read("SELECT MAX(at) FROM care_flags WHERE at <= ? AND (? = 0 OR turn_id NOT IN (SELECT turn_id FROM care_pairs))",
                                         [.real(now), .int(confirmed ? 1 : 0)])) ?? []).first?.first?.real else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let ends = Self.careEnds(flaggedAt: Date(timeIntervalSince1970: flagged), calendar: calendar).timeIntervalSince1970
        let asked = ((try? read("SELECT MIN(id) FROM turns WHERE at > ? AND at <= ? AND ((kind = 'note' AND reply_text = ?) OR (kind = 'talk' AND at >= ? AND instr(reply_text, ?) > 0))",
                                [.real(flagged), .real(now), .text(SpeaksFirstCheckIn.text), .real(ends), .text(BrainRules.careAsk.0)])) ?? []).first?.first?.int
        return (ends, asked, now)
    }

    /// A turn of the care episode: in the transcript, never learned from, never brought back as a moment.
    public func markCare(turnId: String) throws {
        guard !CheckupSeal.active else { throw CheckupSeal.Refused() }
        lock.lock(); defer { lock.unlock() }
        let id = Py.prefix(turnId, 80)
        try atomically {
            try write("INSERT OR IGNORE INTO care_turns (turn_id) VALUES (?)", [.text(id)])
            try write("DELETE FROM owed WHERE turn_id = ?", [.text(id)])
        }
    }

    /// Whether nothing is to be learned of `turnId`: the crisis screen flagged it, or it is one of the turns around one.
    public func isCare(turnId: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        let id = MemoryValue.text(Py.prefix(turnId, 80))
        return !((try? read("SELECT 1 FROM care_turns WHERE turn_id = ? UNION SELECT 1 FROM flagged_turns WHERE turn_id = ?", [id, id])) ?? []).isEmpty
    }

    /// The turns around a flagged one that were kept in the last two hours (a "She learned" card on one of them goes).
    func lateCareTurns() -> [String] {
        lock.lock(); defer { lock.unlock() }
        return ((try? read("SELECT turn_id FROM turns WHERE at >= ? AND turn_id IN (SELECT turn_id FROM care_turns)",
                           [.real(clock() - 2 * Self.careBefore)])) ?? []).compactMap { $0[0].text }
    }

    /// The crisis screen flagged this turn (kept already, or being answered): it is marked, and what they said in the
    /// `careBefore` before it and since (a late flag) is taken back: owed no more, and no fact, thread or moment of it
    /// stays. Returns those turns' ids, this one's first, so the learner drops them too.
    /// `pairOnly` (CareNotice.pairOnly): the flag is not confirmed and the turns after it are ordinary, unless another turn
    /// flagged within `careConfirm` or a care episode is on. A confirmed flag confirms the unconfirmed ones of the hour
    /// before it. nil: told before, as it was told then.
    @discardableResult
    public func flagTurn(turnId: String, pairOnly: Bool? = false) throws -> (ids: [String], takenBack: Int) {
        guard !CheckupSeal.active else { throw CheckupSeal.Refused() }
        lock.lock(); defer { lock.unlock() }
        let id = Py.prefix(turnId, 80)
        let done = try atomically {
            try write("INSERT OR IGNORE INTO flagged_turns (turn_id) VALUES (?)", [.text(id)])
            let at = try read("SELECT at FROM turns WHERE turn_id = ? ORDER BY id DESC LIMIT 1", [.text(id)]).first?.first?.real ?? clock()
            let known = try !read("SELECT 1 FROM care_flags WHERE turn_id = ?", [.text(id)]).isEmpty
            let waiting = try !read("SELECT 1 FROM care_pairs WHERE turn_id = ?", [.text(id)]).isEmpty
            let near: [MemoryValue] = [.real(at - Self.careConfirm), .real(at + Self.careConfirm)]
            let alone = try (pairOnly ?? waiting) && (waiting || !known) && careUntil(at: at) == nil
                && read("SELECT 1 FROM care_flags WHERE at BETWEEN ? AND ? AND turn_id != ? LIMIT 1", near + [.text(id)]).isEmpty
            try write("INSERT OR IGNORE INTO care_flags (turn_id, at) VALUES (?, ?)", [.text(id), .real(at)])
            if alone {
                try write("INSERT OR IGNORE INTO care_pairs (turn_id) VALUES (?)", [.text(id)])
            } else {
                try write("DELETE FROM care_pairs WHERE turn_id = ? OR turn_id IN (SELECT turn_id FROM care_flags WHERE at BETWEEN ? AND ?)",
                          [.text(id)] + near)
            }
            let around = try read("SELECT DISTINCT turn_id FROM turns WHERE kind = 'talk' AND at >= ? AND turn_id != ?",
                                  [.real(at - Self.careBefore), .text(id)]).compactMap { $0[0].text }
            for other in around { try write("INSERT OR IGNORE INTO care_turns (turn_id) VALUES (?)", [.text(other)]) }
            let ids = [id] + around
            for one in ids { try write("DELETE FROM owed WHERE turn_id = ?", [.text(one)]) }
            return (ids: ids, takenBack: try takeBack(turnIds: ids))
        }
        if !keepsFlaggedWords { try dropFlaggedWords() }
        return done
    }
}

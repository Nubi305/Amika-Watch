import Foundation

// remind-me item 4: she asks how it went. For a reminder they set to do something ("buy milk", "call the dentist") that
// rang and that they never closed (no Done, no snooze, no move: NeedsYouList.closedReminder), she may ask once at the
// next fitting moment ("Did you get the milk?"). It goes through speaks-first's own machinery: an `.asked` slot with a
// fixed line (SpeaksFirstWriter.write returns it as it is; her model writes nothing, 0 tokens), booked by the plan only
// where the day's cap has room (it never displaces a line), never in a care hold or after an ask for space (the plan
// returns before it), never in quiet hours. At most one such ask a day. The booking carries the reminder as its thread
// key, so the ledger's askedKeys keep it from ever being asked twice. Their next turn after it rang is the answer: the
// reminder closes (`answered`).

public enum HowItWent {
    /// Its own switch in Settings > Moments (the lead's ruling on D-3703): on by default, apart from the follow-up
    /// switch that waits on a blind read. Stored as a Bool under `switchKey`; unset reads as `enabledDefault`.
    public static let switchKey = "amika.remindMe.asksHowItWent"
    public static let switchTitle = "She asks how your errands went"
    public static let enabledDefault = true
    /// The switch as stored (nil: never set).
    public static func enabled(_ stored: Bool?) -> Bool { stored ?? enabledDefault }

    /// The ledger's thread key for a reminder's ask ("remind:<booking id>").
    public static let keyPrefix = "remind:"
    /// The ask's id inside its booking identifier (SpeaksFirstPlan.identifierPrefix + "asked-" + this + booking id).
    public static let idPrefix = "howitwent-"
    /// A reminder that rang longer ago than this is not asked about.
    public static let lookBack: TimeInterval = 36 * 3600
    /// The ask rings at least this long after the reminder did: the thing has had its time.
    public static let settle: TimeInterval = 2 * 3600
    /// A turn of theirs this soon after the ask rang answers it.
    public static let answerWithin: TimeInterval = 12 * 3600
    /// Their words in the ask at most this long; longer ones are not asked about.
    public static let maxWords = 10
    /// With the words kept off the Lock Screen: nothing of theirs in it.
    public static let hiddenLine = "Did the thing you asked me to remind you of get done?"

    /// The deeds whose question reads as "get": "buy milk" -> "Did you get milk?".
    static let getVerbs = ["buy", "grab"]
    /// Opening words that make no plain question ("be home", "don't forget", "stop …"): no ask.
    static let noAsk = Set(["be", "don't", "dont", "do", "not", "never", "stop", "remember", "keep", "check", "think",
                            "try", "start", "wait", "maybe"])

    /// The question for a reminder's words, or nil: deeds only (a thing, "the meeting", is never asked about).
    public static func question(_ text: String, hideWords: Bool = false) -> String? {
        guard let (words, deed) = HerReminder.what(text), deed else { return nil }
        let parts = words.split(separator: " ").map(String.init)
        guard let first = parts.first?.lowercased(), !noAsk.contains(first), parts.count <= maxWords else { return nil }
        if hideWords { return hiddenLine }
        let lower = words.lowercased()
        for verb in getVerbs where lower.hasPrefix(verb + " ") {
            let rest = String(words.dropFirst(verb.count + 1)).trimmingCharacters(in: .whitespaces)
            guard !rest.isEmpty else { return nil }
            return "Did you get \(rest)?"
        }
        return "Did you \(words)?"
    }

    public static func key(_ bookingId: String) -> String { keyPrefix + bookingId }
    public static func identifier(_ bookingId: String) -> String {
        SpeaksFirstPlan.identifierPrefix + SpeaksFirstKind.asked.rawValue + "-" + idPrefix + bookingId
    }
    static func isOurs(_ identifier: String) -> Bool {
        identifier.hasPrefix(SpeaksFirstPlan.identifierPrefix + SpeaksFirstKind.asked.rawValue + "-" + idPrefix)
    }

    /// The one ask that may be planned now, or nil. `fired`: the hands' fired reminders (HandsLedger.fired);
    /// `closed`: whether the reminder booked as an id was closed (Done, a snooze, a move); a reminder they cancelled
    /// never rang, so it is never here.
    public static func slot(fired: [HandsBooking], closed: (String) -> Bool, ledger: SpeaksFirstLedger, now: Date,
                            calendar: Calendar, settings: AmikaSettings, hideWords: Bool = false,
                            on: Bool = enabledDefault, flaggedTurns: Set<String> = [], care: CareSubjects = .none) -> SpeaksFirstSlot? {
        if !on { return nil }
        // crisis-late (audit hole 7): a reminder a flagged turn booked is never asked about
        let fired = fired.filter { !flaggedTurns.contains($0.turnId ?? "") }
        if ledger.careEpisode(at: now, calendar: calendar) || ledger.endedUnanswered(at: now, calendar: calendar)
            || ledger.spaceAskedAt != nil { return nil }
        let asked = ledger.askedKeys
        let t = now.timeIntervalSince1970
        for b in fired.sorted(by: { $0.fireAt < $1.fireAt }) where b.kind == .reminder {
            guard b.fireAt <= t, t - b.fireAt < lookBack, !closed(b.id), !asked.contains(key(b.id)),
                  OutsideWords.sayable(b.text, care: care),  // a sore one is never asked about
                  // it rings on a locked screen: one that isn't everyday is asked about without its words
                  let line = question(b.text, hideWords: hideWords || OutsideWords.own(b.text, care: care) == nil) else { continue }
            let rang = Date(timeIntervalSince1970: b.fireAt)
            let base = max(rang.addingTimeInterval(settle), now.addingTimeInterval(60))
            guard let ring = SpeaksFirstPlan.next(SpeaksFirstPlan.followUpAt, after: base, calendar: calendar),
                  ring.timeIntervalSince(rang) <= lookBack, !settings.quietHours.contains(ring, calendar: calendar) else { continue }
            // At most one such ask a day.
            if ledger.bookings.contains(where: { isOurs($0.identifier) && calendar.isDate($0.fireDate, inSameDayAs: ring) }) { continue }
            return SpeaksFirstSlot(kind: .asked, fireDate: ring, identifier: identifier(b.id),
                                   thread: SpeaksFirstThread(key: key(b.id), text: b.text), fixed: line)
        }
        return nil
    }

    /// Pending asks whose reminder has since been closed (Done, a snooze, a move from the list or the notification):
    /// they go before they ring.
    /// With the switch off (`on` false), every pending ask goes.
    public static func stale(ledger: SpeaksFirstLedger, now: Date, closed: (String) -> Bool, on: Bool = enabledDefault) -> [String] {
        if !on { return ledger.pending(at: now).filter { isOurs($0.identifier) }.map(\.identifier) }
        return ledger.pending(at: now).filter { isOurs($0.identifier) }.compactMap { b in
            guard let key = b.threadKey, key.hasPrefix(keyPrefix), closed(String(key.dropFirst(keyPrefix.count))) else { return nil }
            return b.identifier
        }
    }

    /// A turn of theirs at `turnAt`: the reminders whose ask rang within `answerWithin` before it (their booking ids).
    /// Their answer closes each one.
    public static func answered(ledger: SpeaksFirstLedger, turnAt: Date, closed: (String) -> Bool) -> [String] {
        ledger.bookings.filter { isOurs($0.identifier) && $0.fireDate <= turnAt && turnAt.timeIntervalSince($0.fireDate) <= answerWithin }
            .compactMap { $0.threadKey }.filter { $0.hasPrefix(keyPrefix) }
            .map { String($0.dropFirst(keyPrefix.count)) }.filter { !closed($0) }
    }
}

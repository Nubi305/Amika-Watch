import Foundation

// Follow-ups on request only (the lead's ruling after round 7; reading their events from free talk is closed,
// F-rules-01). The person asks in a closed form ("ask me tomorrow how the interview went", "check in with me after my
// appointment on Friday"); phone-hands' reader reads it (its kind .askBack: the order word, the when, the thing exactly
// as typed) and this is the delivery: the slot, the frame, the book and the cancel. One line per ask, their words
// quoted in one fixed frame, never reworded. Off by default (`enabledDefault`) until phone-eval's blind read passes.

/// One follow-up the person asked for, as the ledger keeps it until it rings, is taken back or is dropped.
public struct SpeaksFirstAskBack: Codable, Sendable, Equatable {
    /// When they said to ask (phone-hands' reader gives the parts; the ring time is this file's rule).
    public enum When: Codable, Sendable, Equatable {
        /// A clock time on a day ("tomorrow at 5", "on Friday at 7"): that time.
        case clock(day: String, time: ClockTime)
        /// "after" with a clock time ("after my 3pm meeting on Friday"): that time plus `SpeaksFirstAskBacks.afterLength`.
        case after(day: String, time: ClockTime)
        /// A day only ("tomorrow", "on Friday", "after my appointment on Friday"): her evening slot that day.
        case day(String)
        /// "tonight": 21:00 when asked before 20:30, otherwise her next morning slot.
        case tonight
    }

    public var id: String
    /// Their words for the thing, exactly as typed ("how the interview went").
    public var thing: String
    public var askedAt: Date
    public var when: When
    /// Her memory's threads that shared a content word with the thing when it was asked, and each one's day then (""
    /// for none): a later learn step that moves one of them takes the ask back.
    public var threadDays: [String: String]

    public init(id: String, thing: String, askedAt: Date, when: When, threadDays: [String: String] = [:]) {
        (self.id, self.thing, self.askedAt, self.when, self.threadDays) = (id, thing, askedAt, when, threadDays)
    }

    /// The booking's identifier: one per ask (two asks may ring the same day).
    public var identifier: String { SpeaksFirstPlan.identifierPrefix + SpeaksFirstKind.asked.rawValue + "-" + id }
}

public enum SpeaksFirstAskBacks {
    /// Off until phone-eval's blind read passes; then on (it acts only on an explicit ask), as the lead tells the user.
    public static let enabledDefault = false
    /// "tonight" asked before this rings at `tonightAt`; asked later, her next morning slot.
    public static let tonightBefore = ClockTime(hour: 20, minute: 30)
    public static let tonightAt = ClockTime(hour: 21, minute: 0)
    /// "after" a clock time: the thing's length when they gave no end (round 7's, SpeaksFirstOpening.defaultLength).
    public static let afterLength = SpeaksFirstOpening.defaultLength
    /// The ledger keeps at most this many asks.
    public static let maxAsks = 20

    /// The one frame: their words in quotes, unchanged (so "my appointment" stays "my"). Nothing claims it happened.
    public static func line(_ thing: String) -> String { "You asked me to check in: \"\(thing)\"." }

    /// When the line rings: the slot after the stated time, out of quiet hours (her morning slot after them), never
    /// before the ask, at most `SpeaksFirstPlan.eventDays` + 1 days after it (nil: not booked).
    public static func ringAt(_ ask: SpeaksFirstAskBack, calendar: Calendar, settings: AmikaSettings) -> Date? {
        let quiet = settings.quietHours
        var at: Date?
        switch ask.when {
        case .clock(let day, let time): at = date(day, time, calendar)
        case .after(let day, let time): at = date(day, time, calendar)?.addingTimeInterval(afterLength)
        case .day(let day): at = date(day, SpeaksFirstPlan.followUpAt, calendar)
        case .tonight:
            let parts = calendar.dateComponents([.hour, .minute], from: ask.askedAt)
            let asked = ClockTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
            if asked < tonightBefore { at = date(SpeaksFirstOpening.iso(ask.askedAt.timeIntervalSince1970, calendar), tonightAt, calendar) }
        }
        // A time already behind the ask, or "tonight" asked late: her next morning slot.
        if at == nil || at! <= ask.askedAt { at = SpeaksFirstPlan.nextMorning(after: ask.askedAt, calendar: calendar, settings: settings) }
        if let found = at, quiet.contains(found, calendar: calendar) {
            at = SpeaksFirstPlan.nextMorning(after: found, calendar: calendar, settings: settings)
        }
        guard let ring = at, ring > ask.askedAt,
              ring.timeIntervalSince(ask.askedAt) <= TimeInterval(SpeaksFirstPlan.eventDays + 1) * 86400 else { return nil }
        return ring
    }

    static func date(_ iso: String, _ time: ClockTime, _ calendar: Calendar) -> Date? {
        guard let day = MemoryDay.fromISO(iso) else { return nil }
        return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute))
    }

    /// Her memory's threads that share a content word with the thing, and their day now (kept with the ask).
    public static func threadDays(_ thing: String, threads: [MemoryThread]) -> [String: String] {
        let words = MemoryRules.topic(thing)
        guard !words.isEmpty else { return [:] }
        return Dictionary(threads.filter { $0.state != "settled" && !MemoryRules.topic($0.text).isDisjoint(with: words) }
            .map { ($0.key, $0.eventOn ?? "") }, uniquingKeysWith: { a, _ in a })
    }

    /// Her memory recorded, in a learn step after the ask, a move, a call-off or a settle of a thread that shares a
    /// content word with the thing: the reason the ask is taken back silently, or nil. Only what the store writes is
    /// read (read-only); a later line that merely mentions the thing takes nothing back (the lead's ruling).
    public static func undone(_ ask: SpeaksFirstAskBack, threads: [MemoryThread]) -> String? {
        let words = MemoryRules.topic(ask.thing)
        guard !words.isEmpty else { return nil }
        let asked = ask.askedAt.timeIntervalSince1970
        for thread in threads where !MemoryRules.topic(thread.text).isDisjoint(with: words) {
            if let settled = thread.settledAt, settled > asked { return "settled or called off" }
            if let then = ask.threadDays[thread.key], !then.isEmpty, then != (thread.eventOn ?? "") { return "moved" }
        }
        return nil
    }

    /// An order taking an ask back ("don't ask me about the interview", "never mind the check-in"), as phone-hands'
    /// reader reads it: the asks whose thing shares a content word with what it names, or, when it names none of
    /// them, the newest ask. Returns their ids.
    public static func takenBack(_ object: String?, asks: [SpeaksFirstAskBack]) -> [String] {
        let words = object.map { MemoryRules.topic($0) } ?? []
        let named = asks.filter { !words.isEmpty && !MemoryRules.topic($0.thing).isDisjoint(with: words) }
        if !named.isEmpty { return named.map(\.id) }
        return asks.max { $0.askedAt < $1.askedAt }.map { [$0.id] } ?? []
    }
}

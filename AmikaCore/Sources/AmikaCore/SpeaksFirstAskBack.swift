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
        /// A day with a part of it ("tomorrow morning", "Friday afternoon"): morning, her morning slot that day;
        /// afternoon 14:00; evening 18:10 (as a day alone); night 21:00 (as tonight).
        case part(day: String, part: String)
    }

    public var id: String
    /// Their words for the thing, exactly as typed ("how the interview went"); nil for a plain check-in.
    public var thing: String?
    public var askedAt: Date
    public var when: When
    /// Her memory's threads that shared a content word with the thing when it was asked, and each one's day then (""
    /// for none): a later learn step that moves one of them takes the ask back.
    public var threadDays: [String: String]

    public init(id: String, thing: String?, askedAt: Date, when: When, threadDays: [String: String] = [:]) {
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

    /// "afternoon" with no clock time.
    public static let afternoonAt = ClockTime(hour: 14, minute: 0)
    /// A plain check-in ("check in with me tomorrow"): no thing of theirs to quote.
    public static let plainLine = "You asked me to check in."

    /// The one frame: their words in quotes, unchanged (so "my appointment" stays "my"). Nothing claims it happened.
    public static func line(_ thing: String?) -> String {
        guard let thing, !thing.isEmpty else { return plainLine }
        return "You asked me to check in: \"\(thing)\"."
    }

    /// The reader's stated time (phone-hands' HandsAskBack: `day`, `at` "HH:mm" or nil, `tonight`, `after`, `part`) as
    /// this file's `When`. The + 2 h of `after` goes only with a clock time; without one it rings as its day or part.
    public static func when(day: String, at: String?, tonight: Bool, after: Bool, part: String?) -> SpeaksFirstAskBack.When {
        if let at, let time = clock(at) { return after ? .after(day: day, time: time) : .clock(day: day, time: time) }
        if tonight { return .tonight }
        if let part, ["morning", "afternoon", "evening", "night"].contains(part) { return .part(day: day, part: part) }
        return .day(day)
    }

    /// One ask from the reader's fields (HandsAskBack's names), with the threads her memory holds now (for the cancel).
    public static func make(id: String, thing: String?, day: String, at: String?, tonight: Bool, after: Bool, part: String?,
                            askedAt: Date, threads: [MemoryThread]) -> SpeaksFirstAskBack {
        let words = (thing?.isEmpty ?? true) ? nil : thing
        return SpeaksFirstAskBack(id: id, thing: words, askedAt: askedAt,
                                  when: when(day: day, at: at, tonight: tonight, after: after, part: part),
                                  threadDays: threadDays(words, threads: threads))
    }

    static func clock(_ text: String) -> ClockTime? {
        let bits = text.split(separator: ":").compactMap { Int($0) }
        guard bits.count == 2, (0..<24).contains(bits[0]), (0..<60).contains(bits[1]) else { return nil }
        return ClockTime(hour: bits[0], minute: bits[1])
    }

    /// When the line rings: the slot after the stated time, out of quiet hours (her morning slot after them), never
    /// before the ask, at most `SpeaksFirstPlan.eventDays` + 1 days after it (nil: not booked).
    public static func ringAt(_ ask: SpeaksFirstAskBack, calendar: Calendar, settings: AmikaSettings) -> Date? {
        let quiet = settings.quietHours
        var at: Date?
        switch ask.when {
        case .clock(let day, let time): at = date(day, time, calendar)
        case .after(let day, let time): at = date(day, time, calendar)?.addingTimeInterval(afterLength)
        case .day(let day): at = date(day, SpeaksFirstPlan.followUpAt, calendar)
        case .part(let day, let part):
            switch part {
            case "morning": at = SpeaksFirstPlan.morning(on: day, after: ask.askedAt, calendar: calendar, settings: settings)
            case "afternoon": at = date(day, afternoonAt, calendar)
            case "night": at = date(day, tonightAt, calendar)
            default: at = date(day, SpeaksFirstPlan.followUpAt, calendar)
            }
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
    public static func threadDays(_ thing: String?, threads: [MemoryThread]) -> [String: String] {
        let words = MemoryRules.topic(thing ?? "")
        guard !words.isEmpty else { return [:] }
        return Dictionary(threads.filter { $0.state != "settled" && !MemoryRules.topic($0.text).isDisjoint(with: words) }
            .map { ($0.key, $0.eventOn ?? "") }, uniquingKeysWith: { a, _ in a })
    }

    /// Her memory recorded, in a learn step after the ask, a move, a call-off or a settle of a thread that shares a
    /// content word with the thing: the reason the ask is taken back silently, or nil. Only what the store writes is
    /// read (read-only); a later line that merely mentions the thing takes nothing back (the lead's ruling).
    public static func undone(_ ask: SpeaksFirstAskBack, threads: [MemoryThread]) -> String? {
        let words = MemoryRules.topic(ask.thing ?? "")
        guard !words.isEmpty else { return nil }
        let asked = ask.askedAt.timeIntervalSince1970
        for thread in threads where !MemoryRules.topic(thread.text).isDisjoint(with: words) {
            if let settled = thread.settledAt, settled > asked { return "settled or called off" }
            if let then = ask.threadDays[thread.key], !then.isEmpty, then != (thread.eventOn ?? "") { return "moved" }
        }
        return nil
    }

    /// An order taking an ask back, as phone-hands' reader reads it (HandsAskBackTakenBack): with a thing ("don't ask
    /// me about the interview"), the asks whose thing shares a content word with it, and none when it names none of
    /// them; with no thing ("never mind the check-in", "don't check in with me tomorrow"), every ask (erring silent).
    /// Returns their ids.
    public static func takenBack(_ object: String?, asks: [SpeaksFirstAskBack]) -> [String] {
        guard let object, !object.isEmpty else { return asks.map(\.id) }
        let words = MemoryRules.topic(object)
        return asks.filter { !words.isEmpty && !MemoryRules.topic($0.thing ?? "").isDisjoint(with: words) }.map(\.id)
    }
}

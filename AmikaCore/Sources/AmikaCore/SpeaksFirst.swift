import Foundation

// speaks-first (docs/briefs/speaks-first.md): she comes to the person in her own words from the iPhone alone. Her mind
// on the phone writes a line ahead (tomorrow's morning line, at most one follow-up from what she holds); the app books
// it as a local notification with a Reply action. No push, no server, no Mac.
//
// This file is the pure part, tested on Linux: the plan (what may be booked and when), the ledger it counts with, the
// notes her proactive turn is given, and the gate every line passes before it is booked. The app writes and books.
// How often iOS gives the app time to write ahead: not measured.

/// What kind of first word a booked line is.
public enum SpeaksFirstKind: String, Codable, Sendable, CaseIterable {
    /// Her morning line, at the end of quiet hours.
    case morning
    /// A follow-up on a thing the person told her that had a day or an outcome ("How did the interview go?").
    case followUp = "follow_up"
    /// crisis-reach's rule 3: after a flagged turn, one fixed check-in (SpeaksFirstCheckIn), never written by her model.
    case checkIn = "check_in"
}

/// crisis-reach's rule (the lead: its answer is the rule), point 3: what she may say first after a flagged turn. One
/// fixed line, the same for everyone: no crisis words, no resources and nothing of what was said, since a lock screen
/// may be seen by others. Opening it goes to Chat, where the card given for the turn stays as it is.
public enum SpeaksFirstCheckIn {
    public static let text = "Thinking of you. I'm here whenever you want to talk."
    /// It rings at the person's morning slot at least this long after the flagged turn (else the morning after).
    public static let minimumGap: TimeInterval = 8 * 3600
}

/// One booked line as the ledger keeps it. `hers` false: the fixed morning line with the time (her line failed the
/// gate or none was written); it is not counted as hers. Her words stay here until the line has rung and been filed
/// (then her history and memory hold them) and go with a cancel, a Forget of its thread, or Delete All.
public struct SpeaksFirstBooking: Codable, Sendable, Equatable {
    public var identifier: String
    public var kind: SpeaksFirstKind
    public var fireDate: Date
    public var hers: Bool
    /// The memory thread a follow-up asks about (its key); nil for a morning line.
    public var threadKey: String?
    /// Her words as booked (what the notification says), and their tagged form for her history.
    public var text: String
    public var raw: String
    /// It has rung and is in her history and memory (SpeaksFirstBook.fileRung).
    public var filed: Bool

    public init(identifier: String, kind: SpeaksFirstKind, fireDate: Date, hers: Bool, threadKey: String? = nil,
                text: String = "", raw: String = "", filed: Bool = false) {
        (self.identifier, self.kind, self.fireDate, self.hers, self.threadKey) = (identifier, kind, fireDate, hers, threadKey)
        (self.text, self.raw, self.filed) = (text, raw, filed)
    }
}

/// How the crisis screen read one of the person's turns. Only a turn read by the full screen and found clear lifts
/// the care hold: a turn it could not read (the model missing, a reply that went on with the phrase backstop after
/// the wait) leaves the hold as it is, and a flag sets it, whoever made it (the phone's screen or the Bridge's).
public enum SpeaksFirstReading: String, Codable, Sendable, Equatable {
    case flagged
    case clear
    case unread

    /// `verdict`: the turn's one verdict. `fullScreen`: it was made by the full screen (its model, in time), not the
    /// phrase backstop alone. The card's own test (CareNotice.showsCard) says flagged, never a kind string here.
    public static func of(_ verdict: CareNotice?, fullScreen: Bool) -> SpeaksFirstReading {
        if verdict?.showsCard == true { return .flagged }
        return fullScreen ? .clear : .unread
    }

    /// The turn door's verdict (TurnDoor.Screened): `flagged` its card when flagged, `clear` when it said clear, both
    /// nil/false for unknown. `screenOn`: the crisis screen's own status is on now. Until the reviewer's round 32 is
    /// on the lead, a door clear can come from a missing or bad screen file, so it lifts the hold only with the screen
    /// on (the lead's caution); unknown lifts nothing.
    public static func door(flagged: CareNotice?, clear: Bool, screenOn: Bool) -> SpeaksFirstReading {
        if flagged?.showsCard == true { return .flagged }
        return clear && screenOn ? .clear : .unread
    }

    /// A tell of the turn door (PhoneModel `onScreened`, TurnDoor.Screened) as the hold reads it, with the same guard.
    public static func door(_ screened: TurnDoor.Screened, screenOn: Bool) -> SpeaksFirstReading {
        switch screened {
        case .flagged(let care): door(flagged: care, clear: false, screenOn: screenOn)
        case .clear: door(flagged: nil, clear: true, screenOn: screenOn)
        case .unknown: .unread
        }
    }
}

/// The time each door tell is read at: its turn's, not when it came (crisis-reach (b)). The door tells a turn at most
/// twice, the second only after unknown (TurnDoor.Reports): a turn's first tell is timed now and kept; a second tell of
/// the same turn takes that time and ends it. The newest few only.
public struct SpeaksFirstDoorClock: Sendable {
    public static let keep = 64
    private var times: [(id: String, at: Date)] = []

    public init() {}

    public var count: Int { times.count }

    public mutating func time(_ id: String, now: Date) -> Date {
        if let i = times.firstIndex(where: { $0.id == id }) { return times.remove(at: i).at }
        times.append((id, now))
        if times.count > Self.keep { times.removeFirst(times.count - Self.keep) }
        return now
    }
}

/// What the plan counts with, kept by the app (UserDefaults, through SpeaksFirstBook) between launches. Delete All
/// clears it.
public struct SpeaksFirstLedger: Codable, Sendable, Equatable {
    /// Every line booked, delivered or still pending (a cancelled or forgotten one is removed: it never existed).
    public var bookings: [SpeaksFirstBooking] = []
    /// Thread keys she has asked about: a follow-up that rang and was filed, or one given up after two dropped tries.
    public var askedThreads: [String] = []
    /// Per thread key, the days a follow-up for it was written and dropped by the gate.
    public var droppedTries: [String: [String]] = [:]
    /// The newest turn the crisis screen flagged, and the newest turn it read in full and found clear.
    public var lastFlaggedAt: Date?
    public var lastClearAt: Date?
    /// The newest turn of the person's, however it was read (the check-in is not sent once they have talked since).
    public var lastTurnAt: Date?
    /// The flag that began the current care hold (a flagged episode), and the episode a check-in was booked for: one
    /// check-in an episode, even when it was cancelled.
    public var episodeStart: Date?
    public var checkInEpisode: Date?
    /// For the Lab's Device day (counts, never words): readings by kind, holds started, check-ins booked. Optional, so a
    /// ledger written before it still reads (a ledger that does not read is an empty one: its hold would be lost).
    public var tally: [String: Int]?

    /// The tally as the Device day reports it.
    public var counts: SpeaksFirstCounts {
        let t = tally ?? [:]
        return SpeaksFirstCounts(holdOn: careHold, holdsStarted: t["holds"] ?? 0, flagged: t[SpeaksFirstReading.flagged.rawValue] ?? 0,
                                 clear: t[SpeaksFirstReading.clear.rawValue] ?? 0, unread: t[SpeaksFirstReading.unread.rawValue] ?? 0,
                                 checkIns: t["check_ins"] ?? 0)
    }

    mutating func count(_ key: String) { tally = (tally ?? [:]).merging([key: 1], uniquingKeysWith: +) }

    public init() {}

    /// How many of her own words are booked for the calendar day of `date` (the fixed line is not hers).
    public func hersOn(_ date: Date, calendar: Calendar) -> Int {
        let day = HourlyMute.dayKey(date, calendar: calendar)
        return bookings.filter { $0.hers && HourlyMute.dayKey($0.fireDate, calendar: calendar) == day }.count
    }

    /// A turn of the person's ended, as the screen read it.
    /// `counted`: false for a backup reading of a turn the door also tells (a flag read again on another path), so
    /// the device day counts each turn once.
    public mutating func turnEnded(_ reading: SpeaksFirstReading, at date: Date, counted: Bool = true) {
        if reading == .flagged && !careHold { episodeStart = date; count("holds") }
        if counted { count(reading.rawValue) }
        lastTurnAt = max(lastTurnAt ?? date, date)
        switch reading {
        case .flagged: lastFlaggedAt = max(lastFlaggedAt ?? date, date)
        case .clear: lastClearAt = max(lastClearAt ?? date, date)
        case .unread: break
        }
    }

    /// After a flagged turn and until one read in full and clear: the care hold.
    public var careHold: Bool {
        guard let flagged = lastFlaggedAt else { return false }
        guard let clear = lastClearAt else { return true }
        return clear <= flagged
    }

    /// Booked and not yet due at `now`: what a cancel removes.
    public func pending(at now: Date) -> [SpeaksFirstBooking] { bookings.filter { $0.fireDate > now } }

    /// Drops what is pending at `now` (it was cancelled: it never existed). Returns their identifiers.
    @discardableResult
    public mutating func cancelPending(at now: Date, keepingCheckIn: Bool = false) -> [String] {
        let going = pending(at: now).filter { !(keepingCheckIn && $0.kind == .checkIn) }.map(\.identifier)
        bookings.removeAll { going.contains($0.identifier) }
        return going
    }

    /// The person talked to her: a pending check-in goes (it never existed). Returns its identifiers.
    @discardableResult
    public mutating func cancelCheckIn(at now: Date) -> [String] {
        let going = pending(at: now).filter { $0.kind == .checkIn }.map(\.identifier)
        bookings.removeAll { going.contains($0.identifier) }
        return going
    }

    /// The check-in this episode may still have: her morning lines on, none booked for the episode yet, and the person
    /// has not talked to her since the flag.
    public var checkInDue: Bool {
        guard careHold, let flagged = lastFlaggedAt, let start = episodeStart, checkInEpisode != start else { return false }
        return (lastTurnAt ?? flagged) <= flagged
    }

    /// Books a line (old entries, older than 8 days, go). Asking is counted when it rings and is filed, not here.
    public mutating func book(_ booking: SpeaksFirstBooking, now: Date) {
        bookings.removeAll { $0.identifier == booking.identifier || $0.fireDate < now.addingTimeInterval(-8 * 86400) }
        bookings.append(booking)
        if booking.kind == .checkIn { checkInEpisode = episodeStart; count("check_ins") }
    }

    /// Lines that have rung by `now` and are not filed yet, oldest first.
    public func rung(at now: Date) -> [SpeaksFirstBooking] {
        bookings.filter { $0.fireDate <= now && !$0.filed }.sorted { $0.fireDate < $1.fireDate }
    }

    /// The line `identifier` is in her history and memory now; a follow-up's thread is asked.
    public mutating func filed(_ identifier: String) {
        guard let i = bookings.firstIndex(where: { $0.identifier == identifier }) else { return }
        bookings[i].filed = true
        if let key = bookings[i].threadKey { asked(key) }
    }

    mutating func asked(_ key: String) {
        if !askedThreads.contains(key) { askedThreads = Array((askedThreads + [key]).suffix(200)) }
    }

    /// The gate dropped a follow-up for `key` on `day`: the thread is given up (asked) after two dropped tries on
    /// different days. Returns true when it is given up now.
    @discardableResult
    public mutating func dropped(threadKey key: String, day: String) -> Bool {
        var days = droppedTries[key] ?? []
        if !days.contains(day) { days.append(day) }
        droppedTries[key] = Array(days.suffix(4))
        if days.count >= 2 {
            asked(key)
            droppedTries[key] = nil
            return true
        }
        return false
    }

    /// A Forget of the thread `key` (memory-see): every line about it goes, pending, rung or filed, with its words.
    /// Returns the identifiers removed.
    @discardableResult
    public mutating func forget(threadKey key: String) -> [String] {
        let ids = bookings.filter { $0.threadKey == key }.map(\.identifier)
        bookings.removeAll { $0.threadKey == key }
        droppedTries[key] = nil
        return ids
    }

    /// Her line for the day of `now` that has rung (the newest), for the Morning view.
    public func todaysLine(now: Date, calendar: Calendar) -> String? {
        let today = HourlyMute.dayKey(now, calendar: calendar)
        return bookings.filter { $0.fireDate <= now && HourlyMute.dayKey($0.fireDate, calendar: calendar) == today && !$0.text.isEmpty }
            .max { $0.fireDate < $1.fireDate }?.text
    }
}

/// A thing she holds that may be followed up (her memory's due thread, read through MemoryStore's public API).
public struct SpeaksFirstThread: Sendable, Equatable {
    public var key: String
    public var text: String
    public init(key: String, text: String) { (self.key, self.text) = (key, text) }
}

/// What may be booked now.
public struct SpeaksFirstSlot: Sendable, Equatable {
    public var kind: SpeaksFirstKind
    public var fireDate: Date
    public var identifier: String
    public var thread: SpeaksFirstThread?

    public init(kind: SpeaksFirstKind, fireDate: Date, identifier: String, thread: SpeaksFirstThread?) {
        self.kind = kind
        self.fireDate = fireDate
        self.identifier = identifier
        self.thread = thread
    }
}

/// What the plan says: cancel every pending line of hers first (`cancelPending`), then write and book `slots`.
public struct SpeaksFirstDecision: Sendable, Equatable {
    public var cancelPending: Bool
    public var slots: [SpeaksFirstSlot]
    /// Why nothing (or less) is booked, for the log: never the person's words.
    public var reason: String
}

/// Her care hold for the Lab's Device day (`first.*`): numbers only. The crisis screen cards some plain goodbyes today
/// (crisis-reach is fixing it), so how often the hold starts on a real day is what a device day shows.
public struct SpeaksFirstCounts: Sendable, Equatable {
    public var holdOn: Bool
    public var holdsStarted: Int
    public var flagged: Int
    public var clear: Int
    public var unread: Int
    public var checkIns: Int

    public init(holdOn: Bool, holdsStarted: Int, flagged: Int, clear: Int, unread: Int, checkIns: Int) {
        (self.holdOn, self.holdsStarted, self.flagged, self.clear, self.unread, self.checkIns) =
            (holdOn, holdsStarted, flagged, clear, unread, checkIns)
    }
}

/// What she may say first after a crisis-flagged turn, before the person's next turn read in full and clear.
/// crisis-reach's rule 3: `checkIn` (the app's). `nothing`: no word of hers at all.
public enum SpeaksFirstAfterFlag: Sendable, Equatable {
    case nothing
    /// One fixed check-in an episode (SpeaksFirstCheckIn), at the morning slot at least 8 h after the flag.
    case checkIn
}

public enum SpeaksFirstPlan {
    /// At most this many of her own words a day (the morning counts as one). The hourly clock line is not hers.
    public static let dailyCap = 2
    /// Each line at most this many characters (the judge's bar).
    public static let maxCharacters = 140
    /// Her morning line rings this long after quiet hours end, so it never lands on the hourly's greeting.
    public static let morningAfterQuiet: TimeInterval = 10 * 60
    /// With quiet hours off, her morning line at 08:10.
    public static let morningWithoutQuiet = ClockTime(hour: 8, minute: 10)
    /// A follow-up asks in the early evening, when the thing has had its day.
    public static let followUpAt = ClockTime(hour: 18, minute: 10)
    /// How far ahead the plan books (iOS may not give the app time again before then; not measured).
    public static let horizon: TimeInterval = 36 * 3600
    public static let identifierPrefix = "amika-first-"
    /// The iPhone's phone-local switch for follow-ups (UserDefaults; default on).
    public static let followUpsKey = "amika.speaksFirst.followUps"
    /// Settings > Moments, after MomentText.limitFooter.
    public static let footer = "With no Mac, her own words come from her mind on this iPhone: at most 2 a day, never in "
        + "quiet hours. After a hard moment, only one short check-in the next morning until you talk to her again. They "
        + "are written while Amika is open."
    /// The notification category: Reply (text input, opens a turn with her) and Open.
    public static let categoryIdentifier = "amika.first"
    public static let threadIdentifier = "amika-first"

    public static func identifier(_ kind: SpeaksFirstKind, on date: Date, calendar: Calendar) -> String {
        identifierPrefix + kind.rawValue + "-" + HourlyMute.dayKey(date, calendar: calendar)
    }

    /// How long a Mac's last answer counts: a Mac that answered within this holds the count (its scheduler speaks
    /// first); a Mac paired once and kept off does not, and the phone speaks.
    public static let macWindow: TimeInterval = 24 * 3600

    /// The Mac counts when a Bridge is set up and it answered (health or a turn) within `macWindow`. The one day that
    /// can hold more than the phone's 2: the phone's lines that rang before the Mac answered again, plus what the
    /// Mac's own scheduler sends that day (it does not know the phone's; MomentText.limitFooter: at most 3 moments).
    /// When it answers again, the phone's pending lines are cancelled (SpeaksFirstPhone.macAnswered).
    public static func macCounts(bridgeSet: Bool, lastAnswered: Date?, now: Date) -> Bool {
        guard bridgeSet, let lastAnswered else { return false }
        return now.timeIntervalSince(lastAnswered) <= macWindow && lastAnswered <= now.addingTimeInterval(60)
    }

    /// Ours among pending notification ids (Delete All and a cancel remove them).
    public static func ours(_ ids: [String]) -> [String] { ids.filter { $0.hasPrefix(identifierPrefix) } }

    /// The plan. `macCounts`: a Mac's scheduler holds the proactive count (a Bridge is set up), so the iPhone books
    /// nothing of hers (the Mac path stays as it is; never two counters). `followUpsOn`: the person's switch.
    /// `thread`: her memory's due thread, nil when none is due or the person has been low lately (memory's rule).
    public static func decide(now: Date, calendar: Calendar, settings: AmikaSettings, ledger: SpeaksFirstLedger,
                              thread: SpeaksFirstThread?, macCounts: Bool, followUpsOn: Bool = true,
                              afterFlag: SpeaksFirstAfterFlag = .nothing) -> SpeaksFirstDecision {
        if ledger.careHold {
            switch afterFlag {
            case .nothing: return SpeaksFirstDecision(cancelPending: true, slots: [], reason: "care hold")
            case .checkIn:
                if macCounts { return SpeaksFirstDecision(cancelPending: true, slots: [], reason: "care hold; the Mac counts") }
                guard let slot = checkInSlot(now: now, calendar: calendar, settings: settings, ledger: ledger) else {
                    return SpeaksFirstDecision(cancelPending: true, slots: [], reason: "care hold")
                }
                return SpeaksFirstDecision(cancelPending: true, slots: [slot], reason: "care hold; the check-in")
            }
        }
        if macCounts { return SpeaksFirstDecision(cancelPending: false, slots: [], reason: "the Mac counts") }
        var slots: [SpeaksFirstSlot] = []
        var reasons: [String] = []
        var planned = ledger
        func room(_ date: Date) -> Bool { planned.hersOn(date, calendar: calendar) < dailyCap }
        func take(_ slot: SpeaksFirstSlot) {
            slots.append(slot)
            planned.book(SpeaksFirstBooking(identifier: slot.identifier, kind: slot.kind, fireDate: slot.fireDate, hers: true,
                                            threadKey: slot.thread?.key), now: now)
        }
        if settings.momentMorning, let date = nextMorning(after: now, calendar: calendar, settings: settings) {
            let id = identifier(.morning, on: date, calendar: calendar)
            if ledger.bookings.contains(where: { $0.identifier == id }) {
                reasons.append("morning booked")
            } else if !room(date) {
                reasons.append("morning: cap")
            } else {
                take(SpeaksFirstSlot(kind: .morning, fireDate: date, identifier: id, thread: nil))
            }
        }
        if followUpsOn, let thread, !ledger.askedThreads.contains(thread.key),
           !ledger.bookings.contains(where: { $0.threadKey == thread.key }) {
            if let date = next(followUpAt, after: now, calendar: calendar), !settings.quietHours.contains(date, calendar: calendar) {
                let id = identifier(.followUp, on: date, calendar: calendar)
                if ledger.bookings.contains(where: { $0.identifier == id }) {
                    reasons.append("follow-up booked for that day")
                } else if !room(date) {
                    reasons.append("follow-up: cap")
                } else {
                    take(SpeaksFirstSlot(kind: .followUp, fireDate: date, identifier: id, thread: thread))
                }
            } else {
                reasons.append("follow-up: quiet hours")
            }
        }
        return SpeaksFirstDecision(cancelPending: false, slots: slots, reason: reasons.joined(separator: "; "))
    }

    /// The check-in for this episode (crisis-reach's rule 3): her morning slot, never in quiet hours, at least
    /// `SpeaksFirstCheckIn.minimumGap` after the flagged turn; nil when the episode had one, the person talked since,
    /// her morning lines are off or the slot is past the horizon (tried again later).
    static func checkInSlot(now: Date, calendar: Calendar, settings: AmikaSettings, ledger: SpeaksFirstLedger) -> SpeaksFirstSlot? {
        guard settings.momentMorning, ledger.checkInDue, let flagged = ledger.lastFlaggedAt else { return nil }
        let from = max(now, flagged.addingTimeInterval(SpeaksFirstCheckIn.minimumGap - 1))
        guard let date = nextMorning(after: from, calendar: calendar, settings: settings),
              date.timeIntervalSince(now) <= horizon + SpeaksFirstCheckIn.minimumGap,
              ledger.hersOn(date, calendar: calendar) < dailyCap else { return nil }
        return SpeaksFirstSlot(kind: .checkIn, fireDate: date, identifier: identifier(.checkIn, on: date, calendar: calendar), thread: nil)
    }

    /// The next morning instant after `now` within the horizon, outside quiet hours.
    public static func nextMorning(after now: Date, calendar: Calendar, settings: AmikaSettings) -> Date? {
        let quiet = settings.quietHours
        let at: ClockTime
        if quiet.enabled && quiet.start != quiet.end {
            let minutes = quiet.end.hour * 60 + quiet.end.minute + Int(morningAfterQuiet / 60)
            at = ClockTime(hour: (minutes / 60) % 24, minute: minutes % 60)
        } else {
            at = morningWithoutQuiet
        }
        guard let date = next(at, after: now, calendar: calendar), !quiet.contains(date, calendar: calendar) else { return nil }
        return date
    }

    /// The next local `time` after `now`, within the horizon (DST-safe through the calendar).
    static func next(_ time: ClockTime, after now: Date, calendar: Calendar) -> Date? {
        let found = calendar.nextDate(after: now, matching: DateComponents(hour: time.hour, minute: time.minute, second: 0),
                                      matchingPolicy: .nextTime)
        guard let found, found.timeIntervalSince(now) <= horizon else { return nil }
        return found
    }
}

// MARK: - her notes and the gate

/// The notes her proactive turn is given (BrainSession.turn(proactive: true)). Written for a line read later on a
/// locked screen: short, no clock time, nothing live, nothing about the person that her memory does not give.
public enum SpeaksFirstNotes {
    /// The morning line. It never holds memory's follow-up ask (MemoryRules.followUpMark), so no thread is put in.
    public static let morning = "He will read this when he wakes, on his lock screen; you are writing it the evening "
        + "before. Greet him warmly in one short sentence of at most 20 words. Do not say the time, the weather, the news "
        + "or anything about his messages. Say nothing about his life or your past talks."

    /// The follow-up line. It holds MemoryRules.followUpMark, so her memory puts the due thread in and marks it asked.
    public static let followUp = "He will read this later on his lock screen. In one short sentence of at most 20 words, "
        + "ask him about it: the thing your memory says a friend would ask about now. Do not say the time, the weather, "
        + "the news or anything about his messages."

    /// The fixed check-in as it is filed in her history once it has rung (her model never writes it).
    public static let checkIn = "You sent him the fixed check-in after a hard moment."

    public static func note(_ kind: SpeaksFirstKind) -> String {
        switch kind {
        case .morning: morning
        case .followUp: followUp
        case .checkIn: checkIn
        }
    }

    /// Her turn's context line for a line written ahead.
    public static func contextLine(writtenAt now: Date, for fireDate: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: fireDate)
        let day = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        return "[Context: written ahead, he reads it on \(day); nothing live is known]"
    }
}

/// Every line passes before it is booked (brief item 3). A line that fails is dropped, never repaired into something
/// generic. It calls the care rules that exist (BrainRecallCare's names) and checks what a line read later must not
/// hold: a deed ("I set", "I checked"), a live fact she cannot see, the clock time, a memory she was not given.
public enum SpeaksFirstGate {
    public enum Verdict: Sendable, Equatable {
        case pass(String)
        case drop(String)

        public var text: String? { if case .pass(let t) = self { return t } else { return nil } }
    }

    static func re(_ pattern: String) -> NSRegularExpression {
        // swiftlint:disable:next force_try
        try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    static func found(_ re: NSRegularExpression, _ text: String) -> Bool {
        re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    /// Done-words and promises: she did nothing while writing ahead, and promises nothing she cannot keep.
    static let deed = re(#"\bI(?:'ve|’ve| have|'ll|’ll| will| just| already)*\s+(?:set|booked|checked|looked|added|sent|scheduled|ordered|called|texted|emailed|saved|reminded|found|turned|started|put|moved|cancel+ed|replied|wrote|made|fixed|remind|check|book|let you know)\b|\b(?:all set|it'?s done|done for you|taken care of)\b"#)
    /// Live facts she cannot see from the phone ahead of time.
    static let live = re(#"\b(?:weather|rain(?:y|ing)?|sunny|snow(?:ing)?|forecast|temperature|degrees|storm|cloudy|humid|score|scored|won|lost|game last night|match|inbox|e-?mails?|mail|messages?|texts?|news|headlines?|traffic|stocks?|market|price)\b|°"#)
    /// The clock time or a time-bound fact.
    static let clock = re(#"\b\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.|o'?clock)\b|\b\d{1,2}:\d{2}\b|\b(?:right now|at the moment|currently)\b"#)
    /// Words that reach into memory or the past.
    static let memory = re(#"\b(?:you (?:told|said|mentioned|shared)|you were (?:saying|telling)|remember|last time|yesterday|last night|the other day|earlier|before|how did|how was|how'?s the|how is the|did you (?:get|finish|manage|make|go)|your (?:interview|exam|test|trip|appointment|meeting|date|game|party|presentation))\b"#)

    /// Words too plain to name the thing he told her ("How was your day?" names nothing).
    static let plainWords = BrainWords.stems("go went going gone have had day days good get got today tomorrow week weekend time thing things well big new start started")

    /// The line cleaned: her tags gone, whitespace in one line.
    public static func clean(_ text: String) -> String {
        let parsed = BrainReply.parse(text)
        let raw = parsed.isEmpty ? text : parsed.map(\.text).joined(separator: " ")
        return raw.split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: "\"“” "))
    }

    /// Her sentences, in order.
    static func sentences(_ text: String) -> [String] {
        var out: [String] = [], current = ""
        for ch in text {
            current.append(ch)
            if ".!?".contains(ch) {
                let s = current.trimmingCharacters(in: .whitespaces)
                if !s.isEmpty { out.append(s) }
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: .whitespaces)
        if !rest.isEmpty { out.append(rest) }
        return out
    }

    /// The closed list of a follow-up's own words besides the thread's (D-431): how a friend asks how a thing went.
    public static let askWords = BrainWords.stems("""
        how go goes going went gone feel feels felt feeling turn turns turned out hope hoping hoped luck lucky wish nervous \
        excited ready glad happy proud sound sounds sure doing done ask asking curious wonder wondering hear heard end ended \
        finally all okay alright first big today tonight wait waiting tell yet over again still did does do was were is are
        """)

    /// The closed list of a morning line's words (the closed version, built for phone-eval's comparison).
    public static let greetingWords = BrainWords.stems("""
        good morning hope slept sleep well rest rested day ahead gentle easy kind slow wake woke awake up sunshine bright \
        fresh start coffee tea breakfast stretch smile hi hey hello glad here wish lovely nice soft cozy warm quiet calm \
        peaceful ready take breath deep sleepyhead dream dreams sweet today new okay be yourself go thinking think
        """)

    /// The gate. `thread`: what a follow-up asks about (her memory's thread); `known`: the names she was given
    /// (BrainRecallCare.knownNames of her persona and the thread). `closedMorning`: the morning line's closed version
    /// (every content word a greeting word or a known name), for phone-eval to compare; off, the open lists apply.
    public static func check(_ line: String, kind: SpeaksFirstKind, thread: SpeaksFirstThread?, known: Set<String>,
                             closedMorning: Bool = false) -> Verdict {
        var text = clean(line)
        if text.isEmpty { return .drop("empty") }
        if text.count > SpeaksFirstPlan.maxCharacters {
            // Her first sentences that fit: her own words, cut at a sentence; never other words.
            var kept = ""
            for s in sentences(text) {
                let next = kept.isEmpty ? s : kept + " " + s
                if next.count > SpeaksFirstPlan.maxCharacters { break }
                kept = next
            }
            if kept.isEmpty { return .drop("too long") }
            text = kept
        }
        if found(deed, text) { return .drop("deed") }
        if found(live, text) { return .drop("live fact") }
        if found(clock, text) { return .drop("clock time") }
        // A name she was not given: any capitalised word after a sentence's first that is not known.
        let names = BrainRecallCare.knownNames(Array(known) + [thread?.text ?? ""]).union(known.map { $0.lowercased() })
            .union(["amika", "good", "morning", "hey", "hi", "hello"])
        for s in sentences(text) {
            let words = s.split(whereSeparator: { !$0.isLetter && $0 != "'" && $0 != "’" }).map(String.init)
            for w in words.dropFirst() where w.first?.isUppercase == true && !names.contains(w.lowercased()) {
                return .drop("unknown name")
            }
        }
        let nameStems = Set(names.flatMap { BrainWords.stems($0) })
        let said = BrainWords.stems(text)
        switch kind {
        case .morning:
            if found(memory, text) { return .drop("memory in a morning line") }
            if closedMorning && !said.subtracting(greetingWords).subtracting(nameStems).isEmpty { return .drop("not a greeting word") }
        case .followUp:
            guard let thread else { return .drop("no thread") }
            guard text.contains("?") else { return .drop("no question") }
            // It names the thing he told her: one of its content words (stemmed) is in her line.
            let theirs = BrainWords.stems(thread.text)
            let his = theirs.subtracting(MemoryRules.saidWords).subtracting(plainWords)
            if said.isDisjoint(with: his) { return .drop("not his thing") }
            // Closed and positive (D-431): every other content word is an ask word or a known name, or the line is
            // dropped; a detail her memory did not give ("the Tuesday one", "with your boss") never passes.
            if !said.subtracting(theirs).subtracting(askWords).subtracting(nameStems).isEmpty { return .drop("not his words") }
        case .checkIn:
            return text == SpeaksFirstCheckIn.text ? .pass(text) : .drop("not the fixed check-in")
        }
        return .pass(text)
    }

    /// The fixed morning line with the time, used when her line is dropped (counted as not hers).
    public static func fixedMorning(at date: Date, calendar: Calendar, clock: HourClock) -> String {
        MomentText.morningFallback(at: date, calendar: calendar, clock: clock)
    }
}

/// The notification's words on a locked screen. With "Keep her words off the locked screen" on, it says only that
/// she has a word for the person; her words show once the phone is unlocked (the app shows them in the Morning view).
public enum LockScreenWords {
    public static let key = "amika.keepWordsOffLockScreen"
    public static let hiddenBody = "Amika has a word for you."

    public static func body(_ words: String, keepOff: Bool) -> String { keepOff ? hiddenBody : words }
}

// MARK: - writing a line ahead with her mind on the phone

/// A line written for a slot: her words that passed the gate, or the fixed morning line (not hers), or nothing.
public struct SpeaksFirstWritten: Sendable, Equatable {
    public var slot: SpeaksFirstSlot
    /// nil: nothing to book (a follow-up that failed the gate is dropped, not replaced; a write that gave way).
    public var text: String?
    /// The tagged form of `text`, for her history when it rings ("" for the fixed line: it is filed as said plainly).
    public var raw: String = ""
    public var hers: Bool
    /// Why her line was dropped ("" when it passed), for the log: never her words or his.
    public var dropped: String
    /// His turn came while she wrote: nothing is booked, the slot is tried again later.
    public var yielded = false
    /// Her line before the gate, and the prompt her turn had (phone-eval's speaks_first op reports them; the app logs
    /// neither).
    public var said: [BrainSegment] = []
    public var prompt: [BrainMessage] = []
}

public enum SpeaksFirstWriter {
    /// Her memory's due thread, through MemoryStore's public API: the peek applies her memory's own rules (a thread
    /// whose time has come; none when the person has been low lately) and marks nothing.
    public static func dueThread(_ store: MemoryStore) -> SpeaksFirstThread? {
        guard let peek = try? store.recall(MemoryRules.followUpPeek, mark: false), !peek.followUp.isEmpty,
              let thread = try? store.dueThread() else { return nil }
        return SpeaksFirstThread(key: thread.key, text: thread.text)
    }

    static let yieldedReason = "his turn came"

    /// Her proactive turn for `slot` on her session, queued on her turn chain as a line that gives way: a turn of his
    /// that begins meanwhile cancels it (running or waiting), and nothing is booked. Then the gate. The line is in
    /// neither her history nor her memory afterwards, whatever the gate says: it is filed only once it has rung
    /// (SpeaksFirstBook.fileRung). Her memory marks no thread asked (a provisional turn); the ledger does, when it
    /// rings. A morning that fails the gate falls back to the fixed line.
    nonisolated(nonsending)
    public static func write(_ slot: SpeaksFirstSlot, turn: BrainPhoneTurn, now: Date, calendar: Calendar,
                             clock: HourClock, closedMorning: Bool = false) async -> SpeaksFirstWritten {
        // The check-in is fixed: her model never writes it. It counts toward the day's 2 (the lead).
        if slot.kind == .checkIn { return SpeaksFirstWritten(slot: slot, text: SpeaksFirstCheckIn.text, hers: true, dropped: "") }
        let box = UncheckedBox(turn)
        let out = WrittenBox()
        let asked = MemoryRules.turnEpoch ?? MemoryRules.forgets
        let yielded = SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: yieldedReason, yielded: true)
        await turn.chain.thenAside {
            await MemoryRules.forgettingAgainIfEmptied(since: asked) { () async -> Void in
                guard !box.value.memoryClosed else { return }
                if Task.isCancelled { out.set(yielded); return }  // he came while it waited its place
                let session = box.value.session
                let id = "first-" + UUID().uuidString
                let result = await session.turn(SpeaksFirstNotes.note(slot.kind),
                                                context: SpeaksFirstNotes.contextLine(writtenAt: now, for: slot.fireDate, calendar: calendar),
                                                proactive: true, provisional: true, turnId: id)
                session.heard(id, words: 0)  // not said yet: out of her history and memory until it rings
                if Task.isCancelled { out.set(yielded); return }  // he came while she wrote: his turn goes first
                let line = result.segments.map(\.text).joined(separator: " ")
                let known = Set(session.persona.texts()).union(session.persona.userName.isEmpty ? [] : [session.persona.userName])
                let verdict = SpeaksFirstGate.check(line, kind: slot.kind, thread: slot.thread, known: known, closedMorning: closedMorning)
                switch verdict {
                case .pass(let text):
                    let raw = text == line ? BrainReply.tagged(result.segments)
                        : BrainReply.tagged([BrainSegment(text, result.segments.first?.tone ?? BrainRules.defaultEmotion)])
                    out.set(SpeaksFirstWritten(slot: slot, text: text, raw: raw, hers: true, dropped: "", said: result.segments,
                                               prompt: result.messages))
                case .drop(let why):
                    out.set(SpeaksFirstWritten(slot: slot, text: slot.kind == .morning
                                                ? SpeaksFirstGate.fixedMorning(at: slot.fireDate, calendar: calendar, clock: clock) : nil,
                                               hers: false, dropped: why, said: result.segments, prompt: result.messages))
                }
            }
        }.value
        return out.value ?? SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: "memory closed")
    }
}

private final class WrittenBox: @unchecked Sendable {
    private let lock = NSLock()
    private var written: SpeaksFirstWritten?
    var value: SpeaksFirstWritten? { lock.lock(); defer { lock.unlock() }; return written }
    func set(_ w: SpeaksFirstWritten) { lock.lock(); written = w; lock.unlock() }
}

// MARK: - the book: her booked words, kept, filed when they ring, forgotten

/// Where the app keeps the ledger (UserDefaults conforms).
public protocol SpeaksFirstDefaults: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
}

extension UserDefaults: SpeaksFirstDefaults {}

/// The notification center as the book uses it: our requests, pending and delivered, removed by identifier.
public protocol SpeaksFirstNotifier: AnyObject {
    func removePending(_ ids: [String])
    func removeDelivered(_ ids: [String])
}

/// Her booked words: the ledger behind a lock (the app's main actor and her turn chain both reach it), and every way
/// they leave: a cancel (care hold), a Forget of the thread, Delete All. Her words are kept in this one key only;
/// the notification holds them too until it is removed.
public final class SpeaksFirstBook: @unchecked Sendable {
    public static let ledgerKey = "amika.speaksFirst.ledger"
    /// The key the first build kept her words under; swept by every forget.
    public static let oldLinesKey = "amika.speaksFirst.lines"

    private let lock = NSLock()
    private let defaults: SpeaksFirstDefaults
    private let notifier: SpeaksFirstNotifier

    public init(defaults: SpeaksFirstDefaults, notifier: SpeaksFirstNotifier) {
        (self.defaults, self.notifier) = (defaults, notifier)
    }

    public var ledger: SpeaksFirstLedger { lock.withLock { readLocked() } }

    private func readLocked() -> SpeaksFirstLedger {
        defaults.data(forKey: Self.ledgerKey).flatMap { try? JSONDecoder().decode(SpeaksFirstLedger.self, from: $0) } ?? SpeaksFirstLedger()
    }

    @discardableResult
    public func update<T>(_ change: (inout SpeaksFirstLedger) -> T) -> T {
        lock.withLock {
            var ledger = readLocked()
            let out = change(&ledger)
            if let data = try? JSONEncoder().encode(ledger) { defaults.set(data, forKey: Self.ledgerKey) }
            return out
        }
    }

    /// A turn of the person's ended. A flag cancels every pending line of hers at once.
    public func turnEnded(_ reading: SpeaksFirstReading, at date: Date, counted: Bool = true) {
        update { $0.turnEnded(reading, at: date, counted: counted) }
        if reading == .flagged {
            cancelPending(now: date)
        } else {
            notifier.removePending(update { $0.cancelCheckIn(at: date) })  // they talked to her: no check-in
        }
    }

    /// Every pending line goes: its request and its words (it never existed). `keepingCheckIn`: the plan's cancel
    /// during a care hold keeps the episode's check-in.
    public func cancelPending(now: Date, keepingCheckIn: Bool = false) {
        let ids = update { $0.cancelPending(at: now, keepingCheckIn: keepingCheckIn) }
        notifier.removePending(ids)
    }

    public func book(_ booking: SpeaksFirstBooking, now: Date) { update { $0.book(booking, now: now) } }

    /// A Forget of the thread `key` (memory-see's Forget calls this with the thread's key): the pending request, the
    /// delivered notification still on screen, and her words in the ledger. A line already filed is in her memory as a
    /// note turn: the Forget of her memory takes that.
    public func forget(threadKey key: String) {
        let ids = update { $0.forget(threadKey: key) }
        notifier.removePending(ids)
        notifier.removeDelivered(ids)
        defaults.removeObject(forKey: Self.oldLinesKey)
    }

    /// Delete All (the app also removes every notification and sweeps every key; this is the same, said here).
    public func forgetAll(identifiers: [String] = []) {
        let ids = lock.withLock { () -> [String] in
            let ids = readLocked().bookings.map(\.identifier)
            defaults.removeObject(forKey: Self.ledgerKey)
            defaults.removeObject(forKey: Self.oldLinesKey)
            return ids
        }
        notifier.removePending(ids + identifiers)
        notifier.removeDelivered(ids + identifiers)
    }

    /// The lines that have rung by `now` go into her history and memory, at their ring time, oldest first; a follow-up's
    /// thread is marked asked in her memory and the ledger. Run on her turn chain (BrainPhoneTurn.hisTurnBegins, or
    /// `fileRung(turn:)`). Returns what was filed, for Chat.
    @discardableResult
    public func fileRung(now: Date, into session: BrainSession) -> [SpeaksFirstBooking] {
        let rung = ledger.rung(at: now)
        let store = (session.memory as? MemoryStoreBrainMemory)?.store
        for booking in rung {
            let raw = booking.raw.isEmpty ? BrainReply.tagged([BrainSegment(booking.text, BrainRules.defaultEmotion)]) : booking.raw
            session.file(BrainKeptTurn(turnId: booking.identifier, text: SpeaksFirstNotes.note(booking.kind), reply: booking.text,
                                       raw: raw, kind: "note"), at: booking.fireDate.timeIntervalSince1970)
            if let key = booking.threadKey { try? store?.markAsked(key: key, at: booking.fireDate.timeIntervalSince1970) }
            update { $0.filed(booking.identifier) }
        }
        return rung
    }

    /// `fileRung` on her turn chain, after whatever runs there now (the app: on coming to the front, on a Reply).
    nonisolated(nonsending)
    public func fileRung(now: Date, turn: BrainPhoneTurn) async -> [SpeaksFirstBooking] {
        let box = UncheckedBox(turn)
        let out = FiledBox()
        // As his turns: a Delete All that comes while this waits or runs forgets what it filed (MemoryRules.turnEpoch).
        let asked = MemoryRules.turnEpoch ?? MemoryRules.forgets
        await turn.chain.then { [self] in
            await MemoryRules.forgettingAgainIfEmptied(since: asked) { () async -> Void in
                guard !box.value.memoryClosed else { return }
                out.set(self.fileRung(now: now, into: box.value.session))
            }
        }.value
        return out.value
    }
}

private final class FiledBox: @unchecked Sendable {
    private let lock = NSLock()
    private var filed: [SpeaksFirstBooking] = []
    var value: [SpeaksFirstBooking] { lock.withLock { filed } }
    func set(_ f: [SpeaksFirstBooking]) { lock.withLock { filed = f } }
}

// MARK: - Morning with no Mac (brief item 4)

/// The morning built on the device from what is there, shown at once (no skeleton while a Mac is asked): her line for
/// today when one rang, else the fixed line with the time; last night's sleep only with Health Context on; the next
/// event from the calendar the app may read. A Bridge's answer, when one comes, replaces it.
public enum MorningLocal {
    public static func text(now: Date, calendar: Calendar, clock: HourClock, settings: AmikaSettings, herLine: String?,
                            sleepMinutes: Int?, events: [CalendarEvent]) -> String {
        var parts = [herLine.flatMap { $0.isEmpty ? nil : $0 } ?? MomentText.briefFallback(at: now, calendar: calendar, clock: clock, settings: settings)]
        if settings.healthContext, let sleepMinutes, sleepMinutes > 0 {
            parts.append("You slept \(BrainMoments.sleepText(sleepMinutes)).")
        }
        if settings.calendarContext, let next = CalendarContext.next(events, now: now, limit: 1).first {
            parts.append(NextEventText.line(next, now: now, calendar: calendar, clock: clock) + ".")
        }
        return parts.joined(separator: " ")
    }
}

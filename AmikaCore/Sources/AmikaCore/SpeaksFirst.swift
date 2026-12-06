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
}

/// One booked line as the ledger keeps it. `hers` false: the fixed morning line with the time (her line failed the
/// gate or none was written); it is not counted as hers.
public struct SpeaksFirstBooking: Codable, Sendable, Equatable {
    public var identifier: String
    public var kind: SpeaksFirstKind
    public var fireDate: Date
    public var hers: Bool
    /// The memory thread a follow-up asks about (its key); nil for a morning line.
    public var threadKey: String?

    public init(identifier: String, kind: SpeaksFirstKind, fireDate: Date, hers: Bool, threadKey: String? = nil) {
        (self.identifier, self.kind, self.fireDate, self.hers, self.threadKey) = (identifier, kind, fireDate, hers, threadKey)
    }
}

/// What the plan counts with, kept by the app (UserDefaults) between launches. Delete All clears it.
public struct SpeaksFirstLedger: Codable, Sendable, Equatable {
    /// Every line booked, delivered or still pending (pending ones that were cancelled are removed).
    public var bookings: [SpeaksFirstBooking] = []
    /// Thread keys a follow-up was booked for, ever (a cancelled one stays: asked once, never repeated).
    public var askedThreads: [String] = []
    /// The newest turn the crisis screen flagged, and the newest turn it did not.
    public var lastFlaggedAt: Date?
    public var lastUnflaggedAt: Date?

    public init() {}

    /// How many of her own words are booked for the calendar day of `date` (the fixed line is not hers).
    public func hersOn(_ date: Date, calendar: Calendar) -> Int {
        let day = HourlyMute.dayKey(date, calendar: calendar)
        return bookings.filter { $0.hers && HourlyMute.dayKey($0.fireDate, calendar: calendar) == day }.count
    }

    /// A turn of the person's ended: flagged by the crisis screen or not.
    public mutating func turnEnded(flagged: Bool, at date: Date) {
        if flagged { lastFlaggedAt = max(lastFlaggedAt ?? date, date) } else { lastUnflaggedAt = max(lastUnflaggedAt ?? date, date) }
    }

    /// After a flagged turn and until an unflagged one: the care hold.
    public var careHold: Bool {
        guard let flagged = lastFlaggedAt else { return false }
        guard let unflagged = lastUnflaggedAt else { return true }
        return unflagged <= flagged
    }

    /// Booked and not yet due at `now`: what a cancel removes.
    public func pending(at now: Date) -> [SpeaksFirstBooking] { bookings.filter { $0.fireDate > now } }

    /// Drops what is pending at `now` (it was cancelled) and old entries (older than 8 days).
    public mutating func cancelPending(at now: Date) {
        bookings.removeAll { $0.fireDate > now }
    }

    public mutating func book(_ booking: SpeaksFirstBooking, now: Date) {
        bookings.removeAll { $0.identifier == booking.identifier || $0.fireDate < now.addingTimeInterval(-8 * 86400) }
        bookings.append(booking)
        if let key = booking.threadKey, !askedThreads.contains(key) { askedThreads = Array((askedThreads + [key]).suffix(200)) }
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

/// What she may say first after a crisis-flagged turn, before the person's next unflagged turn. Until crisis-reach
/// answers (docs/briefs/speaks-first.md, rule 3), `nothing`.
public enum SpeaksFirstAfterFlag: Sendable, Equatable {
    case nothing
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
        + "quiet hours, and none after a hard moment until you talk to her again. They are written while Amika is open."
    /// The notification category: Reply (text input, opens a turn with her) and Open.
    public static let categoryIdentifier = "amika.first"
    public static let threadIdentifier = "amika-first"

    public static func identifier(_ kind: SpeaksFirstKind, on date: Date, calendar: Calendar) -> String {
        identifierPrefix + kind.rawValue + "-" + HourlyMute.dayKey(date, calendar: calendar)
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
        if followUpsOn, let thread, !ledger.askedThreads.contains(thread.key) {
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

    public static func note(_ kind: SpeaksFirstKind) -> String { kind == .morning ? morning : followUp }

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

    /// The gate. `thread`: what a follow-up asks about (her memory's thread); `known`: the names she was given
    /// (BrainRecallCare.knownNames of her persona and the thread).
    public static func check(_ line: String, kind: SpeaksFirstKind, thread: SpeaksFirstThread?, known: Set<String>) -> Verdict {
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
        switch kind {
        case .morning:
            if found(memory, text) { return .drop("memory in a morning line") }
        case .followUp:
            guard let thread else { return .drop("no thread") }
            guard text.contains("?") else { return .drop("no question") }
            // It names the thing he told her: one of its content words (stemmed) is in her line.
            let his = BrainWords.stems(thread.text).subtracting(MemoryRules.saidWords).subtracting(plainWords)
            if BrainWords.stems(text).isDisjoint(with: his) { return .drop("not his thing") }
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
    /// nil: nothing to book (a follow-up that failed the gate is dropped, not replaced).
    public var text: String?
    public var hers: Bool
    /// Why her line was dropped ("" when it passed), for the log: never her words or his.
    public var dropped: String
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

    /// Her proactive turn for `slot` on her session, queued behind any Talk (her turn chain), then the gate. A line
    /// that fails is dropped from her history and memory (she never said it); a morning falls back to the fixed line.
    /// A follow-up's thread is marked asked by her memory when the turn runs (asked once, even if it is dropped).
    nonisolated(nonsending)
    public static func write(_ slot: SpeaksFirstSlot, turn: BrainPhoneTurn, now: Date, calendar: Calendar,
                             clock: HourClock) async -> SpeaksFirstWritten {
        let box = UncheckedBox(turn)
        let out = WrittenBox()
        let asked = MemoryRules.turnEpoch ?? MemoryRules.forgets
        await turn.chain.then {
            await MemoryRules.forgettingAgainIfEmptied(since: asked) { () async -> Void in
                guard !box.value.memoryClosed else { return }
                let session = box.value.session
                let id = "first-" + UUID().uuidString
                let result = await session.turn(SpeaksFirstNotes.note(slot.kind),
                                                context: SpeaksFirstNotes.contextLine(writtenAt: now, for: slot.fireDate, calendar: calendar),
                                                proactive: true, turnId: id)
                let line = result.segments.map(\.text).joined(separator: " ")
                let known = Set(session.persona.texts()).union(session.persona.userName.isEmpty ? [] : [session.persona.userName])
                let verdict = SpeaksFirstGate.check(line, kind: slot.kind, thread: slot.thread, known: known)
                switch verdict {
                case .pass(let text):
                    out.set(SpeaksFirstWritten(slot: slot, text: text, hers: true, dropped: "", said: result.segments,
                                               prompt: result.messages))
                case .drop(let why):
                    session.heard(id, words: 0)  // never said: out of her history and memory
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

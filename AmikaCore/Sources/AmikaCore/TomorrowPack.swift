import Foundation

// her-morning step 1 (docs/briefs/her-morning.md; memory sweep row 13): tomorrow's pack. The nightly pass reads what the
// coming day needs and keeps it as one ready row with the time it was made: the day's events, reminders and routines,
// the weather, whose birthday it is, the one follow-up that is due, and what they told her about that day or about
// someone in its events. Her morning line and the day's first turn read the row; a missing or stale one is built live.
// No model call. Nothing from a flagged turn goes in, none is made in a care episode, and any flag, Forget or import
// deletes it (PhoneTomorrow). It is a copy, never the truth: export leaves it out, and Delete All removes it.

/// A routine as the coming day needs it. The routine store is the routines worker's (docs/briefs/her-morning.md): it
/// fills this through `DayRoutineSource`; until it does, no routine is read.
public struct DayRoutine: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    /// When it starts that day; nil when it has no time.
    public var at: Date?
    /// The turns it came from: one of them flagged and it stays out.
    public var turns: [String]

    public init(id: String, name: String, at: Date? = nil, turns: [String] = []) {
        (self.id, self.name, self.at, self.turns) = (id, name, at, turns)
    }
}

/// The routines that run on a day. Only ones the person has confirmed (never one learned silently).
public protocol DayRoutineSource: Sendable {
    func routines(on day: Date, calendar: Calendar) -> [DayRoutine]
}

/// One thing from her memory or her dates, with where it came from.
public struct TomorrowNote: Codable, Sendable, Equatable {
    /// Her memory's key, or the date's.
    public var key: String
    public var text: String
    /// It is about that very day (SpeaksFirstOpening.opensWith); nil: not known to be.
    public var dated: Bool?
    public init(key: String, text: String, dated: Bool? = nil) { (self.key, self.text, self.dated) = (key, text, dated) }
}

public struct TomorrowPack: Codable, Sendable, Equatable {
    /// The local day it is for ("2026-12-04"), in `zone`.
    public var day: String
    public var zone: String
    public var madeAt: Date
    /// nil: off, or not read.
    public var events: [CalendarEvent]?
    public var reminders: [HandsBooking]?
    public var weather: MorningWeather?
    public var weatherAt: Date?
    public var routines: [DayRoutine]?
    public var birthdays: [TomorrowNote] = []
    public var followUp: TomorrowNote?
    public var facts: [TomorrowNote] = []
    /// What is sore for them, as her memory had it when the pack was made; nil in a pack from an earlier build: unread.
    public var care: CareSubjects? = CareSubjects.none

    public init(day: String, zone: String, madeAt: Date) { (self.day, self.zone, self.madeAt) = (day, zone, madeAt) }

    /// Too old for the day's first turn (their plans may have moved since).
    public static let firstTurnAge: TimeInterval = 12 * 3600
    /// The day's first turn waits this long at most for a pack read live; without one she answers all the same.
    public static let firstTurnWait: TimeInterval = 0.3

    /// Whether it may be read at `now` for `day`: that day, the same time zone, no older than `maxAge`, not from a clock
    /// since set back, and nothing said to her since it was made (`talkedAt`: their last turn before this one).
    public func ready(for day: Date, now: Date, calendar: Calendar, maxAge: TimeInterval, talkedAt: Date?) -> Bool {
        guard self.day == Tomorrow.key(day, calendar), zone == calendar.timeZone.identifier else { return false }
        let age = now.timeIntervalSince(madeAt)
        guard age >= 0, age <= maxAge else { return false }
        return talkedAt.map { $0 <= madeAt } ?? true
    }

    /// What her morning line may add, only from what is on now (a switch turned off since the pack was made counts).
    /// `booked`: whether a reminder is still theirs (one cancelled since is not said).
    public func morning(calendarOn: Bool, remindersOn: Bool, weatherOn: Bool, booked: (HandsBooking) -> Bool) -> MorningDayFacts {
        MorningDayFacts(events: calendarOn ? events : nil, reminders: remindersOn ? reminders?.filter(booked) : nil,
                        weather: weatherOn ? weather : nil, routines: routines, care: care ?? .unreadable)
    }
}

/// What a pack is made from besides her memory, read by the app from what is on.
public struct TomorrowSources: Sendable {
    public var events: [CalendarEvent]?
    public var reminders: [HandsBooking]?
    public var weather: MorningWeather?
    public var routines: [DayRoutine]?
    public var dates: [DateToRemember]
    /// Turns the crisis screen flagged, as the app knows them (her memory's own are added).
    public var flaggedTurns: Set<String>
    /// With no memory to read: `.unreadable` when there is one that did not open.
    public var careWithoutMemory: CareSubjects = .none

    public init(events: [CalendarEvent]? = nil, reminders: [HandsBooking]? = nil, weather: MorningWeather? = nil,
                routines: [DayRoutine]? = nil, dates: [DateToRemember] = [], flaggedTurns: Set<String> = []) {
        (self.events, self.reminders, self.weather, self.routines) = (events, reminders, weather, routines)
        (self.dates, self.flaggedTurns) = (dates, flaggedTurns)
    }
}

public enum Tomorrow {
    /// A pass before this hour gets the day that is starting ready; after it, the next day.
    public static let turnsAt = 12
    /// The weather read earlier for the same day is kept this long when none could be read now.
    public static let weatherKept: TimeInterval = 12 * 3600
    static let maxFacts = 3

    static func key(_ day: Date, _ calendar: Calendar) -> String { HourlyMute.dayKey(day, calendar: calendar) }

    /// The start of the day a pass at `now` gets ready.
    public static func day(for now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        guard calendar.component(.hour, from: now) >= turnsAt else { return today }
        return calendar.date(byAdding: .day, value: 1, to: today) ?? today
    }

    /// The pack for `day`, or nil in a care episode. `earlier`: the pack before it (its weather is kept when none was
    /// read now).
    public static func build(_ sources: TomorrowSources, store: MemoryStore?, day: Date, now: Date, calendar: Calendar,
                             careEpisode: Bool, earlier: TomorrowPack? = nil) -> TomorrowPack? {
        guard !careEpisode else { return nil }
        // Her flagged turns unread: her memory gives nothing to this pack, rather than something from one of them.
        let marked = store.flatMap { try? $0.flaggedTurns() }
        let flagged = sources.flaggedTurns.union(marked ?? [])
        var pack = TomorrowPack(day: key(day, calendar), zone: calendar.timeZone.identifier, madeAt: now)
        let care = store.map { marked == nil ? .unreadable : CareSubjects.read($0) } ?? sources.careWithoutMemory
        pack.care = care
        let end = calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
        pack.events = sources.events?.filter { $0.start < end && $0.ends > day }.sorted { $0.start < $1.start }
        pack.reminders = sources.reminders?.filter { b in
            b.kind == .reminder && b.fireAt >= day.timeIntervalSince1970 && b.fireAt < end.timeIntervalSince1970
                && !flagged.contains { b.isTurn($0) }
        }.sorted { $0.fireAt < $1.fireAt }
        pack.routines = sources.routines?.filter { flagged.isDisjoint(with: $0.turns) }
        if let weather = sources.weather {
            (pack.weather, pack.weatherAt) = (weather, now)
        } else if let earlier, earlier.day == pack.day, earlier.zone == pack.zone, let at = earlier.weatherAt,
                  at <= now, now.timeIntervalSince(at) <= weatherKept {
            (pack.weather, pack.weatherAt) = (earlier.weather, at)
        }
        let month = calendar.component(.month, from: day), dayOfMonth = calendar.component(.day, from: day)
        let year = calendar.component(.year, from: day)
        pack.birthdays = sources.dates.filter { $0.month == month && $0.day == dayOfMonth && !($0.turnId.map(flagged.contains) ?? false) && !$0.sore(care) }
            .compactMap { d in Birthdays.todayLine(d, year: year).map { TomorrowNote(key: d.key, text: $0) } }
        if let store, marked != nil { remember(store, into: &pack, now: now, calendar: calendar, flagged: flagged) }
        return pack
    }

    /// From her memory: the one follow-up due that day, what they told her about the day, and one line about someone
    /// named in its events. Never what she only worked out ("learned"): her guess at how they feel about someone is not
    /// theirs to be met with in the morning. Nothing when they were low, or a turn was flagged, in the last day (memory's own rule).
    private static func remember(_ store: MemoryStore, into pack: inout TomorrowPack, now: Date, calendar: Calendar, flagged: Set<String>) {
        guard let turns = try? store.recentTurns(200) else { return }
        let since = now.timeIntervalSince1970 - 86_400
        guard !turns.contains(where: { $0.at >= since && (flagged.contains($0.turnId) || MemoryRules.distress.test($0.userText)) })
        else { return }
        func clean(_ key: String) -> Bool {  // hers to guess, or where it came from unread: left out
            guard let from = try? store.sourceTurns(ofKey: key), let why = try? store.why(key: key) else { return false }
            return why.kind != "learned" && flagged.isDisjoint(with: from) && !(why.turnId.map(flagged.contains) ?? false)
        }
        if let today = MemoryDay.fromISO(pack.day), let due = try? store.dueThread(today: today), clean(due.key) {
            pack.followUp = TomorrowNote(key: due.key, text: due.text)
        }
        let heard = SpeaksFirstWriter.heard(store), notes = SpeaksFirstWriter.notes(store)
        var found = SpeaksFirstWriter.sources(store, ringDay: pack.day).dated.filter { s in
            s.eventOn == pack.day && clean(s.key)
                && !SpeaksFirstOpening.calledOff(s, heard: heard, notes: notes, calendar: calendar)
                && !SpeaksFirstOpening.told(s, heard: heard, notes: notes, calendar: calendar)
        }.map { TomorrowNote(key: $0.key, text: $0.text, dated: true) }
        let titles = (pack.events ?? []).map { Set($0.title.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)) }
        let facts = (try? store.facts()) ?? []
        for name in Set(facts.compactMap(\.person)).sorted() where titles.contains(where: { $0.contains(name.lowercased()) }) {
            let about = facts.filter { $0.person == name && ($0.eventOn ?? "").isEmpty && clean($0.key) }.max { $0.at < $1.at }
            if let about, !found.contains(where: { $0.key == about.key }) { found.append(TomorrowNote(key: about.key, text: about.text)) }
        }
        pack.facts = Array(found.prefix(maxFacts))
    }

    // MARK: - the day's first turn

    /// The hour a new day's talk begins (a talk that runs past midnight is still yesterday's).
    public static let dayStarts = 4

    /// The part her prompt gets on the day's first turn, or [] when the day holds nothing. Short: what is still ahead, at
    /// most two events and two reminders. Outside words are marked UNTRUSTED as the calendar's are (BrainCalendar), and
    /// words that read as orders are left out.
    /// Only what she may open a day with: everyday plans from the calendar (OutsideWords.plan), their own reminders and
    /// routines unless sore, birthdays, and a fact that is an everyday plan for the day or one they look forward to
    /// (PlainPlan.opens). Any other, the follow-up too, only when their words this turn raise it.
    /// [] too when `words` (theirs, this turn) read as low: she answers them, not the calendar.
    public static func contextParts(_ pack: TomorrowPack, words: String, now: Date, calendar: Calendar, calendarOn: Bool, remindersOn: Bool,
                                    booked: (HandsBooking) -> Bool) -> [String] {
        guard !MemoryRules.distress.test(words) else { return [] }
        let care = pack.care ?? .unreadable
        func raised(_ text: String) -> Bool { SpeaksFirstOpening.raised(text, by: words) }
        func opens(_ text: String) -> Bool { OutsideWords.sayable(text, care: care) || raised(text) }
        func opens(_ note: TomorrowNote) -> Bool { SpeaksFirstOpening.opensWith(note.text, dated: note.dated ?? false, care: care) || raised(note.text) }
        func plain(_ text: String, _ limit: Int = 90) -> String? {
            guard !BrainSanitize.looksLikeOrders(text) else { return nil }
            let said = BrainSanitize.cleanUntrusted(text, limit: limit)
            return said.isEmpty ? nil : said
        }
        func clock(_ date: Date) -> String {
            Habits.time(calendar.component(.hour, from: date), calendar.component(.minute, from: date))
        }
        var said: [String] = []
        if calendarOn {
            said += (pack.events ?? []).filter { $0.ends > now }.compactMap { e in
                let named = OutsideWords.plan(e.title, care: care)?.trimmingCharacters(in: ["\""])
                    ?? (raised(e.title) ? BrainSanitize.cleanUntrusted(e.title, limit: 80) : nil)
                return named.map { BrainSanitize.untrusted(e.isAllDay ? "all day" : "at \(clock(e.start))", $0, limit: 80,
                                                           withheld: BrainRules.sanitizeEventWithheld) }
            }.prefix(2)
        }
        if remindersOn {
            said += (pack.reminders ?? []).filter { $0.fireAt > now.timeIntervalSince1970 && booked($0) && opens($0.text) }.prefix(2).compactMap { r in
                plain(r.text).map { BrainSanitize.untrusted("reminder at \(clock(Date(timeIntervalSince1970: r.fireAt)))", $0, limit: 90) }
            }
        }
        said += (pack.routines ?? []).filter { ($0.at ?? .distantFuture) > now && opens($0.name) }.compactMap { r in
            plain(r.name, 40).map { BrainSanitize.untrusted(r.at.map { "routine at \(clock($0))" } ?? "routine", $0, limit: 40) }
        }.prefix(1)
        said += pack.birthdays.filter { opens($0.text) }.compactMap { plain($0.text) }.prefix(2)
        said += pack.facts.filter(opens).compactMap { plain($0.text) }.prefix(2)
        if let ask = pack.followUp.flatMap({ opens($0) ? plain($0.text) : nil }) { said.append("not asked about yet: \(ask)") }
        guard !said.isEmpty else { return [] }
        return ["what today holds (bring up one at most, only if it fits): " + said.joined(separator: ", ")]
    }
}

/// When they last talked to her, to know the day's first turn and whether a pack is older than their words. Turn ids and
/// times only.
public struct TomorrowTalks: Codable, Sendable, Equatable {
    public private(set) var turn: String?
    public private(set) var at: Date?
    /// The turn before `turn`.
    public private(set) var before: Date?

    public init() {}

    /// A turn of theirs (told more than once for one turn: only the first counts).
    public mutating func talked(_ id: String, at date: Date) {
        guard id != turn else { return }
        (before, turn, at) = (at, id, date)
    }

    /// Their last turn other than `id`.
    public func last(except id: String?) -> Date? { id != nil && id == turn ? before : at }

    /// Whether turn `id` at `now` is the first since the day began (`Tomorrow.dayStarts`).
    public func first(_ id: String, now: Date, calendar: Calendar) -> Bool {
        guard calendar.component(.hour, from: now) >= Tomorrow.dayStarts,
              let start = calendar.date(bySettingHour: Tomorrow.dayStarts, minute: 0, second: 0, of: now) else { return false }
        return last(except: id).map { $0 < start } ?? true
    }
}

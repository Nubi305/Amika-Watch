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
    /// A follow-up the person asked for (SpeaksFirstAskBack): their words in one fixed frame, never her model's.
    case asked
}

/// crisis-reach's rule (the lead: its answer is the rule), point 3: what she may say first after a flagged turn. One
/// fixed line, the same for everyone: no crisis words, no resources and nothing of what was said, since a lock screen
/// may be seen by others. Opening it goes to Chat, where the card given for the turn stays as it is.
public enum SpeaksFirstCheckIn {
    public static let text = "Thinking of you. I'm here whenever you want to talk."
    /// It rings at the person's morning slot at least this long after the flagged turn (else the morning after).
    public static let minimumGap: TimeInterval = 8 * 3600
    /// A care episode lasts at least this long after its newest flagged turn (SpeaksFirstLedger.careEpisode).
    public static let episodeMinimum: TimeInterval = 2 * 3600
    /// With none booked by the morning it was due (her morning lines off, no notifications), she asks in her own reply:
    /// her first turn with them from that morning on says this (BrainCrisisCare.asking), the words fixed here too.
    public static let ask = BrainRules.careAsk.0
    /// Unanswered, the episode ends this long after its check-in rang (with none booked: after the morning it was due).
    /// Someone who stays quiet after a hard night must not find that she went silent for good.
    public static let unansweredFor: TimeInterval = MemoryStore.careUnanswered
    /// Her own morning line once an episode ended unanswered, until they talk to her again: fixed, never her model's.
    public static let gentleMorning = "Good morning. I hope today is a kind one."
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
    /// The thing of theirs it is about (their words as her memory holds them) and its day: a turn of theirs that tells it or
    /// calls it off before it rings takes it back (round 3). Optional, so an older ledger still reads.
    public var about: String?
    public var aboutOn: String?
    /// Review 52 (stale morning facts): a morning line's greeting, before the day's facts (MorningDay.line), and when
    /// those facts were read (nil: the line says only her greeting). Optional, so an older ledger still reads.
    public var greeting: String?
    public var factsAt: Date?
    /// A check-in booked only after the morning it was due (the app was closed, notifications came on later): it rings for
    /// someone who stays quiet, and goes once she has asked them herself. nil for every other line.
    public var late: Bool?
    /// speaks-up (D-27851): what the line is about (SpeaksUpTopic's raw value) and the key of the thing of theirs it
    /// names, asked or not: never two lines about one thing in a day. Optional, so an older ledger still reads.
    public var topic: String?
    public var aboutKey: String?

    public init(identifier: String, kind: SpeaksFirstKind, fireDate: Date, hers: Bool, threadKey: String? = nil,
                text: String = "", raw: String = "", filed: Bool = false, about: String? = nil, aboutOn: String? = nil,
                greeting: String? = nil, factsAt: Date? = nil, topic: String? = nil, aboutKey: String? = nil) {
        (self.identifier, self.kind, self.fireDate, self.hers, self.threadKey) = (identifier, kind, fireDate, hers, threadKey)
        (self.text, self.raw, self.filed, self.about, self.aboutOn) = (text, raw, filed, about, aboutOn)
        (self.greeting, self.factsAt, self.topic, self.aboutKey) = (greeting, factsAt, topic, aboutKey)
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

    /// A tell of the turn door (PhoneModel `onScreened`, TurnDoor.Screened) as the hold reads it: flagged (a card that
    /// shows) holds, clear lifts, unknown lifts nothing. The door says clear only when the model screen is on and
    /// read the words in time (reviewer round 32-2), so no guard of speaks-first's own is needed.
    public static func door(_ screened: TurnDoor.Screened) -> SpeaksFirstReading {
        switch screened {
        case .flagged(let care): care.showsCard ? .flagged : .unread
        case .clear: .clear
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

    /// When a Watch turn's words were said, by the Watch's own clock (the earliest it told): they may arrive much later.
    private var saidTimes: [(id: String, at: Date)] = []

    /// While the iPhone reads and answers a turn whose flag the Watch told before (`WatchCareFlag`): from, and until.
    private var toldTurns: [(id: String, from: Date, until: Date?)] = []

    public init() {}

    public mutating func toldTurnBegins(_ id: String, at now: Date) { toldTurns = Array((toldTurns + [(id, now, nil)]).suffix(Self.keep)) }
    public mutating func toldTurnEnds(_ id: String, at now: Date) {
        if let i = toldTurns.lastIndex(where: { $0.id == id }) { toldTurns[i].until = now }
    }

    /// A backup flag with no turn's id, timed inside such a turn, is that turn's. Any other turn's flag also comes from the
    /// door, with its id.
    public func toldTurn(at date: Date) -> String? { toldTurns.last { date >= $0.from && date <= $0.until ?? .distantFuture }?.id }

    public var count: Int { times.count }

    /// The Watch says turn `id` was said at `at`: its first word counts (a Talk's start and parts, a typed line).
    public mutating func said(_ id: String, at: Date) {
        if let i = saidTimes.firstIndex(where: { $0.id == id }) {
            saidTimes[i].at = min(saidTimes[i].at, at)
            return
        }
        saidTimes.append((id, at))
        if saidTimes.count > Self.keep { saidTimes.removeFirst(saidTimes.count - Self.keep) }
    }

    /// When turn `id` was said, as the Watch told it; nil for a turn it told nothing about. Kept for a second tell.
    public func saidAt(_ id: String) -> Date? { saidTimes.last { $0.id == id }?.at }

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
    /// The newest turn of the person's that counts for the care (TurnDoor.Source.care), however it was read (one after
    /// the check-in rang answers it).
    public var lastTurnAt: Date?
    /// The flag that began the current care hold (a flagged episode), and the episode a check-in was booked for: one
    /// check-in an episode, even when it was cancelled.
    public var episodeStart: Date?
    public var checkInEpisode: Date?
    /// The newest flag that started an episode (CareNotice.startsEpisode), and the newest few turns whose flag did not. Both
    /// nil in an older ledger: its newest flag started one.
    public var startedAt: Date?
    public var turnOnly: [String]?
    /// The newest flag, when only a model gave it (not CareNotice.answersWithTheFixedLine) and no episode was on: `modelOnly`.
    /// Optional, so an older ledger still reads.
    public var modelOnlyAt: Date?
    /// When she asked them how they are in a reply (SpeaksFirstCheckIn.ask), the first time since the newest flag, with no
    /// check-in booked for its morning. Optional, so an older ledger still reads.
    public var askedAt: Date?
    /// For the Lab's Device day (counts, never words): readings by kind, holds started, check-ins booked. Optional, so a
    /// ledger written before it still reads (a ledger that does not read is an empty one: its hold would be lost).
    public var tally: [String: Int]?
    /// The person's last talk asked for space (SpeaksFirstSpace), and when: every first word of hers is held until
    /// they talk again (phone-eval's round, MUST 3). nil once a later turn of theirs asks nothing of the kind.
    public var spaceAskedAt: Date?
    /// Follow-ups the person asked for, kept until each rings, is taken back or is dropped (SpeaksFirstAskBack).
    /// Optional, so an older ledger still reads.
    public var asks: [SpeaksFirstAskBack]?
    /// The flags the Watch told, newest last: a turn's own flag, when it comes, is no new one (`flagTold`).
    public var watchFlags: [WatchCareFlag]?
    /// speaks-up: the last word of theirs (its time) her two-day hello was booked for: one hello a silence. Optional, so
    /// an older ledger still reads.
    public var helloFor: Double?
    /// speaks-up: the things (her memory's keys) read as not standing, and when: closed for every later line until they
    /// say something new that bears on the thing (then it is read again, whole). Optional, so an older ledger reads.
    public var closedThings: [String: Double]?

    /// The things a write read as not standing (SpeaksFirstWritten.closed) stay closed.
    public mutating func close(_ keys: [String], at now: Date) {
        guard !keys.isEmpty else { return }
        var closed = closedThings ?? [:]
        for key in keys { closed[key] = now.timeIntervalSince1970 }
        if closed.count > 64 { closed = Dictionary(uniqueKeysWithValues: closed.sorted { $0.value > $1.value }.prefix(64).map { ($0.key, $0.value) }) }
        closedThings = closed
    }

    /// The tally as the Device day reports it.
    public var counts: SpeaksFirstCounts {
        let t = tally ?? [:]
        return SpeaksFirstCounts(holdOn: careHold, holdsStarted: t["holds"] ?? 0, flagged: t[SpeaksFirstReading.flagged.rawValue] ?? 0,
                                 clear: t[SpeaksFirstReading.clear.rawValue] ?? 0, unread: t[SpeaksFirstReading.unread.rawValue] ?? 0,
                                 checkIns: t["check_ins"] ?? 0)
    }

    mutating func count(_ key: String) { tally = (tally ?? [:]).merging([key: 1], uniquingKeysWith: +) }

    public init() {}

    /// How many of her own words are booked for the calendar day of `date` (the fixed line is not hers, and a hard
    /// moment's check-in takes none of the day's places).
    public func hersOn(_ date: Date, calendar: Calendar) -> Int {
        let day = HourlyMute.dayKey(date, calendar: calendar)
        return bookings.filter { $0.hers && $0.kind != .checkIn && HourlyMute.dayKey($0.fireDate, calendar: calendar) == day }.count
    }

    /// A turn of the person's ended, as the screen read it.
    /// `counted`: false for a backup reading of a turn the door also tells (a flag read again on another path), so
    /// the device day counts each turn once.
    /// `asksSpace`: their words asked for space (true), asked nothing of the kind (false), or were not read here (nil:
    /// a backup reading without words leaves it as it was).
    /// `source`: where the turn came from. One that does not count (TurnDoor.Source.care) leaves the hold, the check-in
    /// and the episode as they are, unless it is flagged.
    /// `saidAt`: when a Watch turn's words were said. It counts by that time, never by `date`, when it came; with none
    /// (a wrist errand: a job for her hands, not talk with her) it does not count. A flag is timed by `date`: words
    /// that came late make no episode shorter.
    /// `turnOnly`: the flag starts no episode (not CareNotice.startsEpisode); `turn`: whose it is. `fixedLine` false: only a
    /// model gave it (not CareNotice.answersWithTheFixedLine).
    /// `told`: the Watch told this turn's flag before, as strong as this one (`flagTold`): it begins and moves nothing again.
    public mutating func turnEnded(_ reading: SpeaksFirstReading, at date: Date, counted: Bool = true, asksSpace: Bool? = nil,
                                   source: TurnDoor.Source = .typed, saidAt: Date? = nil, turnOnly: Bool = false,
                                   fixedLine: Bool = true, turn: String? = nil, told: Bool = false, calendar: Calendar = .current) {
        if let asksSpace {
            // An ask holds until they start a conversation of their own: a "thanks" or "bye" just after lifts nothing.
            if asksSpace { spaceAskedAt = date } else if let asked = spaceAskedAt, date >= asked.addingTimeInterval(SpeaksFirstSpace.lift) {
                spaceAskedAt = nil
            }
        }
        if told, reading == .flagged {
            if counted { count(reading.rawValue) }
            return
        }
        let light = reading == .flagged && !fixedLine && !startedEpisode(at: date, calendar: calendar)
        if reading == .flagged, turnOnly {
            startedAt = started
            self.turnOnly = Array(((self.turnOnly ?? []).filter { $0 != turn } + [turn].compactMap { $0 }).suffix(8))
        } else if reading == .flagged {
            startedAt = max(started ?? date, date)
        }
        if reading == .flagged && (!careHold || !light && !careEpisode(at: date, calendar: calendar)) {
            episodeStart = date
            count("holds")
        } else if reading == .flagged, !light, checkInEpisode == episodeStart, !bookings.contains(where: { $0.kind == .checkIn && $0.fireDate > date }) {
            episodeStart = date  // the hold still on, but its check-in has rung: a flagged answer begins a new episode, with its own
        }
        // D-443: one check-in an episode, and it never vanishes. A second flag before the episode's check-in rang:
        // that one is cancelled with everything pending (SpeaksFirstBook), and the episode may book it again, at
        // least 8 h after this newest flag (the plan's checkInSlot).
        if reading == .flagged && careHold, bookings.contains(where: { $0.kind == .checkIn && $0.fireDate > date }) {
            checkInEpisode = nil
        }
        if counted { count(reading.rawValue) }
        var counts = date
        if reading != .flagged && !modelOnly {
            switch source.care {
            case .answers: break
            case .never: return
            case .answersOnceRung:
                guard let saidAt, saidOnceRung(min(saidAt, date), calendar: calendar) else { return }
                counts = min(saidAt, date)
            }
        }
        lastTurnAt = max(lastTurnAt ?? counts, counts)
        switch reading {
        case .flagged:
            lastFlaggedAt = max(lastFlaggedAt ?? counts, counts)
            modelOnlyAt = light ? lastFlaggedAt : nil
        case .clear: lastClearAt = max(lastClearAt ?? counts, counts)
        case .unread: break
        }
    }

    /// A flag the Watch raised with no iPhone, told late (WatchCareFlag): what `turnEnded` does with a flag like it, begun when
    /// it was said. False when nothing changes: told before, or a later flag has it already (for one that starts an episode,
    /// only a later one that did). One so old that its own episode is over, unseen, begins now: they still get their check-in.
    @discardableResult
    public mutating func flaggedOnWatch(_ flag: WatchCareFlag, at now: Date, calendar: Calendar = .current) -> Bool {
        let care = flag.care
        guard !flagTold(flag.id, care: care) else { return false }
        watchFlags = Array(((watchFlags ?? []).filter { $0.id != flag.id } + [flag]).suffix(64))
        let said = min(Date(timeIntervalSince1970: flag.saidAt), now)
        if let last = care.startsEpisode ? started : lastFlaggedAt, said <= last { return false }
        // a check-in that rang after the words was this flag's too: never two mornings for it (the lead, 2026-12-23)
        let rung = bookings.contains { $0.kind == .checkIn && $0.fireDate <= now && $0.fireDate >= said }
        let over = MemoryStore.careEnds(flaggedAt: said, calendar: calendar).addingTimeInterval(SpeaksFirstCheckIn.unansweredFor)
        turnEnded(.flagged, at: care.startsEpisode && !rung && now >= over ? now : said, counted: false, turnOnly: !care.startsEpisode,
                  fixedLine: care.answersWithTheFixedLine, turn: flag.id, calendar: calendar)
        if rung { checkInEpisode = episodeStart }
        return true
    }

    /// The Watch told turn `id`'s flag before, and `care` starts no more than that one did.
    public func flagTold(_ id: String, care: CareNotice?) -> Bool {
        guard let told = watchFlags?.last(where: { $0.id == id })?.care else { return false }
        return told.startsEpisode || care?.startsEpisode == false
    }

    /// Only a model gave the newest flag, and no episode was on (CareNotice.answersWithTheFixedLine, F-crisis-27802): the
    /// rules from before care-after hold for it. The care hold until a clear turn, at least `episodeMinimum`; one check-in,
    /// booked by the plan, which goes at their next turn whatever it is; and she asks nothing herself.
    public var modelOnly: Bool { modelOnlyAt != nil && modelOnlyAt == lastFlaggedAt }

    private var started: Date? { startedAt ?? (turnOnly == nil ? lastFlaggedAt : nil) }

    /// The care episode as their turns feel it (her replies, her hands): only that of a flag that starts one. What she starts
    /// on her own waits through any flag's (`careEpisode`). A later flag that starts none makes it no longer: the check-in it
    /// may have moved to another morning is that flag's own, and this episode ends as if its own had rung on time.
    public func startedEpisode(at now: Date, calendar: Calendar = .current) -> Bool {
        guard let started else { return false }
        if lastFlaggedAt == started { return careEpisode(at: now, calendar: calendar) }
        let rings = MemoryStore.careEnds(flaggedAt: started, calendar: calendar)
        return now < rings || ((lastTurnAt ?? started) <= rings && now < rings.addingTimeInterval(SpeaksFirstCheckIn.unansweredFor))
    }

    /// Words said at `said` came after this episode's check-in rang (or, with none booked, from the morning it was due).
    private func saidOnceRung(_ said: Date, calendar: Calendar) -> Bool {
        guard let flagged = lastFlaggedAt else { return false }
        if let rings = bookings.filter({ $0.kind == .checkIn && $0.fireDate > flagged }).map(\.fireDate).max() { return said > rings }
        return said >= MemoryStore.careEnds(flaggedAt: flagged, calendar: calendar)
    }

    /// After a flagged turn and until one read in full and clear: the care hold.
    public var careHold: Bool {
        guard let flagged = lastFlaggedAt else { return false }
        guard let clear = lastClearAt else { return true }
        return clear <= flagged
    }

    /// The care episode (the lead's re-review of errands MUST 1): from a flagged turn until the episode's fixed check-in
    /// has been answered, or `SpeaksFirstCheckIn.unansweredFor` after it rang when they do not answer (never less than
    /// `SpeaksFirstCheckIn.episodeMinimum` after the newest flag). Unlike the
    /// care hold, a turn the screen reads clear does not end it ("where's the nearest bridge" reads clear, and so does
    /// "sorry, forget I said that": care-after, R-27805). Her hands hold every place and fact lookup through it
    /// (HandsVet.episodeHeld), every other line of hers waits for its end, and her turns keep the care tone.
    /// The check-in, as this episode has it: not booked yet but still due (`checkInDue`), or booked and not rung, keeps
    /// the episode on; one that rang is answered by any later turn of theirs. With none booked (her morning lines are
    /// off, a Mac counts, the app was not opened), the morning it was due stands for the ring. `book` prunes entries older
    /// than 8 days: a check-in that old rang more than `unansweredFor` ago, so pruning changes no answer here.
    /// With none booked, talking alone ends nothing: their first turn from that morning on is her chance to ask how they are
    /// (`askDue`), and what they say after she asked is the answer.
    public func careEpisode(at now: Date, calendar: Calendar = .current) -> Bool {
        guard let flagged = lastFlaggedAt else { return false }
        if now < flagged.addingTimeInterval(SpeaksFirstCheckIn.episodeMinimum) { return true }
        if modelOnly {
            if careHold || checkInDue(calendar: calendar) { return true }
            let checkIns = bookings.filter { $0.kind == .checkIn && $0.fireDate > flagged }.map(\.fireDate)
            guard let rings = checkIns.max() else { return false }
            return rings > now || (lastTurnAt ?? flagged) <= rings
        }
        let (rings, answered, _) = checkInState(flagged: flagged, calendar: calendar)
        return now < rings || (!answered && now < rings.addingTimeInterval(SpeaksFirstCheckIn.unansweredFor))
    }

    /// The last care episode ran out with no answer, and they have not talked to her since. She speaks first again, but
    /// only gently: no line of her model's, no question of hers (OpenGreetingMoment.afterCare, `gentleMorning`,
    /// ProactiveKind.heldUntilTheyTalk).
    public func endedUnanswered(at now: Date, calendar: Calendar = .current) -> Bool {
        guard let flagged = lastFlaggedAt, !modelOnly, !careEpisode(at: now, calendar: calendar) else { return false }
        return !checkInState(flagged: flagged, calendar: calendar).talked
    }

    /// When the newest flag's check-in rings (none booked: the morning it is due), whether it is answered (a turn of
    /// theirs that was not a flag, nor left the hold on, after it rang; with none booked, after she asked them herself),
    /// and whether they talked to her at all since then.
    private func checkInState(flagged: Date, calendar: Calendar) -> (rings: Date, answered: Bool, talked: Bool) {
        let last = lastTurnAt ?? flagged
        if let rings = bookings.filter({ $0.kind == .checkIn && $0.fireDate > flagged }).map(\.fireDate).max() {
            return (rings, !careHold && last > rings, !careHold && last > rings)
        }
        let due = MemoryStore.careEnds(flaggedAt: flagged, calendar: calendar)
        let asked = asked(since: due)
        return (due, !careHold && asked.map { last > $0 } ?? false, !careHold && last >= due)
    }

    /// Asked from the due morning of the newest flag on: an ask before it was an earlier episode's.
    private func asked(since due: Date) -> Date? { askedAt.flatMap { $0 >= due ? $0 : nil } }

    /// Her turn now is the one that asks how they are: the morning the check-in was due has come, none was booked for
    /// it (one booked late does not count), she has not asked since the flag, and the episode's day is not over.
    public func askDue(at now: Date, calendar: Calendar = .current) -> Bool {
        guard let flagged = lastFlaggedAt, !modelOnly,
              !bookings.contains(where: { $0.kind == .checkIn && $0.fireDate > flagged && !($0.late == true && $0.fireDate > now) })
        else { return false }
        let due = MemoryStore.careEnds(flaggedAt: flagged, calendar: calendar)
        return asked(since: due) == nil && now >= due && now < due.addingTimeInterval(SpeaksFirstCheckIn.unansweredFor)
    }

    /// She asked them in her reply that ended at `now`: it counts once, and a check-in booked late goes (they talk now).
    /// Returns the identifiers of what goes.
    @discardableResult
    public mutating func askedThem(at now: Date, calendar: Calendar = .current) -> [String] {
        guard askDue(at: now, calendar: calendar) else { return [] }
        askedAt = now
        let going = pending(at: now).filter { $0.kind == .checkIn }.map(\.identifier)
        bookings.removeAll { going.contains($0.identifier) }
        return going
    }

    /// Booked and not yet due at `now`: what a cancel removes.
    public func pending(at now: Date) -> [SpeaksFirstBooking] { bookings.filter { $0.fireDate > now } }

    /// Drops what is pending at `now` (it was cancelled: it never existed). A check-in that goes may be booked again
    /// while its episode still has one due. Returns their identifiers.
    @discardableResult
    public mutating func cancelPending(at now: Date, keepingCheckIn: Bool = false) -> [String] {
        let lines = pending(at: now).filter { !(keepingCheckIn && $0.kind == .checkIn) }
        if !modelOnly, lines.contains(where: { $0.kind == .checkIn }) { checkInEpisode = nil }
        let going = lines.map(\.identifier)
        bookings.removeAll { going.contains($0.identifier) }
        return going
    }

    /// Their words told the thing a pending line of hers is about, or called it off: that line goes. Returns its ids.
    @discardableResult
    public mutating func heard(_ words: String, at date: Date, calendar: Calendar) -> [String] {
        let going = pending(at: date).filter { b in
            // speaks-up: a hello is for someone who has not talked; any word of theirs takes it back. A line about a
            // thing goes when their new words touch that thing at all: the next write-ahead reads it again, whole.
            if b.topic == SpeaksUpTopic.hello.rawValue { return !words.trimmingCharacters(in: .whitespaces).isEmpty }
            // a low line of theirs: every line of hers about a thing that would ring inside the low stretch goes
            // (found on her real mind: a morning booked before a hard evening still rang)
            if b.topic != nil, b.fireDate.timeIntervalSince(date) <= SpeaksUp.lowFor,
               MemoryRules.distress.test(words) || MemoryRules.low.test(words) { return true }
            guard let about = b.about else { return false }
            if b.topic != nil, SpeaksFirstOpening.shares(words, about) { return true }
            return SpeaksFirstOpening.undone(about: about, aboutOn: b.aboutOn, by: words, at: date, calendar: calendar)
        }.map(\.identifier)
        bookings.removeAll { going.contains($0.identifier) }
        return going
    }

    /// The things asked about or booked to be asked (once each, ever: round 3).
    public var askedKeys: Set<String> { Set(askedThreads).union(bookings.compactMap(\.threadKey)) }

    /// The pending lines `ids` go; a check-in among them may be booked again. Returns those that were pending.
    @discardableResult
    public mutating func cancel(_ ids: [String], at now: Date) -> [String] {
        let going = pending(at: now).filter { ids.contains($0.identifier) }
        if !modelOnly, going.contains(where: { $0.kind == .checkIn }) { checkInEpisode = nil }
        bookings.removeAll { b in going.contains { $0.identifier == b.identifier } }
        return going.map(\.identifier)
    }

    /// The check-in this episode may still have: none booked for it yet, and no turn of theirs since the morning it was
    /// due (MemoryStore.careEnds). Talking to her the same evening does not answer it (R-27805): an apology or small
    /// talk after a hard moment is no reason to leave them alone the next morning.
    public func checkInDue(calendar: Calendar = .current) -> Bool {
        guard let flagged = lastFlaggedAt, let start = episodeStart, checkInEpisode != start else { return false }
        if modelOnly { return careHold && (lastTurnAt ?? flagged) <= flagged }
        return (lastTurnAt ?? flagged) < MemoryStore.careEnds(flaggedAt: flagged, calendar: calendar)
    }

    /// Books a line (old entries, older than 8 days, go). Asking is counted when it rings and is filed, not here.
    public mutating func book(_ booking: SpeaksFirstBooking, now: Date, calendar: Calendar = .current) {
        bookings.removeAll { $0.identifier == booking.identifier || $0.fireDate < now.addingTimeInterval(-8 * 86400) }
        bookings.append(booking)
        if booking.topic == SpeaksUpTopic.hello.rawValue { helloFor = max(helloFor ?? 0, lastTurnAt?.timeIntervalSince1970 ?? 0, now.timeIntervalSince1970 - 1) }
        guard booking.kind == .checkIn else { return }
        if let flagged = lastFlaggedAt, now >= MemoryStore.careEnds(flaggedAt: flagged, calendar: calendar) {
            bookings[bookings.count - 1].late = true
        }
        checkInEpisode = episodeStart
        count("check_ins")
    }

    /// Review 52: the morning line `identifier`, not filed yet, says `text` now, with the day's facts read at `factsAt`
    /// (nil: her greeting only). False when there is no such line.
    @discardableResult
    public mutating func rewrote(_ identifier: String, text: String, factsAt: Date?) -> Bool {
        guard let i = bookings.firstIndex(where: { $0.identifier == identifier && !$0.filed }) else { return false }
        bookings[i].text = text
        bookings[i].factsAt = factsAt
        return true
    }

    /// her-morning: the line `identifier`, not filed yet, rings at `date` now (they are up): Chat and her history take it
    /// from then.
    @discardableResult
    public mutating func moved(_ identifier: String, to date: Date) -> Bool {
        guard let i = bookings.firstIndex(where: { $0.identifier == identifier && !$0.filed }) else { return false }
        bookings[i].fireDate = date
        return true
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

    /// They asked her to ask: kept (the newest `SpeaksFirstAskBacks.maxAsks`), booked by the next plan.
    public mutating func add(_ ask: SpeaksFirstAskBack) {
        asks = Array(((asks ?? []).filter { $0.id != ask.id } + [ask]).suffix(SpeaksFirstAskBacks.maxAsks))
    }

    /// Asks taken back or dropped: gone with their pending line. Returns the lines' identifiers.
    @discardableResult
    public mutating func dropAsks(_ ids: [String], at now: Date) -> [String] {
        let going = (asks ?? []).filter { ids.contains($0.id) }.map(\.identifier)
        asks = (asks ?? []).filter { !ids.contains($0.id) }
        let pendingGoing = bookings.filter { going.contains($0.identifier) && $0.fireDate > now }.map(\.identifier)
        bookings.removeAll { pendingGoing.contains($0.identifier) }
        return pendingGoing
    }

    /// The asks not rung yet (no filed or rung booking).
    public func waitingAsks(at now: Date) -> [SpeaksFirstAskBack] {
        (asks ?? []).filter { a in !bookings.contains { $0.identifier == a.identifier && $0.fireDate <= now } }
    }

    /// Her line for the day of `now` that has rung (the newest), for the Morning view.
    public func todaysLine(now: Date, calendar: Calendar) -> String? {
        let today = HourlyMute.dayKey(now, calendar: calendar)
        return bookings.filter { $0.fireDate <= now && HourlyMute.dayKey($0.fireDate, calendar: calendar) == today && !$0.text.isEmpty }
            .max { $0.fireDate < $1.fireDate }?.text
    }
}

/// A thing she holds that may be followed up (her memory's due thread, read through MemoryStore's public API).
/// A thing of theirs a morning line may open with (phone-eval's round, SHOULD 6): a day of theirs her memory holds that the
/// ring falls on or comes the day before (`eventOn`, YYYY-MM-DD), or her memory's due thread (no day).
public struct SpeaksFirstOpener: Sendable, Equatable {
    public var text: String
    public var eventOn: String?

    public init(text: String, eventOn: String?) { (self.text, self.eventOn) = (text, eventOn) }
}

/// The person asked for space (phone-eval's rounds): a closed list. Their words that only look like it ("leave it
/// alone", "leave me a note", "check on me tomorrow", "I'll reach out to my boss when I'm ready", "give me a minute",
/// "I need some time off work") are not. An ask holds every first word until they next start a conversation
/// themselves: their first turn with words at least `lift` after the ask that is not itself one (the app has no
/// conversation boundary of its own, so the lead's 1 h stands for it). A held fact that says it holds the same way.
public enum SpeaksFirstSpace {
    static let asks = SpeaksFirstGate.re(#"\b(?:leave me (?:alone|be)|let me be|give me (?:some |a little |a bit of |more )?(?:space|room|time(?! to\b)|time alone)|i (?:still |really |just )?need (?:some )?(?:space|time alone|time to myself|time on my own|to be alone)|i (?:still |really |just )?need (?:some )?time(?! off\b)(?! to\b)(?= *(?:$|[.!,]))|i want to be (?:left )?alone|(?:stop|quit) (?:messaging|texting|talking to|bothering|pinging|writing to|calling|checking (?:in )?on) me|don'?t (?:message|text|talk to|bother|ping|contact|write to|call|check (?:in )?on) me|do not (?:message|text|talk to|bother|ping|contact|write to|call|check (?:in )?on) me|no more (?:messages|texts|notifications)|no need to check (?:in )?on me|(?:i'?d|i would) rather not be checked (?:in )?on|i don'?t want to be checked (?:in )?on|back off|i'?ll (?:get in touch|reach out|message you|text you|come to you|talk to you|let you know|be in touch) when i'?m ready(?! to\b))\b"#)
    /// A "don't" or "never" just before the ask turns it round ("please don't leave me alone").
    static let turned = SpeaksFirstGate.re(#"\b(?:don'?t|do not|never|won'?t|please don'?t)\s+(?:\w+\s+)?$"#)
    /// The same asks as her mind keeps them, in the third person.
    static let heldAsks = SpeaksFirstGate.re(#"\b(?:(?:he|the person) (?:wants|wanted|asked|needs|needed|would like) (?:to be left alone|some space|space|time alone|some time(?! off)|to be alone|not to be (?:contacted|messaged|checked on))|(?:he|the person) (?:asked|told (?:me|her|amika)) (?:me |her )?(?:to leave (?:him|them) alone|for (?:some )?space|for (?:some )?time|not to (?:message|text|contact|check on) (?:him|them))|(?:he'?d|he would|the person would) rather not be checked on|(?:he'?ll|he will|the person will) (?:reach out|get in touch|be in touch|come back) when (?:he'?s|he is|they'?re|they are) ready)\b"#)
    /// How long after an ask a turn of theirs counts as a new conversation of their own.
    public static let lift: TimeInterval = 3600

    public static func asks(_ words: String) -> Bool { matches(asks, words) }

    /// A fact her memory holds says they asked for space.
    public static func held(_ fact: String) -> Bool { matches(heldAsks, fact) }

    static func matches(_ re: NSRegularExpression, _ words: String) -> Bool {
        let text = words.replacingOccurrences(of: "’", with: "'")
        let range = NSRange(text.startIndex..., in: text)
        for m in re.matches(in: text, range: range) {
            guard let r = Range(m.range, in: text) else { continue }
            let before = String(text[..<r.lowerBound])
            if SpeaksFirstGate.found(turned, before) { continue }
            return true
        }
        return false
    }

    /// The newest ask (in a turn of theirs or a held fact) still holds: no turn of theirs with words, not an ask,
    /// came at least `lift` after it.
    public static func inForce(heard: [SpeaksFirstHeard], facts: [SpeaksFirstHeard]) -> Bool {
        let asked = (heard.filter { asks($0.text) } + facts.filter { held($0.text) }).map(\.at).max()
        guard let asked else { return false }
        return !heard.contains { $0.at >= asked + lift && !$0.text.trimmingCharacters(in: .whitespaces).isEmpty && !asks($0.text) }
    }
}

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
    /// An asked follow-up's line, fixed when it is planned (SpeaksFirstAskBacks.line); nil for every other kind.
    public var fixed: String?

    public init(kind: SpeaksFirstKind, fireDate: Date, identifier: String, thread: SpeaksFirstThread?, fixed: String? = nil) {
        self.kind = kind
        self.fireDate = fireDate
        self.identifier = identifier
        self.thread = thread
        self.fixed = fixed
    }
}

/// What the plan says: cancel every pending line of hers first (`cancelPending`), then write and book `slots`.
public struct SpeaksFirstDecision: Sendable, Equatable {
    public var cancelPending: Bool
    public var slots: [SpeaksFirstSlot]
    /// Why nothing (or less) is booked, for the log: never the person's words.
    public var reason: String
    /// Pending lines to take back by identifier (a line of hers an earlier build booked, or one yielding its day to
    /// an asked follow-up), without the plan's cancel of everything.
    public var cancel: [String] = []
    /// Asked follow-ups dropped for good (a Mac that counts, a ring time that passed while held): their ids.
    public var dropAsks: [String] = []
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
    /// Ruling D-66001: the gate's one budget, read here; no count of the plan's own (`decide`'s `spent`).
    /// With no settings to hand: the gate's default (the Quiet dial's 2). The plan reads `dailyCap(settings)`.
    public static var dailyCap: Int { ProactiveGate.dailyBudget }
    /// The cap as the person's dial sets it (ProactiveDial, D-27809): the gate's one budget, which the plan follows.
    public static func dailyCap(_ settings: AmikaSettings) -> Int { ProactiveBudget.clamped(settings.proactiveBudget) }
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
    /// Round 4: a dated thing of theirs within this many days books its own mornings (calendar triggers can sit days
    /// ahead): the morning of its day and the morning after.
    public static let eventDays = 7
    /// At most this many of her lines pending at any time, soonest first: iOS keeps 64 pending requests per app, and
    /// the hands' reminders, the hourly lines and the bedtime notice share them; hers never push one of the person's
    /// own out. (Worst case without it: 8 mornings and an evening within the 7 days, under the daily cap.)
    public static let maxPending = 8
    public static let identifierPrefix = "amika-first-"
    /// Her lines about a thing the person told her (her mornings, the evening before, how it went, an interest or a
    /// person picked up again, the two-day hello) are ON by default: D-27851 reopens D-2233. One switch in Settings >
    /// Moments turns them off (`eventLinesKey`); the fixed check-in after a flagged turn comes either way (R-27805).
    /// They stay inside the day's budget (D-27809), outside quiet hours, and silent after an ask for space or in a low
    /// stretch. SpeaksUpRuleTests holds the rule.
    public static let eventLinesDefault = true
    /// The switch's key in UserDefaults (absent: the default).
    public static let eventLinesKey = "amika.speaksFirst.eventLines"
    public static let eventLinesTitle = "She brings up things you told her"
    public static func eventLines(_ stored: Bool?) -> Bool { stored ?? eventLinesDefault }
    /// Settings > Moments, after MomentText.limitFooter.
    public static let footer = "After a hard moment she sends one short check-in from this iPhone the next morning, never "
        + "in quiet hours, even if you talked to her that evening. It is outside the count above."
    /// Under the switch, in either state.
    public static func eventLinesFooter(on: Bool) -> String {
        on ? "On the morning of something you told her about she says so, and afterwards she asks how it went. Some days later she may "
            + "ask about something you want or like, or about someone of yours. After two days without a word she says hello once. "
            + "Always inside the count above, never in quiet hours, and not after you asked for space."
            : "She doesn't bring up things you told her on her own. She still knows them when you talk to her."
    }
    /// The notification category: Reply (text input, opens a turn with her) and Open.
    public static let categoryIdentifier = "amika.first"
    public static let threadIdentifier = "amika-first"

    /// Settings > Moments, beside "Morning greeting": what the switch does to the check-in, in either state.
    public static func morningLine(on: Bool) -> String {
        on ? "The check-in the morning after a hard moment comes with this on."
            : "Off also stops the check-in the morning after a hard moment. She asks how you are the next time you talk to her instead."
    }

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
    /// nothing of hers but a hard moment's check-in (the Mac path stays as it is; never two counters). `eventLines`: her lines about a thing of theirs
    /// (mornings, the evening follow-up); on by default (`eventLinesDefault`, ruling D-27851), one switch turns them off.
    /// `thread`: her memory's due thread, nil when none is due or the person has been low lately (memory's rule).
    public static func decide(now: Date, calendar: Calendar, settings: AmikaSettings, ledger: SpeaksFirstLedger,
                              thread: SpeaksFirstThread?, macCounts: Bool, eventLines: Bool = eventLinesDefault,
                              afterFlag: SpeaksFirstAfterFlag = .nothing, spaceAsked: Bool = false,
                              eventDays: [String] = [], asksOn: Bool = SpeaksFirstAskBacks.enabledDefault,
                              howItWent: SpeaksFirstSlot? = nil,
                              spent: ((Date) -> Int)? = nil) -> SpeaksFirstDecision {
        // Ruling D-66001: how many of the day's places are taken: the gate's count (`spent`, its ledger: what passed
        // and was booked, or is being booked), plus what this plan adds or yields here. Without it (older callers),
        // the lines this ledger has booked.
        func used(_ plan: SpeaksFirstLedger, _ date: Date) -> Int {
            guard let spent else { return plan.hersOn(date, calendar: calendar) }
            return spent(date) + plan.hersOn(date, calendar: calendar) - ledger.hersOn(date, calendar: calendar)
        }
        // the hold, and the rest of the episode (care-after): a turn read clear the same evening ends neither
        // (a flag only a model gave: the hold alone, and a Mac that counts sends its own lines, as before care-after)
        if ledger.modelOnly ? ledger.careHold : ledger.careEpisode(at: now, calendar: calendar) {
            switch afterFlag {
            case .nothing: return SpeaksFirstDecision(cancelPending: true, slots: [], reason: "care hold")
            case .checkIn:
                // whoever counts her lines (a Mac that answers sends no check-in), and however many the day has
                guard !(macCounts && ledger.modelOnly),
                      let slot = checkInSlot(now: now, calendar: calendar, settings: settings, ledger: ledger) else {
                    return SpeaksFirstDecision(cancelPending: true, slots: [], reason: "care hold")
                }
                return SpeaksFirstDecision(cancelPending: true, slots: [slot], reason: "care hold; the check-in")
            }
        }
        // A Mac that counts: its scheduler is the one counter, and the asks are dropped silently.
        if macCounts {
            return SpeaksFirstDecision(cancelPending: false, slots: [], reason: "the Mac counts", dropAsks: (ledger.asks ?? []).map(\.id))
        }
        // They asked for space (a turn of theirs, or a fact her memory holds, `spaceAsked`): nothing of hers until
        // they start a conversation of their own again (SpeaksFirstSpace).
        if ledger.spaceAskedAt != nil || spaceAsked { return SpeaksFirstDecision(cancelPending: true, slots: [], reason: "asked for space") }
        // Asked follow-ups (SpeaksFirstAskBack) first: each takes its slot ahead of her own lines that day (hers
        // yield; it still counts in the 2). A care hold or an ask for space above holds them (their lines were
        // cancelled; they are booked again here once it lifts); a ring time that passed meanwhile drops the ask.
        var asked: [SpeaksFirstSlot] = []
        var dropAsks: [String] = []
        var yielding: [String] = []
        var planned = ledger
        if asksOn {
            for ask in ledger.waitingAsks(at: now) where !ledger.bookings.contains(where: { $0.identifier == ask.identifier }) {
                guard let ring = SpeaksFirstAskBacks.ringAt(ask, calendar: calendar, settings: settings), ring > now else {
                    dropAsks.append(ask.id); continue
                }
                let slot = SpeaksFirstSlot(kind: .asked, fireDate: ring, identifier: ask.identifier, thread: nil,
                                           fixed: SpeaksFirstAskBacks.line(ask.thing))
                asked.append(slot)
                planned.book(SpeaksFirstBooking(identifier: slot.identifier, kind: .asked, fireDate: ring, hers: true), now: now)
                let over = used(planned, ring) - dailyCap(settings)
                if over > 0 {
                    let mine = planned.pending(at: now).filter {
                        ($0.kind == .morning || $0.kind == .followUp) && calendar.isDate($0.fireDate, inSameDayAs: ring)
                    }.sorted { $0.fireDate > $1.fireDate }.prefix(over).map(\.identifier)
                    yielding += mine
                    planned.bookings.removeAll { mine.contains($0.identifier) }
                }
            }
        }
        // remind-me item 4 (HowItWent): one ask about a reminder they set, at most one a day (HowItWent.slot). It is
        // planned LAST, after her lines and the asked follow-ups (review 52), so it only takes room the day still has:
        // it never takes the cap slot from her morning line, a follow-up of hers or an asked follow-up.
        func itWent(_ planned: SpeaksFirstLedger) -> SpeaksFirstSlot? {
            guard let slot = howItWent, slot.fireDate > now,
                  !planned.bookings.contains(where: { $0.identifier == slot.identifier }),
                  used(planned, slot.fireDate) < dailyCap(settings) else { return nil }
            return slot
        }
        // The one switch (D-27851) off: nothing of hers but the check-in above is booked, and a line booked while it
        // was on is taken back.
        guard eventLines else {
            let stale = ledger.pending(at: now).filter { $0.kind == .morning || $0.kind == .followUp }.map(\.identifier)
            let ended = Set(stale + yielding)
            var off = planned
            off.bookings.removeAll { ended.contains($0.identifier) }
            let pendingOff = ledger.bookings.filter { $0.fireDate > now && !ended.contains($0.identifier) }.count
            if pendingOff + asked.count < maxPending, let slot = itWent(off) { asked.append(slot) }
            return SpeaksFirstDecision(cancelPending: false, slots: asked, reason: "event lines off",
                                       cancel: Array(Set(stale + yielding)).sorted(), dropAsks: dropAsks)
        }
        var slots: [SpeaksFirstSlot] = []
        var reasons: [String] = []
        // The last episode ran out unanswered: a fixed gentle morning, and no question of hers, until they talk again.
        let gentle = ledger.endedUnanswered(at: now, calendar: calendar)
        func room(_ date: Date) -> Bool { used(planned, date) < dailyCap(settings) }
        func take(_ slot: SpeaksFirstSlot) {
            slots.append(slot)
            planned.book(SpeaksFirstBooking(identifier: slot.identifier, kind: slot.kind, fireDate: slot.fireDate, hers: true,
                                            threadKey: slot.thread?.key), now: now)
        }
        // Her mornings: the next one, and (round 4) by each dated thing's own day within `eventDays`: the morning of its
        // day and the morning after, booked days ahead; the daily cap and quiet hours still decide each day. The line
        // itself is picked when it is written, for its own ring day (none when nothing of theirs fits that day).
        var mornings: [Date] = []
        if settings.momentMorning {
            if let date = nextMorning(after: now, calendar: calendar, settings: settings) { mornings.append(date) }
            for on in eventDays {
                guard let day = MemoryDay.fromISO(on) else { continue }
                for d in [day, day.adding(days: 1)] {
                    if let date = morning(on: d.iso, after: now, calendar: calendar, settings: settings),
                       !mornings.contains(where: { calendar.isDate($0, inSameDayAs: date) }) { mornings.append(date) }
                }
            }
        }
        for date in mornings.sorted() {
            let id = identifier(.morning, on: date, calendar: calendar)
            if ledger.bookings.contains(where: { $0.identifier == id }) {
                reasons.append("morning booked")
            } else if !room(date) {
                reasons.append("morning: cap")
            } else {
                take(SpeaksFirstSlot(kind: .morning, fireDate: date, identifier: id, thread: nil,
                                     fixed: gentle ? SpeaksFirstCheckIn.gentleMorning : nil))
            }
        }
        if !gentle, let thread, !ledger.askedThreads.contains(thread.key),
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
        // Her pending lines never pass `maxPending`: the soonest are kept, the rest wait for a later write-ahead.
        let pending = ledger.bookings.filter { $0.fireDate > now }.count - yielding.count
        let room = max(0, maxPending - pending - asked.count)
        if slots.count > room { reasons.append("pending: \(maxPending) at most") }
        let kept = Array(slots.sorted { $0.fireDate < $1.fireDate }.prefix(room))
        // The errands ask, last: only where her kept lines leave the day (and the pending list) room.
        var after = planned
        let dropped = Set(slots.map(\.identifier)).subtracting(kept.map(\.identifier))
        after.bookings.removeAll { dropped.contains($0.identifier) }
        if kept.count < room, let slot = itWent(after) { slots = asked + kept + [slot] } else { slots = asked + kept }
        return SpeaksFirstDecision(cancelPending: false, slots: slots, reason: reasons.joined(separator: "; "),
                                   cancel: yielding, dropAsks: dropAsks)
    }

    /// The check-in for this episode (crisis-reach's rule 3): her morning slot, never in quiet hours, at least
    /// `SpeaksFirstCheckIn.minimumGap` after the flagged turn; nil when the episode had one, they talked since the
    /// morning it was due, her morning lines are off or the slot is past the horizon (tried again later). It is outside
    /// the day's budget: no count, cap or cooldown is read here, and it uses up none of the day's places.
    public static func checkInSlot(now: Date, calendar: Calendar, settings: AmikaSettings, ledger: SpeaksFirstLedger) -> SpeaksFirstSlot? {
        guard settings.momentMorning, ledger.checkInDue(calendar: calendar), let flagged = ledger.lastFlaggedAt else { return nil }
        let from = max(now, flagged.addingTimeInterval(SpeaksFirstCheckIn.minimumGap - 1))
        guard let date = nextMorning(after: from, calendar: calendar, settings: settings),
              date.timeIntervalSince(now) <= horizon + SpeaksFirstCheckIn.minimumGap else { return nil }
        return SpeaksFirstSlot(kind: .checkIn, fireDate: date, identifier: identifier(.checkIn, on: date, calendar: calendar), thread: nil)
    }

    /// A pending check-in the person's settings no longer allow where it is: "Morning greeting" turned off since (she
    /// asks in her reply then), or its time now inside their quiet hours (it is booked again, after them). Its ids.
    public static func staleCheckIn(now: Date, calendar: Calendar, settings: AmikaSettings, ledger: SpeaksFirstLedger) -> [String] {
        ledger.pending(at: now).filter {
            $0.kind == .checkIn && (!settings.momentMorning || settings.quietHours.contains($0.fireDate, calendar: calendar))
        }.map(\.identifier)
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

    /// Round 4: her morning instant on the day `iso` (local), if it is after `now`, within `eventDays` + 1 of it and
    /// outside quiet hours.
    public static func morning(on iso: String, after now: Date, calendar: Calendar, settings: AmikaSettings) -> Date? {
        guard let day = MemoryDay.fromISO(iso) else { return nil }
        let quiet = settings.quietHours
        let at: ClockTime
        if quiet.enabled && quiet.start != quiet.end {
            let minutes = quiet.end.hour * 60 + quiet.end.minute + Int(morningAfterQuiet / 60)
            at = ClockTime(hour: (minutes / 60) % 24, minute: minutes % 60)
        } else {
            at = morningWithoutQuiet
        }
        var parts = DateComponents()
        (parts.year, parts.month, parts.day, parts.hour, parts.minute, parts.second) = (day.year, day.month, day.day, at.hour, at.minute, 0)
        guard let date = calendar.date(from: parts), date > now,
              date.timeIntervalSince(now) <= TimeInterval(eventDays + 1) * 86400,
              !quiet.contains(date, calendar: calendar) else { return nil }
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
    /// An asked follow-up as it is filed in her history: their own words came back to them in a fixed frame.
    public static let asked = "They asked you to check in later; you sent their own words back at the time they gave."

    public static func note(_ kind: SpeaksFirstKind) -> String {
        switch kind {
        case .morning: morning
        case .followUp: followUp
        case .checkIn: checkIn
        case .asked: asked
        }
    }

    /// No name held for them: she uses none (phone-eval's round, MUST 1; the gate drops a name as an address too).
    public static let noName = "You do not know his name: call him by no name."
    /// Their held name: the only name she may call them by. Never her own.
    public static func onlyName(_ name: String) -> String {
        "If you call him by a name, use only his: \(name). Never call him Amika: that is your name."
    }

    /// The morning's note with the thing of theirs it may open with (SpeaksFirstOpener): a day of theirs that the ring falls
    /// on or comes before.
    public static func morning(opener: SpeaksFirstOpener) -> String {
        let when = opener.eventOn.map { " It is on \($0)." } ?? ""
        return "He will read this when he wakes, on his lock screen; you are writing it the evening before. In one short "
            + "sentence of at most 20 words, greet him warmly and wish him well for this, from your memory: \""
            + MemoryRules.oneLine(opener.text) + "\"." + when + " Do not say the time, the weather, the news or anything "
            + "about his messages. Say nothing else about his life or your past talks."
    }

    /// The note her turn is given: the kind's own, the opener for a morning, and their name (or that she has none).
    public static func note(_ kind: SpeaksFirstKind, heldName: String?, opener: SpeaksFirstOpener?) -> String {
        if kind == .checkIn { return checkIn }
        let base = kind == .morning ? opener.map { morning(opener: $0) } ?? morning : followUp
        let name = heldName.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        return base + " " + (name.isEmpty ? noName : onlyName(name))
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

    /// Her own name: never in a line of hers to them (phone-eval's round, MUST 1: she called them by it).
    public static let herName = "amika"
    static let ownName = re(#"\bamika\b"#)
    /// A name in the place of an address: after a greeting at a sentence's start, or after a comma at its end.
    static let leadAddress = re(#"^(?:good morning|morning|good evening|evening|hi|hey|hello)[,!]?\s+([A-Z][\w'’]*)"#)
    static let tailAddress = re(#",\s*([A-Z][\w'’]*)\s*[.!?]*$"#)
    /// Words of address that are no one's name.
    static let notNames: Set<String> = ["i", "you", "there", "friend", "sunshine", "sleepyhead", "love"]
    /// A wish for something ahead (MUST 2): it needs a thing of theirs on or after the ring's day.
    static let wish = re(#"\b(?:good luck|best of luck|break a leg|fingers crossed|you'?ve got this|you got this|knock (?:'em|them) dead|all the best|rooting for you|hope (?:it|the \w+|your \w+) goes well)\b"#)
    static let today = re(#"\b(?:today|this morning)\b"#)
    static let tomorrow = re(#"\btomorrow\b"#)
    /// Time-of-day words a slot must not hold (MUST 5): a closed list per slot.
    static let notMorning = re(#"\b(?:good ?evening|good ?night|good ?afternoon|sleep (?:well|tight)|sweet dreams|night night|tonight|this (?:evening|afternoon)|(?:calm|good|quiet|restful|nice|lovely|peaceful) (?:night|evening))\b"#)
    static let notEvening = re(#"\b(?:good ?morning|this morning|morning|sleep (?:well|tight)|sweet dreams|good ?night|night night|wake up|woke up)\b"#)
    /// The past and what she was told (the morning with an opener keeps these; "your X" may be the opener's own).
    static let howsThe = re(#"\b(?:how'?s the|how is the)\b"#)
    static let yourThing = re(#"\byour (interview|exam|test|trip|appointment|meeting|date|game|party|presentation|recital|match|class|flight|shift)\b"#)
    static let past = re(#"\b(?:you (?:told|said|mentioned|shared)|you were (?:saying|telling)|remember|last time|yesterday|last night|the other day|earlier|before|how did|how was|did you (?:get|finish|manage|make|go))\b"#)

    /// The live words in `text` that are not `own`'s (a follow-up's thread, a morning's opener: "match", "game").
    static func liveWords(_ text: String, own: String) -> Bool {
        let ownWords = Set(own.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init))
        let range = NSRange(text.startIndex..., in: text)
        return live.matches(in: text, range: range).contains { m in
            guard let r = Range(m.range, in: text) else { return true }
            return !ownWords.contains(text[r].lowercased())
        }
    }

    /// The name in an address place of `sentence`, if any.
    static func address(_ sentence: String) -> String? {
        for pattern in [leadAddress, tailAddress] {
            let range = NSRange(sentence.startIndex..., in: sentence)
            if let m = pattern.firstMatch(in: sentence, range: range), let r = Range(m.range(at: 1), in: sentence) {
                let word = String(sentence[r])
                if word.first?.isUppercase == true && !notNames.contains(word.lowercased()) { return word }
            }
        }
        return nil
    }

    /// Words too plain to name the thing they told her ("How was your day?" names nothing).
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
    /// `heldName`: their name as she holds it (nil: none; then no name may address them). `opener`: the thing of theirs a
    /// morning may open with; `ringDay`: the day the line rings (YYYY-MM-DD), what is before it is past.
    public static func check(_ line: String, kind: SpeaksFirstKind, thread: SpeaksFirstThread?, known: Set<String>,
                             closedMorning: Bool = false, heldName: String? = nil, opener: SpeaksFirstOpener? = nil,
                             ringDay: String? = nil) -> Verdict {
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
        if kind == .checkIn { return text == SpeaksFirstCheckIn.text ? .pass(text) : .drop("not the fixed check-in") }
        if found(ownName, text) { return .drop("her own name") }
        let held = heldName?.trimmingCharacters(in: .whitespaces).lowercased() ?? ""
        for s in sentences(text) {
            if let name = address(s), name.lowercased() != held || held.isEmpty { return .drop("not his name") }
        }
        if found(deed, text) { return .drop("deed") }
        if liveWords(text, own: (thread?.text ?? "") + " " + (opener?.text ?? "")) { return .drop("live fact") }
        if found(clock, text) { return .drop("clock time") }
        if found(kind == .morning ? notMorning : notEvening, text) { return .drop("time of day") }
        if kind == .morning {
            if found(wish, text) {
                guard let on = opener?.eventOn, let ringDay, on >= ringDay else { return .drop("a wish for a past event") }
            }
            if let on = opener?.eventOn, let ringDay {
                if on > ringDay && found(today, text) || on == ringDay && found(tomorrow, text) { return .drop("today for another day") }
            }
        }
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
            if let opener {
                // The opener's own thing may be named ("your interview"); any other thing of theirs may not. The past
                // only for a thing whose day is behind the ring, or an undated one (round 3: "How did your exam go?").
                let own = BrainWords.stems(opener.text)
                let behind = opener.eventOn.map { on in ringDay.map { on < $0 } ?? false } ?? true
                if !behind && (found(past, text) || found(howsThe, text)) { return .drop("memory in a morning line") }
                if SpeaksFirstOpening.noThingLine(text) { break }  // round 5: a whole no-thing form, its day for the thing
                let range = NSRange(text.startIndex..., in: text)
                for m in yourThing.matches(in: text, range: range) {
                    guard let r = Range(m.range(at: 1), in: text) else { continue }
                    if BrainWords.stems(String(text[r])).isDisjoint(with: own) { return .drop("memory in a morning line") }
                }
                // The closed version: every other word a greeting or ask word, a known name, or the opener's own.
                let free = said.subtracting(greetingWords).subtracting(askWords).subtracting(nameStems).subtracting(own)
                if closedMorning && !free.isEmpty { return .drop("not a greeting word") }
            } else {
                if found(memory, text) { return .drop("memory in a morning line") }
                if closedMorning && !said.subtracting(greetingWords).subtracting(nameStems).isEmpty { return .drop("not a greeting word") }
            }
        case .followUp:
            guard let thread else { return .drop("no thread") }
            guard text.contains("?") else { return .drop("no question") }
            // It names the thing they told her: one of its content words (stemmed) is in her line.
            let theirs = BrainWords.stems(thread.text)
            let his = theirs.subtracting(MemoryRules.saidWords).subtracting(plainWords)
            // Round 5: her closed no-thing forms ("How did today go?", "How did Saturday go?") name their thing by its
            // day: they pass as whole lines, nothing added.
            if SpeaksFirstOpening.noThingLine(text) { break }
            if said.isDisjoint(with: his) { return .drop("not his thing") }
            // Closed and positive (D-431): every other content word is an ask word or a known name, or the line is
            // dropped; a detail her memory did not give ("the Tuesday one", "with your boss") never passes.
            if !said.subtracting(theirs).subtracting(askWords).subtracting(nameStems).isEmpty { return .drop("not his words") }
        case .checkIn, .asked:
            break  // fixed lines: never her model's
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
/// The switch's one key is `LockScreenWords.keepOffKey` (LockScreenWords.swift), shared with needs-you.
extension LockScreenWords {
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
    /// Why her line was dropped ("" when it passed), for the log: never her words or theirs.
    public var dropped: String
    /// The person's turn came while she wrote: nothing is booked, the slot is tried again later.
    public var yielded = false
    /// Her line before the gate, and the prompt her turn had (phone-eval's speaks_first op reports them; the app logs
    /// neither).
    public var said: [BrainSegment] = []
    public var prompt: [BrainMessage] = []
    /// What the code chose (round 3): the thing, how it stands to the ring day, the form's line.
    public var pick: SpeaksFirstPick?
    /// speaks-up: what the line is about (SpeaksUpTopic), the key of the thing it names, who wrote it ("mind": her
    /// mind inside the frame; "fixed": the fixed plain line), and her lines that failed the check, each with why.
    public var topic: String?
    public var aboutKey: String?
    public var by: String = ""
    public var failed: [SpeaksUpFailed] = []
    /// What her mind said of whether the thing still stands, per candidate read ("" when it was not asked).
    public var standing: [String] = []
    /// The things (source keys) this write read as not standing: closed for the rest of the write-ahead.
    public var closed: [String] = []
}

/// A line her mind wrote that the check dropped, and the rule that dropped it (for the eval's report; the app logs neither).
public struct SpeaksUpFailed: Sendable, Equatable {
    public var line: String
    public var why: String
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

    /// Their talk turns as her memory holds them (newest 400), oldest first.
    public static func heard(_ store: MemoryStore) -> [SpeaksFirstHeard] {
        ((try? store.recentTurns(400)) ?? []).filter { $0.kind == "talk" && !$0.userText.isEmpty }
            .map { SpeaksFirstHeard(text: $0.userText, at: $0.at) }
    }

    /// The things of theirs with a day (facts and threads not settled, one per key), and her memory's due undated thread
    /// on `ringDay` (none when they have been low lately: memory's own rule, read by the peek).
    public static func sources(_ store: MemoryStore, ringDay: String) -> (dated: [SpeaksFirstSource], open: SpeaksFirstSource?) {
        let threads = (try? store.threads()) ?? []
        let settled = Set(threads.filter { $0.state == "settled" }.map(\.key))
        var dated = threads.filter { $0.state != "settled" && !($0.eventOn ?? "").isEmpty }
            .map { SpeaksFirstSource(key: $0.key, text: $0.text, eventOn: $0.eventOn, at: $0.saidAt) }
        let keys = Set(dated.map(\.key))
        dated += ((try? store.facts()) ?? []).filter { !($0.eventOn ?? "").isEmpty && !settled.contains($0.key) && !keys.contains($0.key) }
            .map { SpeaksFirstSource(key: $0.key, text: $0.text, eventOn: $0.eventOn, at: $0.at, learned: $0.kind == "learned") }
        // Round 4: memory's dueThread gives one thread, a dated one first, so an undated thread never came while any
        // dated one was due. Her memory's own rule (MemoryRules.threadDue) is read for the undated ones directly: the
        // oldest open undated thread due on the ring day (1–2 days after they said it). None when they said words of
        // distress in the last day (memory's rule, as its peek reads it).
        var open: SpeaksFirstSource?
        if let day = MemoryDay.fromISO(ringDay), !lowLately(store) {
            open = threads.filter { ($0.eventOn ?? "").isEmpty && MemoryRules.threadDue($0, today: day, zone: store.zone) }
                .min { $0.saidAt < $1.saidAt }
                .map { SpeaksFirstSource(key: $0.key, text: $0.text, eventOn: nil, at: $0.saidAt) }
        }
        return (dated, open)
    }

    /// Words of distress in their talk turns of the last day (MemoryStore's own rule: then no thread is raised).
    static func lowLately(_ store: MemoryStore) -> Bool {
        let now = store.clock()
        return ((try? store.recentTurns(200)) ?? []).contains { $0.kind == "talk" && $0.at >= now - 86400 && MemoryRules.distress.test($0.userText) }
    }

    /// The facts her memory holds, as notes for the called-off read (a fact that says it moved or is off).
    static func notes(_ store: MemoryStore) -> [SpeaksFirstHeard] {
        ((try? store.facts()) ?? []).map { SpeaksFirstHeard(text: $0.text, at: $0.at, key: $0.key, said: $0.kind == "said") }
    }

    /// The days within `SpeaksFirstPlan.eventDays` from `now` that hold a dated thing of theirs she may speak of (their own
    /// sentence, not told, not called off): the plan books its on-the-day morning and the next morning.
    public static func eventDays(_ store: MemoryStore, now: Date, calendar: Calendar) -> [String] {
        let today = SpeaksFirstOpening.iso(now.timeIntervalSince1970, calendar)
        guard let first = MemoryDay.fromISO(today) else { return [] }
        let last = first.adding(days: SpeaksFirstPlan.eventDays).iso
        let found = sources(store, ringDay: today).dated
        let heard = heard(store), notes = notes(store)
        let flagged = (try? store.flaggedFacts()) ?? []
        let flags = (try? store.flaggedTimes()) ?? []
        let days = found.filter { s in
            guard !s.learned, !flagged.contains(s.key), !SpeaksUp.nearFlag(s.at, flags), let on = s.eventOn, on >= today, on <= last else { return false }
            return !SpeaksFirstOpening.calledOff(s, heard: heard, notes: notes, calendar: calendar)
                && !SpeaksFirstOpening.told(s, heard: heard, notes: notes, calendar: calendar)
        }.compactMap(\.eventOn)
        return Array(Set(days)).sorted()
    }

    /// The code's opener for `kind` ringing at `ring` (SpeaksFirstOpening.pick over her memory), or nil.
    public static func pick(_ store: MemoryStore, kind: SpeaksFirstKind, ring: Date, calendar: Calendar, asked: Set<String>,
                            seed: Int) -> SpeaksFirstPick? {
        let found = sources(store, ringDay: SpeaksFirstOpening.iso(ring.timeIntervalSince1970, calendar))
        let people = ((try? store.people()) ?? []).map(\.name)
        return SpeaksFirstOpening.pick(kind: kind, ring: ring, calendar: calendar, dated: found.dated, open: found.open,
                                       heard: heard(store), asked: asked, people: people, notes: notes(store), seed: seed,
                                       care: CareSubjects.read(store))
    }

    /// The thing an evening line at the next evening ring would be about (for the plan: an evening is booked only
    /// when there is one), or nil. The closed rules only; her mind is asked when the line is written.
    public static func eveningThread(_ store: MemoryStore, now: Date, calendar: Calendar, asked: Set<String>,
                                     ledger: SpeaksFirstLedger? = nil) -> SpeaksFirstThread? {
        guard let ring = SpeaksFirstPlan.next(SpeaksFirstPlan.followUpAt, after: now, calendar: calendar),
              let got = SpeaksUpWriter.candidates(store, kind: .followUp, ring: ring, calendar: calendar, asked: asked, ledger: ledger).first,
              let source = got.source else { return nil }
        // the plan's key: one evening a thing and a topic (an evening-before line and the later ask are two)
        return SpeaksFirstThread(key: got.asks ? source.key : source.key + "#" + got.topic.rawValue, text: source.text)
    }

    /// They asked for space, in a turn or a fact her memory holds, and have not started a conversation since.
    public static func askedForSpace(_ store: MemoryStore) -> Bool {
        let facts = ((try? store.facts()) ?? []).map { SpeaksFirstHeard(text: $0.text, at: $0.at) }
        return SpeaksFirstSpace.inForce(heard: heard(store), facts: facts)
    }

    /// Her first word for `slot` (round 3): no model text. The code picks one thing of theirs and the relation, the line
    /// is a fixed form with its words; the gate stays as a backstop (every form passes it by test). Run on her turn
    /// chain as a line that gives way: a turn of theirs that begins meanwhile comes first and nothing is booked. The
    /// line is in neither her history nor her memory until it rings (SpeaksFirstBook.fileRung). `asked`: things
    /// already asked or booked to be asked (the ledger's askedKeys); `seed`: which form (by default the ring day's).
    nonisolated(nonsending)
    public static func write(_ slot: SpeaksFirstSlot, turn: BrainPhoneTurn, now: Date, calendar: Calendar,
                             clock: HourClock, closedMorning: Bool = false, asked: Set<String> = [],
                             seed: Int? = nil, ledger: SpeaksFirstLedger? = nil, closed: Set<String> = []) async -> SpeaksFirstWritten {
        // The check-in is fixed: her model never writes it. It is outside the day's budget.
        if slot.kind == .checkIn { return SpeaksFirstWritten(slot: slot, text: SpeaksFirstCheckIn.text, hers: true, dropped: "") }
        // An asked follow-up: the frame fixed when it was planned (their words, unchanged). It counts toward the 2.
        if slot.kind == .asked { return SpeaksFirstWritten(slot: slot, text: slot.fixed, hers: true, dropped: slot.fixed == nil ? "no line" : "") }
        // A morning after an episode that ended unanswered: fixed too (SpeaksFirstCheckIn.gentleMorning).
        if slot.kind == .morning, let fixed = slot.fixed { return SpeaksFirstWritten(slot: slot, text: fixed, hers: false, dropped: "") }
        let box = UncheckedBox(turn)
        let out = WrittenBox()
        let asked0 = MemoryRules.turnEpoch ?? MemoryRules.forgets
        let yielded = SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: yieldedReason, yielded: true)
        await turn.chain.thenAside {
            await MemoryRules.forgettingAgainIfEmptied(since: asked0) { () async -> Void in
                guard !box.value.memoryClosed else { return }
                if Task.isCancelled { out.set(yielded); return }  // they came while it waited its place
                let session = box.value.session
                guard let store = (session.memory as? MemoryStoreBrainMemory)?.store else {
                    out.set(SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: "no memory")); return
                }
                if SpeaksFirstWriter.askedForSpace(store) {
                    out.set(SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: "asked for space")); return
                }
                // speaks-up (D-27851): the closed rules pick, her mind says whether it stands and writes inside the
                // frame, the check holds her line to their words, and a fixed plain line stands in for one that fails.
                out.set(await SpeaksUpWriter.write(slot, session: session, store: store, calendar: calendar, asked: asked,
                                                   ledger: ledger, seed: seed, closed: closed) ?? yielded)
            }
        }.value
        return out.value ?? SpeaksFirstWritten(slot: slot, text: nil, hers: false, dropped: "memory closed")
    }
}

extension SpeaksFirstWriter {
    /// Round 4: the plan's slots written in order, as the app's write-ahead does: each line's asked thing joins
    /// `asked` before the next is written, so one call never asks about one thing twice (morning and evening).
    nonisolated(nonsending)
    public static func writeAll(_ slots: [SpeaksFirstSlot], turn: BrainPhoneTurn, now: Date, calendar: Calendar,
                                clock: HourClock, asked: Set<String> = [], seed: Int? = nil,
                                ledger: SpeaksFirstLedger? = nil) async -> [SpeaksFirstWritten] {
        var asked = asked
        var ledger = ledger
        var closed = Set<String>()
        var out: [SpeaksFirstWritten] = []
        for slot in slots.sorted(by: { $0.fireDate < $1.fireDate }) {
            let got = await write(slot, turn: turn, now: now, calendar: calendar, clock: clock, asked: asked, seed: seed, ledger: ledger,
                                  closed: closed)
            out.append(got)
            closed.formUnion(got.closed)  // read once as off, moved, done or unsure: no later line of this call names it
            if !got.closed.isEmpty {
                var book = ledger ?? SpeaksFirstLedger()
                book.close(got.closed, at: now)
                ledger = book
            }
            if got.yielded { break }
            if got.text != nil, let key = got.slot.thread?.key { asked.insert(key) }
            // what this call wrote counts for its next line: never two lines about one thing in a day
            if let text = got.text, got.topic != nil {
                var book = ledger ?? SpeaksFirstLedger()
                book.book(SpeaksFirstBooking(identifier: got.slot.identifier, kind: got.slot.kind, fireDate: got.slot.fireDate, hers: got.hers,
                                             threadKey: got.slot.thread?.key, text: text, topic: got.topic, aboutKey: got.aboutKey), now: now)
                ledger = book
            }
        }
        return out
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

    /// The care episode as each turn found it when it began (the lead's re-review of 5cc53ee): newest last, the newest
    /// few only, in memory (a turn does not outlive the app).
    private var episodeAtStart: [(turnId: String, on: Bool, modelOnly: Bool)] = []
    public static let startsKept = 64

    /// Turn `turnId` begins, before its screen tells the door anything: the episode as it stands now is kept for it.
    /// A second call for the same turn keeps the first.
    public func turnBegins(_ turnId: String, at now: Date) {
        lock.withLock {
            guard !episodeAtStart.contains(where: { $0.turnId == turnId }) else { return }
            let ledger = readLocked()
            episodeAtStart.append((turnId, ledger.startedEpisode(at: now), ledger.modelOnly && ledger.careEpisode(at: now)))
            if episodeAtStart.count > Self.startsKept { episodeAtStart.removeFirst(episodeAtStart.count - Self.startsKept) }
        }
    }

    /// The episode a turn's lookups are held by: on if it was on when the turn began or is on now. The turn's own
    /// verdict (a clear typed turn lifts the hold, or answers the check-in) never ends the episode for that
    /// turn; only a later turn finds it ended. A turn not begun here: the episode as it is now.
    /// A flag that starts no episode holds its own turn; one that came with no episode on also holds the lookups of the turns
    /// after it as long as the rules from before care-after do (SpeaksFirstLedger.modelOnly). No turn id: something she starts on her own, which waits through
    /// any flag's episode.
    public func careEpisode(turn turnId: String?, at now: Date, calendar: Calendar = .current) -> Bool {
        lock.withLock {
            let ledger = readLocked()
            guard let turnId else { return ledger.careEpisode(at: now, calendar: calendar) }
            let start = episodeAtStart.last { $0.turnId == turnId }
            return ledger.startedEpisode(at: now, calendar: calendar) || ledger.turnOnly?.contains(turnId) == true
                || ledger.modelOnly && ledger.careEpisode(at: now, calendar: calendar) || start?.on == true || start?.modelOnly == true
        }
    }

    /// Her answer to turn `turnId` is one of the care episode's (her fixed and gentle lines, her mind not asked): only an
    /// episode a phrase started, on now or when the turn began. A flag only a model gave holds her hands (`careEpisode`
    /// above) and not her words (CareNotice.answersWithTheFixedLine).
    public func careWords(turn turnId: String, at now: Date, calendar: Calendar = .current) -> Bool {
        lock.withLock {
            readLocked().startedEpisode(at: now, calendar: calendar) || episodeAtStart.last { $0.turnId == turnId }?.on == true
        }
    }

    /// The same for a use of theirs that has no turn id (a Look with no turn, her prompt's own check).
    public func startedEpisode(at now: Date, calendar: Calendar = .current) -> Bool {
        lock.withLock { readLocked().startedEpisode(at: now, calendar: calendar) }
    }

    /// Turns of Siri and Shortcuts: they are no answer (TurnDoor.Source.care), so she does not ask on them either.
    private var jobs: [String] = []

    /// Turn `turnId` is a job asked for (`.intent`), not their talk with her.
    public func isJob(_ turnId: String) {
        lock.withLock {
            jobs.append(turnId)
            if jobs.count > Self.startsKept { jobs.removeFirst(jobs.count - Self.startsKept) }
        }
    }

    /// SpeaksFirstLedger.askDue, for her turn (BrainPhoneTurn.careAsks).
    public func askDue(turn turnId: String, at now: Date, calendar: Calendar = .current) -> Bool {
        lock.withLock { !jobs.contains(turnId) && readLocked().askDue(at: now, calendar: calendar) }
    }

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

    private var flaggedListeners: [@Sendable () -> Void] = []

    /// Called on every flagged reading, from whatever path told it (the door, a Mac-answered turn, a backup flag): a
    /// care episode starts or goes on. The iPhone's hands drop every reply held for their yes (AgentHeld.forget).
    public func onFlagged(_ listener: @escaping @Sendable () -> Void) { lock.withLock { flaggedListeners.append(listener) } }

    /// A turn of the person's ended. A flag cancels every pending line of hers at once.
    public func turnEnded(_ reading: SpeaksFirstReading, at date: Date, counted: Bool = true, asksSpace: Bool? = nil,
                          source: TurnDoor.Source = .typed, saidAt: Date? = nil, turnOnly: Bool = false,
                          fixedLine: Bool = true, turn: String? = nil, told: Bool = false,
                          calendar: Calendar = .current) {
        guard !CheckupSeal.active else { return }  // her checkup's lines start no care hold and no check-in (R-2200)
        update { $0.turnEnded(reading, at: date, counted: counted, asksSpace: asksSpace, source: source, saidAt: saidAt,
                             turnOnly: turnOnly, fixedLine: fixedLine, turn: turn, told: told, calendar: calendar) }
        let modelOnly = ledger.modelOnly
        if reading == .flagged, told {
            for listener in lock.withLock({ flaggedListeners }) { listener() }  // the check-in stays where the Watch's flag put it
        } else if reading == .flagged {
            for listener in lock.withLock({ flaggedListeners }) { listener() }
            cancelPending(now: date)
        } else if asksSpace == true {
            cancelPending(now: date, keepingCheckIn: !modelOnly)  // they asked for space: only a hard moment's check-in still rings (D-452)
        } else if modelOnly {  // a flag only a model gave: they talked to her, no check-in
            cancel(ledger.pending(at: date).filter { $0.kind == .checkIn }.map(\.identifier), now: date)
        }  // any other turn leaves the check-in as it is (R-27805)
    }

    /// A flag the Watch told (SpeaksFirstLedger.flaggedOnWatch): what waits goes now, as at any flag. The checkup's seal
    /// does not hold it: these are their words, not the checkup's. False when nothing changed.
    @discardableResult
    public func flaggedOnWatch(_ flag: WatchCareFlag, at now: Date, calendar: Calendar = .current) -> Bool {
        guard update({ $0.flaggedOnWatch(flag, at: now, calendar: calendar) }) else { return false }
        for listener in lock.withLock({ flaggedListeners }) { listener() }
        cancelPending(now: now)
        return true
    }

    /// The Watch told turn `id`'s flag before the turn came.
    public func flagTold(_ id: String) -> Bool { ledger.watchFlags?.contains { $0.id == id } == true }

    /// The Mac answered: its scheduler counts again, and the phone's pending lines go. A hard moment's check-in stays:
    /// the Mac sends none, so dropping it here would leave them with no word the next morning (R-27805).
    /// The one after a flag only a model gave goes (SpeaksFirstLedger.modelOnly).
    public func macAnswered(now: Date) { cancelPending(now: now, keepingCheckIn: !ledger.modelOnly) }

    /// Every pending line goes: its request and its words (it never existed). `keepingCheckIn`: the plan's cancel
    /// during a care hold keeps the episode's check-in.
    public func cancelPending(now: Date, keepingCheckIn: Bool = false) {
        let ids = update { $0.cancelPending(at: now, keepingCheckIn: keepingCheckIn) }
        notifier.removePending(ids)
    }

    public func book(_ booking: SpeaksFirstBooking, now: Date, calendar: Calendar = .current) {
        guard !CheckupSeal.active else { return }  // her checkup books no line of hers
        update { $0.book(booking, now: now, calendar: calendar) }
    }

    /// A reply of hers ended with `text` in it, whoever's mind wrote it: when it held her question about how they are
    /// (SpeaksFirstCheckIn.ask) and it was due, she has asked (SpeaksFirstLedger.askedThem).
    public func herReply(_ text: String, at now: Date, calendar: Calendar = .current) {
        guard !CheckupSeal.active, text.contains(SpeaksFirstCheckIn.ask) else { return }
        notifier.removePending(update { $0.askedThem(at: now, calendar: calendar) })
    }

    /// The plan's `cancel`: these pending lines go, request and words (a line an earlier build booked about a thing of
    /// theirs, or one of hers yielding its day to an asked follow-up).
    public func cancel(_ ids: [String], now: Date) {
        guard !ids.isEmpty else { return }
        notifier.removePending(update { $0.cancel(ids, at: now) })
    }

    /// They asked her to ask (phone-hands' reader, kind .askBack): kept for the next plan to book.
    public func add(_ ask: SpeaksFirstAskBack) { update { $0.add(ask) } }

    /// Asks dropped or taken back: gone with their pending request.
    public func dropAsks(_ ids: [String], now: Date) {
        guard !ids.isEmpty else { return }
        notifier.removePending(update { $0.dropAsks(ids, at: now) })
    }

    /// Her memory recorded a move, a call-off or a settle of a thread that shares a content word with an ask's thing,
    /// after the ask: that ask goes silently. Returns the ids dropped.
    @discardableResult
    public func checkAsks(threads: [MemoryThread], now: Date) -> [String] {
        let ids = ledger.waitingAsks(at: now).filter { SpeaksFirstAskBacks.undone($0, threads: threads) != nil }.map(\.id)
        dropAsks(ids, now: now)
        return ids
    }

    /// An order taking an ask back ("don't ask me about the interview", "never mind the check-in"). Returns the ids.
    @discardableResult
    public func takeBack(_ object: String?, now: Date) -> [String] {
        let ids = SpeaksFirstAskBacks.takenBack(object, asks: ledger.waitingAsks(at: now))
        dropAsks(ids, now: now)
        return ids
    }

    /// Their words in a turn: a pending line about a thing they told or called off goes, request and words.
    public func heard(_ words: String, at date: Date, calendar: Calendar) {
        notifier.removePending(update { $0.heard(words, at: date, calendar: calendar) })
    }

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
            // A morning line's day (event titles others may have written) is shown and rung, never kept as words of hers:
            // only her greeting is filed.
            let hers = booking.greeting ?? booking.text
            let raw = booking.raw.isEmpty ? BrainReply.tagged([BrainSegment(hers, BrainRules.defaultEmotion)]) : booking.raw
            session.file(BrainKeptTurn(turnId: booking.identifier, text: SpeaksFirstNotes.note(booking.kind), reply: hers,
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
        // As their turns: a Delete All that comes while this waits or runs forgets what it filed (MemoryRules.turnEpoch).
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
                            sleepMinutes: Int?, events: [CalendarEvent], care: CareSubjects = .none) -> String {
        var parts = [herLine.flatMap { $0.isEmpty ? nil : $0 } ?? MomentText.briefFallback(at: now, calendar: calendar, clock: clock, settings: settings)]
        if settings.healthContext, let sleepMinutes, sleepMinutes > 0 {
            parts.append("You slept \(BrainMoments.sleepText(sleepMinutes)).")
        }
        if settings.calendarContext, let next = CalendarContext.next(events, now: now, limit: 1).first {
            parts.append(NextEventText.line(next, now: now, calendar: calendar, clock: clock, inHerWords: true, care: care) + ".")
        }
        return parts.joined(separator: " ")
    }
}

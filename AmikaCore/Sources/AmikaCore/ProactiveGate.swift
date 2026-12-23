import Foundation

// The one proactive gate (docs/research/REPO_SWEEP_2026-12.md idea #4; ideas from OpenClaw, Omi and Kai, rebuilt here,
// R-017). Everything she says first passes it in code, never in her model: the morning line, follow-ups, the "Did you
// …?" ask, leave-time nudges, and any later kind (recaps, birthdays). It holds a line for a named reason, waits a
// one-shot that falls due when it may not ring, skips a recurring one, and picks the iOS interruption level from need.
//
// - Quiet window: QuietHours' [start, end), overnight allowed, read on the local wall clock (so a clock change moves
//   nothing). A one-shot due inside it waits until the window's end; a recurring one is skipped.
// - Daily budget per LOCAL calendar day (Omi counted by UTC, which let 18 through in one Los Angeles day).
// - Repeats: a per-topic cooldown, and a fingerprint of the words so nothing unchanged is said twice.
// - A call or CarPlay: the card stays, her voice is silent and the spoken part is deferred.
// - A new line replaces an unread one of its kind instead of stacking.
// - R-27805: the fixed check-in after a flagged turn is outside the budget: never held by the gate, and it uses up none
//   of the day's places. Only quiet hours move it (SpeaksFirstPlan.checkInSlot).
// - Ruling D-66001 (review 52 re-check): ONE budget, this one: 2 unprompted lines a local day, for speaks-first, the
//   errands ask and follow-ups (SpeaksFirstPlan.dailyCap reads it, and its plan counts from this ledger). What they
//   switched on themselves (the recaps) is asked for: not counted, still held by quiet hours, care and repeats. The
//   lead's round 3: a date she marks (a birthday, our first day) is hers, unprompted: counted in the 2. A one-shot held until a time is booked at that time (`settle`), not dropped.
// - Reserve, then commit or release (review 52 re-check, MUST 3): a line that passes is reserved (it counts at once,
//   so two bookings cannot both take the last place); it is committed once iOS has taken it, and released when iOS
//   refused it or did not answer in time. A reservation left by a booking that never finished stops counting after
//   `reservationLasts`.
// The person's own reminders, timers and alarms are theirs, not hers: they never pass here.

/// What she would say first.
public enum ProactiveKind: String, Codable, Sendable, CaseIterable {
    case morning, followUp, asked, howItWent, leave, recap, birthday, habit, herNote, herNoteAsked, checkIn
    /// her-morning step 4: she comes to the Lock Screen at the time they chose (LockVisit). Counted (the brief, D-27809).
    case visit
    /// The nightly wind-down as quiet hours start (D-62, BedtimeSchedule): the moment is the point, so the window it
    /// opens does not hold it; a care episode, a snooze and a Focus do.
    case bedtime

    /// Counted in the daily budget. A leave nudge is tied to the calendar they let her read and its time is the point:
    /// it is held only by the quiet window, repeats and a snooze, never by the budget. Ruling D-66001: a recap is asked
    /// for (they switched it on themselves): not counted either. Round 3 (the lead): a date she marks is counted.
    /// Review-53 (D-66001, D-27803): her note or promise the person asked for ("remind me to ...", "ask me tomorrow how it
    /// went") is theirs (`herNoteAsked`): not counted; one only she inferred from her own reply (`herNote`) is.
    /// A hard moment's check-in is not counted: no count blocks it, and it takes no place from another line.
    public var counted: Bool {
        switch self {
        case .leave, .recap, .habit, .herNoteAsked, .bedtime, .checkIn: false
        case .morning, .followUp, .asked, .howItWent, .birthday, .herNote, .visit: true
        }
    }
    /// awake-2 (the lead, 2026-12-23: a made-up day carried 8 of her lines, 4 counted and 4 not): a line that is not
    /// counted still takes room in its day. A counted line passes only while the day's lines, counted or not, are
    /// under the budget; what they asked for is never held by it. The check-in takes no place from another line.
    public var takesRoom: Bool { self != .checkIn }
    /// Held in a care episode. The check-in is the one line an episode allows (R-2200); a leave nudge is practical and
    /// rings plain, as their own reminders do.
    /// Review 52, MUST 2 (ruling D-65701): leave nudges are extras, held in care like the rest. The reminders the person
    /// set never pass this gate and still ring.
    public var heldInCare: Bool { self != .checkIn }
    /// Her own questions and remarks: held as in care after an episode that ended unanswered, until they talk to her
    /// (SpeaksFirstLedger.endedUnanswered). What they asked for and dated facts come back when the episode ends.
    public var heldUntilTheyTalk: Bool {
        switch self {
        case .followUp, .howItWent, .herNote: true
        case .morning, .asked, .leave, .recap, .birthday, .habit, .herNoteAsked, .checkIn, .bedtime, .visit: false
        }
    }
    /// Round 3: a habit's check-in says the same words every day by design: never a repeat, and one habit's line never
    /// replaces another's (each keeps its Done). A date's line names its own person: it replaces no other either.
    /// awake-2: a leave nudge too. Its words are its event's title and time: a class every Tuesday at 6 says the same
    /// words each week, and the repeat rule held every one after the first for a week (found by AwakeSimTests).
    public var repeatsByDesign: Bool { self == .habit || self == .bedtime || self == .leave }
    public var replacesUnread: Bool { self != .habit && self != .birthday && self != .bedtime }
}

/// How much a line needs them now (the iOS interruption level follows).
public enum ProactiveNeed: String, Codable, Sendable {
    /// Nice to know: the Notification Summary may hold it (passive).
    case low
    /// Hers, at its time (active).
    case normal
    /// Late is useless: leave now (time-sensitive). Never critical.
    case timely

    public var interruption: NotificationInterruption {
        switch self {
        case .low: .passive
        case .normal: .active
        case .timely: .timeSensitive
        }
    }
}

public struct ProactiveItem: Sendable, Equatable {
    public var id: String
    public var kind: ProactiveKind
    /// What it is about ("remind:b1", a memory thread key, "leave-…", "morning"): the cooldown's key.
    public var topic: String
    /// Her words as they would show: the fingerprint's source.
    public var text: String
    /// When it would ring.
    public var at: Date
    /// A check that comes round again (the evening recap, the hourly): skipped, not waited, when held by time.
    public var recurring: Bool
    public var need: ProactiveNeed

    public init(id: String, kind: ProactiveKind, topic: String, text: String, at: Date, recurring: Bool = false,
                need: ProactiveNeed = .normal) {
        (self.id, self.kind, self.topic, self.text, self.at, self.recurring, self.need) = (id, kind, topic, text, at, recurring, need)
    }

    /// The words without case, spacing or punctuation, hashed (FNV-1a, stable across launches and platforms).
    public var fingerprint: String { ProactiveGate.fingerprint(text) }
}

/// Why a line was held: one code each, counted for the lab and the tests.
public enum ProactiveHold: String, Codable, Sendable {
    case quietHours = "quiet_hours"
    case duplicate
    case budget
    case snoozed
    case careEpisode = "care_episode"
    case cooldown
    /// Their morning has its one greeting already: a morning line, or her visit to the Lock Screen.
    case greeted
}

public struct ProactiveVerdict: Sendable, Equatable {
    public enum Decision: Sendable, Equatable {
        /// It may ring at `at`, at this level. `voice` false: a call or CarPlay, the card only (her voice deferred).
        case pass(at: Date, interruption: NotificationInterruption, voice: Bool)
        /// A one-shot held until `until` (then checked again), for `reason`.
        case wait(until: Date, reason: ProactiveHold)
        /// Not said, for `reason`.
        case skip(ProactiveHold)
    }

    public var decision: Decision
    /// Unread lines of the same kind this one replaces (their notifications go when it is booked).
    public var replaces: [String]

    public var passes: Bool { if case .pass = decision { return true } else { return false } }
    public var reason: ProactiveHold? {
        switch decision {
        case .pass: nil
        case .wait(_, let r): r
        case .skip(let r): r
        }
    }
}

/// What the gate has let through, kept on the device (cleared by Delete All).
public struct ProactiveLedger: Codable, Sendable, Equatable {
    public struct Entry: Codable, Sendable, Equatable {
        public var id: String
        public var kind: ProactiveKind
        public var topic: String
        public var fingerprint: String
        public var at: Date
        public var read: Bool
        /// When it was reserved and not yet committed (nil: committed; an older ledger's entries read as committed).
        public var reservedAt: Date?
    }

    public var entries: [Entry] = []
    /// A committed entry a reservation under the same id stands over (a line written again): back on its release.
    public var reservedOver: [String: Entry]? = nil
    /// "Snooze her" (1 h, 4 h, 8 h, until 9 AM): nothing of hers rings before this, the check-in excepted.
    public var snoozedUntil: Date?
    /// Holds by reason, for the lab (no words).
    public var holds: [String: Int] = [:]

    public init() {}

    /// A line was booked: it counts from its ring time. Entries older than `ProactiveGate.kept` go.
    public mutating func record(_ item: ProactiveItem, now: Date) {
        entries.removeAll { $0.id == item.id || now.timeIntervalSince($0.at) > ProactiveGate.kept }
        entries.append(Entry(id: item.id, kind: item.kind, topic: item.topic, fingerprint: item.fingerprint, at: item.at, read: false))
    }

    /// A line passed the gate and is being booked: it counts from now (`live`), until it is committed or released.
    public mutating func reserve(_ item: ProactiveItem, now: Date) {
        if let old = entries.first(where: { $0.id == item.id && $0.reservedAt == nil }) {
            var over = reservedOver ?? [:]
            over[item.id] = old
            reservedOver = over
        }
        record(item, now: now)
        entries[entries.count - 1].reservedAt = now
    }

    /// iOS took the booking: it counts for good.
    public mutating func commit(_ id: String) {
        for i in entries.indices where entries[i].id == id { entries[i].reservedAt = nil }
        reservedOver?[id] = nil
    }

    /// iOS refused it or did not answer in time: it does not count; a committed line it was to replace stands again.
    public mutating func release(_ id: String) {
        guard entries.contains(where: { $0.id == id && $0.reservedAt != nil }) else { return }
        entries.removeAll { $0.id == id && $0.reservedAt != nil }
        if let old = reservedOver?[id] { entries.append(old) }
        reservedOver?[id] = nil
    }

    /// What counts at `now`: the committed lines, and the reservations still within `ProactiveGate.reservationLasts`.
    public func live(now: Date) -> [Entry] {
        entries.filter { e in e.reservedAt.map { now.timeIntervalSince($0) <= ProactiveGate.reservationLasts } ?? true }
    }

    /// Ruling D-66001: the one budget's count for the local day of `date` (what SpeaksFirstPlan plans against).
    public func spent(on date: Date, calendar: Calendar, now: Date) -> Int {
        let day = HourlyMute.dayKey(date, calendar: calendar)
        return live(now: now).filter { $0.kind.counted && HourlyMute.dayKey($0.at, calendar: calendar) == day }.count
    }

    /// The lines of `kind` in the morning of `date`'s day (MorningTrigger.wakes): what greets them that morning.
    public func greetings(_ kind: ProactiveKind, on date: Date, calendar: Calendar, now: Date) -> [Entry] {
        let day = HourlyMute.dayKey(date, calendar: calendar)
        return live(now: now).filter {
            $0.kind == kind && HourlyMute.dayKey($0.at, calendar: calendar) == day && MorningTrigger.wakes(at: $0.at, calendar: calendar)
        }
    }

    /// A line was taken back before it rang: it no longer counts.
    public mutating func forget(_ id: String) { entries.removeAll { $0.id == id } }

    /// They opened or saw these lines.
    public mutating func read(_ ids: [String]) {
        for i in entries.indices where ids.contains(entries[i].id) { entries[i].read = true }
    }

    public mutating func held(_ reason: ProactiveHold) { holds[reason.rawValue, default: 0] += 1 }
}

/// What is going on around them now.
public struct ProactivePresence: Sendable, Equatable {
    public var onCall: Bool
    public var carPlay: Bool
    public init(onCall: Bool = false, carPlay: Bool = false) { (self.onCall, self.carPlay) = (onCall, carPlay) }
    public static let free = ProactivePresence()
}

public struct ProactiveGate: Sendable {
    /// Her lines a local calendar day (the steal list's 2, Omi's epic default).
    public static let dailyBudget = 2
    /// The same topic again no sooner than this.
    public static let cooldown: TimeInterval = 4 * 3600
    /// The same words again no sooner than this (in effect never: the ledger keeps a week).
    public static let repeatWindow: TimeInterval = 7 * 86400
    /// How long the ledger keeps an entry.
    public static let kept: TimeInterval = 8 * 86400
    /// A reservation never committed nor released (the app was stopped mid-booking) stops counting after this.
    public static let reservationLasts: TimeInterval = 5 * 60
    /// The snooze presets.
    public enum Snooze: String, CaseIterable, Sendable { case hour1, hours4, hours8, until9 }

    public var quiet: QuietHours
    public var budget: Int
    /// The same topic again no sooner than this (the dial's: ProactiveDial.cooldown; `cooldown` when not given).
    public var topicCooldown: TimeInterval
    public var calendar: Calendar

    public init(quiet: QuietHours, calendar: Calendar, budget: Int = dailyBudget, topicCooldown: TimeInterval = cooldown) {
        (self.quiet, self.calendar, self.budget, self.topicCooldown) = (quiet, calendar, budget, topicCooldown)
    }

    /// The gate's answer for `item`. `careEpisode`: the speaks-first ledger's (a flagged turn's episode or hold).
    public func check(_ item: ProactiveItem, ledger: ProactiveLedger, now: Date, careEpisode: Bool,
                      presence: ProactivePresence = .free) -> ProactiveVerdict {
        let live = ledger.live(now: now)
        let replaces = item.kind.replacesUnread
            ? live.filter { $0.kind == item.kind && !$0.read && $0.id != item.id && $0.at <= now }.map(\.id) : []
        func held(_ reason: ProactiveHold, until: Date?) -> ProactiveVerdict {
            if let until, !item.recurring { return ProactiveVerdict(decision: .wait(until: until, reason: reason), replaces: []) }
            return ProactiveVerdict(decision: .skip(reason), replaces: [])
        }
        // R-2200: the check-in passes, whatever the window, the budget or a snooze.
        if item.kind == .checkIn {
            return ProactiveVerdict(decision: .pass(at: item.at, interruption: .active, voice: false), replaces: [])
        }
        if careEpisode && item.kind.heldInCare { return held(.careEpisode, until: nil) }
        // One greeting a morning. The visit is the one they switched on: it holds the morning line, and takes the place
        // of one still to ring (the app withdraws that once the visit is booked); a line that has rung holds the visit.
        var others = live.filter { $0.id != item.id }
        if item.kind == .morning, !ledger.greetings(.visit, on: item.at, calendar: calendar, now: now).isEmpty { return held(.greeted, until: nil) }
        if item.kind == .visit, MorningTrigger.wakes(at: item.at, calendar: calendar) {
            let lines = ledger.greetings(.morning, on: item.at, calendar: calendar, now: now)
            if lines.contains(where: { $0.at <= now }) { return held(.greeted, until: nil) }
            others.removeAll { o in lines.contains { $0.id == o.id } }
        }
        if !item.kind.repeatsByDesign,
           others.contains(where: { $0.fingerprint == item.fingerprint && abs(item.at.timeIntervalSince($0.at)) < Self.repeatWindow }) {
            return held(.duplicate, until: nil)
        }
        if let until = ledger.snoozedUntil, item.at < until { return held(.snoozed, until: until) }
        if item.kind != .bedtime, quiet.contains(item.at, calendar: calendar) { return held(.quietHours, until: windowEnd(after: item.at)) }
        if let last = others.filter({ $0.topic == item.topic }).map(\.at).filter({ $0 <= item.at }).max(),
           item.at.timeIntervalSince(last) < topicCooldown {
            return held(.cooldown, until: last.addingTimeInterval(topicCooldown))
        }
        if item.kind.counted {
            let day = HourlyMute.dayKey(item.at, calendar: calendar)
            let spent = others.filter { $0.kind.takesRoom && HourlyMute.dayKey($0.at, calendar: calendar) == day }.count
            if spent >= budget { return held(.budget, until: nextDay(after: item.at)) }
        }
        // awake-2 (the lead, 2026-12-23): a line they asked for is never held by the budget, and it takes its room:
        // when its day would then be over, her own counted lines of that day still to ring give way, the latest first
        // (the app withdraws them with the unread ones it replaces). One that has rung cannot be taken back.
        var gone = replaces
        if !item.kind.counted, item.kind.takesRoom {
            let day = HourlyMute.dayKey(item.at, calendar: calendar)
            let same = others.filter { $0.kind.takesRoom && HourlyMute.dayKey($0.at, calendar: calendar) == day }
            let over = same.count + 1 - budget
            if over > 0 {
                gone += same.filter { $0.kind.counted && $0.at > now }.sorted { $0.at > $1.at }.prefix(over).map(\.id)
            }
        }
        let interruption = item.need.interruption
        return ProactiveVerdict(decision: .pass(at: item.at, interruption: interruption, voice: !(presence.onCall || presence.carPlay)),
                                replaces: gone)
    }

    /// Ruling D-66001: a one-shot held until a time is booked at that time, not dropped. The wait is followed (checked
    /// again at its `until`, a few times at most: a budget's next day may fall in the quiet window) to the first time
    /// it may ring, no later than `latest` (past it the line no longer means anything: it is skipped for the reason
    /// that held it). The pass's `at` is when to book it.
    public func settle(_ item: ProactiveItem, ledger: ProactiveLedger, now: Date, careEpisode: Bool,
                       presence: ProactivePresence = .free, latest: Date?) -> ProactiveVerdict {
        var at = item
        var verdict = check(at, ledger: ledger, now: now, careEpisode: careEpisode, presence: presence)
        for _ in 0..<4 {
            guard case .wait(let until, let reason) = verdict.decision else { return verdict }
            if let latest, until > latest { return ProactiveVerdict(decision: .skip(reason), replaces: []) }
            at.at = until
            verdict = check(at, ledger: ledger, now: now, careEpisode: careEpisode, presence: presence)
        }
        if case .wait(_, let reason) = verdict.decision { return ProactiveVerdict(decision: .skip(reason), replaces: []) }
        return verdict
    }

    /// The first moment after `date` that the quiet window is over (its end on the local wall clock; a clock change
    /// that skips that minute gives the next one that exists).
    public func windowEnd(after date: Date) -> Date? {
        calendar.nextDate(after: date, matching: DateComponents(hour: quiet.end.hour, minute: quiet.end.minute, second: 0),
                          matchingPolicy: .nextTime)
    }

    /// The start of the local day after `date`.
    public func nextDay(after date: Date) -> Date? {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))
    }

    /// When a snooze preset ends, from `now`.
    public func snoozeEnd(_ snooze: Snooze, now: Date) -> Date? {
        switch snooze {
        case .hour1: now.addingTimeInterval(3600)
        case .hours4: now.addingTimeInterval(4 * 3600)
        case .hours8: now.addingTimeInterval(8 * 3600)
        case .until9: calendar.nextDate(after: now, matching: DateComponents(hour: 9, minute: 0, second: 0), matchingPolicy: .nextTime)
        }
    }

    public static func fingerprint(_ text: String) -> String {
        let plain = text.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
        var h: UInt64 = 14_695_981_039_346_656_037
        for b in String(String.UnicodeScalarView(plain)).utf8 { h = (h ^ UInt64(b)) &* 1_099_511_628_211 }
        return String(h, radix: 16)
    }
}

extension ProactiveItem {
    /// A speaks-first line as the gate sees it: its kind (a "Did you …?" ask is its own), its thread or kind as the
    /// topic, her words, its ring time. Speaks-first lines are one-shots at their slot.
    public static func speaksFirst(_ slot: SpeaksFirstSlot, text: String) -> ProactiveItem {
        let kind: ProactiveKind
        switch slot.kind {
        case .morning: kind = .morning
        case .followUp: kind = .followUp
        case .checkIn: kind = .checkIn
        case .asked: kind = HowItWent.isOurs(slot.identifier) ? .howItWent : .asked
        }
        return ProactiveItem(id: slot.identifier, kind: kind, topic: slot.thread?.key ?? kind.rawValue, text: text, at: slot.fireDate)
    }

    /// A leave-time nudge: time-sensitive, its event as the topic.
    public static func leave(_ nudge: LeaveNudge, text: String) -> ProactiveItem {
        ProactiveItem(id: nudge.identifier, kind: .leave, topic: "leave-" + nudge.key, text: text, at: nudge.fireAt, need: .timely)
    }
}

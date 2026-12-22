import Foundation

// Heart & rituals (docs/MOMENTS.md): she notices and cares. Three proactive moments:
// - stress check-in: heart rate high for a while while you were still. She says what she noticed and offers a
//   1-minute breathing session. Never a diagnosis (spec 18.2), the health disclaimer once (spec 16.15).
// - morning: the first wrist raise after the night's quiet hours. A short morning brief from the Bridge.
// - bedtime: at the start of quiet hours, a wind-down offer. The only moment allowed inside quiet hours. It is the
//   device's own local notification (D-62, BedtimeSchedule): the Watch's, or the iPhone's with no Watch app.
// Each has its own toggle (default on). The proactive cap (2 a day, every proactive thing together) is counted by the
// Bridge's scheduler only (docs/V15_DESIGN.md section 6): the Watch never keeps a second count of those. The one
// things outside it: a stress check-in the Watch shows by itself (Health Context off, D-49; the Bridge unreachable,
// D-54), once a local day, and the bedtime wind-down. At most 3 moments a day in all. Locally it checks
// only what it can see (toggle, quiet hours, Focus, workout, per-moment cooldown), then asks the Bridge, which
// answers allowed or not. No answer (iPhone or Bridge away) means no moment: missing one is better than spamming.
// The exception (D-54): a stress check-in with Health Context on and no Bridge falls back to the Watch's own.

public enum MomentKind: String, Sendable, Codable, CaseIterable, Equatable {
    case morning, stress, bedtime
}

/// Why a moment did not happen. Raw values travel in moment_push `reason` and the Bridge's /moments/claim answer.
public enum MomentBlock: String, Sendable, Equatable, Codable {
    case off               // its toggle is off
    case quietHours = "quiet_hours"
    case focus
    case workout           // no stress check-in during a workout
    case notNow = "not_now"  // outside its time window (morning after quiet hours, bedtime at their start)
    case cooldown          // the same moment happened too recently
    case capReached = "cap_reached"  // the Bridge's scheduler said no (2 a day)
    case unreachable       // iPhone or Bridge away: no answer, no moment
    case noScheduler = "no_scheduler"  // the Bridge has no scheduler yet (the alerts piece): no answer, no moment
    /// The iPhone's Health Context is off (D-49) and the Watch asked anyway (its settings are behind): not a refusal.
    /// The Watch shows its own check-in.
    case watchOnly = "watch_only"
}

// MARK: - stress check-in rule

/// One heart-rate reading (beats per minute) as HealthKit gives it.
public struct HeartSample: Sendable, Equatable, Codable {
    public var at: Date
    public var bpm: Double

    public init(at: Date, bpm: Double) {
        self.at = at
        self.bpm = bpm
    }
}

/// "Sustained high heart rate while still for N minutes". Not a medical rule: a simple pattern that makes her ask.
/// Every reading in the last `minutes` is at least `thresholdBPM`, the readings cover the window (the first within
/// `coverSlack` of its start, the last within `coverSlack` of now), there are at least `minSamples` of them, the
/// steps over the window are at most `maxSteps` and the active energy at most `maxActiveKcal` (still: cycling has no
/// steps but burns energy), and no workout is running. Unknown steps = not still; unknown energy = not used.
public struct StressRule: Sendable, Equatable, Codable {
    public var thresholdBPM: Double
    public var minutes: Double
    public var maxSteps: Double
    public var minSamples: Int
    public var coverSlack: TimeInterval
    public var maxActiveKcal: Double

    public init(thresholdBPM: Double = 100, minutes: Double = 10, maxSteps: Double = 60, minSamples: Int = 3,
                coverSlack: TimeInterval = 180, maxActiveKcal: Double = 25) {
        self.thresholdBPM = thresholdBPM
        self.minutes = minutes
        self.maxSteps = maxSteps
        self.minSamples = minSamples
        self.coverSlack = coverSlack
        self.maxActiveKcal = maxActiveKcal
    }

    public static let standard = StressRule()

    public var window: TimeInterval { minutes * 60 }

    public func matches(samples: [HeartSample], stepsInWindow: Double?, workoutActive: Bool, now: Date,
                        activeKcalInWindow: Double? = nil) -> Bool {
        guard !workoutActive, let steps = stepsInWindow, steps.isFinite, steps >= 0, steps <= maxSteps else { return false }
        if let kcal = activeKcalInWindow, !kcal.isFinite || kcal > maxActiveKcal { return false }
        let start = now.addingTimeInterval(-window)
        let inWindow = samples.filter { $0.at >= start && $0.at <= now && $0.bpm.isFinite }.sorted { $0.at < $1.at }
        guard inWindow.count >= minSamples, let first = inWindow.first, let last = inWindow.last else { return false }
        guard first.at.timeIntervalSince(start) <= coverSlack, now.timeIntervalSince(last.at) <= coverSlack else { return false }
        return inWindow.allSatisfy { $0.bpm >= thresholdBPM }
    }
}

// MARK: - when each moment may happen

/// What the Watch knows right now. `focus` is false where watchOS gives no Focus API (DeviceState.swift).
public struct MomentConditions: Sendable, Equatable {
    public var now: Date
    public var calendar: Calendar
    public var settings: AmikaSettings
    public var focus: Bool
    public var workoutActive: Bool
    /// When the last workout ended: heart rate stays up for a while after one, which is not a reason to ask.
    public var lastWorkoutEnded: Date?

    public init(now: Date, calendar: Calendar, settings: AmikaSettings, focus: Bool = false, workoutActive: Bool = false,
                lastWorkoutEnded: Date? = nil) {
        self.now = now
        self.calendar = calendar
        self.settings = settings
        self.focus = focus
        self.workoutActive = workoutActive
        self.lastWorkoutEnded = lastWorkoutEnded
    }
}

/// When each moment last happened (a time per kind, for cooldowns). Not a count: the daily cap is the Bridge's.
public struct MomentLedger: Sendable, Equatable, Codable {
    public private(set) var last: [String: Date] = [:]

    public init() {}

    public func lastShown(_ kind: MomentKind) -> Date? { last[kind.rawValue] }

    public mutating func record(_ kind: MomentKind, at date: Date) {
        set(kind.rawValue, date)
    }

    /// A record never moves backwards: an earlier time (the clock was set back since) leaves the later one, so a
    /// day's limit stays on its day. One more than a day ahead was written under a wrong clock and is replaced.
    private mutating func set(_ key: String, _ date: Date) {
        if let old = last[key], Self.ahead(old, of: date) { return }
        last[key] = date
    }

    /// A check-in the Watch showed by itself (D-49, D-54): also the day's check-in, so none is claimed from the Bridge
    /// later that local day (that keeps the day at 3 moments at most: D-62).
    public mutating func recordWatchOwn(_ kind: MomentKind, at date: Date) {
        record(kind, at: date)
        set("\(kind.rawValue)_watch", date)
    }

    public func watchOwn(_ kind: MomentKind, sameDayAs now: Date, calendar: Calendar) -> Bool {
        guard let at = last["\(kind.rawValue)_watch"] else { return false }
        return Self.sameDay(at, as: now, calendar: calendar)
    }

    /// The Bridge refused this moment (the cap, quiet hours, Focus): not asked again that local day (stress).
    public mutating func refuse(_ kind: MomentKind, at date: Date) {
        set("\(kind.rawValue)_refused", date)
    }

    public func refused(_ kind: MomentKind, sameDayAs now: Date, calendar: Calendar) -> Bool {
        guard let at = last["\(kind.rawValue)_refused"] else { return false }
        return Self.sameDay(at, as: now, calendar: calendar)
    }

    /// How far ahead of the clock a record may be and still count: the Watch's clock was set back since.
    public static let clockSetBack: TimeInterval = 24 * 3600

    /// A record ahead of the clock by up to a day: the clock went back, and the record counts as "just now" (a limit
    /// is not opened again by it). Further ahead, the clock was wrong when it was written: ignored.
    public static func ahead(_ at: Date, of now: Date) -> Bool {
        at > now && at.timeIntervalSince(now) <= clockSetBack
    }

    /// The record is on `now`'s local day, or the clock was set back behind it.
    public static func sameDay(_ at: Date, as now: Date, calendar: Calendar) -> Bool {
        ahead(at, of: now) || (at <= now && calendar.isDate(at, inSameDayAs: now))
    }
}

public enum MomentPolicy {
    /// How long the Watch waits for a moment_push before it gives up (MomentsWatch).
    public static let watchWait: TimeInterval = 30
    /// No second stress check-in within 3 hours of the last.
    public static let stressCooldown: TimeInterval = 3 * 3600
    /// No stress check-in in the 30 minutes after a workout ends (recovery heart rate).
    public static let afterWorkout: TimeInterval = 30 * 60
    /// The bedtime wind-down may start in the first 15 minutes of quiet hours, no later.
    public static let bedtimeWindow: TimeInterval = 15 * 60
    /// The morning moment: the first wrist raise in the 4 hours after quiet hours end.
    public static let morningWindow: TimeInterval = 4 * 3600
    /// With quiet hours off, the morning window starts at 05:00 (so 05:00-09:00).
    public static let morningFallbackStart = ClockTime(hour: 5, minute: 0)

    public static func isEnabled(_ kind: MomentKind, _ settings: AmikaSettings) -> Bool {
        switch kind {
        case .morning: settings.momentMorning
        case .stress: settings.momentStress
        case .bedtime: settings.momentBedtime
        }
    }

    /// How long an unanswered ask keeps its id (MomentAskIds): the morning window; half an hour for a stress check-in
    /// (the next pattern after that is a new moment); the bedtime window.
    public static func resendWindow(_ kind: MomentKind) -> TimeInterval {
        switch kind {
        case .morning: morningWindow
        case .stress: 30 * 60
        case .bedtime: bedtimeWindow
        }
    }

    /// D-49: with Health Context off, a stress check-in never reaches the Bridge. The Watch shows the fixed message
    /// itself, at most once a local day (its own limit), and it takes none of the Bridge's 2 shared slots. With Health
    /// Context on it is claimed like any moment.
    public static func stressStaysOnWatch(_ settings: AmikaSettings) -> Bool { !settings.healthContext }

    /// Whether this kind is decided on the Watch alone (nothing is asked): only a stress check-in with Health Context off.
    public static func watchOnly(_ kind: MomentKind, _ settings: AmikaSettings) -> Bool {
        kind == .stress && stressStaysOnWatch(settings)
    }

    /// The push the Watch makes for itself for a Watch-only moment (D-49): the fixed text, never generated.
    public static func watchOnlyPush(_ kind: MomentKind, at now: Date) -> MomentPush? {
        guard kind == .stress else { return nil }
        let id = "watch-\(kind.rawValue)-\(Int(now.timeIntervalSince1970))"
        return MomentPush(id: id, kind: .stress, allowed: true, reason: "", text: MomentText.stressCheckIn,
                          timestamp: now.timeIntervalSince1970)
    }

    /// D-54: with Health Context on, a stress ask the Bridge could not be reached for ("unreachable": the Mac asleep)
    /// falls back to the Watch-only check-in instead of showing nothing. A refusal (the cap, quiet hours) does not.
    /// "watch_only" (the iPhone's Health Context is off, the Watch's not yet) is the same case from the other side.
    public static func fallsBackToWatch(_ push: MomentPush) -> Bool {
        push.kind == .stress && !push.allowed
            && [MomentBlock.unreachable.rawValue, MomentBlock.watchOnly.rawValue].contains(push.reason)
    }

    /// The fallback itself (D-54), for an "unreachable" answer or none at all: D-49's fixed message under the Watch's
    /// own rules as they are now (toggle, Focus, workout, quiet hours, not refused today, and one a local day whoever
    /// showed the first). nil: nothing is shown. The ask keeps its id, so the Bridge's answer, if it comes after
    /// all, is recorded and not shown on top (`handling`, r5 B5).
    public static func watchFallback(_ kind: MomentKind, _ c: MomentConditions, ledger: MomentLedger) -> MomentPush? {
        guard kind == .stress, !stressStaysOnWatch(c.settings) else { return nil }
        var alone = c
        alone.settings.healthContext = false
        guard localBlock(.stress, alone, ledger: ledger) == nil else { return nil }
        return watchOnlyPush(.stress, at: c.now)
    }

    /// How late a proactive push may arrive (after its ask) and still be shown. The morning greeting says the time it
    /// was claimed ("It's 7:05am"): 10 minutes at most (heart review r4, note 3). A stress check-in has no time in it:
    /// its resend window. Bedtime is never asked by the Watch.
    public static let morningPresentLate: TimeInterval = 10 * 60
    public static func presentWindow(_ kind: MomentKind) -> TimeInterval {
        kind == .morning ? morningPresentLate : resendWindow(kind)
    }

    /// What the Watch does with a moment_push for a proactive ask it made at `askedAt` (nil: not an ask of this Watch's,
    /// so nothing). `waiting`: the push came within the Watch's 30 s wait. However late, an answer or a refusal is
    /// recorded (heart review r4, note 1: else the Watch asks again under a new id); it is shown only if allowed and
    /// within `presentWindow`.
    /// `lastShown`: when the ledger last showed this kind. A stress check-in shown since the ask (the Watch's own,
    /// after Health Context went off with the ask still out) is the one for this pattern: the answer is recorded and
    /// not shown on top of it (heart review r5, B5). A morning answer older than `morningPresentLate` by the iPhone's
    /// stamp is not shown either, waiting or not (r5, NB3: it says the time it was made).
    /// `shownByWatch`: the ask's own mark (`MomentAskIds.markShownByWatch`), which holds whatever the clock did in
    /// between; the comparison of times is kept beside it.
    public static func handling(_ push: MomentPush, askedAt: Date?, waiting: Bool, now: Date, lastShown: Date? = nil,
                                shownByWatch: Bool = false) -> (record: Bool, refuse: Bool, present: Bool)? {
        guard let askedAt else { return nil }
        var inTime = waiting || (now >= askedAt && now.timeIntervalSince(askedAt) <= presentWindow(push.kind))
        if push.kind == .stress, shownByWatch { inTime = false }
        if push.kind == .stress, let lastShown, lastShown >= askedAt { inTime = false }
        if oldMorning(push, now: now) { inTime = false }
        return (recordsAnswer(push), recordsRefusal(push), push.allowed && inTime)
    }

    /// An allowed morning answer to a request made more than `morningPresentLate` from now (either way): its "It's
    /// 7:05am" is no longer the time. The stamp is the Watch's own request time, sent back by the iPhone
    /// (`MomentRelay.answer`), so only the Watch's clock is read. No stamp (0): unknown, taken as in time.
    static func oldMorning(_ push: MomentPush, now: Date) -> Bool {
        guard push.kind == .morning, push.allowed, push.timestamp > 0 else { return false }
        return abs(now.timeIntervalSince1970 - push.timestamp) > morningPresentLate
    }

    /// An old copy of a morning answer that came while the Watch waits for the answer to a resend of the same id (the
    /// iPhone's queue delivered it first): not the answer. The Watch keeps waiting for the fresh one (r5, NB3).
    public static func staleAnswer(_ push: MomentPush, waiting: Bool, now: Date) -> Bool {
        waiting && oldMorning(push, now: now)
    }

    /// A refused stress check-in (not "unreachable": the Bridge never answered) is held until the end of the local
    /// day: asking every 5 minutes would tell by its cadence when the heart rate was high (heart review r3, B1).
    /// "off" and "watch_only" are not the Bridge's no either (a toggle, or Health Context, is off on the iPhone and the
    /// Watch's settings are behind): they must not block the Watch's own check-in for the day.
    public static func recordsRefusal(_ push: MomentPush) -> Bool {
        let notRefusals = [MomentBlock.unreachable, .off, .watchOnly].map(\.rawValue)
        return !push.allowed && push.kind == .stress && !notRefusals.contains(push.reason)
    }

    /// In the 4 hours after quiet hours end (05:00 with quiet hours off): the morning greeting's window.
    public static func inMorningWindow(_ c: MomentConditions) -> Bool {
        guard let start = morningStart(before: c.now, c) else { return false }
        return c.now.timeIntervalSince(start) < morningWindow
    }

    /// Whether the Watch's ledger records this answer (so the moment is not asked again in its window). Allowed: yes.
    /// A refused morning: yes, the Bridge answered for today (else every foreground would ask again). "unreachable"
    /// (the Bridge was never asked) and a refused stress check-in (the next pattern may be let through): no.
    public static func recordsAnswer(_ push: MomentPush) -> Bool {
        if push.allowed { return true }
        return push.kind == .morning && push.reason != MomentBlock.unreachable.rawValue
    }

    /// The local check, before asking the Bridge's cap. nil = ask the cap; a block = no moment, nothing asked.
    public static func localBlock(_ kind: MomentKind, _ c: MomentConditions, ledger: MomentLedger) -> MomentBlock? {
        guard isEnabled(kind, c.settings) else { return .off }
        if c.focus { return .focus }
        switch kind {
        case .stress:
            if ledger.refused(.stress, sameDayAs: c.now, calendar: c.calendar) { return .capReached }
            // D-49: Watch-only (Health Context off): one a local day, the Watch's own limit.
            // A clock set back does not open it again (MomentLedger.sameDay).
            if stressStaysOnWatch(c.settings), let last = ledger.lastShown(.stress),
               MomentLedger.sameDay(last, as: c.now, calendar: c.calendar) { return .capReached }
            if c.workoutActive { return .workout }
            if let ended = c.lastWorkoutEnded, c.now >= ended, c.now.timeIntervalSince(ended) < afterWorkout { return .workout }
            if c.settings.quietHours.contains(c.now, calendar: c.calendar) { return .quietHours }
            if let last = ledger.lastShown(.stress),
               (c.now >= last && c.now.timeIntervalSince(last) < stressCooldown) || MomentLedger.ahead(last, of: c.now) { return .cooldown }
            if ledger.watchOwn(.stress, sameDayAs: c.now, calendar: c.calendar) { return .capReached }
        case .morning:
            if c.settings.quietHours.contains(c.now, calendar: c.calendar) { return .quietHours }
            guard let start = morningStart(before: c.now, c), c.now.timeIntervalSince(start) < morningWindow else { return .notNow }
            if let last = ledger.lastShown(.morning), last >= start, last <= c.now || MomentLedger.ahead(last, of: c.now) { return .cooldown }
        case .bedtime:
            guard let start = bedtimeStart(atOrBefore: c.now, c), c.now.timeIntervalSince(start) < bedtimeWindow else { return .notNow }
            if let last = ledger.lastShown(.bedtime), last >= start, last <= c.now { return .cooldown }
        }
        return nil
    }

    /// The final answer: the local check first; then the Bridge's (nil = no answer came back).
    public static func decide(local: MomentBlock?, capAllowed: Bool?) -> MomentBlock? {
        if let local { return local }
        guard let capAllowed else { return .unreachable }
        return capAllowed ? nil : .capReached
    }

    /// The latest quiet-hours start at or before `now` (today's or yesterday's), in the user's calendar. nil when quiet
    /// hours are off or empty. On a spring-forward night a start inside the missing hour moves to the next valid time.
    public static func bedtimeStart(atOrBefore now: Date, _ c: MomentConditions) -> Date? {
        let q = c.settings.quietHours
        guard q.enabled, q.start != q.end else { return nil }
        return latest(q.start, atOrBefore: now, calendar: c.calendar)
    }

    /// The next quiet-hours start after `now` (where the device's own wind-down notice falls next: D-62).
    public static func nextBedtime(after now: Date, settings: AmikaSettings, calendar: Calendar) -> Date? {
        let q = settings.quietHours
        guard settings.momentBedtime, q.enabled, q.start != q.end else { return nil }
        let day = calendar.startOfDay(for: now)
        for offset in 0...2 {
            guard let d = calendar.date(byAdding: .day, value: offset, to: day),
                  let t = at(q.start, on: d, calendar: calendar), t > now else { continue }
            return t
        }
        return nil
    }

    /// When the morning began: the latest quiet-hours end at or before now (or 05:00 with quiet hours off).
    static func morningStart(before now: Date, _ c: MomentConditions) -> Date? {
        let q = c.settings.quietHours
        let edge = (q.enabled && q.start != q.end) ? q.end : morningFallbackStart
        return latest(edge, atOrBefore: now, calendar: c.calendar)
    }

    static func at(_ time: ClockTime, on day: Date, calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day, matchingPolicy: .nextTime,
                      repeatedTimePolicy: .first, direction: .forward)
    }

    static func latest(_ time: ClockTime, atOrBefore now: Date, calendar: Calendar) -> Date? {
        let today = calendar.startOfDay(for: now)
        for offset in [0, -1, -2] {
            guard let d = calendar.date(byAdding: .day, value: offset, to: today),
                  let t = at(time, on: d, calendar: calendar), t <= now else { continue }
            return t
        }
        return nil
    }
}

// MARK: - what she says (never a diagnosis)

public enum MomentText {
    /// The stress check-in: what she noticed, and an offer. No diagnosis, no "you are stressed" (spec 18.2).
    public static let stressCheckIn = "Your heart rate has been high for a while and you've been still. Want to breathe with me for a minute?"
    /// Spec 16.15, shown once, before the first stress check-in.
    public static let healthDisclaimer = "Amika is an AI companion, not a medical professional. Her health comments are not medical advice. If you're worried about your health, please talk to a doctor."
    public static let bedtime = "Quiet hours are starting. Want to breathe with me for a minute before bed?"
    public static let breathingDone = "Nice. That was one minute."

    /// The morning line when the Bridge can't be reached: the time only, from the Watch.
    public static func morningFallback(at date: Date, calendar: Calendar, clock: HourClock) -> String {
        "Good morning. It's \(TimeText.spoken(date, calendar: calendar, clock: clock))."
    }

    /// The Watch's own brief with no Bridge: good morning only in the morning window, else "Hi." (as the Bridge's).
    public static func briefFallback(at date: Date, calendar: Calendar, clock: HourClock, settings: AmikaSettings) -> String {
        let morning = MomentPolicy.inMorningWindow(MomentConditions(now: date, calendar: calendar, settings: settings))
        return morning ? morningFallback(at: date, calendar: calendar, clock: clock)
            : "Hi. It's \(TimeText.spoken(date, calendar: calendar, clock: clock))."
    }

    /// The iPhone's Settings > Moments footer. At most 3 a day in all (D-62): the morning greeting and the heart
    /// check-in within the Bridge's shared 2, or the check-in from the Watch itself once a day (D-49, D-54; it is then
    /// the day's check-in), plus the device's bedtime wind-down.
    public static let limitFooter = "At most 3 moments a day. The morning greeting and the heart check-in share 2 a day with Amika's other alerts; with Health Context off, or when Amika's computer can't be reached, the heart check-in comes from your Watch itself, once a day. The bedtime wind-down comes from your Watch (your iPhone without the Watch app) as quiet hours start. Apart from that, nothing comes in quiet hours or in Focus, and the heart check-in waits while you are moving and for 30 minutes after a workout. The heart check-in says what Amika noticed and offers a minute of breathing. It is not medical advice."

    /// Words a stress check-in must never use (tested): she notices, she does not diagnose.
    public static let diagnosisWords = ["stress", "anxiety", "anxious", "panic", "attack", "arrhythmia", "condition",
                                        "disease", "symptom", "diagnos", "abnormal", "dangerous"]
}

/// Spec 16.15: the health disclaimer, shown once (the Watch remembers it was shown).
public enum HealthDisclaimer {
    public static func shouldShow(alreadyShown: Bool, kind: MomentKind) -> Bool {
        kind == .stress && !alreadyShown
    }
}

// MARK: - breathing (data, so it is tested here and the Watch only plays it)

public enum BreathPhase: String, Sendable, Equatable, Codable {
    case inhale, hold, exhale

    public var label: String {
        switch self {
        case .inhale: "Breathe in"
        case .hold: "Hold"
        case .exhale: "Breathe out"
        }
    }

    /// The watchOS haptic at the start of the phase (WKHapticType by name; the Watch maps it).
    public var haptic: BreathHaptic {
        switch self {
        case .inhale: .directionUp
        case .hold: .click
        case .exhale: .directionDown
        }
    }
}

public enum BreathHaptic: String, Sendable, Equatable, Codable {
    case directionUp, directionDown, click, success
}

public struct BreathStep: Sendable, Equatable, Codable {
    public var phase: BreathPhase
    public var seconds: Double

    public init(_ phase: BreathPhase, _ seconds: Double) {
        self.phase = phase
        self.seconds = seconds
    }
}

/// One haptic at a time offset from the start.
public struct BreathCue: Sendable, Equatable {
    public var at: TimeInterval
    public var phase: BreathPhase?  // nil for the closing cue
    public var haptic: BreathHaptic
}

/// Where the session is at `elapsed` seconds.
public struct BreathMoment: Sendable, Equatable {
    public var phase: BreathPhase
    /// 0...1 through the current phase.
    public var progress: Double
    public var cycle: Int
    /// The ring's size, 0.5 (empty lungs) ... 1.0 (full). Under Reduce Motion the Watch keeps it still.
    public var ringScale: Double
}

/// The 1-minute guided breathing session: in 4 s, out 6 s (6 breaths a minute), repeated to fill `total`.
public struct BreathingPattern: Sendable, Equatable, Codable {
    public var steps: [BreathStep]
    public var total: TimeInterval

    public init(steps: [BreathStep], total: TimeInterval) {
        self.steps = steps.filter { $0.seconds > 0 }
        self.total = max(0, total)
    }

    public static let standard = BreathingPattern(steps: [BreathStep(.inhale, 4), BreathStep(.exhale, 6)], total: 60)
    /// UI tests (-AmikaUITest): the same shape, 6 s in all.
    public static let uiTest = BreathingPattern(steps: [BreathStep(.inhale, 1), BreathStep(.exhale, 2)], total: 6)

    public var cycleLength: TimeInterval { steps.reduce(0) { $0 + $1.seconds } }
    public var cycles: Int { cycleLength > 0 ? Int((total / cycleLength).rounded(.up)) : 0 }

    /// Every haptic of the session in order: one at each phase start, then `success` at the end.
    public var cues: [BreathCue] {
        guard cycleLength > 0 else { return [] }
        var out: [BreathCue] = []
        var t: TimeInterval = 0
        while t < total - 0.0001 {
            for step in steps where t < total - 0.0001 {
                out.append(BreathCue(at: t, phase: step.phase, haptic: step.phase.haptic))
                t += step.seconds
            }
        }
        out.append(BreathCue(at: total, phase: nil, haptic: .success))
        return out
    }

    /// nil once the session is over (elapsed >= total) or before it starts.
    public func moment(at elapsed: TimeInterval) -> BreathMoment? {
        guard elapsed >= 0, elapsed < total, cycleLength > 0 else { return nil }
        let cycle = Int(elapsed / cycleLength)
        var t = elapsed - Double(cycle) * cycleLength
        var scale = 0.5
        for step in steps {
            if t < step.seconds {
                let p = t / step.seconds
                switch step.phase {
                case .inhale: scale = 0.5 + 0.5 * p
                case .hold: break
                case .exhale: scale = 1.0 - 0.5 * p
                }
                return BreathMoment(phase: step.phase, progress: p, cycle: cycle, ringScale: scale)
            }
            if step.phase == .inhale { scale = 1.0 } else if step.phase == .exhale { scale = 0.5 }
            t -= step.seconds
        }
        return nil
    }
}

/// How the session is presented. Voice is never used (works with Voice off); Reduce Motion keeps the ring still and
/// the haptics on; the global haptics switch is respected, and then the text alone guides.
public struct BreathingPresentation: Sendable, Equatable {
    public var animate: Bool
    public var haptics: Bool
    public var speaks: Bool

    public init(reduceMotion: Bool, settings: AmikaSettings) {
        animate = !reduceMotion
        haptics = settings.haptics
        speaks = false
    }
}

// MARK: - WatchConnectivity payloads (moment_request Watch -> iPhone, moment_push iPhone -> Watch)

public struct MomentAsk: Sendable, Equatable {
    public var id: String
    public var kind: MomentKind
    public var timestamp: TimeInterval
    /// Last night's sleep, minutes, only for the morning moment and only with Health Context on.
    public var sleepMinutes: Int?
    /// The user opened it (the morning brief on demand): not proactive, the cap is not asked.
    public var onDemand: Bool

    public init(id: String, kind: MomentKind, timestamp: TimeInterval, sleepMinutes: Int? = nil, onDemand: Bool = false) {
        self.id = id
        self.kind = kind
        self.timestamp = timestamp
        self.sleepMinutes = sleepMinutes
        self.onDemand = onDemand
    }
}

public struct MomentPush: Sendable, Equatable, Identifiable {
    public var id: String
    public var kind: MomentKind
    public var allowed: Bool
    /// A MomentBlock raw value when not allowed ("" when allowed).
    public var reason: String
    public var text: String
    public var timestamp: TimeInterval

    public init(id: String, kind: MomentKind, allowed: Bool, reason: String, text: String, timestamp: TimeInterval) {
        self.id = id
        self.kind = kind
        self.allowed = allowed
        self.reason = reason
        self.text = text
        self.timestamp = timestamp
    }

    public var block: MomentBlock? { allowed ? nil : (MomentBlock(rawValue: reason) ?? .capReached) }
}

extension WCMessage {
    func momentsDictionary() -> [String: Any]? {
        switch self {
        case .momentRequest(let m):
            var d: [String: Any] = ["id": m.id, "kind": m.kind.rawValue, "timestamp": m.timestamp, "on_demand": m.onDemand]
            if let s = m.sleepMinutes { d["sleep_minutes"] = s }
            return d
        case .momentPush(let m):
            return ["id": m.id, "kind": m.kind.rawValue, "allowed": m.allowed, "reason": m.reason, "text": m.text,
                    "timestamp": m.timestamp]
        default:
            return nil
        }
    }

    /// nil: not a moments type. .some(nil): a moments type with a required key missing.
    static func momentsMessage(type: String, _ d: [String: Any]) -> WCMessage?? {
        let r = Reader(d)
        let id = r.string("id") ?? ""
        let ts = r.double("timestamp") ?? 0
        switch type {
        case "moment_request":
            guard !id.isEmpty, let kind = r.string("kind").flatMap(MomentKind.init(rawValue:)) else { return .some(nil) }
            let sleep = r.int("sleep_minutes").flatMap { (0...1440).contains($0) ? $0 : nil }
            return .some(.momentRequest(MomentAsk(id: id, kind: kind, timestamp: ts, sleepMinutes: sleep,
                                                  onDemand: r.bool("on_demand") ?? false)))
        case "moment_push":
            guard !id.isEmpty, let kind = r.string("kind").flatMap(MomentKind.init(rawValue:)) else { return .some(nil) }
            return .some(.momentPush(MomentPush(id: id, kind: kind, allowed: r.bool("allowed") ?? false,
                                                reason: r.string("reason") ?? "", text: r.string("text") ?? "", timestamp: ts)))
        default:
            return nil
        }
    }
}

// MARK: - Bridge (bridge/moments.py): POST /moments/claim, GET /moments/morning

public struct MomentClaimRequest: Codable, Sendable, Equatable {
    public var id: String
    public var kind: String
    public var sleepMinutes: Int?

    enum CodingKeys: String, CodingKey { case id, kind, sleepMinutes = "sleep_minutes" }

    public init(_ ask: MomentAsk) {
        id = ask.id
        kind = ask.kind.rawValue
        sleepMinutes = ask.kind == .morning ? ask.sleepMinutes : nil
    }
}

/// The Bridge's answer. `text` is what she says (the morning brief, or the fixed stress / bedtime line).
public struct MomentClaimResponse: Codable, Sendable, Equatable {
    public var id: String
    public var kind: String
    public var allowed: Bool
    public var reason: String
    public var text: String

    public init(id: String, kind: String, allowed: Bool, reason: String, text: String) {
        self.id = id
        self.kind = kind
        self.allowed = allowed
        self.reason = reason
        self.text = text
    }

    public func push(at timestamp: TimeInterval) -> MomentPush? {
        guard let kind = MomentKind(rawValue: kind) else { return nil }
        return MomentPush(id: id, kind: kind, allowed: allowed, reason: reason, text: text, timestamp: timestamp)
    }
}

/// GET /moments/morning: the morning brief on demand (the user opened it: not proactive, not counted).
public struct MorningBrief: Codable, Sendable, Equatable {
    public var text: String
    public var time: String
    public var sleepMinutes: Int?
    public var needsReplyCount: Int
    public var firstItem: String?
    public var firstApproval: String?
    /// true when OpenAmika wrote it in her own words; false for the Bridge's template.
    public var voiced: Bool

    enum CodingKeys: String, CodingKey {
        case text, time, voiced
        case sleepMinutes = "sleep_minutes", needsReplyCount = "needs_reply_count", firstItem = "first_item"
        case firstApproval = "first_approval"
    }
}

// MARK: - settings toggles (appended to AmikaSettings; default on)

/// A Bool that decodes as true when its key is missing (settings saved before the moments existed).
@propertyWrapper
public struct DefaultOn: Codable, Sendable, Equatable {
    public var wrappedValue: Bool

    public init(wrappedValue: Bool = true) {
        self.wrappedValue = wrappedValue
    }

    public init(from decoder: Decoder) throws {
        wrappedValue = (try? decoder.singleValueContainer().decode(Bool.self)) ?? true
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(wrappedValue)
    }
}

extension KeyedDecodingContainer {
    public func decode(_ type: DefaultOn.Type, forKey key: Key) throws -> DefaultOn {
        (try? decodeIfPresent(type, forKey: key)) ?? DefaultOn()
    }
}

extension AmikaSettings {
    /// Settings Sync keys for the moment toggles (Phone -> Watch and Phone -> Bridge).
    public static let momentKeys = ["moment_morning_enabled", "moment_stress_enabled", "moment_bedtime_enabled"]

    func momentsDictionary() -> [String: Any] {
        ["moment_morning_enabled": momentMorning, "moment_stress_enabled": momentStress,
         "moment_bedtime_enabled": momentBedtime]
    }

    mutating func readMoments(_ r: Reader) {
        momentMorning = r.bool("moment_morning_enabled") ?? momentMorning
        momentStress = r.bool("moment_stress_enabled") ?? momentStress
        momentBedtime = r.bool("moment_bedtime_enabled") ?? momentBedtime
    }
}

// MARK: - sleep (the morning brief's "you slept 7h 12m")

public enum SleepTotal {
    /// Minutes asleep from HealthKit's asleep intervals, overlaps counted once (several sources can record the same
    /// night). Intervals that are empty or reversed are ignored. nil when there are none.
    public static func minutes(_ intervals: [(start: Date, end: Date)]) -> Int? {
        let valid = intervals.filter { $0.end > $0.start }.sorted { $0.start < $1.start }
        guard !valid.isEmpty else { return nil }
        var total: TimeInterval = 0
        var current = valid[0]
        for next in valid.dropFirst() {
            if next.start <= current.end {
                current.end = max(current.end, next.end)
            } else {
                total += current.end.timeIntervalSince(current.start)
                current = next
            }
        }
        total += current.end.timeIntervalSince(current.start)
        return min(1440, Int((total / 60).rounded()))
    }
}


// MARK: - the iPhone relay (moment_request -> Bridge -> moment_push; health_update -> /health-context)

public enum MomentRelay {
    /// One moment_request, one moment_push. On demand: the morning brief (GET /moments/morning, not counted).
    /// Otherwise the claim (POST /moments/claim: the Bridge's scheduler decides). Any failure answers "not allowed,
    /// unreachable": the Watch shows nothing (it fails closed), except the on-demand brief, which falls back to the time.
    /// Runs on the caller's actor (#isolation), so the iPhone's main-actor closures need not be Sendable.
    public static func answer(_ ask: MomentAsk, now: Date, settings: AmikaSettings,
                              claim: (MomentClaimRequest) async throws -> MomentClaimResponse,
                              morning: () async throws -> MorningBrief,
                              isolation: isolated (any Actor)? = #isolation) async -> MomentPush {
        // The push carries the time of the request it answers, on the Watch's clock (the iPhone's own when the
        // request has none): the Watch tells an old answer from a fresh one without comparing two clocks (N6).
        let stamp = ask.timestamp > 0 ? ask.timestamp : now.timeIntervalSince1970
        let refused = MomentPush(id: ask.id, kind: ask.kind, allowed: false, reason: MomentBlock.unreachable.rawValue, text: "",
                                 timestamp: stamp)
        // D-49: with Health Context off a stress check-in never reaches the Bridge (the Watch does not ask; one whose
        // settings are behind does, and nothing is sent on).
        if MomentPolicy.watchOnly(ask.kind, settings) {
            // "off" when the check-in itself is switched off here; else "watch_only": the Watch shows its own.
            let reason: MomentBlock = MomentPolicy.isEnabled(ask.kind, settings) ? .watchOnly : .off
            return MomentPush(id: ask.id, kind: ask.kind, allowed: false, reason: reason.rawValue, text: "", timestamp: stamp)
        }
        if ask.kind == .stress, !MomentPolicy.isEnabled(.stress, settings) {  // switched off here, the Watch is behind
            return MomentPush(id: ask.id, kind: ask.kind, allowed: false, reason: MomentBlock.off.rawValue, text: "", timestamp: stamp)
        }
        if ask.onDemand {
            guard ask.kind == .morning, let brief = try? await morning() else { return refused }
            return MomentPush(id: ask.id, kind: .morning, allowed: true, reason: "", text: brief.text, timestamp: stamp)
        }
        guard let response = try? await claim(MomentClaimRequest(ask)), response.id == ask.id,
              var push = response.push(at: stamp), push.kind == ask.kind else { return refused }
        if !push.allowed { push.text = "" }
        return push
    }

    /// health_update from the Watch goes on to the Bridge's /health-context only with Health Context on (spec 2.7).
    public static func healthContext(_ update: HealthUpdate, settings: AmikaSettings) -> HealthContextRequest? {
        guard settings.healthContext else { return nil }
        return HealthContextRequest(heartRate: update.heartRate, stepsToday: update.stepsToday, workoutActive: update.workoutActive,
                                    workoutType: update.workoutType)
    }
}

// MARK: - exercise vs Companion Mode

/// Amika's own Companion Mode (voice at :00, docs/VOICE.md) runs an HKWorkoutSession only to keep the Watch awake.
/// The user is not exercising: it must not block the heart check-in, nor count as a workout anywhere in Moments.
public enum ExerciseSignal {
    /// A workout session counts as exercise unless it is Companion Mode's.
    public static func exercising(workoutSessionActive: Bool, companionModeActive: Bool) -> Bool {
        workoutSessionActive && !companionModeActive
    }

    /// The end of the latest saved workout, for the 30-minute block after one. A workout Amika saved herself is not
    /// exercise (Companion Mode saves none today; this guards a later change).
    public static func workoutEnd(_ end: Date?, savedByAmika: Bool) -> Date? {
        savedByAmika ? nil : end
    }

    /// A saved workout was seen (background delivery is hourly, so maybe long after it ended). `lastEnded` always
    /// moves forward to it, so the 30-minute block holds however late it was seen; `tellPhone` only for a fresh one
    /// (ended in the last 15 minutes: the spec 4.8 health update).
    public static func saved(_ ended: Date, previous: Date?, now: Date) -> (lastEnded: Date, tellPhone: Bool) {
        (max(ended, previous ?? ended), now.timeIntervalSince(ended) < 15 * 60)
    }
}

/// The id each proactive ask goes under. While an ask is unanswered (its moment_push lost: the wrist went down), the
/// next ask of the same kind within `MomentPolicy.resendWindow` reuses its id, so the Bridge answers from its memory
/// (ClaimMemory) and does not count it again. A push that comes late for a pending id is still taken.
public struct MomentAskIds: Sendable, Equatable, Codable {
    /// One ask: its id, kind and when it was first made. Saved by the Watch, so asks survive a relaunch (r5, NB1).
    struct Entry: Sendable, Equatable, Codable {
        var id: String
        var kind: String
        var at: Date

        var momentKind: MomentKind? { MomentKind(rawValue: kind) }
    }

    /// The unanswered ask per kind (keyed by the kind's raw value).
    private var open: [String: Entry] = [:]
    /// Every proactive id asked and not yet answered, however old (the last `askedLimit`): a refusal that comes back
    /// hours late is still recorded (heart review r4, note 1).
    private var asked: [Entry] = []
    public static let askedLimit = 16
    /// Ids of asks still out that the Watch answered itself (its own check-in was shown for them): their answer, when
    /// it comes, is not shown on top. A mark, not a time: a clock step in between changes nothing.
    private var shown: Set<String> = []

    public init() {}

    enum CodingKeys: String, CodingKey { case open, asked, shown }

    /// Entries of a kind this build does not know are dropped: saved data never stops the app.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let savedOpen = (try? c.decodeIfPresent([String: Entry].self, forKey: .open)) ?? [:]
        let savedAsked = (try? c.decodeIfPresent([Entry].self, forKey: .asked)) ?? []
        open = savedOpen.filter { $0.value.momentKind != nil && $0.value.kind == $0.key && !$0.value.id.isEmpty }
        asked = Array(savedAsked.filter { $0.momentKind != nil && !$0.id.isEmpty }.suffix(Self.askedLimit))
        let savedShown = (try? c.decodeIfPresent(Set<String>.self, forKey: .shown)) ?? []
        shown = savedShown.intersection(asked.map(\.id))
    }

    /// The Watch showed its own moment of this kind: every ask of the kind still out is answered by it.
    public mutating func markShownByWatch(_ kind: MomentKind) {
        shown.formUnion(asked.filter { $0.kind == kind.rawValue }.map(\.id))
    }

    public func shownByWatch(_ id: String) -> Bool { shown.contains(id) }

    public mutating func id(for kind: MomentKind, now: Date, make: () -> String) -> String {
        if let pending = open[kind.rawValue], now >= pending.at,
           now.timeIntervalSince(pending.at) <= MomentPolicy.resendWindow(kind) {
            return pending.id
        }
        let fresh = Entry(id: make(), kind: kind.rawValue, at: now)
        open[kind.rawValue] = fresh
        asked.append(fresh)
        if asked.count > Self.askedLimit { asked.removeFirst(asked.count - Self.askedLimit) }
        shown.formIntersection(asked.map(\.id))
        return fresh.id
    }

    /// The kind and ask time of an id this Watch asked and has no answer for yet, at any age.
    public func asked(_ id: String) -> (kind: MomentKind, at: Date)? {
        guard let entry = asked.last(where: { $0.id == id }), let kind = entry.momentKind else { return nil }
        return (kind, entry.at)
    }

    /// The kind of a pending (unanswered) id still within its resend window at `now`, or nil: a push that comes back
    /// hours later is not shown (heart review r3, B2).
    public func pending(_ id: String, now: Date) -> MomentKind? {
        guard let ask = open.values.first(where: { $0.id == id }), let kind = ask.momentKind else { return nil }
        return now >= ask.at && now.timeIntervalSince(ask.at) <= MomentPolicy.resendWindow(kind) ? kind : nil
    }

    public mutating func answered(_ id: String) {
        open = open.filter { $0.value.id != id }
        asked.removeAll { $0.id == id }
        shown.remove(id)
    }
}

/// `amika://moment/<kind>`: the bedtime wind-down's link (bridge/moments.py BEDTIME_DEEP_LINK). On the Watch it opens
/// the moment (her line and Breathe); on the iPhone the alerts piece's DeepLink opens Amika's tab.
public enum MomentLink {
    public static let bedtime = "amika://moment/bedtime"

    public static func kind(for url: URL) -> MomentKind? {
        guard url.scheme?.lowercased() == "amika", url.host?.lowercased() == "moment" else { return nil }
        return MomentKind(rawValue: url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased())
    }

    /// The deep link of a tapped notification (`userInfo["deep_link"]`, as the alerts piece posts it), if any.
    public static func url(fromUserInfo info: [AnyHashable: Any]) -> URL? {
        (info["deep_link"] as? String).flatMap(URL.init(string:))
    }

    /// What the Watch shows for an opened link: bedtime or morning, never a stress check-in (only the Watch's own rule
    /// starts one). The user opened it, so it is allowed and not counted.
    public static func push(for kind: MomentKind, at timestamp: TimeInterval) -> MomentPush? {
        switch kind {
        case .bedtime:
            MomentPush(id: "link-bedtime", kind: .bedtime, allowed: true, reason: "", text: MomentText.bedtime, timestamp: timestamp)
        case .morning, .stress:
            nil
        }
    }
}

// MARK: - D-62: the bedtime wind-down, a local notification of the device

/// The wind-down as the device schedules it: every night at `hour`:`minute` (the start of quiet hours), the fixed
/// text, the Breathe link. The iPhone turns it into one repeating calendar notification under
/// `identifier`, the Watch into one for a single night its iPhone's gate passed (WindDownWord).
public struct BedtimeNotice: Sendable, Equatable {
    /// One request, replaced on every re-plan; `MomentNotifications.prefix`, so the Watch's wipe removes it.
    public static let identifier = MomentNotifications.prefix + "bedtime"

    public var hour: Int
    public var minute: Int
    public var title: String
    public var body: String
    public var deepLink: String

    public init(hour: Int, minute: Int, title: String = "Amika", body: String = MomentText.bedtime,
                deepLink: String = MomentLink.bedtime) {
        self.hour = hour
        self.minute = minute
        self.title = title
        self.body = body
        self.deepLink = deepLink
    }

    /// As the alerts piece posts links: a tap opens the moment (Watch) or Amika's tab (iPhone).
    public var userInfo: [String: String] { ["deep_link": deepLink] }

    /// nil: every night (one request, `identifier`). 1...7 (Calendar's weekday): that weekday only, one of the six
    /// requests of a plan that leaves tonight out (BedtimeSchedule.plan, review NB4).
    public var weekday: Int?
    /// The Watch's: this one night only, the one the iPhone's gate passed (WindDownWord). nil: it repeats.
    public var once: Date?

    /// The request this notice is pending under.
    public var requestIdentifier: String {
        weekday.map { BedtimeNotice.identifier + "-w\($0)" } ?? BedtimeNotice.identifier
    }

    /// Every identifier a bedtime request can have: what a re-plan and a wipe remove by name, without listing first.
    public static let allIdentifiers: [String] = [identifier] + (1...7).map { identifier + "-w\($0)" }
}

/// What a device remembers of its bedtime notice, so that moving quiet hours later the same evening does not bring a
/// second wind-down (review NB4). Saved by the apps; Delete All and Forget moments remove it.
public struct BedtimeMemory: Codable, Sendable, Equatable {
    /// The time last planned, and since when.
    public var hour: Int?
    public var minute: Int?
    public var since: Date?
    /// The last time a notice is taken to have fired (its time passed while it was planned).
    public var shown: Date?
    /// The one occurrence left out of the plan now pending.
    public var skipped: Date?

    public init(hour: Int? = nil, minute: Int? = nil, since: Date? = nil, shown: Date? = nil, skipped: Date? = nil) {
        self.hour = hour
        self.minute = minute
        self.since = since
        self.shown = shown
        self.skipped = skipped
    }
}

/// What a device should have pending after a re-plan: add `requests`, remove `remove` (by identifier, no listing).
public struct BedtimePlan: Sendable, Equatable {
    public var requests: [BedtimeNotice]
    public var remove: [String]
    public var memory: BedtimeMemory
}

/// What the iPhone's gate says of the Watch's wind-down: the one ring that may sound, or none. It goes as its own small
/// message by transferUserInfo (the application context is the settings' alone, spec 22.1-e). The Watch cannot know of a care episode, a snooze or a Focus itself,
/// so it stays quiet on any night no word names. Not measured: how soon the Watch gets a word taken back.
public struct WindDownWord: Sendable, Equatable {
    public static let type = "wind_down"
    public var at: Date
    /// The ring that passed; nil: stay quiet.
    public var ring: Date?
    /// The newest flagged turn the iPhone knew of when it said so: only a word that knows of the Watch's card clears it.
    public var flagged: Date?

    public init(at: Date, ring: Date?, flagged: Date? = nil) { (self.at, self.ring, self.flagged) = (at, ring, flagged) }

    /// A card the iPhone never heard of keeps the Watch quiet this long at most.
    public static let careWindow: TimeInterval = 24 * 3600
    /// The Watch shows its card a little after the turn the iPhone flagged, by its own clock.
    static let slack: TimeInterval = 10 * 60

    /// The iPhone's word on the Watch's next one.
    public static func make(settings: AmikaSettings, now: Date, calendar: Calendar, focus: FocusVoice, flagged: Date?,
                            gate: (ProactiveItem) -> ProactiveVerdict) -> WindDownWord {
        guard focus.allows(.bedtime), let notice = BedtimeSchedule.notice(settings: settings, device: .watch),
              let next = BedtimeSchedule.fireDates(notice, after: now, count: 1, calendar: calendar).first,
              gate(BedtimeSchedule.item(notice, at: next)).passes else { return WindDownWord(at: now, ring: nil, flagged: flagged) }
        return WindDownWord(at: now, ring: next, flagged: flagged)
    }

    /// Whether the ring at `date` may sound. `careAt`: when the Watch last showed a crisis card. From then it stays quiet
    /// until a later word of the iPhone's that knows of it passes a ring, or for `careWindow` when none comes.
    public func passes(_ date: Date, careAt: Date?) -> Bool {
        guard let ring, abs(ring.timeIntervalSince(date)) < 1 else { return false }
        guard let careAt, date < careAt.addingTimeInterval(Self.careWindow) else { return true }
        return at > careAt && flagged.map { $0 >= careAt.addingTimeInterval(-Self.slack) } ?? false
    }

    public func dictionary() -> [String: Any] {
        var d: [String: Any] = ["type": Self.type, "timestamp": at.timeIntervalSince1970]
        if let ring { d["ring"] = ring.timeIntervalSince1970 }
        if let flagged { d["flagged"] = flagged.timeIntervalSince1970 }
        return d
    }

    /// The one the Watch goes by from now: the newer. A word to stay quiet is always taken, so an old go-ahead that
    /// comes late, or an iPhone's clock set back, never brings a sound.
    public func kept(over last: WindDownWord?) -> WindDownWord {
        guard let last, ring != nil, at < last.at else { return self }
        return last
    }

    public init?(dictionary d: [String: Any]) {
        guard d["type"] as? String == Self.type, let at = (d["timestamp"] as? NSNumber)?.doubleValue else { return nil }
        self.init(at: Date(timeIntervalSince1970: at), ring: (d["ring"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) },
                  flagged: (d["flagged"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) })
    }
}

public enum BedtimeSchedule {
    public enum Device: Sendable, Equatable {
        case watch
        /// The iPhone, with what WCSession says of the Watch.
        case phone(paired: Bool, watchAppInstalled: Bool)
    }

    /// One sender, never both: the Watch app when there is one (it plans for itself), else the iPhone.
    public static func sends(_ device: Device) -> Bool {
        switch device {
        case .watch: true
        case .phone(let paired, let installed): !(paired && installed)
        }
    }

    /// What this device should have pending: the notice, or nil (remove it): not this device's to send, the bedtime
    /// switch off, quiet hours off or empty. Asked again whenever settings or the Watch's presence change.
    public static func notice(settings: AmikaSettings, device: Device) -> BedtimeNotice? {
        let q = settings.quietHours
        guard sends(device), settings.momentBedtime, q.enabled, q.start != q.end else { return nil }
        return BedtimeNotice(hour: q.start.hour, minute: q.start.minute)
    }

    /// A second wind-down within this long of the last one is the same evening (review NB4).
    public static let sameEvening: TimeInterval = 12 * 3600

    /// Right after Delete All the settings are the defaults (bedtime on, quiet hours 23:00): what the device plans at
    /// once, without waiting for a settings save (review NB2).
    public static func afterDeleteAll(device: Device, now: Date, calendar: Calendar) -> BedtimePlan {
        plan(settings: AmikaSettings(), device: device, memory: BedtimeMemory(), now: now, calendar: calendar)
    }

    /// The re-plan (launch, a settings change, the Watch appearing or leaving, after a wipe). Normally one request that
    /// repeats every night. When the notice already fired this evening and its next time is still within
    /// `sameEvening` of that (quiet hours were moved later), tonight is left out: six weekly requests, one for each
    /// other weekday, until a later re-plan puts the nightly one back. The system has no "repeat from tomorrow", and
    /// this way no night but tonight is lost even if the app is not opened again for a week.
    /// `gate`: the proactive gate's answer for the next one (the iPhone's). Held in a care episode: none is pending until a
    /// later re-plan; held for that night only (a snooze): that night is left out.
    /// The Watch has no gate: it books one night at a time, and only the one `word` (the iPhone's gate) passed; with no
    /// word for it, or a crisis card shown on the Watch since `careAt`, none.
    public static func plan(settings: AmikaSettings, device: Device, memory: BedtimeMemory, now: Date,
                            calendar: Calendar, gate: ((ProactiveItem) -> ProactiveVerdict)? = nil,
                            word: WindDownWord? = nil, careAt: Date? = nil) -> BedtimePlan {
        var memory = memory
        // Did the plan that was pending fire? Its last time up to now, if it was planned before that and not left out.
        if let h = memory.hour, let m = memory.minute, let since = memory.since,
           let last = lastFire(BedtimeNotice(hour: h, minute: m), upTo: now, calendar: calendar),
           since < last, memory.skipped != last, memory.shown.map({ $0 < last }) ?? true {
            memory.shown = last
        }
        let wanted = notice(settings: settings, device: device)
        let next = wanted.flatMap { fireDates($0, after: now, count: 1, calendar: calendar).first }
        let hold = wanted.flatMap { w in next.flatMap { gate?(item(w, at: $0)).reason } }
        let vouched = device != .watch || next.map { word?.passes($0, careAt: careAt) ?? false } ?? false
        guard let notice = wanted, hold != .careEpisode, vouched else {
            memory.hour = nil
            memory.minute = nil
            memory.since = nil
            memory.skipped = nil
            return BedtimePlan(requests: [], remove: BedtimeNotice.allIdentifiers, memory: memory)
        }
        var skip: Date?
        if let next, hold != nil || memory.shown.map({ next.timeIntervalSince($0) < sameEvening }) ?? false { skip = next }
        if memory.hour != notice.hour || memory.minute != notice.minute || memory.skipped != skip || memory.since == nil {
            memory.since = now
        }
        memory.hour = notice.hour
        memory.minute = notice.minute
        memory.skipped = skip
        var requests = [notice]
        if device == .watch {
            requests = skip == nil ? next.map { var one = notice; one.once = $0; return [one] } ?? [] : []
        } else if let skip {
            let left = calendar.component(.weekday, from: skip)
            requests = (1...7).filter { $0 != left }.map { day in
                var one = notice
                one.weekday = day
                return one
            }
        }
        let keep = Set(requests.map(\.requestIdentifier))
        return BedtimePlan(requests: requests, remove: BedtimeNotice.allIdentifiers.filter { !keep.contains($0) }, memory: memory)
    }

    /// The wind-down as the gate sees it.
    static func item(_ notice: BedtimeNotice, at date: Date) -> ProactiveItem {
        ProactiveItem(id: BedtimeNotice.identifier, kind: .bedtime, topic: "bedtime", text: notice.body, at: date, recurring: true)
    }

    /// The last time a nightly notice fell at or before `now` (today's, else yesterday's).
    static func lastFire(_ notice: BedtimeNotice, upTo now: Date, calendar: Calendar) -> Date? {
        let day = calendar.startOfDay(for: now)
        for offset in [0, -1, -2] {
            if let d = calendar.date(byAdding: .day, value: offset, to: day),
               let t = MomentPolicy.at(ClockTime(hour: notice.hour, minute: notice.minute), on: d, calendar: calendar), t <= now {
                return t
            }
        }
        return nil
    }

    /// The next `count` times a nightly notice falls after `now`, by this package's own clock rule (a time inside a
    /// spring-forward gap moves to the next valid time; a repeated hour counts once). How the system's repeating
    /// calendar trigger treats those two nights on a device is not measured.
    public static func fireDates(_ notice: BedtimeNotice, after now: Date, count: Int, calendar: Calendar) -> [Date] {
        var out: [Date] = []
        let day = calendar.startOfDay(for: now)
        var offset = 0
        while out.count < count, offset < count + 3 {
            if let d = calendar.date(byAdding: .day, value: offset, to: day),
               let t = MomentPolicy.at(ClockTime(hour: notice.hour, minute: notice.minute), on: d, calendar: calendar),
               t > now, out.last.map({ t > $0 }) ?? true {
                out.append(t)
            }
            offset += 1
        }
        return out
    }
}

/// The Watch's own moment notifications (posted when a moment comes with the app in the background).
public enum MomentNotifications {
    public static let prefix = "amika-moment-"

    public static func identifier(for id: String) -> String { prefix + id }

    /// Forget moments removes these, delivered or pending: they carry the moment's text.
    public static func ours(_ identifiers: [String]) -> [String] { identifiers.filter { $0.hasPrefix(prefix) } }

    /// For a wipe that lists pending requests first (it has to wait for the list): ours but the bedtime requests.
    /// Those the wipe removes by name at once and plans again, and a settings sync landing while the list is fetched
    /// must not lose the newly planned one (review NB3).
    public static func listed(_ identifiers: [String]) -> [String] {
        ours(identifiers).filter { !BedtimeNotice.allIdentifiers.contains($0) }
    }
}

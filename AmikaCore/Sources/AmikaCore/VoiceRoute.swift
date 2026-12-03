import Foundation

// Amika speaks at :00 by herself (D-26, docs/VOICE.md). HourlyRuntime stays the planner of the hourly: which hours
// notify (M3's HourlyNotificationPlan), the voice rules (HourlyPolicy) and which device is the speaker. This file adds
// the routes it chooses between for her voice at the top of the hour, the guards of Companion Mode (a workout session
// that keeps the Watch app running, so she can speak through the Watch speaker), the smart-alarm chain (experiment)
// and the Lab numbers of the two (she spoke at :00; Companion Mode's battery per hour). Plain logic, tested on Linux;
// the Watch and iPhone files only carry out what it decides.

/// How her voice reaches the user at the top of an hour.
public enum VoiceRoute: String, Codable, Sendable, CaseIterable {
    /// Companion Mode: a workout session keeps the Watch app running, and she speaks at :00 through the Watch speaker
    /// (or the AirPods connected to the Watch; the system picks the route).
    case companion
    /// The smart-alarm chain (experiment): an extended runtime session armed for this hour starts just before :00,
    /// taps with the system alarm alert and she speaks.
    case smartAlarm = "smart_alarm"
    /// The iPhone's hourly notification with her clip as its sound: the Watch is off the wrist (charging), absent or
    /// silent for 2 h (HourlyRuntime.speaker == .phone). Through the iPhone speaker, or AirPods connected to it.
    case phone
    /// The last fallback: the Watch's own notification taps at :00 (system sound) and she speaks when it is tapped.
    case tapToHear = "tap_to_hear"
    /// Her voice is held back this hour (quiet hours, voice off, mute, haptics only, VoiceOver, a workout...).
    case silent

    /// The line in Settings and in the Debug row ("At 3pm: ...").
    public var title: String {
        switch self {
        case .companion: "Watch speaker (Companion Mode)"
        case .smartAlarm: "Watch speaker (smart alarm, experiment)"
        case .phone: "iPhone (Watch off the wrist)"
        case .tapToHear: "Tap the hourly to hear her"
        case .silent: "Silent"
        }
    }

    /// True for the routes where she speaks at :00 without a tap.
    public var speaksByHerself: Bool {
        switch self {
        case .companion, .smartAlarm, .phone: true
        case .tapToHear, .silent: false
        }
    }

    /// True for the routes the Watch app plays itself at :00 (the Lab times these).
    public var playedByTheWatch: Bool { self == .companion || self == .smartAlarm }
}

/// What the devices know at the moment the route is chosen.
public struct VoiceRouteState: Sendable, Equatable {
    /// HourlyRuntime.speaker: the Watch, or the iPhone when the Watch is off the wrist / absent / silent.
    public var speaker: HourlySpeaker
    /// A Companion Mode workout session is running now.
    public var companionRunning: Bool
    /// The hour a smart-alarm session is armed for, if any.
    public var smartAlarmArmedFor: Date?
    /// A voiced clip (her voice, not the chime) exists for the hour on the device that would play it.
    public var hasClip: Bool

    public init(speaker: HourlySpeaker = .watch, companionRunning: Bool = false, smartAlarmArmedFor: Date? = nil,
                hasClip: Bool = false) {
        self.speaker = speaker
        self.companionRunning = companionRunning
        self.smartAlarmArmedFor = smartAlarmArmedFor
        self.hasClip = hasClip
    }
}

public struct VoiceRouteDecision: Sendable, Equatable {
    public var route: VoiceRoute
    /// Why this route (for the Debug row and the Lab), never content.
    public var reason: String
    /// The routes tried before this one and why they were passed over, in order (Debug).
    public var passedOver: [String]

    public init(route: VoiceRoute, reason: String, passedOver: [String] = []) {
        self.route = route
        self.reason = reason
        self.passedOver = passedOver
    }
}

extension HourlyRuntime {
    /// Which route carries her voice at `hour`. Order: the voice rules first (HourlyPolicy: a silent hour stays
    /// silent on every route); then the iPhone when it is the speaker; then, with the Watch worn, Companion Mode, the
    /// armed smart alarm, and tap-to-hear last. Each route needs its own switch. AirPods connected to the Watch get the
    /// Watch routes by themselves (the system picks the output); an iPhone notification's sound cannot be sent to
    /// AirPods (docs/VOICE.md, spike d).
    ///
    /// `conditions.workoutActive` is the user's own workout. Companion Mode's session is not one: the caller must not
    /// set it for that session (else spec 4.4's "in a workout, only haptic" would silence the very route it enables).
    public static func voiceRoute(at hour: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                                  conditions: DeviceConditions, state: VoiceRouteState) -> VoiceRouteDecision {
        let policy = HourlyPolicy.decide(at: hour, calendar: calendar, settings: settings, mute: mute, conditions: conditions,
                                         needsReply: 0)
        guard policy.speak else { return VoiceRouteDecision(route: .silent, reason: policy.reason) }
        var passed: [String] = []

        if state.speaker == .phone {
            if settings.phoneVoice {
                return VoiceRouteDecision(route: .phone, reason: state.hasClip ? "Watch off the wrist" : "Watch off the wrist; no clip yet, default sound")
            }
            return VoiceRouteDecision(route: .tapToHear, reason: "Watch off the wrist; her voice on the iPhone is off",
                                      passedOver: ["phone: switch off"])
        }

        if settings.companionMode {
            if state.companionRunning {
                return VoiceRouteDecision(route: .companion, reason: "Companion Mode is running", passedOver: passed)
            }
            passed.append("companion: not running")
        } else {
            passed.append("companion: switch off")
        }

        if settings.smartAlarmChain {
            if let armed = state.smartAlarmArmedFor, abs(armed.timeIntervalSince(hour)) < 1 {
                return VoiceRouteDecision(route: .smartAlarm, reason: "smart alarm armed for this hour", passedOver: passed)
            }
            passed.append("smart alarm: not armed for this hour")
        } else {
            passed.append("smart alarm: switch off")
        }

        return VoiceRouteDecision(route: .tapToHear, reason: "no route speaks by herself", passedOver: passed)
    }

    /// The hourly arrived while the app is open, or Companion Mode / the smart alarm reached :00: she says the hour
    /// only once. A tap on the notification always plays it (the user asked).
    public static func shouldSpeak(hour: Date, onArrival: Bool, spokenHours: [Date]) -> Bool {
        guard onArrival else { return true }
        return !spokenHours.contains { abs($0.timeIntervalSince(hour)) < 1 }
    }

    /// The hours already spoken, kept short: only those within the last day.
    public static func rememberSpoken(_ hour: Date, in spoken: [Date], now: Date) -> [Date] {
        (spoken + [hour]).filter { now.timeIntervalSince($0) < 24 * 3600 }.suffix(48).map { $0 }
    }
}

// MARK: - Companion Mode

/// Why Companion Mode may not run (or must end) now. A tap cannot override these.
public enum CompanionStop: String, Codable, Sendable, Equatable, CaseIterable {
    case switchOff = "switch_off"
    case lowBattery = "low_battery"
    case lowPowerMode = "low_power_mode"
    /// Quiet hours are her bedtime too: it ends when they start and cannot start inside them.
    case bedtime
    /// On the charger = off the wrist (the only public sign, docs/HOURLY.md 1d): the iPhone speaks instead.
    case charging
    /// The user's own workout is running: the Watch allows one workout session at a time.
    case userWorkout = "user_workout"
    case healthDenied = "health_denied"
    case unsupported
    /// Amika was closed (or crashed) while Companion Mode ran: the session went with it. It never restarts by itself.
    case interrupted

    public var text: String {
        switch self {
        case .switchOff: "Companion Mode is off. Turn it on in the iPhone app."
        case .lowBattery: "Stopped: battery below your floor."
        case .lowPowerMode: "Stopped: Low Power Mode is on."
        case .bedtime: "Stopped for the night (quiet hours)."
        case .charging: "Stopped: the Watch is charging."
        case .userWorkout: "Paused: a workout is running."
        case .healthDenied: "Needs Health access to run a workout session."
        case .unsupported: "Not available on this Watch."
        case .interrupted: "Stopped: Amika was closed. Tap Start."
        }
    }
}

public enum CompanionModeState: Sendable, Equatable {
    case off
    /// Allowed: waits for the Start tap (watchOS starts a workout session from the app in the foreground).
    case ready
    case running(since: TimeInterval)
    case stopped(CompanionStop)

    public var isRunning: Bool {
        if case .running = self { return true }
        return false
    }

    public var statusText: String {
        switch self {
        case .off: CompanionStop.switchOff.text
        case .ready: "Ready. Tap Start: she speaks every hour until bedtime."
        case .running: "On: she speaks at :00 on the Watch speaker."
        case .stopped(let reason): reason.text
        }
    }
}

public enum CompanionGuard {
    /// Default battery floor (percent): Companion Mode ends below it. A workout session keeps the heart-rate sensor and
    /// the app running, so it costs battery; its cost per hour is not measured (Lab: Companion Mode battery).
    public static let defaultBatteryFloor = 30

    /// What stops Companion Mode now, if anything. Battery unknown (the simulator) is not a stop.
    public static func stop(now: Date, calendar: Calendar, settings: AmikaSettings, batteryPercent: Int?, charging: Bool,
                            lowPowerMode: Bool, userWorkout: Bool = false) -> CompanionStop? {
        if !settings.companionMode { return .switchOff }
        if charging { return .charging }
        if lowPowerMode { return .lowPowerMode }
        if let batteryPercent, settings.companionBatteryFloor > 0, batteryPercent < settings.companionBatteryFloor { return .lowBattery }
        if settings.quietHours.contains(now, calendar: calendar) { return .bedtime }
        if userWorkout { return .userWorkout }
        return nil
    }

    /// The state after a check: running stays running unless something stops it; a stop never restarts by itself.
    public static func next(_ state: CompanionModeState, stop: CompanionStop?, now: Date) -> CompanionModeState {
        switch (state, stop) {
        case (.running, nil): state
        case (_, .some(let reason)): reason == .switchOff ? .off : .stopped(reason)
        case (_, nil): .ready
        }
    }

    /// When the running session should next check its guards and speak: the sooner of the next top of the hour and a
    /// minute from now (battery and bedtime are checked every minute).
    public static func nextCheck(after now: Date, calendar: Calendar) -> Date {
        let hour = HourlySchedule.hoursAhead(after: now, count: 1, calendar: calendar).first ?? now.addingTimeInterval(3600)
        return min(hour, now.addingTimeInterval(60))
    }

    /// The top of the hour `now` is at, if it is within `window` after it: the moment to speak. A check that wakes
    /// late (the system delayed the timer) still speaks within the window, never an hour late.
    public static func hourToSpeak(now: Date, calendar: Calendar, window: TimeInterval = 120) -> Date? {
        // Minutes and seconds back from now, not a date rebuilt from its components: on a fall-back night the
        // repeated 1am would otherwise always resolve to the first one (found by a test).
        let parts = calendar.dateComponents([.minute, .second, .nanosecond], from: now)
        let intoHour = Double((parts.minute ?? 0) * 60 + (parts.second ?? 0)) + Double(parts.nanosecond ?? 0) / 1e9
        let top = now.addingTimeInterval(-intoHour)
        let late = now.timeIntervalSince(top)
        return late >= 0 && late <= window ? top : nil
    }
}

// MARK: - smart-alarm chain (experiment)

public enum SmartAlarmPlan {
    /// Whether the Watch app is built with the smart-alarm session type (`alarm` in AmikaWatch/Info.plist
    /// WKBackgroundModes). "Each app can only support one type of extended runtime session" (Apple), and the breathing
    /// minute's `mindfulness` has it, so the smart alarm is built but cannot be armed. To ship it instead: swap the
    /// plist value and this flag (a test holds the two together).
    public static let inThisBuild = false

    /// The session starts this long before :00, so it is running (and the audio session is up) when the hour comes.
    public static let lead: TimeInterval = 60
    /// watchOS schedules a smart-alarm session at most 36 hours ahead (docs/HOURLY.md 1c).
    public static let maxAhead: TimeInterval = 36 * 3600

    /// The next hour to arm: the first planned hour after `now` whose voice rules let her speak, whose start (hour -
    /// lead) is still ahead, within 36 hours. Nil when none (quiet all day, voice off, muted).
    public static func nextHour(after now: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                                conditions: DeviceConditions = DeviceConditions()) -> Date? {
        guard settings.smartAlarmChain else { return nil }
        let slots = HourlyNotificationPlan.plan(after: now, hours: 36, calendar: calendar, clock: .twentyFour, settings: settings,
                                                mute: mute, digest: nil)
        return slots.lazy.compactMap(\.notification).map(\.fireDate).first { hour in
            hour.addingTimeInterval(-lead) > now.addingTimeInterval(5)
                && hour.timeIntervalSince(now) <= maxAhead
                && HourlyRuntime.speaksAt(hour, calendar: calendar, settings: settings, mute: mute, conditions: conditions)
        }
    }

    /// Why the hour that is armed must not sound its alarm any more, or nil while it still should. Asked whenever
    /// something changes (mute, snooze, settings, the app comes to the front), when the session starts and again at
    /// :00, before the tap that shows the system alarm alert: a silent hour is silent on this route too (review B3).
    public static func disarmReason(armedFor hour: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                                    conditions: DeviceConditions, speaker: HourlySpeaker, companionRunning: Bool) -> String? {
        guard settings.smartAlarmChain else { return "smart alarm: switch off" }
        if speaker == .phone { return "Watch off the wrist: the iPhone speaks" }
        if settings.companionMode, companionRunning { return "Companion Mode speaks this hour" }
        let policy = HourlyPolicy.decide(at: hour, calendar: calendar, settings: settings, mute: mute, conditions: conditions,
                                         needsReply: 0)
        return policy.speak ? nil : policy.reason
    }

    public static func startDate(for hour: Date) -> Date { hour.addingTimeInterval(-lead) }
}

/// What the chain knows between sessions (saved on the Watch).
public struct SmartAlarmChainState: Codable, Sendable, Equatable {
    public var armedFor: Date?
    /// Hours spoken through the chain.
    public var spoken: Int
    /// Times a session could not arm the next one (the chain then needs the app opened).
    public var armFailures: Int
    /// The last failure ("start(at:) refused in the background"), never content.
    public var lastError: String

    public init(armedFor: Date? = nil, spoken: Int = 0, armFailures: Int = 0, lastError: String = "") {
        self.armedFor = armedFor
        self.spoken = spoken
        self.armFailures = armFailures
        self.lastError = lastError
    }

    /// An armed hour that has passed (by more than the session's 30 minutes) is no longer armed.
    public func current(now: Date) -> SmartAlarmChainState {
        var copy = self
        if let armed = armedFor, now.timeIntervalSince(armed) > 30 * 60 { copy.armedFor = nil }
        return copy
    }

    public var statusText: String {
        if let armedFor {
            return "Armed for \(Int(armedFor.timeIntervalSince1970))"  // the view formats the time; this is for tests/Debug
        }
        return armFailures > 0 ? "Not armed: open Amika to arm the next hour" : "Not armed"
    }
}

// MARK: - Lab: she spoke at :00, Companion Mode's battery

/// One hour that a Watch route was meant to speak: when her audio started (nil = it did not).
public struct VoiceAtHourSample: Codable, Sendable, Equatable {
    public var hour: TimeInterval
    public var audioStart: TimeInterval?
    public var route: VoiceRoute
    /// Which voice was heard (her own, stock, or the system voice); nil while nothing started, and in older samples.
    public var voice: HourlyVoiceLabel?

    public init(hour: TimeInterval, audioStart: TimeInterval?, route: VoiceRoute, voice: HourlyVoiceLabel? = nil) {
        self.hour = hour
        self.audioStart = audioStart
        self.route = route
        self.voice = voice
    }

    /// Audio start minus the top of the hour, in ms (negative = before :00).
    public var delayMs: Double? { audioStart.map { ($0 - hour) * 1000 } }

    /// Spoken (within `VoiceLab.lateAfterMs` of :00), late, or missed (nothing started).
    public var outcome: VoiceHourOutcome {
        guard let delayMs else { return .missed }
        return delayMs > VoiceLab.lateAfterMs ? .late : .spoken
    }
}

public enum VoiceHourOutcome: String, Sendable, Equatable, CaseIterable {
    case spoken, late, missed
}

/// What the Watch remembers between runs so that every hour a Watch route was meant to speak gets a line in the Lab,
/// also the hours the app slept through (review B2). Times only.
public struct VoiceHourLedger: Codable, Sendable, Equatable {
    /// The last top of the hour already accounted for.
    public var lastChecked: TimeInterval?
    /// Companion Mode has been running since then (nil = not running).
    public var companionSince: TimeInterval?

    public init(lastChecked: TimeInterval? = nil, companionSince: TimeInterval? = nil) {
        self.lastChecked = lastChecked
        self.companionSince = companionSince
    }
}

public enum VoiceLab {
    /// Samples kept (two days of hours).
    public static let keep = 48

    /// Her audio starting more than this after :00 counts as late.
    public static let lateAfterMs: Double = 10_000
    /// The hours looked back over at most.
    public static let lookBack: TimeInterval = 48 * 3600

    /// The hours that came and went with nothing recorded: every top of the hour since the ledger's last check during
    /// which Companion Mode was running and the voice rules let her speak (`speaks`), and the hour the smart alarm
    /// was armed for, once they are more than `window` in the past (inside the window the caller still speaks them,
    /// late). Run whenever the app runs: at launch, when it comes to the front, on each Companion Mode check. Returns
    /// the missed samples to record and the ledger to save.
    public static func unaccounted(ledger: VoiceHourLedger, smartAlarmArmedFor: Date?, now: Date, calendar: Calendar,
                                   samples: [VoiceAtHourSample], window: TimeInterval = 120,
                                   speaks: (Date) -> Bool) -> (missed: [VoiceAtHourSample], ledger: VoiceHourLedger) {
        var missed: [VoiceAtHourSample] = []
        var next = ledger
        let cutoff = now.addingTimeInterval(-window)
        func recorded(_ hour: Date) -> Bool {
            (samples + missed).contains { abs($0.hour - hour.timeIntervalSince1970) < 1 }
        }
        if let since = ledger.companionSince, since <= now.timeIntervalSince1970 {
            let from = max(since, ledger.lastChecked ?? since, now.timeIntervalSince1970 - lookBack)
            let hours = HourlySchedule.hoursAhead(after: Date(timeIntervalSince1970: from), count: Int(lookBack / 3600) + 1,
                                                  calendar: calendar).filter { $0 <= cutoff }
            for hour in hours where !recorded(hour) && speaks(hour) {
                missed.append(VoiceAtHourSample(hour: hour.timeIntervalSince1970, audioStart: nil, route: .companion))
            }
            if let last = hours.last { next.lastChecked = last.timeIntervalSince1970 }
        }
        if let armed = smartAlarmArmedFor, armed <= cutoff, !recorded(armed) {
            missed.append(VoiceAtHourSample(hour: armed.timeIntervalSince1970, audioStart: nil, route: .smartAlarm))
        }
        return (missed, next)
    }

    /// "5 spoken, 1 late, 2 missed; own 4, stock 1, system 1": the Lab line under the number (at most 58 characters
    /// with two-digit counts, under the Bridge's 60). The voices
    /// part says which voice was heard in the hours that started (docs/briefs/own-voice.md); absent when none says.
    public static func summary(_ samples: [VoiceAtHourSample]) -> String {
        let outcomes = VoiceHourOutcome.allCases.map { outcome in "\(samples.filter { $0.outcome == outcome }.count) \(outcome.rawValue)" }
            .joined(separator: ", ")
        let voices = HourlyVoiceLabel.summary(samples.filter { $0.audioStart != nil }.compactMap(\.voice))
        return voices.isEmpty ? outcomes : "\(outcomes); \(voices)"
    }

    public static func add(_ sample: VoiceAtHourSample, to samples: [VoiceAtHourSample]) -> [VoiceAtHourSample] {
        let others = samples.filter { abs($0.hour - sample.hour) >= 1 }
        return Array((others + [sample]).sorted { $0.hour < $1.hour }.suffix(keep))
    }

    /// "She spoke at :00": the delay from the top of the hour to her audio starting, per hour a Watch route was meant
    /// to speak. An hour where nothing started counts as lost; all lost is a Fail. No spec budget (Measured).
    public static func spokeAtHourResult(_ samples: [VoiceAtHourSample], at now: TimeInterval) -> LabResult {
        guard !samples.isEmpty else { return .notMeasured(.voiceAtHour) }
        let delays = samples.compactMap(\.delayMs)
        var result = LabResult.timings(.voiceAtHour, delays, lost: samples.count - delays.count, at: now)
        result.label = summary(samples)
        return result
    }

    /// Companion Mode's drain in %/hour: the latest finished-or-running Companion battery run with a slope.
    public static func companionBatteryResult(_ runs: [BatteryRun], at now: TimeInterval) -> LabResult {
        guard let run = runs.last(where: { $0.device == .watch && $0.kind == .companionMode && $0.drainPerHour != nil }) else {
            return .notMeasured(.batteryCompanion)
        }
        return LabResult.number(.batteryCompanion, run.drainPerHour, samples: run.samples.count, label: run.label, at: now)
    }
}

// MARK: - Talk and Look answers on the iPhone (spec 13.8, 22.4-d)

/// Whether the iPhone says a Talk reply out loud itself (D-57). A Talk turn made on the Watch is spoken on the
/// Watch: the user is at the Watch, whatever the hourly's speaker rule says. The iPhone speaks it only when the Watch
/// is on its charger: the turn itself says so (`WatchContext.charging`, sent with every turn), else the Watch's last
/// report does. A report that is merely old (the hourly's 2 h rule) never moves her voice: the Watch that just sent
/// the turn is plainly there. The Watch is told with `TalkReplyChunk.spokenOnPhone` and only shows the text.
/// Never with Voice off or in quiet hours ("no voice at night", spec 13), never in a quiet-hours wake turn.
public enum TalkVoice {
    /// Who says the reply to a turn that came from the Watch. `turnCharging`: what the turn said (nil: an older Watch
    /// build, or a message without context); `lastReport`: the Watch's last state report, however old.
    public static func speaker(turnCharging: Bool?, lastReport: WatchStateReport?) -> HourlySpeaker {
        (turnCharging ?? lastReport?.charging ?? false) ? .phone : .watch
    }

    public static func phoneSpeaks(speaker: HourlySpeaker, settings: AmikaSettings, now: Date, calendar: Calendar,
                                   quietWakeTurn: Bool = false) -> Bool {
        guard speaker == .phone, settings.voice, !quietWakeTurn else { return false }
        return !settings.quietHours.contains(now, calendar: calendar)
    }

    public static func phoneSpeaks(turnCharging: Bool?, lastReport: WatchStateReport?, settings: AmikaSettings, now: Date,
                                   calendar: Calendar, quietWakeTurn: Bool = false) -> Bool {
        phoneSpeaks(speaker: speaker(turnCharging: turnCharging, lastReport: lastReport), settings: settings, now: now,
                    calendar: calendar, quietWakeTurn: quietWakeTurn)
    }
}

/// Where a Talk turn was made. A reply made on the iPhone (Amika Lite, an error text) goes back to where he is.
public enum TurnOrigin: Sendable, Equatable {
    case watch, phone

    /// The iPhone's own turns (its Talk button, a typed message) carry this in their session id.
    public static let phoneSessionPrefix = "phone-"

    public static func phoneSessionId(turnId: String) -> String { phoneSessionPrefix + turnId }

    public init(sessionId: String) { self = sessionId.hasPrefix(Self.phoneSessionPrefix) ? .phone : .watch }

    /// talk_reply messages are for the Watch that made the turn; the iPhone's own turn has no Watch waiting for it.
    public var repliesToWatch: Bool { self == .watch }
}

public extension TalkVoice {
    /// Who says a reply the iPhone relays. A Watch turn: D-57, as above. A turn made on the iPhone: the iPhone,
    /// under the same two switches a streamed iPhone turn uses (Voice on, not quiet hours); the Watch's charger has
    /// nothing to do with it. `isError`: the reply is an error text ("Bridge offline"), which the iPhone shows as a
    /// line and does not read out on its own turn.
    static func phoneSpeaks(origin: TurnOrigin, isError: Bool = false, turnCharging: Bool?, lastReport: WatchStateReport?,
                            settings: AmikaSettings, now: Date, calendar: Calendar) -> Bool {
        switch origin {
        case .watch:
            phoneSpeaks(turnCharging: turnCharging, lastReport: lastReport, settings: settings, now: now, calendar: calendar)
        case .phone:
            !isError && phoneSpeaks(speaker: .phone, settings: settings, now: now, calendar: calendar)
        }
    }
}

/// The replies the iPhone says for the Watch, one at a time in arrival order, each tied to its turn. Stop on the
/// Watch (talk_interrupted) names a turn: only that turn's replies are dropped, and her voice is cut only if that
/// turn is the one being said, so a late Stop for an old turn never cuts the next reply.
public struct PhoneReplyQueue<Reply> {
    public private(set) var waiting: [(turnId: String, reply: Reply)] = []
    /// The turn whose reply is being said now.
    public private(set) var speakingTurn: String?
    /// The caller's loop runs (from the `add` that returned true until `next` returns nil): no second loop starts,
    /// even before the first has taken its first reply.
    public private(set) var started = false

    public init() {}

    /// While she speaks, the wake mic's deaf window (`cap` = AlwaysListeningPolicy.ownVoiceMax from each report) is
    /// reported again this often, so a reply longer than the cap stays covered with half a cap to spare.
    public static func renewEvery(cap: TimeInterval) -> TimeInterval { cap / 2 }

    /// Adds a reply. True when nothing is being said or waiting: the caller starts saying.
    public mutating func add(_ reply: Reply, turnId: String) -> Bool {
        waiting.append((turnId, reply))
        guard !started else { return false }
        started = true
        return true
    }

    /// The next reply to say (it becomes the one being said), or nil when none waits (nothing is being said then).
    public mutating func next() -> Reply? {
        guard !waiting.isEmpty else {
            speakingTurn = nil
            started = false
            return nil
        }
        let item = waiting.removeFirst()
        speakingTurn = item.turnId
        return item.reply
    }

    /// Stop for `turnId`: its waiting replies are dropped. True when that turn is being said now: cut her voice.
    public mutating func stop(turnId: String) -> Bool {
        waiting.removeAll { $0.turnId == turnId }
        return speakingTurn == turnId
    }
}

/// Which playback a "finished" or "cancelled" callback belongs to. Callbacks hop to the main actor and can land after
/// the next playback has started: only the callback of the playback that is current may end it.
public struct PlaybackGeneration: Sendable, Equatable {
    public private(set) var current = 0
    public init() {}

    /// A new playback starts: its number.
    public mutating func begin() -> Int {
        current += 1
        return current
    }

    /// A callback for playback `number` arrived: true (once) if that playback is still the current one.
    public mutating func ends(_ number: Int) -> Bool {
        guard number == current else { return false }
        current += 1
        return true
    }
}

/// The playback number of each live player or utterance, readable from the audio callbacks (any thread) at the
/// moment they fire: the object is alive then, so its identity is its own. Reset when a new playback begins, so an
/// object of an earlier playback has no number and its late callback ends nothing.
public final class PlaybackNumbers: @unchecked Sendable {
    private let lock = NSLock()
    private var numbers: [ObjectIdentifier: Int] = [:]

    public init() {}

    public func reset() { lock.withLock { numbers = [:] } }
    public func set(_ number: Int, for object: AnyObject) { lock.withLock { numbers[ObjectIdentifier(object)] = number } }
    public func number(for object: AnyObject) -> Int? { lock.withLock { numbers[ObjectIdentifier(object)] } }
}

// MARK: - AirPods lost mid-speech (spec 16.4-e, 22.4-b)

/// What to do when the audio route changes while she is speaking. Headphones that go away (AirPods out of the ear,
/// out of range, battery dead: `AVAudioSession.RouteChangeReason.oldDeviceUnavailable` with a Bluetooth or wired
/// headphone port as the old output) pause her and ask "Continue on Watch speaker?", so her words never jump to the
/// speaker unasked. No answer within `askTimeout`: she stops.
public enum SpeechRouteChange {
    public enum Action: Sendable, Equatable {
        case none
        case pauseAndAsk
        /// The headphones (and their mic) went away while she listened: the turn ends (talkInput(.stop)). The route
        /// loss is this piece's; watch-interaction's AudioDisruptionPolicy leaves it here.
        case endListening
    }

    public static let askTimeout: TimeInterval = 30
    /// `AVAudioSession.Port` raw values of private outputs (a public speaker is not one).
    public static let headphonePorts: Set<String> = ["BluetoothA2DPOutput", "BluetoothHFP", "BluetoothLE", "Headphones"]

    /// `oldDeviceUnavailable`: the notification's reason was `.oldDeviceUnavailable`. `oldOutputs`: the previous route's
    /// output port types (raw values). `speaking`: her voice is playing now (not merely paused).
    /// `oldInputs`: the previous route's input port types; `listening`: a Talk turn is recording.
    public static func action(oldDeviceUnavailable: Bool, oldOutputs: [String], speaking: Bool,
                              oldInputs: [String] = [], listening: Bool = false) -> Action {
        guard oldDeviceUnavailable else { return .none }
        if listening, (oldInputs + oldOutputs).contains(where: headphonePorts.contains) { return .endListening }
        guard speaking, oldOutputs.contains(where: headphonePorts.contains) else { return .none }
        return .pauseAndAsk
    }

    public static let prompt = "AirPods disconnected. Continue on Watch speaker?"
}

// MARK: - Haptics Only at :00 (spec 18.9, 19.2)

/// The Haptics Only pattern the Watch app plays itself when it runs at :00 (Companion Mode, the hourly arriving with
/// the app open): 3 taps when something needs a reply, 1 for all clear. Empty unless Haptics Only is on and the hour
/// is not silenced (quiet hours, mute, Focus, Theater Mode). The notification's own tap is the system's.
public enum HourHaptics {
    public static let spacing: TimeInterval = 0.45

    public static func pattern(at hour: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                               conditions: DeviceConditions, needsReply: Int) -> [HapticKind] {
        guard settings.hapticsOnly else { return [] }
        return HourlyPolicy.decide(at: hour, calendar: calendar, settings: settings, mute: mute, conditions: conditions,
                                   needsReply: needsReply).haptics
    }
}

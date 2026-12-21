import Foundation

// User settings (spec 4.1 screen 5, 16.8). The iPhone is the source of truth; the Watch gets them via
// updateApplicationContext (latest value wins, docs/DECISIONS.md D-14).

public enum VoiceSpeed: String, Codable, Sendable, CaseIterable {
    case slow, normal, fast

    /// AVSpeechUtterance rate for the system-voice fallback.
    public var speechRate: Float {
        switch self {
        case .slow: 0.42
        case .normal: 0.5
        case .fast: 0.58
        }
    }
}

public struct ClockTime: Codable, Sendable, Equatable, Comparable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    /// "23:00" -> 23:00. nil for anything else.
    public init?(_ text: String) {
        let parts = text.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]), (0...23).contains(h), (0...59).contains(m) else { return nil }
        self.init(hour: h, minute: m)
    }

    public var text: String { String(format: "%02d:%02d", hour, minute) }
    var minutes: Int { hour * 60 + minute }

    public static func < (lhs: ClockTime, rhs: ClockTime) -> Bool { lhs.minutes < rhs.minutes }
}

public struct QuietHours: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var start: ClockTime
    public var end: ClockTime

    public init(enabled: Bool = true, start: ClockTime = ClockTime(hour: 23, minute: 0), end: ClockTime = ClockTime(hour: 7, minute: 0)) {
        self.enabled = enabled
        self.start = start
        self.end = end
    }

    /// True inside [start, end). Wraps past midnight (23:00-07:00). start == end means no quiet hours.
    public func contains(_ date: Date, calendar: Calendar) -> Bool {
        guard enabled, start != end else { return false }
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let now = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        return start < end ? (start.minutes <= now && now < end.minutes) : (now >= start.minutes || now < end.minutes)
    }
}

public struct AmikaSettings: Codable, Sendable, Equatable {
    // Defaults are spec 4.1 / 16.2 step 5.
    public var hourlyTimeVoice = true
    public var hourlyDigest = true
    public var haptics = true
    public var healthContext = false  // opt-in (spec 2.7)
    public var voice = true
    public var manualLook = true
    public var autoLook = false
    public var quietHours = QuietHours()
    public var gmail = true
    public var outlook = true
    public var iMessage = false  // needs a Mac Bridge (spec 6.3)
    public var voiceSpeed = VoiceSpeed.normal
    /// Spec 18.9: hourly as haptic patterns only, no voice.
    public var hapticsOnly = false
    /// Spec 18.9: with VoiceOver on, Amika's voice stays off unless the user turns this on.
    public var voiceWithVoiceOver = false
    /// Spec 4.4: in a workout, haptic only unless the user overrides.
    public var voiceDuringWorkout = false
    /// D-007 Always Listening: off until the user turns it on (after the one-time consent screen on the iPhone).
    /// Settings saved before these existed decode with these defaults (ListeningSetting, WakeWord.swift).
    @ListeningSetting<ListeningOffByDefault> public var alwaysListening = false
    @ListeningSetting<ListeningDefaultPhrase> public var wakePhrase = WakePhraseMatcher.defaultPhrase
    /// Pause listening below this battery percent; 0 = never pause for battery.
    @ListeningSetting<ListeningDefaultBatteryFloor> public var listeningBatteryFloor = 20
    @ListeningSetting<ListeningDefaultDevice> public var listeningDevice = ListeningDevice.watch
    /// v1.5 #6/#26: how the Watch Talk control behaves. Hold-to-Talk is the default. Old saved settings decode as it.
    /// Watch-sync keys the Bridge does not store (GET/POST /settings): device-only preferences. v1.5: talk_mode.
    public static let watchOnlyKeys: Set<String> = Set(["talk_mode", "crisis_country", "presence_enabled", "look_buddy", "buddy_idle"])
        .union(voiceRouteKeys).union(wristKeys)
    @DefaultTalkMode public var talkMode: TalkMode = .holdToTalk
    /// Crisis care (D-31, Crisis.swift): the crisis card beside her reply, on by default. Old saved settings decode as on.
    @ListeningSetting<CrisisCardOnByDefault> public var crisisCard = true
    /// The country whose helplines the card shows (ISO 3166 code, e.g. "US"). "" = not chosen yet: the card then
    /// follows the device's region when the table has it, else the international list, and says which
    /// (CrisisCountry.resolve), never silently. Stays on the devices.
    @ListeningSetting<CrisisCountryNotChosen> public var crisisCountry = ""
    /// Voice at :00 (D-26, docs/VOICE.md, VoiceRoute.swift): one switch per route. Device preferences, synced to the
    /// Watch, not stored by the Bridge. Old saved settings decode with these defaults.
    public static let voiceRouteKeys: Set<String> = ["companion_mode", "companion_battery_floor", "smart_alarm_chain",
                                                     "phone_voice"]
    /// Companion Mode: a workout session keeps the Watch app awake so she speaks at :00 (off: battery and rings).
    @ListeningSetting<VoiceRouteOff> public var companionMode = false
    /// Companion Mode ends below this battery percent; 0 = never for battery.
    @ListeningSetting<CompanionDefaultFloor> public var companionBatteryFloor = CompanionGuard.defaultBatteryFloor
    /// The smart-alarm chain (experiment).
    @ListeningSetting<VoiceRouteOff> public var smartAlarmChain = false
    /// Her voice from the iPhone when the Watch is off the wrist (the iPhone hourly's sound is her clip).
    @ListeningSetting<VoiceRouteOn> public var phoneVoice = true
    /// Heart & rituals (Moments.swift): one toggle per moment, default on. Old saved settings decode as on.
    @DefaultOn public var momentMorning = true
    @DefaultOn public var momentStress = true
    @DefaultOn public var momentBedtime = true
    /// Her knowledge of your day (docs/CONTEXT.md, D-36..D-38): each off until the user turns it on. Old saved
    /// settings decode as off.
    @ListeningSetting<ListeningOffByDefault> public var calendarContext = false
    @ListeningSetting<ListeningOffByDefault> public var weatherContext = false
    @ListeningSetting<ListeningOffByDefault> public var homeContext = false
    /// Presence (Presence.swift): a short "Mm." or a breath while she thinks. On by default; old saved settings decode as on.
    @DefaultOn public var presence = true
    /// Wrist (docs/briefs/wrist.md): device preferences, synced to the Watch, not stored by the Bridge.
    public static let wristKeys: Set<String> = ["hourly_nothing_new", "companion_auto_start"]
    /// An hour with nothing new: a light tap with the time (default), or no notification at all.
    @ListeningSetting<NothingNewDefault> public var nothingNewHour = NothingNewHour.lightTap
    /// Opt-in: Companion Mode starts by itself the first time the Watch app opens after quiet hours.
    @ListeningSetting<VoiceRouteOff> public var companionAutoStart = false
    /// Her look (docs/briefs/buddies.md): "" is her own; a buddy's id (BuddyCatalog) shows that buddy instead.
    /// A device preference, synced to the Watch, not stored by the Bridge. Old saved settings decode as her own.
    @ListeningSetting<LookIsHerOwn> public var lookBuddy = ""
    /// How much a buddy moves on its own (BuddyIdle): "" is each device's default (Full; the Watch, Gentle).
    /// Synced to the Watch, not stored by the Bridge.
    @ListeningSetting<LookIsHerOwn> public var buddyIdle = ""

    public init() {}

    /// Her look as a value (an id no buddy has any more is her own).
    public var look: HerLook {
        get { HerLook(stored: lookBuddy) }
        set { lookBuddy = newValue.stored }
    }

    /// A buddy's idle animation on this device (`watch`: the Watch's default is Gentle).
    public func idle(watch: Bool) -> BuddyIdle { BuddyIdle(stored: buddyIdle, watch: watch) }

    /// Keys as in spec 22.2 "Settings Sync", plus the rest of 4.1's toggles in the same style.
    public func wcDictionary() -> [String: Any] {
        [
            "quiet_hours_enabled": quietHours.enabled, "quiet_start": quietHours.start.text, "quiet_end": quietHours.end.text,
            "hourly_enabled": hourlyTimeVoice, "hourly_digest_enabled": hourlyDigest, "auto_look_enabled": autoLook,
            "manual_look_enabled": manualLook, "voice_enabled": voice, "haptics_enabled": haptics, "haptics_only": hapticsOnly,
            "health_context_enabled": healthContext, "voice_speed": voiceSpeed.rawValue, "gmail_enabled": gmail,
            "outlook_enabled": outlook, "imessage_enabled": iMessage, "voice_with_voiceover": voiceWithVoiceOver,
            "voice_during_workout": voiceDuringWorkout,
            "always_listening": alwaysListening, "wake_phrase": wakePhrase, "listening_battery_floor": listeningBatteryFloor,
            "listening_device": listeningDevice.rawValue,
            "talk_mode": talkMode.rawValue,
            "crisis_card_enabled": crisisCard, "crisis_country": crisisCountry,
            "companion_mode": companionMode, "companion_battery_floor": companionBatteryFloor,
            "smart_alarm_chain": smartAlarmChain, "phone_voice": phoneVoice,
            "calendar_context_enabled": calendarContext, "weather_enabled": weatherContext,
            "home_context_enabled": homeContext, "presence_enabled": presence,
            "hourly_nothing_new": nothingNewHour.rawValue, "companion_auto_start": companionAutoStart,
            "look_buddy": lookBuddy,
            "buddy_idle": buddyIdle,
        ].merging(momentsDictionary()) { current, _ in current }
    }

    /// Reads a settings dictionary; a missing or malformed key keeps its default.
    public init(wc d: [String: Any]) {
        let r = Reader(d)
        var s = AmikaSettings()
        s.quietHours.enabled = r.bool("quiet_hours_enabled") ?? s.quietHours.enabled
        s.quietHours.start = r.string("quiet_start").flatMap(ClockTime.init) ?? s.quietHours.start
        s.quietHours.end = r.string("quiet_end").flatMap(ClockTime.init) ?? s.quietHours.end
        s.hourlyTimeVoice = r.bool("hourly_enabled") ?? s.hourlyTimeVoice
        s.hourlyDigest = r.bool("hourly_digest_enabled") ?? s.hourlyDigest
        s.autoLook = r.bool("auto_look_enabled") ?? s.autoLook
        s.manualLook = r.bool("manual_look_enabled") ?? s.manualLook
        s.voice = r.bool("voice_enabled") ?? s.voice
        s.haptics = r.bool("haptics_enabled") ?? s.haptics
        s.hapticsOnly = r.bool("haptics_only") ?? s.hapticsOnly
        s.healthContext = r.bool("health_context_enabled") ?? s.healthContext
        s.voiceSpeed = r.string("voice_speed").flatMap(VoiceSpeed.init) ?? s.voiceSpeed
        s.gmail = r.bool("gmail_enabled") ?? s.gmail
        s.outlook = r.bool("outlook_enabled") ?? s.outlook
        s.iMessage = r.bool("imessage_enabled") ?? s.iMessage
        s.voiceWithVoiceOver = r.bool("voice_with_voiceover") ?? s.voiceWithVoiceOver
        s.voiceDuringWorkout = r.bool("voice_during_workout") ?? s.voiceDuringWorkout
        s.alwaysListening = r.bool("always_listening") ?? s.alwaysListening
        s.wakePhrase = r.string("wake_phrase").map(WakePhraseMatcher.sanitizedPhrase) ?? s.wakePhrase
        s.listeningBatteryFloor = r.int("listening_battery_floor").map { min(max($0, 0), 100) } ?? s.listeningBatteryFloor
        s.listeningDevice = r.string("listening_device").flatMap(ListeningDevice.init(rawValue:)) ?? s.listeningDevice
        s.talkMode = r.string("talk_mode").flatMap(TalkMode.init(rawValue:)) ?? s.talkMode
        s.crisisCard = r.bool("crisis_card_enabled") ?? s.crisisCard
        s.crisisCountry = r.string("crisis_country").map(CrisisCountry.sanitized) ?? s.crisisCountry
        s.companionMode = r.bool("companion_mode") ?? s.companionMode
        s.companionBatteryFloor = r.int("companion_battery_floor").map { min(max($0, 0), 100) } ?? s.companionBatteryFloor
        s.smartAlarmChain = r.bool("smart_alarm_chain") ?? s.smartAlarmChain
        s.phoneVoice = r.bool("phone_voice") ?? s.phoneVoice
        s.readMoments(r)
        s.calendarContext = r.bool("calendar_context_enabled") ?? s.calendarContext
        s.weatherContext = r.bool("weather_enabled") ?? s.weatherContext
        s.homeContext = r.bool("home_context_enabled") ?? s.homeContext
        s.presence = r.bool("presence_enabled") ?? s.presence
        s.nothingNewHour = r.string("hourly_nothing_new").flatMap(NothingNewHour.init(rawValue:)) ?? s.nothingNewHour
        s.companionAutoStart = r.bool("companion_auto_start") ?? s.companionAutoStart
        s.lookBuddy = r.string("look_buddy").map { HerLook(stored: $0).stored } ?? s.lookBuddy
        s.buddyIdle = r.string("buddy_idle").map { BuddyIdle(rawValue: $0)?.stored ?? "" } ?? s.buddyIdle
        self = s
    }
}

/// Snooze / mute state (spec 16.3, 16.8): last write wins by timestamp.
public struct HourlyMute: Codable, Sendable, Equatable {
    public var snoozedUntil: Date?
    public var mutedDay: String?  // "2026-12-01" in the user's calendar
    public var updatedAt: Date

    public init(snoozedUntil: Date? = nil, mutedDay: String? = nil, updatedAt: Date) {
        self.snoozedUntil = snoozedUntil
        self.mutedDay = mutedDay
        self.updatedAt = updatedAt
    }

    public static func latest(_ a: HourlyMute, _ b: HourlyMute) -> HourlyMute {
        b.updatedAt > a.updatedAt ? b : a
    }

    public func isSilenced(at date: Date, calendar: Calendar) -> Bool {
        if let snoozedUntil, date < snoozedUntil { return true }
        return mutedDay == Self.dayKey(date, calendar: calendar)
    }

    public static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let p = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0)
    }
}

/// What an hour with nothing new does (docs/briefs/wrist.md part 1): the hourly was 16 identical taps and chimes a day.
public enum NothingNewHour: String, Codable, Sendable, CaseIterable {
    /// The notification with the time, no sound: the lightest tap the system gives (not measured on a device).
    case lightTap = "light_tap"
    /// No notification that hour (the complication still updates).
    case skip

    public var title: String {
        switch self {
        case .lightTap: "Light tap"
        case .skip: "Skip the hour"
        }
    }
}

public enum NothingNewDefault: ListeningSettingDefault { public static let value = NothingNewHour.lightTap }

// Defaults of the voice-route settings (decoded through ListeningSetting, so old saved settings keep working).
public enum LookIsHerOwn: ListeningSettingDefault { public static let value = "" }
public enum VoiceRouteOff: ListeningSettingDefault { public static let value = false }
public enum VoiceRouteOn: ListeningSettingDefault { public static let value = true }
public enum CompanionDefaultFloor: ListeningSettingDefault { public static let value = CompanionGuard.defaultBatteryFloor }

import Foundation

// Mirrors of the Bridge's M6/M7 schemas (amika-watch-bridge/bridge/schemas.py): /settings, /health-context,
// /avatar-state, /feedback, DELETE /data, /debug. Keys are spelled out so a rename on either side fails the shared
// contract fixtures (Tests/AmikaCoreTests/Fixtures/bridge).

/// The Bridge's copy of the user's settings. The keys are spec 22.2's Settings Sync keys, the same ones
/// `AmikaSettings.wcDictionary()` gives the Watch, so one set of names travels Phone -> Watch and Phone -> Bridge.
public struct BridgeSettings: Codable, Sendable, Equatable {
    public var quietHoursEnabled: Bool
    public var quietStart: String
    public var quietEnd: String
    public var hourlyEnabled: Bool
    public var hourlyDigestEnabled: Bool
    public var autoLookEnabled: Bool
    public var manualLookEnabled: Bool
    public var voiceEnabled: Bool
    public var hapticsEnabled: Bool
    public var hapticsOnly: Bool
    public var healthContextEnabled: Bool
    public var voiceSpeed: String
    public var gmailEnabled: Bool
    public var outlookEnabled: Bool
    public var imessageEnabled: Bool
    public var voiceWithVoiceover: Bool
    public var voiceDuringWorkout: Bool
    // Always Listening (D-007): settings only, wake audio never reaches the Bridge.
    public var alwaysListening: Bool
    public var wakePhrase: String
    public var listeningBatteryFloor: Int
    public var listeningDevice: String
    /// Crisis care (D-31): the crisis card beside her reply; the Bridge does not screen turns while it is off.
    public var crisisCardEnabled: Bool
    // Heart & rituals (Moments.swift)
    public var momentMorningEnabled: Bool
    public var momentStressEnabled: Bool
    public var momentBedtimeEnabled: Bool
    // Her knowledge of your day (docs/CONTEXT.md): each off by default.
    public var calendarContextEnabled: Bool
    public var weatherEnabled: Bool
    public var homeContextEnabled: Bool

    enum CodingKeys: String, CodingKey {
        case quietHoursEnabled = "quiet_hours_enabled", quietStart = "quiet_start", quietEnd = "quiet_end"
        case hourlyEnabled = "hourly_enabled", hourlyDigestEnabled = "hourly_digest_enabled"
        case autoLookEnabled = "auto_look_enabled", manualLookEnabled = "manual_look_enabled", voiceEnabled = "voice_enabled"
        case hapticsEnabled = "haptics_enabled", hapticsOnly = "haptics_only", healthContextEnabled = "health_context_enabled"
        case voiceSpeed = "voice_speed", gmailEnabled = "gmail_enabled", outlookEnabled = "outlook_enabled"
        case imessageEnabled = "imessage_enabled", voiceWithVoiceover = "voice_with_voiceover"
        case voiceDuringWorkout = "voice_during_workout"
        case alwaysListening = "always_listening", wakePhrase = "wake_phrase"
        case listeningBatteryFloor = "listening_battery_floor", listeningDevice = "listening_device"
        case crisisCardEnabled = "crisis_card_enabled"
        case momentMorningEnabled = "moment_morning_enabled", momentStressEnabled = "moment_stress_enabled"
        case momentBedtimeEnabled = "moment_bedtime_enabled"
        case calendarContextEnabled = "calendar_context_enabled", weatherEnabled = "weather_enabled"
        case homeContextEnabled = "home_context_enabled"
    }

    /// Every key is optional on the way in (spec 22.2 forward compatibility): an older Bridge does not send a key a
    /// newer app added, and that key takes the app's default. A key sent with the wrong type is still an error.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = BridgeSettings(AmikaSettings())
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) throws -> T {
            try c.decodeIfPresent(T.self, forKey: key) ?? fallback
        }
        quietHoursEnabled = try value(.quietHoursEnabled, d.quietHoursEnabled)
        quietStart = try value(.quietStart, d.quietStart)
        quietEnd = try value(.quietEnd, d.quietEnd)
        hourlyEnabled = try value(.hourlyEnabled, d.hourlyEnabled)
        hourlyDigestEnabled = try value(.hourlyDigestEnabled, d.hourlyDigestEnabled)
        autoLookEnabled = try value(.autoLookEnabled, d.autoLookEnabled)
        manualLookEnabled = try value(.manualLookEnabled, d.manualLookEnabled)
        voiceEnabled = try value(.voiceEnabled, d.voiceEnabled)
        hapticsEnabled = try value(.hapticsEnabled, d.hapticsEnabled)
        hapticsOnly = try value(.hapticsOnly, d.hapticsOnly)
        healthContextEnabled = try value(.healthContextEnabled, d.healthContextEnabled)
        voiceSpeed = try value(.voiceSpeed, d.voiceSpeed)
        gmailEnabled = try value(.gmailEnabled, d.gmailEnabled)
        outlookEnabled = try value(.outlookEnabled, d.outlookEnabled)
        imessageEnabled = try value(.imessageEnabled, d.imessageEnabled)
        voiceWithVoiceover = try value(.voiceWithVoiceover, d.voiceWithVoiceover)
        voiceDuringWorkout = try value(.voiceDuringWorkout, d.voiceDuringWorkout)
        alwaysListening = try value(.alwaysListening, d.alwaysListening)
        wakePhrase = try value(.wakePhrase, d.wakePhrase)
        listeningBatteryFloor = try value(.listeningBatteryFloor, d.listeningBatteryFloor)
        listeningDevice = try value(.listeningDevice, d.listeningDevice)
        crisisCardEnabled = try value(.crisisCardEnabled, d.crisisCardEnabled)
        momentMorningEnabled = try value(.momentMorningEnabled, d.momentMorningEnabled)
        momentStressEnabled = try value(.momentStressEnabled, d.momentStressEnabled)
        momentBedtimeEnabled = try value(.momentBedtimeEnabled, d.momentBedtimeEnabled)
        calendarContextEnabled = try value(.calendarContextEnabled, d.calendarContextEnabled)
        weatherEnabled = try value(.weatherEnabled, d.weatherEnabled)
        homeContextEnabled = try value(.homeContextEnabled, d.homeContextEnabled)
    }

    /// The Bridge's copy of `settings`: what the iPhone POSTs (spec 16.8: the iPhone is the source of truth).
    public init(_ settings: AmikaSettings) {
        quietHoursEnabled = settings.quietHours.enabled
        quietStart = settings.quietHours.start.text
        quietEnd = settings.quietHours.end.text
        hourlyEnabled = settings.hourlyTimeVoice
        hourlyDigestEnabled = settings.hourlyDigest
        autoLookEnabled = settings.autoLook
        manualLookEnabled = settings.manualLook
        voiceEnabled = settings.voice
        hapticsEnabled = settings.haptics
        hapticsOnly = settings.hapticsOnly
        healthContextEnabled = settings.healthContext
        voiceSpeed = settings.voiceSpeed.rawValue
        gmailEnabled = settings.gmail
        outlookEnabled = settings.outlook
        imessageEnabled = settings.iMessage
        voiceWithVoiceover = settings.voiceWithVoiceOver
        voiceDuringWorkout = settings.voiceDuringWorkout
        alwaysListening = settings.alwaysListening
        wakePhrase = settings.wakePhrase
        listeningBatteryFloor = settings.listeningBatteryFloor
        listeningDevice = settings.listeningDevice.rawValue
        crisisCardEnabled = settings.crisisCard
        momentMorningEnabled = settings.momentMorning
        momentStressEnabled = settings.momentStress
        momentBedtimeEnabled = settings.momentBedtime
        calendarContextEnabled = settings.calendarContext
        weatherEnabled = settings.weatherContext
        homeContextEnabled = settings.homeContext
    }
}

extension AmikaSettings {
    /// Settings read back from the Bridge (e.g. after reinstalling the app). A malformed time or speed keeps the default.
    public init(bridge b: BridgeSettings) {
        var s = AmikaSettings()
        s.quietHours = QuietHours(enabled: b.quietHoursEnabled, start: ClockTime(b.quietStart) ?? s.quietHours.start,
                                  end: ClockTime(b.quietEnd) ?? s.quietHours.end)
        s.hourlyTimeVoice = b.hourlyEnabled
        s.hourlyDigest = b.hourlyDigestEnabled
        s.autoLook = b.autoLookEnabled
        s.manualLook = b.manualLookEnabled
        s.voice = b.voiceEnabled
        s.haptics = b.hapticsEnabled
        s.hapticsOnly = b.hapticsOnly
        s.healthContext = b.healthContextEnabled
        s.voiceSpeed = VoiceSpeed(rawValue: b.voiceSpeed) ?? s.voiceSpeed
        s.gmail = b.gmailEnabled
        s.outlook = b.outlookEnabled
        s.iMessage = b.imessageEnabled
        s.voiceWithVoiceOver = b.voiceWithVoiceover
        s.voiceDuringWorkout = b.voiceDuringWorkout
        s.alwaysListening = b.alwaysListening
        s.wakePhrase = WakePhraseMatcher.sanitizedPhrase(b.wakePhrase)
        s.listeningBatteryFloor = min(max(b.listeningBatteryFloor, 0), 100)
        s.listeningDevice = ListeningDevice(rawValue: b.listeningDevice) ?? s.listeningDevice
        s.crisisCard = b.crisisCardEnabled
        s.momentMorning = b.momentMorningEnabled
        s.momentStress = b.momentStressEnabled
        s.momentBedtime = b.momentBedtimeEnabled
        s.calendarContext = b.calendarContextEnabled
        s.weatherContext = b.weatherEnabled
        s.homeContext = b.homeContextEnabled
        self = s
    }

    public var bridgeSettings: BridgeSettings { BridgeSettings(self) }
}

/// GET/POST /settings answer: the stored settings, when they were set (nil: never, these are the defaults), and the
/// keys the Bridge did not know (an older Bridge ignores newer keys instead of refusing them).
public struct SettingsResponse: Decodable, Sendable, Equatable {
    public var settings: BridgeSettings
    public var updatedAt: String?
    public var ignored: [String]

    enum CodingKeys: String, CodingKey { case updatedAt = "updated_at", ignored }

    public init(from decoder: Decoder) throws {
        settings = try BridgeSettings(from: decoder)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt)
        ignored = try c.decodeIfPresent([String].self, forKey: .ignored) ?? []
    }
}

/// POST /health-context (spec 4.8): the latest values, sent only while Health Context is on.
public struct HealthContextRequest: Codable, Sendable, Equatable {
    public var heartRate: Int?
    public var stepsToday: Int?
    public var workoutActive: Bool
    public var workoutType: String?

    enum CodingKeys: String, CodingKey {
        case heartRate = "heart_rate", stepsToday = "steps_today", workoutActive = "workout_active", workoutType = "workout_type"
    }

    public init(heartRate: Int? = nil, stepsToday: Int? = nil, workoutActive: Bool = false, workoutType: String? = nil) {
        self.heartRate = heartRate
        self.stepsToday = stepsToday
        self.workoutActive = workoutActive
        self.workoutType = workoutType
    }

    /// Sends nil fields as JSON null, as the Bridge's own example does.
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(heartRate, forKey: .heartRate)
        try c.encode(stepsToday, forKey: .stepsToday)
        try c.encode(workoutActive, forKey: .workoutActive)
        try c.encode(workoutType, forKey: .workoutType)
    }
}

public struct HealthContextResponse: Codable, Sendable, Equatable {
    public var ok: Bool
    public var stored: Bool
    public var error: String

    /// The Bridge has Health Context off while the iPhone has it on: POST /settings again.
    public var bridgeHasHealthOff: Bool { error == "health_context_off" }
}

/// GET /avatar-state (spec 5.2).
public struct AvatarStateResponse: Codable, Sendable, Equatable {
    public var state: String
    public var updatedAt: String?

    enum CodingKeys: String, CodingKey { case state, updatedAt = "updated_at" }

    public var avatar: AvatarState { AvatarState(bridge: state) }
}

/// POST /feedback (spec 21.5): "Amika said X, should have said Y".
public struct FeedbackRequest: Codable, Sendable, Equatable {
    public var said: String
    public var shouldSay: String
    public var sessionId: String?

    enum CodingKeys: String, CodingKey { case said, shouldSay = "should_say", sessionId = "session_id" }

    public init(said: String, shouldSay: String, sessionId: String? = nil) {
        self.said = said
        self.shouldSay = shouldSay
        self.sessionId = sessionId
    }
}

public struct FeedbackResponse: Codable, Sendable, Equatable {
    public var received: Bool
}

/// DELETE /data (spec 20.2 Delete All). The user typed DELETE; `force` stops OpenAmika if she is busy and wipes anyway.
public struct DeleteDataRequest: Codable, Sendable, Equatable {
    public var confirm: String
    public var force: Bool

    public init(force: Bool = false) {
        self.confirm = "DELETE"
        self.force = force
    }
}

public struct DeleteDataResponse: Codable, Sendable, Equatable {
    /// True only when the Bridge's data and (in live mode) OpenAmika's memory are both gone.
    public var deleted: Bool
    /// Rows removed per Bridge store: counts only.
    public var counts: [String: Int]
    /// wiped | skipped_mock | busy | refused | unreachable | unconfirmed | failed | not_attempted
    public var openamikaMemory: String
    /// OpenAmika keeps a backup of the wiped memory in memory_f/backups/<id> on the PC.
    public var openamikaBackupId: String?
    public var error: String

    enum CodingKeys: String, CodingKey {
        case deleted, counts, openamikaMemory = "openamika_memory", openamikaBackupId = "openamika_backup_id", error
    }

    public init(deleted: Bool, counts: [String: Int], openamikaMemory: String, openamikaBackupId: String?, error: String) {
        self.deleted = deleted
        self.counts = counts
        self.openamikaMemory = openamikaMemory
        self.openamikaBackupId = openamikaBackupId
        self.error = error
    }

    /// What the iPhone shows after Delete All (spec 20.2, 16.10: never a silent failure).
    public var userMessage: String {
        if deleted { return "All Amika data deleted" }
        // RT-09: a backup program had the database open; the Bridge finishes on its own as soon as it lets go.
        if error == "finishing" { return "Almost done - the Mac is finishing the last step on its own" }
        switch openamikaMemory {
        case "busy": return "Amika is busy - try again in a few seconds, or delete anyway"
        case "unreachable": return "OpenAmika is not running - start it on the Mac, then delete again"
        case "unconfirmed": return "OpenAmika did not confirm the wipe - check her memory on the Mac, then delete again"
        default:
            return error == "confirmation_required" ? "Type DELETE to confirm" : "Not everything was deleted - try again"
        }
    }
}

/// GET /debug (spec 16.12, 17.13, 21.1): for the Debug screen and the bug report. No content, only times, counts,
/// statuses and error kinds.
public struct DebugInfo: Codable, Sendable, Equatable {
    public var version: String
    public var startedAt: String
    public var uptimeS: Int
    public var serverTime: String
    public var timezone: String
    public var openamikaMode: String
    public var openamika: String
    public var lastTalkAt: String?
    public var lastDigestAt: String?
    public var lastLookAt: String?
    public var lastErrorKind: String?
    public var lastErrorAt: String?
    public var errors24h: Int
    public var authFailures24h: Int
    public var blockedIps: Int
    public var lastPurgeAt: String?
    public var lastPurgeRows: Int?
    public var backupAgeDays: Double?
    public var bonjour: String
    public var lanOnly: Bool
    public var apiKeyRotation: String
    public var healthContextEnabled: Bool
    public var healthContextAgeS: Int?
    public var storeCounts: [String: Int?]
    /// Optional endpoints this Bridge has ("export"). nil from a Bridge older than phone-wiring.
    public var capabilities: [String]?
    // bridge-ops (spec 21.1, 17.3, 17.4, 24.3): nil from an older Bridge or when that part is not on it.
    public var userId: String?
    public var gmail: String?
    public var outlook: String?
    public var pc: PcStatus?
    public var gpu: GpuStatus?
    /// The Mac guard's reading (memory pressure, heat): the guard that matters when the PC is a Mac (D-52).
    public var mac: MacStatus?
    /// The last wake from sleep the Bridge noticed; for 90 s after it a silent OpenAmika is not counted as down.
    public var pcWokeAt: String?
    public var openamikaDownSince: String?
    public var openamikaRestarts: Int?
    /// "off" (no OPENAMIKA_RESTART_CMD), "on", or "gave_up" after three tries.
    public var openamikaRestart: String?
    public var openamikaVersion: String?
    public var openamikaPinned: Bool?
    public var openamikaApiFingerprint: String?
    public var personaHash: String?

    enum CodingKeys: String, CodingKey {
        case version, startedAt = "started_at", uptimeS = "uptime_s", serverTime = "server_time", timezone
        case openamikaMode = "openamika_mode", openamika, lastTalkAt = "last_talk_at", lastDigestAt = "last_digest_at"
        case lastLookAt = "last_look_at", lastErrorKind = "last_error_kind", lastErrorAt = "last_error_at"
        case errors24h = "errors_24h", authFailures24h = "auth_failures_24h", blockedIps = "blocked_ips"
        case lastPurgeAt = "last_purge_at", lastPurgeRows = "last_purge_rows", backupAgeDays = "backup_age_days", bonjour
        case lanOnly = "lan_only", apiKeyRotation = "api_key_rotation", healthContextEnabled = "health_context_enabled"
        case healthContextAgeS = "health_context_age_s", storeCounts = "store_counts", capabilities
        case userId = "user_id", gmail, outlook, pc, gpu, mac, pcWokeAt = "pc_woke_at"
        case openamikaDownSince = "openamika_down_since"
        case openamikaRestarts = "openamika_restarts", openamikaRestart = "openamika_restart"
        case openamikaVersion = "openamika_version", openamikaPinned = "openamika_pinned"
        case openamikaApiFingerprint = "openamika_api_fingerprint", personaHash = "persona_hash"
    }

    /// Spec 21.2: back up weekly. nil when no backup is due.
    public var backupWarning: String? {
        guard let age = backupAgeDays else { return "No Bridge backup found - run backup on the Mac" }
        return age > 7 ? "Last Bridge backup is \(Int(age)) days old - run backup on the Mac" : nil
    }
}

import Foundation

// What happens at the top of the hour (spec 4.4, 16.3, 18.9): voice, haptic, or only a silent complication update.

public enum HapticKind: String, Sendable, Equatable {
    case notification  // hourly (2 taps)
    case alert  // NEEDS REPLY (3 strong taps)
    case success
    case failure
    case click
}

public struct DeviceConditions: Sendable, Equatable {
    /// System Focus (Do Not Disturb, Sleep, Work...). Spec 16.3: respect it, not only the app's quiet hours.
    public var focusActive = false
    public var theaterMode = false
    public var waterLock = false
    public var workoutActive = false
    public var lowPower = false
    public var voiceOverRunning = false

    public init(focusActive: Bool = false, theaterMode: Bool = false, waterLock: Bool = false, workoutActive: Bool = false,
                lowPower: Bool = false, voiceOverRunning: Bool = false) {
        self.focusActive = focusActive
        self.theaterMode = theaterMode
        self.waterLock = waterLock
        self.workoutActive = workoutActive
        self.lowPower = lowPower
        self.voiceOverRunning = voiceOverRunning
    }
}

public struct HourlyAction: Sendable, Equatable {
    /// Speak (her voice, or the system voice as fallback).
    public var speak: Bool
    /// Haptic taps to play, in order (empty = none).
    public var haptics: [HapticKind]
    /// Show the text (always, so a silent hour is still readable: spec 16.9 captions).
    public var showText: Bool
    /// Why voice was held back, for the Debug screen.
    public var reason: String

    public static let silent = HourlyAction(speak: false, haptics: [], showText: true, reason: "")
}

public enum HourlyPolicy {
    public static func decide(at date: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                              conditions: DeviceConditions, needsReply: Int) -> HourlyAction {
        func silent(_ reason: String) -> HourlyAction {
            HourlyAction(speak: false, haptics: [], showText: true, reason: reason)
        }
        if !settings.hourlyTimeVoice && !settings.hourlyDigest { return silent("hourly off") }
        if let mute, mute.isSilenced(at: date, calendar: calendar) { return silent("snoozed or muted today") }
        if settings.quietHours.contains(date, calendar: calendar) { return silent("quiet hours") }
        if conditions.focusActive { return silent("focus") }
        if conditions.theaterMode { return silent("theater mode") }

        let tap: [HapticKind] = settings.haptics ? [needsReply > 0 ? .alert : .notification] : []
        if settings.hapticsOnly {
            // Spec 18.9: 3 taps when something needs a reply, 1 tap for all clear.
            let pattern: [HapticKind] = needsReply > 0 ? [.alert, .alert, .alert] : [.notification]
            return HourlyAction(speak: false, haptics: pattern, showText: true, reason: "haptics only")
        }
        if conditions.waterLock { return HourlyAction(speak: false, haptics: tap, showText: true, reason: "water lock") }
        if conditions.workoutActive && !settings.voiceDuringWorkout {
            return HourlyAction(speak: false, haptics: tap, showText: true, reason: "workout")
        }
        if !settings.voice { return HourlyAction(speak: false, haptics: tap, showText: true, reason: "voice off") }
        if conditions.voiceOverRunning && !settings.voiceWithVoiceOver {
            return HourlyAction(speak: false, haptics: tap, showText: true, reason: "VoiceOver reads the text")
        }
        return HourlyAction(speak: true, haptics: tap, showText: true, reason: "")
    }

    /// Background refreshes per hour to ask for (spec 2.4: about 4 with a complication; 16.3: 1 in Low Power).
    public static func refreshesPerHour(conditions: DeviceConditions) -> Int {
        conditions.lowPower ? 1 : 4
    }

    /// Spec 16.11: cache the digest 15 minutes; do not fetch on every wrist raise.
    public static func shouldFetchDigest(lastFetch: Date?, now: Date, force: Bool) -> Bool {
        force || lastFetch.map { now.timeIntervalSince($0) >= 15 * 60 } ?? true
    }
}

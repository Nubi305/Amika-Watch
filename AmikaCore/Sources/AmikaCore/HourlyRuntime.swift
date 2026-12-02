import Foundation

// What the hourly flow adds on top of M3 (docs/HOURLY.md). Which hours notify, quiet hours, snooze, mute,
// identifiers and bodies come from `HourlyNotificationPlan`; background wakes from `BackgroundRefreshPlanner`.
// This file keeps only the new parts: her voice clips (which clip belongs to which hour, the sound a notification
// gets, when a clip is deleted, which hour the iPhone renders) and which device speaks the hour (the Watch, or the
// iPhone when the Watch is on its charger = off the wrist).

/// The sound of one hourly notification.
public enum HourlySound: Sendable, Equatable {
    /// No sound or haptic (Haptics off: the plan's `playsSound == false`).
    case silent
    /// The system notification sound, with the system's notification haptic.
    case systemDefault
    /// Her voice: a clip in the app's Library/Sounds, played by the system at delivery. iPhone only: watchOS has no
    /// custom notification sounds (docs/HOURLY.md 1a), so on the Watch she speaks when the notification is tapped.
    case clip(fileName: String)
}

/// Which device speaks the hour (spec 13 criterion 8: "the Phone speaks when the Watch is off-wrist").
public enum HourlySpeaker: String, Sendable, Equatable {
    case watch, phone
}

public enum HourlyRuntime {
    /// The iPhone's own hourly (only while it is the speaker) gets its own ids, so the Watch's and the iPhone's
    /// pending notifications never replace or remove each other.
    public static let phonePrefix = "amika-hourly-phone-"
    public static let clipPrefix = "amika-clip-"
    public static let clipExtension = "wav"
    /// A clip is kept this long after its hour, so a late tap still plays it, then deleted (spec 2.7).
    public static let clipGrace: TimeInterval = 15 * 60
    /// A Watch report older than this means the Watch has gone quiet (dead, off, far away): the iPhone speaks.
    public static let watchReportStaleAfter: TimeInterval = 2 * 3600

    // MARK: names

    public static func clipFileName(for hour: Date) -> String {
        "\(clipPrefix)\(Int(hour.timeIntervalSince1970.rounded())).\(clipExtension)"
    }

    /// The hour a clip file is for; nil for any file that is not one of ours.
    public static func hour(fromClipName name: String) -> Date? {
        guard name.hasPrefix(clipPrefix), name.hasSuffix(".\(clipExtension)") else { return nil }
        let stem = name.dropFirst(clipPrefix.count).dropLast(clipExtension.count + 1)
        guard let seconds = Int(stem), seconds > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(seconds))
    }

    /// The iPhone's id for an hour: M3's id with the phone prefix.
    public static func phoneIdentifier(for hour: Date) -> String {
        phonePrefix + HourlyNotificationPlan.identifier(for: hour).dropFirst(HourlyNotification.threadIdentifier.count + 1)
    }

    // MARK: clips

    /// The newest clip made for exactly this hour (an instant: after a zone change an old clip never matches).
    public static func clip(for hour: Date, in clips: [HourlyClipMeta]) -> HourlyClipMeta? {
        clips.filter { abs($0.hourStart - hour.timeIntervalSince1970) < 1 }.max { $0.timestamp < $1.timestamp }
    }

    /// Would her voice be heard this hour? M3's plan says whether the hour notifies at all; the policy adds the voice
    /// rules (voice off, haptics-only, VoiceOver, workout...).
    public static func speaks(_ notification: HourlyNotification, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                              conditions: DeviceConditions) -> Bool {
        HourlyPolicy.decide(at: notification.fireDate, calendar: calendar, settings: settings, mute: mute, conditions: conditions,
                            needsReply: 0).speak
    }

    /// The sound for one of M3's notifications. `customSounds`: true on the iPhone, false on the Watch (1a).
    public static func sound(for notification: HourlyNotification, speaks: Bool, clips: [HourlyClipMeta],
                             customSounds: Bool) -> HourlySound {
        guard notification.playsSound else { return .silent }
        if customSounds, speaks, let clip = clip(for: notification.fireDate, in: clips) { return .clip(fileName: clip.fileName) }
        return .systemDefault
    }

    /// The notification's text: the clip's line when there is one (what she will say), else M3's body.
    public static func body(for notification: HourlyNotification, clips: [HourlyClipMeta]) -> String {
        clip(for: notification.fireDate, in: clips).map(\.text) ?? notification.body
    }

    /// Clip files to delete: played (past the grace time), replaced by a newer clip for the same hour, or for an
    /// upcoming hour that is no longer planned (zone change, snooze, quiet hours), plus files of ours with no metadata.
    /// Never a file that is not ours.
    public static func clipsToDelete(files: [String], clips: [HourlyClipMeta], now: Date, plannedHours: [Date]) -> [String] {
        let planned = Set(plannedHours.map { Int($0.timeIntervalSince1970.rounded()) })
        var keep = Set<String>()
        for clip in clips {
            let hour = Date(timeIntervalSince1970: clip.hourStart)
            guard now.timeIntervalSince(hour) <= clipGrace else { continue }
            if hour > now && !planned.contains(Int(clip.hourStart.rounded())) { continue }
            if self.clip(for: hour, in: clips) == clip { keep.insert(clip.fileName) }
        }
        return files.filter { hour(fromClipName: $0) != nil && !keep.contains($0) }.sorted()
    }

    /// The hour the iPhone should render a clip for now, if any: the next hour M3's plan notifies, if her voice
    /// would be heard then and no clip for it exists yet. Rendered once per hour.
    public static func hourToRender(now: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                                    existing: [HourlyClipMeta]) -> Date? {
        let slot = HourlyNotificationPlan.plan(after: now, hours: 1, calendar: calendar, clock: .twentyFour, settings: settings,
                                               mute: mute, digest: nil).first
        guard let note = slot?.notification,
              speaks(note, calendar: calendar, settings: settings, mute: mute, conditions: DeviceConditions()),
              clip(for: note.fireDate, in: existing) == nil else { return nil }
        return note.fireDate
    }

    /// M3 ids of ours that are pending but no longer planned. `prefix` picks the Watch's (M3's) or the iPhone's.
    public static func staleIdentifiers(pending: [String], keep: [String], phone: Bool) -> [String] {
        let wanted = Set(keep)
        let watchPrefix = HourlyNotification.threadIdentifier + "-"
        return pending.filter { id in
            guard !wanted.contains(id) else { return false }
            return phone ? id.hasPrefix(phonePrefix) : id.hasPrefix(watchPrefix) && !id.hasPrefix(phonePrefix)
        }
    }

    // MARK: who speaks

    /// The Watch speaks unless it is on its charger (the only public sign it is off the wrist, docs/HOURLY.md 1d),
    /// is not there at all, or has not reported for two hours. No report yet: the Watch (it plans its own hours, and
    /// an iPhone notification would be mirrored to the Watch on top of its own).
    public static func speaker(watchPaired: Bool, watchAppInstalled: Bool, lastReport: WatchStateReport?, now: Date) -> HourlySpeaker {
        guard watchPaired, watchAppInstalled else { return .phone }
        guard let report = lastReport else { return .watch }
        let reportedAt = Date(timeIntervalSince1970: report.timestamp)
        if now.timeIntervalSince(reportedAt) > watchReportStaleAfter { return .phone }
        return report.charging ? .phone : .watch
    }
}

// MARK: - Bridge models for POST /hourly/clip (bridge/hourly_voice.py)

public struct HourlyClipRequest: Codable, Sendable, Equatable {
    public var text: String
    /// ISO 8601 with offset: "2026-12-01T15:00:00-05:00".
    public var hour: String

    public init(text: String, hour: String) {
        self.text = text
        self.hour = hour
    }

    public init(text: String, hour: Date, timeZone: TimeZone) {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = timeZone
        formatter.formatOptions = [.withInternetDateTime]
        self.init(text: String(text.prefix(300)), hour: formatter.string(from: hour))
    }
}

public struct HourlyClipResponse: Codable, Sendable, Equatable {
    public var hour: String
    public var audioBase64: String
    public var audioFormat: String
    public var sampleRate: Int
    public var durationMs: Int
    public var voice: String
    public var truncated: Bool
    public var error: String

    enum CodingKeys: String, CodingKey {
        case hour, voice, truncated, error
        case audioBase64 = "audio_base64", audioFormat = "audio_format", sampleRate = "sample_rate", durationMs = "duration_ms"
    }

    /// The WAV bytes, or nil if they are not a RIFF/WAVE file (never handed to the system as a sound then).
    public var wav: Data? {
        guard let data = Data(base64Encoded: audioBase64), data.count > 44,
              data.prefix(4) == Data("RIFF".utf8), data.subdata(in: 8..<12) == Data("WAVE".utf8) else { return nil }
        return data
    }
}

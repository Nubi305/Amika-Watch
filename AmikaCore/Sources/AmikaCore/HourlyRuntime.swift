import Foundation

// The glue of the hourly flow (spec 4.4, 16.3, 16.7, 2.4; docs/HOURLY.md): what the Watch schedules for the next hours,
// which voice clip belongs to which hour, when clips are deleted, when the next background refresh is asked for, and
// whether the Watch or the iPhone speaks (Watch on its charger = off the wrist). Pure logic: the Watch's
// HourlyScheduler and the iPhone's HourlyClipRenderer turn these values into UNNotificationRequests and files.

/// The sound of one hourly notification.
public enum HourlySound: Sendable, Equatable {
    /// No sound and no haptic: the hour is silent (quiet hours, Focus, snoozed...). Not scheduled at all.
    case silent
    /// The system notification sound, which brings the system's notification haptic with it.
    case systemDefault
    /// Her voice: a clip file in the app's Library/Sounds, played by the system at delivery. iPhone only: watchOS has
    /// no custom notification sounds (docs/HOURLY.md 1a), so on the Watch she speaks when the notification is tapped.
    case clip(fileName: String)
}

/// One top-of-hour notification to schedule.
public struct HourlySlot: Sendable, Equatable {
    public var fireDate: Date
    public var identifier: String
    public var body: String
    public var sound: HourlySound
    /// The policy's decision, kept so the app can tell why an hour has no voice (Debug screen).
    public var action: HourlyAction
    public var timeSensitive: Bool

    public init(fireDate: Date, identifier: String, body: String, sound: HourlySound, action: HourlyAction, timeSensitive: Bool) {
        self.fireDate = fireDate
        self.identifier = identifier
        self.body = body
        self.sound = sound
        self.action = action
        self.timeSensitive = timeSensitive
    }
}

/// What the Watch knows about the digest when it plans (only the spoken summary: never message bodies, spec 17.7).
public struct HourlyDigestSnapshot: Sendable, Equatable {
    public var digestId: String
    public var needsReply: Int
    public var summary: String
    public var fetchedAt: Date

    public init(digestId: String, needsReply: Int, summary: String, fetchedAt: Date) {
        self.digestId = digestId
        self.needsReply = needsReply
        self.summary = summary
        self.fetchedAt = fetchedAt
    }
}

/// Which device speaks the hour (spec 13 criterion 8: "the Phone speaks when the Watch is off-wrist").
public enum HourlySpeaker: String, Sendable, Equatable {
    case watch, phone
}

public enum HourlyRuntime {
    public static let categoryIdentifier = "amika-hourly"  // V15_DESIGN section 9
    public static let threadIdentifier = "amika"  // spec 16.3: grouped under one "Amika" thread
    public static let watchPrefix = "amika-hourly-"
    public static let phonePrefix = "amika-hourly-phone-"
    public static let clipPrefix = "amika-hourly-"
    public static let clipExtension = "wav"
    /// Hours scheduled ahead. iOS and watchOS keep at most 64 pending local notifications per app; 12 leaves room
    /// for the other categories and the plan is rebuilt at every background refresh anyway.
    public static let horizon = 12
    /// A digest older than this is not read out as if it were fresh (spec 4.4: "Do NOT show stale as fresh").
    public static let digestFreshFor: TimeInterval = 90 * 60
    /// A clip is kept this long after its hour, so a late delivery can still play it, then deleted (spec 2.7).
    public static let clipGrace: TimeInterval = 15 * 60
    /// Minute of the hour the Watch asks to be woken to prepare the next hour (spec 2.4, 4.4 step 8).
    public static let refreshMinute = 45
    /// A Watch report older than this means the Watch has gone quiet (dead, off, far away): the iPhone speaks.
    public static let watchReportStaleAfter: TimeInterval = 2 * 3600

    // MARK: identifiers

    public static func identifier(for fireDate: Date, prefix: String = watchPrefix) -> String {
        "\(prefix)\(Int(fireDate.timeIntervalSince1970.rounded()))"
    }

    public static func clipFileName(for fireDate: Date) -> String {
        "\(clipPrefix)\(Int(fireDate.timeIntervalSince1970.rounded())).\(clipExtension)"
    }

    /// The hour a clip file or notification identifier is for; nil for anything that is not ours.
    public static func fireDate(fromName name: String) -> Date? {
        var stem = name.hasSuffix(".\(clipExtension)") ? String(name.dropLast(clipExtension.count + 1)) : name
        for prefix in [phonePrefix, watchPrefix] where stem.hasPrefix(prefix) {
            stem = String(stem.dropFirst(prefix.count))
            guard let seconds = Int(stem), seconds > 0 else { return nil }
            return Date(timeIntervalSince1970: TimeInterval(seconds))
        }
        return nil
    }

    // MARK: the plan

    /// The line for one hour: "It's 3pm. You have 2 that need you: Sarah about dinner." The digest part only while
    /// the digest is fresh for that hour, so a Watch that missed its refreshes says the time, not old news.
    public static func line(at hour: Date, calendar: Calendar, clock: HourClock, settings: AmikaSettings,
                            digest: HourlyDigestSnapshot?) -> String {
        let fresh = digest.flatMap { hour.timeIntervalSince($0.fetchedAt) <= digestFreshFor ? $0 : nil }
        let summary = settings.hourlyDigest ? fresh?.summary : nil
        let text = TimeText.hourlyAnnouncement(at: hour, calendar: calendar, clock: clock, includeTime: settings.hourlyTimeVoice,
                                               digestSummary: summary)
        if text.isEmpty, settings.hourlyDigest {
            return "It's \(TimeText.spoken(hour, calendar: calendar, clock: clock))."  // digest on, nothing fresh to say
        }
        return text
    }

    /// The notifications for the next `count` top-of-hour moments (DST-safe, in the calendar's current zone).
    /// A silent hour gets no notification; the complication still updates from its own timeline.
    /// `customSounds`: true on the iPhone, false on the Watch (docs/HOURLY.md 1a). `timeSensitive` stays false on a
    /// free Apple ID (1e). `clips` are the clips on disk; one is used only for its exact hour, so after a time-zone change an old clip
    /// is never played at the wrong time (it falls back to the system sound and is deleted by `clipsToDelete`).
    public static func plan(now: Date, calendar: Calendar, clock: HourClock, settings: AmikaSettings, mute: HourlyMute?,
                            conditions: DeviceConditions, digest: HourlyDigestSnapshot?, clips: [HourlyClipMeta],
                            customSounds: Bool, timeSensitive: Bool = false, count: Int = horizon) -> [HourlySlot] {
        HourlySchedule.nextHours(after: now, count: count, calendar: calendar).compactMap { hour in
            let needsReply = digest.map { hour.timeIntervalSince($0.fetchedAt) <= digestFreshFor ? $0.needsReply : 0 } ?? 0
            let action = HourlyPolicy.decide(at: hour, calendar: calendar, settings: settings, mute: mute,
                                             conditions: conditions, needsReply: needsReply)
            guard action.speak || !action.haptics.isEmpty else { return nil }
            let clip = action.speak ? clip(for: hour, in: clips) : nil
            let body = clip?.text ?? line(at: hour, calendar: calendar, clock: clock, settings: settings, digest: digest)
            let sound: HourlySound = customSounds ? clip.map { .clip(fileName: $0.fileName) } ?? .systemDefault : .systemDefault
            return HourlySlot(fireDate: hour, identifier: identifier(for: hour), body: body, sound: sound, action: action,
                              timeSensitive: timeSensitive)
        }
    }

    /// The newest clip made for exactly this hour.
    public static func clip(for hour: Date, in clips: [HourlyClipMeta]) -> HourlyClipMeta? {
        clips.filter { abs($0.hourStart - hour.timeIntervalSince1970) < 1 }.max { $0.timestamp < $1.timestamp }
    }

    /// Pending identifiers of ours that the new plan no longer has (snoozed, muted, quiet hours, zone change).
    /// The rest are re-added with the same identifier, which replaces them.
    public static func staleIdentifiers(pending: [String], plan: [HourlySlot], prefix: String = watchPrefix) -> [String] {
        let keep = Set(plan.map(\.identifier))
        return pending.filter { id in
            guard id.hasPrefix(prefix), !keep.contains(id) else { return false }
            return prefix != watchPrefix || !id.hasPrefix(phonePrefix)  // the Watch prefix is a prefix of the iPhone's
        }
    }

    // MARK: clips

    /// Clip files to delete: played (past the grace time), replaced by a newer clip for the same hour, or for an
    /// hour that is no longer planned (zone change, snooze), plus files of ours with no metadata. Never anything else.
    public static func clipsToDelete(files: [String], clips: [HourlyClipMeta], now: Date, plannedHours: [Date]) -> [String] {
        let planned = Set(plannedHours.map { Int($0.timeIntervalSince1970.rounded()) })
        var keep = Set<String>()
        for clip in clips {
            let hour = Date(timeIntervalSince1970: clip.hourStart)
            guard now.timeIntervalSince(hour) <= clipGrace else { continue }
            let isUpcoming = hour > now
            if isUpcoming && !planned.contains(Int(clip.hourStart.rounded())) { continue }
            if self.clip(for: hour, in: clips) == clip { keep.insert(clip.fileName) }
        }
        return files.filter { fireDate(fromName: $0) != nil && $0.hasSuffix(".\(clipExtension)") && !keep.contains($0) }.sorted()
    }

    /// The hour the iPhone should render a clip for now, if any: the next top of the hour, when it would speak
    /// (as far as the iPhone knows: the Watch decides again with its own conditions) and no clip for it exists yet.
    public static func hourToRender(now: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                                    existing: [HourlyClipMeta]) -> Date? {
        guard let hour = HourlySchedule.nextHours(after: now, count: 1, calendar: calendar).first else { return nil }
        let action = HourlyPolicy.decide(at: hour, calendar: calendar, settings: settings, mute: mute,
                                         conditions: DeviceConditions(), needsReply: 0)
        guard action.speak, clip(for: hour, in: existing) == nil else { return nil }
        return hour
    }

    // MARK: background refresh (spec 2.4, 4.4 step 8)

    /// The next wake to ask for: minute 45 of an hour, at least 5 minutes away, so the iPhone has 15 minutes to
    /// render the next hour's clip and send it. Always scheduled before a background task completes.
    public static func nextRefresh(after now: Date, calendar: Calendar) -> Date {
        var cursor = now.addingTimeInterval(5 * 60)
        for _ in 0..<3 {
            if let next = calendar.nextDate(after: cursor, matching: DateComponents(minute: refreshMinute, second: 0),
                                            matchingPolicy: .nextTime, direction: .forward) {
                return next
            }
            cursor = cursor.addingTimeInterval(3600)
        }
        return now.addingTimeInterval(3600)
    }

    // MARK: snooze / mute (spec 16.3: "Snooze must actually snooze next hourly")

    /// Snooze 1h from the notification of `hour`: the next hour is silent, the one after speaks again.
    public static func snooze(from hour: Date, now: Date) -> HourlyMute {
        HourlyMute(snoozedUntil: hour.addingTimeInterval(3600 + 60), mutedDay: nil, updatedAt: now)
    }

    public static func muteToday(now: Date, calendar: Calendar) -> HourlyMute {
        HourlyMute(snoozedUntil: nil, mutedDay: HourlyMute.dayKey(now, calendar: calendar), updatedAt: now)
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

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

    /// iOS keeps the 64 requests that ring soonest (HourlyNotificationPlan.maxPending). Before a hard moment's check-in
    /// is booked, the furthest of the iPhone's hourly lines give way so that it is always among them: `pending` is every
    /// request waiting now. The person's own reminders are never touched.
    public static func givesWay(pending: [String], checkIn: String) -> [String] {
        let over = pending.filter { $0 != checkIn }.count - (HourlyNotificationPlan.maxPending - 1)
        guard over > 0 else { return [] }
        return Array(pending.filter { $0.hasPrefix(phonePrefix) }.sorted().suffix(over))  // the identifier ends in its hour
    }

    /// How many hours the iPhone may book now: with a check-in waiting, only what leaves room for it.
    public static func phoneRoom(pending: [String], checkInWaits: Bool, hours: Int) -> Int {
        guard checkInWaits else { return hours }
        return max(0, min(hours, HourlyNotificationPlan.maxPending - pending.filter { !$0.hasPrefix(phonePrefix) }.count))
    }

    /// The iPhone's id for an hour: M3's id with the phone prefix.
    public static func phoneIdentifier(for hour: Date) -> String {
        phonePrefix + HourlyNotificationPlan.identifier(for: hour).dropFirst(HourlyNotification.threadIdentifier.count + 1)
    }

    // MARK: clips

    /// The Bridge's `voice` for a clip in her own voice; "stock" is Kokoro (her brain's voice on an Intel Mac), "tone"
    /// the two-note chime it sends when no TTS is plugged in (docs/briefs/own-voice.md).
    public static let spokenVoice = HourlyVoiceLabel.amika.rawValue
    public static let stockVoice = HourlyVoiceLabel.stock.rawValue

    /// A clip with a voice in it: hers or the stock one. A chime is not her line: it is never played for it, nor used
    /// as the iPhone's sound (review B1); the Watch then reads the line with the system voice, the iPhone uses the
    /// default sound.
    public static func isSpoken(_ clip: HourlyClipMeta) -> Bool { isSpoken(voice: clip.voice) }
    public static func isSpoken(voice: String) -> Bool { voice == spokenVoice || voice == stockVoice }

    /// The voice that will be heard for this hour: the clip's (hers or stock), else the device's own system voice.
    public static func voiceLabel(for hour: Date, in clips: [HourlyClipMeta]) -> HourlyVoiceLabel {
        clip(for: hour, in: clips).flatMap { HourlyVoiceLabel(clipVoice: $0.voice) } ?? .system
    }

    /// The newest clip with a voice made for exactly this hour (an instant: after a zone change an old clip never
    /// matches). Chime clips are ignored.
    public static func clip(for hour: Date, in clips: [HourlyClipMeta]) -> HourlyClipMeta? {
        clips.filter { isSpoken($0) && abs($0.hourStart - hour.timeIntervalSince1970) < 1 }.max { $0.timestamp < $1.timestamp }
    }

    /// Ask the Bridge again for this clip: it is the stock voice and the Bridge said her own voice is still making the
    /// line (`own_voice_pending`), and its hour has not come. Asked again, the same line comes back in her voice.
    public static func shouldAskAgain(_ clip: HourlyClipMeta, now: Date) -> Bool {
        clip.voice == stockVoice && clip.ownVoicePending && clip.hourStart > now.timeIntervalSince1970
    }

    /// How long to wait in the same pass before asking again (the iPhone is awake for a short while only): the
    /// Bridge's `retry_after_s` when it is short enough, else nil (the next pass asks).
    public static let askAgainWithin: Int = 15
    public static func askAgainDelay(_ response: HourlyClipResponse) -> Int? {
        guard response.voice == stockVoice, response.ownVoicePending, response.retryAfterS > 0,
              response.retryAfterS <= askAgainWithin else { return nil }
        return response.retryAfterS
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
        // Nothing new this hour: no chime (docs/briefs/wrist.md part 1); the light tap is the system's, not a sound.
        return notification.nothingNew ? .silent : .systemDefault
    }

    /// The notification's text: the clip's line when there is one (what she will say), else M3's body.
    public static func body(for notification: HourlyNotification, clips: [HourlyClipMeta]) -> String {
        // A spare clip only says the time: the text keeps what M3's plan has to show (the digest hint).
        guard let clip = clip(for: notification.fireDate, in: clips), !isTimeOnly(clip) else { return notification.body }
        return clip.text
    }

    // MARK: spare clips for when the Bridge cannot be reached (D-52: the PC is a laptop, and it sleeps)

    /// `digestId` of a spare clip: her voice saying only the time ("It's 4pm."), rendered hours ahead while the
    /// Bridge is awake. At :45 the clip with the digest replaces it; if the Bridge is asleep by then, the spare is
    /// what the Watch plays and what the iPhone's hourly sounds like, so she still speaks the hour in her own voice.
    public static let timeOnlyDigestId = "time_only"
    public static func isTimeOnly(_ clip: HourlyClipMeta) -> Bool { clip.digestId == timeOnlyDigestId }
    /// How far ahead spares are kept, and how many are asked of the Bridge in one pass (her voice server renders one
    /// at a time; the rest come on the next passes).
    public static let spareHoursAhead = 12
    public static let sparesPerPass = 3

    public struct SpareClip: Sendable, Equatable {
        public var hour: Date
        public var text: String
    }

    /// The spare clips to render now: the next planned hours (at most `ahead`) where her voice would be heard and
    /// no clip of any kind exists (or a stock one her own voice is still making), soonest first, at most `limit`.
    /// None when she does not say the time.
    public static func spareClipsToRender(now: Date, calendar: Calendar, clock: HourClock, settings: AmikaSettings,
                                          mute: HourlyMute?, existing: [HourlyClipMeta], ahead: Int = spareHoursAhead,
                                          limit: Int = sparesPerPass) -> [SpareClip] {
        guard settings.hourlyTimeVoice else { return [] }
        let notes = HourlyNotificationPlan.notifications(after: now, hours: ahead, calendar: calendar, clock: clock,
                                                         settings: settings, mute: mute, digest: nil)
        return notes.filter { note in
            speaks(note, calendar: calendar, settings: settings, mute: mute, conditions: DeviceConditions())
                && (clip(for: note.fireDate, in: existing).map { shouldAskAgain($0, now: now) } ?? true)
        }.prefix(limit).map { note in
            SpareClip(hour: note.fireDate, text: TimeText.hourlyAnnouncement(at: note.fireDate, calendar: calendar, clock: clock,
                                                                             includeTime: true, digestSummary: nil))
        }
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
    /// would be heard then and no clip for it exists yet (a spare, time-only clip does not count: the line with the
    /// digest replaces it; nor does a stock clip whose line her own voice is still making). Rendered once per hour.
    public static func hourToRender(now: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                                    existing: [HourlyClipMeta]) -> Date? {
        let slot = HourlyNotificationPlan.plan(after: now, hours: 1, calendar: calendar, clock: .twentyFour, settings: settings,
                                               mute: mute, digest: nil).first
        guard let note = slot?.notification,
              speaks(note, calendar: calendar, settings: settings, mute: mute, conditions: DeviceConditions()),
              clip(for: note.fireDate, in: existing).map({ isTimeOnly($0) || shouldAskAgain($0, now: now) }) ?? true
        else { return nil }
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

    // MARK: the iPhone's own hours (review B2-B4)

    /// The iPhone's hourly notifications. Exactly one device rings each hour (docs/briefs/wrist.md part 1):
    /// - the Watch reports the last hour it has booked (`bookedThrough`); the iPhone books only hours after it, so a
    ///   report hours old (no Amika on the face = no background time) still never gives both;
    /// - on its charger (= off the wrist) the Watch withdraws its own hours, and the iPhone books every planned hour;
    /// - a Watch that has not reported at all, or an older Watch app (no `bookedThrough`): as before, hours from 2 h
    ///   after its last on-wrist report (or every hour once that report is 2 h old or the Watch is not there).
    /// The cost of the first rule: a Watch that dies with hours booked leaves those hours silent (up to its 12).
    /// Snooze / Mute Today: the newer of the Watch's (in its report) and the iPhone's own.
    public static func phoneNotifications(now: Date, hours: Int, calendar: Calendar, clock: HourClock, settings: AmikaSettings,
                                          phoneMute: HourlyMute?, digest: HourlyDigestInfo?, watchPaired: Bool,
                                          watchAppInstalled: Bool, lastReport: WatchStateReport?,
                                          bridge: Bool = true) -> [HourlyNotification] {
        let mute = [lastReport?.mute, phoneMute].compactMap { $0 }.reduce(nil as HourlyMute?) { a, b in a.map { HourlyMute.latest($0, b) } ?? b }
        let notes = HourlyNotificationPlan.notifications(after: now, hours: hours, calendar: calendar, clock: clock,
                                                         settings: settings, mute: mute, digest: digest, bridge: bridge)
        let from = phoneHoursStart(now: now, watchPaired: watchPaired, watchAppInstalled: watchAppInstalled, lastReport: lastReport)
        return notes.filter { $0.fireDate >= from }
    }

    /// The first instant the iPhone may ring (the rules above).
    public static func phoneHoursStart(now: Date, watchPaired: Bool, watchAppInstalled: Bool,
                                       lastReport: WatchStateReport?) -> Date {
        guard watchPaired, watchAppInstalled else { return .distantPast }
        if let report = lastReport, report.charging { return .distantPast }
        if let report = lastReport, let booked = report.bookedThrough {
            // The Watch's booked hours hold the iPhone off only while its report is at most 2 h old (lead review): a
            // dead Watch costs at most about 2 h of silence, a live one reports again before then.
            let held = Date(timeIntervalSince1970: report.timestamp).addingTimeInterval(watchReportStaleAfter)
            return min(Date(timeIntervalSince1970: booked + 1), held)
        }
        if speaker(watchPaired: watchPaired, watchAppInstalled: watchAppInstalled, lastReport: lastReport, now: now) == .phone {
            return .distantPast
        }
        let reportedAt = lastReport.map { Date(timeIntervalSince1970: $0.timestamp) } ?? now
        return reportedAt.addingTimeInterval(watchReportStaleAfter)
    }

    /// The Watch's own hourly: the plan, or none while it is on its charger (the iPhone has those hours then). It books
    /// at most 2 h ahead (`watchReportStaleAfter`, lead review), the same window its report holds the iPhone off: past
    /// it the iPhone has the hours, so a dead Watch costs at most about 2 h and a live one that gets no background
    /// time (not on the face) is never doubled; it books its next 2 h at its next run and reports them.
    public static func watchNotifications(_ planned: [HourlyNotification], charging: Bool, now: Date) -> [HourlyNotification] {
        charging ? [] : planned.filter { $0.fireDate <= now.addingTimeInterval(watchReportStaleAfter) }
    }

    /// What the Watch reports as booked: its last hour, nil when none.
    public static func bookedThrough(_ booked: [HourlyNotification]) -> TimeInterval? {
        booked.map(\.fireDate.timeIntervalSince1970).max()
    }

    /// When the digest was last confirmed by the Bridge: a failed refresh keeps the old time, so a digest from 9am
    /// is not read out at 6pm as current (spec 4.4 "Do NOT show stale as fresh"). Nil until one has been fetched.
    public static func digestConfirmedAt(previous: Date?, refreshSucceeded: Bool, now: Date) -> Date? {
        refreshSucceeded ? now : previous
    }

    /// Whether she speaks at this hour (the policy's voice rules: voice off, haptics only, VoiceOver, workout, mute,
    /// quiet hours). Used when the hourly arrives with the app open or is tapped (review non-blocking 1).
    public static func speaksAt(_ hour: Date, calendar: Calendar, settings: AmikaSettings, mute: HourlyMute?,
                                conditions: DeviceConditions) -> Bool {
        HourlyPolicy.decide(at: hour, calendar: calendar, settings: settings, mute: mute, conditions: conditions, needsReply: 0).speak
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
        self.init(text: Self.cut(text), hour: formatter.string(from: hour))
    }

    /// The Bridge allows 300 code points (pydantic counts Python str length). Cut on a grapheme boundary at or
    /// under that, so a flag emoji is never split (review non-blocking 6).
    static func cut(_ text: String, limit: Int = 300) -> String {
        guard text.unicodeScalars.count > limit else { return text }
        var out = "", count = 0
        for character in text {
            let n = character.unicodeScalars.count
            if count + n > limit { break }
            out.append(character)
            count += n
        }
        return out
    }
}

public struct HourlyClipResponse: Codable, Sendable, Equatable {
    public var hour: String
    public var audioBase64: String
    public var audioFormat: String
    public var sampleRate: Int
    public var durationMs: Int
    /// "amika" her own voice, "stock" Kokoro, "tone" the chime (no voice). HourlyVoiceLabel.
    public var voice: String
    public var truncated: Bool
    public var error: String
    /// Her own voice is still making this line on the Bridge: ask again in about `retryAfterS` seconds for hers.
    /// Absent from older Bridges (false, 0).
    public var ownVoicePending: Bool
    public var retryAfterS: Int

    enum CodingKeys: String, CodingKey {
        case hour, voice, truncated, error
        case audioBase64 = "audio_base64", audioFormat = "audio_format", sampleRate = "sample_rate", durationMs = "duration_ms"
        case ownVoicePending = "own_voice_pending", retryAfterS = "retry_after_s"
    }

    public init(hour: String, audioBase64: String, audioFormat: String, sampleRate: Int, durationMs: Int, voice: String,
                truncated: Bool, error: String, ownVoicePending: Bool = false, retryAfterS: Int = 0) {
        self.hour = hour
        self.audioBase64 = audioBase64
        self.audioFormat = audioFormat
        self.sampleRate = sampleRate
        self.durationMs = durationMs
        self.voice = voice
        self.truncated = truncated
        self.error = error
        self.ownVoicePending = ownVoicePending
        self.retryAfterS = retryAfterS
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(hour: try c.decode(String.self, forKey: .hour), audioBase64: try c.decode(String.self, forKey: .audioBase64),
                  audioFormat: try c.decode(String.self, forKey: .audioFormat), sampleRate: try c.decode(Int.self, forKey: .sampleRate),
                  durationMs: try c.decode(Int.self, forKey: .durationMs), voice: try c.decode(String.self, forKey: .voice),
                  truncated: try c.decodeIfPresent(Bool.self, forKey: .truncated) ?? false,
                  error: try c.decodeIfPresent(String.self, forKey: .error) ?? "",
                  ownVoicePending: try c.decodeIfPresent(Bool.self, forKey: .ownVoicePending) ?? false,
                  retryAfterS: try c.decodeIfPresent(Int.self, forKey: .retryAfterS) ?? 0)
    }

    /// The WAV bytes, or nil if they are not a RIFF/WAVE file (never handed to the system as a sound then).
    public var wav: Data? {
        guard let data = Data(base64Encoded: audioBase64), data.count > 44,
              data.prefix(4) == Data("RIFF".utf8), data.subdata(in: 8..<12) == Data("WAVE".utf8) else { return nil }
        return data
    }
}

// MARK: - which voice spoke (docs/briefs/own-voice.md)

/// Which voice made a line the user hears, never more than the truth: `amika` only when her own voice made it.
public enum HourlyVoiceLabel: String, Codable, Sendable, Equatable, CaseIterable {
    /// Her own voice (OpenAmika's voice server, her Genie voice on the CPU, or a line made ahead of time in it).
    case amika
    /// A stock voice: Kokoro (her brain's voice on an Intel Mac, or Lite Amika's on the iPhone).
    case stock
    /// The device's own voice (AVSpeechSynthesizer): no clip could be had.
    case system

    /// The Bridge's clip `voice` ("amika", "stock"); nil for the chime ("tone") and anything unknown.
    public init?(clipVoice: String) {
        switch clipVoice {
        case HourlyVoiceLabel.amika.rawValue: self = .amika
        case HourlyVoiceLabel.stock.rawValue: self = .stock
        default: return nil
        }
    }

    /// For the Lab and Settings: what was heard, in a few words.
    public var spokenName: String {
        switch self {
        case .amika: "her own voice"
        case .stock: "a stock voice (Kokoro)"
        case .system: "the system voice"
        }
    }

    /// The Lab's line for the hours ahead, from `summary`.
    public static func labLine(_ summary: String) -> String {
        let counts = summary.isEmpty ? "no hours planned" : summary
        return "Next 12 hours: \(counts). Own is her own voice, stock is Kokoro, system is the device's voice."
    }

    /// "own 3, stock 1, system 1": counts of what was heard, in this order, zeros left out ("" for none). Short: it
    /// shares the Lab's 60-character label (BatteryRun.labelMax) with the outcomes.
    public static func summary(_ labels: [HourlyVoiceLabel]) -> String {
        let names: [HourlyVoiceLabel: String] = [.amika: "own", .stock: "stock", .system: "system"]
        return allCases.compactMap { label in
            let n = labels.filter { $0 == label }.count
            return n > 0 ? "\(names[label] ?? label.rawValue) \(n)" : nil
        }.joined(separator: ", ")
    }
}

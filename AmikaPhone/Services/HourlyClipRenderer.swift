// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import Foundation
import UserNotifications
import WatchConnectivity
import AmikaCore

/// The iPhone's half of the hourly (docs/HOURLY.md section 2). When the Watch reports in (its background refresh at
/// about :45 sends `watch_state`, which wakes this app), the iPhone:
/// 1. refreshes the digest (which also goes to the Watch),
/// 2. asks the Bridge for the next hour's line in her voice (`POST /hourly/clip`, a WAV under 30 s),
/// 3. sends the clip to the Watch with `transferFile` (played there when the hourly is tapped: watchOS has no
///    custom notification sounds, 1a),
/// 4. and when the Watch is on its charger, silent for 2 hours or absent (`HourlyRuntime.speaker`), schedules its own
///    notification for that hour with the clip as its sound: she speaks from the iPhone (spec 13 criterion 8).
///    Otherwise it removes that notification, so the Watch's own hourly is not doubled by a mirrored one.
/// Clips live in Library/Sounds (where UNNotificationSound(named:) looks) only until their hour has passed.
@MainActor
final class HourlyClipRenderer {
    static let shared = HourlyClipRenderer()

    private static let reportKey = "amika.watchState"
    private static let clipsKey = "amika.phoneHourlyClips"
    private weak var model: PhoneModel?
    private(set) var lastReport: WatchStateReport?
    private(set) var clips: [HourlyClipMeta] = []
    private var rendering = false

    init() {
        let defaults = UserDefaults.standard
        lastReport = (defaults.dictionary(forKey: Self.reportKey)).flatMap(WatchStateReport.init(dictionary:))
        clips = (defaults.array(forKey: Self.clipsKey) as? [[String: Any]] ?? []).compactMap(HourlyClipMeta.init(dictionary:))
    }

    func attach(_ model: PhoneModel) {
        self.model = model
    }

    static var soundsDirectory: URL {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        return library.appendingPathComponent("Sounds", isDirectory: true)
    }

    /// A `watch_state` from the Watch (charging = off the wrist, docs/HOURLY.md 1d).
    func watchReported(_ report: WatchStateReport) {
        if let last = lastReport, last.timestamp > report.timestamp { return }  // an older one arrived late
        lastReport = report
        UserDefaults.standard.set(report.dictionary(), forKey: Self.reportKey)
        Task { await prepareNextHour() }
    }

    /// Steps 1-4 above. Safe to call often: it renders an hour once.
    func prepareNextHour(now: Date = Date()) async {
        guard let model, !rendering else { return }
        rendering = true
        defer { rendering = false }
        cleanUp(now: now)
        await model.refreshDigest()
        let calendar = Calendar.current
        let settings = model.settings
        let speaker = self.speaker(now: now)
        let digest = model.digest.map { HourlyDigestInfo(summary: $0.summary, needsReplyCount: $0.needsReplyCount, receivedAt: now) }
        if let hour = HourlyRuntime.hourToRender(now: now, calendar: calendar, settings: settings, mute: nil, existing: clips),
           let note = HourlyNotificationPlan.notifications(after: now, hours: 1, calendar: calendar, clock: HourClock.preferred(),
                                                           settings: settings, mute: nil, digest: digest).first,
           note.fireDate == hour {
            await render(hour: hour, text: note.body, digestId: model.digest?.digestId ?? "", model: model)
        }
        await schedulePhoneHour(now: now, speaker: speaker)
    }

    func speaker(now: Date) -> HourlySpeaker {
        let session = WCSession.default
        let active = session.activationState == .activated
        return HourlyRuntime.speaker(watchPaired: active && session.isPaired, watchAppInstalled: active && session.isWatchAppInstalled,
                                     lastReport: lastReport, now: now)
    }

    private func render(hour: Date, text: String, digestId: String, model: PhoneModel) async {
        do {
            let request = HourlyClipRequest(text: text, hour: hour, timeZone: .current)
            let response = try await model.client().hourlyClip(request)
            guard let wav = response.wav else { return }
            let name = HourlyRuntime.clipFileName(for: hour)
            try FileManager.default.createDirectory(at: Self.soundsDirectory, withIntermediateDirectories: true)
            let url = Self.soundsDirectory.appendingPathComponent(name)
            try wav.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            let meta = HourlyClipMeta(id: UUID().uuidString, timestamp: now(), hourStart: hour.timeIntervalSince1970, fileName: name,
                                      text: text, durationMs: response.durationMs, voice: response.voice, digestId: digestId)
            clips.removeAll { $0.fileName == name }
            clips.append(meta)
            save()
            let session = WCSession.default
            if session.activationState == .activated, session.isPaired, session.isWatchAppInstalled {
                session.transferFile(url, metadata: meta.dictionary())
            }
        } catch {
            // The Bridge is down or has no clip: the Watch's hourly still taps with the text, the iPhone's (if any)
            // uses the default sound. Nothing to show here; the Digest screen already says when the Bridge is offline.
        }
    }

    /// The iPhone's own notification for the next hour: only when it is the speaker, with her clip as the sound.
    /// M3's HourlyNotificationPlan decides whether the hour notifies (quiet hours, toggles) and its text.
    private func schedulePhoneHour(now: Date, speaker: HourlySpeaker) async {
        guard let model else { return }
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        let calendar = Calendar.current
        var note: HourlyNotification?
        if speaker == .phone {
            let digest = model.digest.map { HourlyDigestInfo(summary: $0.summary, needsReplyCount: $0.needsReplyCount, receivedAt: now) }
            note = HourlyNotificationPlan.notifications(after: now, hours: 1, calendar: calendar, clock: HourClock.preferred(),
                                                        settings: model.settings, mute: nil, digest: digest).first
        }
        let id = note.map { HourlyRuntime.phoneIdentifier(for: $0.fireDate) }
        center.removePendingNotificationRequests(withIdentifiers: HourlyRuntime.staleIdentifiers(
            pending: pending, keep: id.map { [$0] } ?? [], phone: true))
        guard let note, let id else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        let speaks = HourlyRuntime.speaks(note, calendar: calendar, settings: model.settings, mute: nil,
                                          conditions: DeviceConditions(lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled))
        let content = UNMutableNotificationContent()
        content.title = note.title
        content.body = HourlyRuntime.body(for: note, clips: clips)
        switch HourlyRuntime.sound(for: note, speaks: speaks, clips: clips, customSounds: true) {
        case .clip(let fileName): content.sound = UNNotificationSound(named: UNNotificationSoundName(fileName))
        case .systemDefault: content.sound = .default
        case .silent: content.sound = nil
        }
        // The category's actions (Open Digest, Snooze 1h, Mute Hourly Today) are registered by the alerts piece's
        // Notifications.swift: setNotificationCategories replaces the whole set, so it is set in one place only.
        content.categoryIdentifier = note.categoryIdentifier
        content.threadIdentifier = note.threadIdentifier
        content.userInfo = ["hour_start": note.fireDate.timeIntervalSince1970]
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: note.fireDate)
        let request = UNNotificationRequest(identifier: id, content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
        try? await center.add(request)
    }

    /// Clips are deleted once their hour has passed (docs/HOURLY.md: they live only until played).
    private func cleanUp(now: Date) {
        let dir = Self.soundsDirectory
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        let upcoming = HourlySchedule.hoursAhead(after: now, count: 2, calendar: .current)
        let doomed = HourlyRuntime.clipsToDelete(files: files, clips: clips, now: now, plannedHours: upcoming)
        for name in doomed { try? FileManager.default.removeItem(at: dir.appendingPathComponent(name)) }
        let gone = Set(doomed)
        clips.removeAll { gone.contains($0.fileName) }
        save()
    }

    private func save() {
        UserDefaults.standard.set(clips.map { $0.dictionary() }, forKey: Self.clipsKey)
    }

    private func now() -> TimeInterval { Date().timeIntervalSince1970 }
}

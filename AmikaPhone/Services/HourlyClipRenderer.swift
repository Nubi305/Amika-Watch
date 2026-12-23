// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import BackgroundTasks
import Foundation
import UserNotifications
import WatchConnectivity
import AmikaCore

/// The iPhone's half of the hourly (docs/HOURLY.md section 2, review docs/reviews/v15-hourly.md B1-B4).
/// It runs at launch, when the app comes to the foreground, at its own background refresh (BGAppRefreshTask, spec
/// 18.6) and whenever the Watch reports in (`watch_state`, sent at the Watch's wake at about :45). Each run:
/// 1. refreshes the digest (which also goes to the Watch) and notes when the Bridge last answered,
/// 2. asks the Bridge for the next hour's line in her voice (`POST /hourly/clip`); a chime ("tone") is dropped, a
///    stock clip (Kokoro) is kept labelled so, and asked for again while her own voice is still making the line,
/// 3. sends a voiced clip to the Watch with `transferFile` (played there when the hourly is tapped),
/// 4. books the iPhone's own hours ahead (`HourlyRuntime.phoneNotifications`): every hour while the Watch is off the
///    wrist, absent or silent for 2 h, else only hours from 2 h after its last on-wrist report, so a Watch that dies
///    still leaves an hourly here; the clip, when there is one, is the sound: she speaks from the iPhone (criterion 8).
/// Snooze / Mute Today from the Watch (in its report) or from the iPhone's own notification silence these hours.
@MainActor
final class HourlyClipRenderer: NSObject {
    static let shared = HourlyClipRenderer()
    static let refreshIdentifier = "amika-hourly-phone-refresh"
    static let hoursAhead = 12

    private static let reportKey = "amika.watchState"
    private static let clipsKey = "amika.phoneHourlyClips"
    private static let muteKey = "amika.phoneHourlyMute"
    private static let digestAtKey = "amika.phoneDigestConfirmedAt"
    /// Wrist part 1: the digest id last seen and when the digest last brought news (ids and a time, no text).
    private static let newsIdKey = "amika.phoneDigestNewsId"
    private static let newsAtKey = "amika.phoneDigestNewsAt"
    private static let runsKey = "amika.phoneHourlyRefreshRuns"
    private weak var model: PhoneModel?
    private(set) var lastReport: WatchStateReport?
    private(set) var clips: [HourlyClipMeta] = []
    private(set) var mute: HourlyMute?
    /// When the Bridge last answered a digest request (review B4): the digest's age, not "now".
    private(set) var digestConfirmedAt: Date?
    private var running = false

    override init() {
        super.init()
        let defaults = UserDefaults.standard
        lastReport = (defaults.dictionary(forKey: Self.reportKey)).flatMap(WatchStateReport.init(dictionary:))
        clips = (defaults.array(forKey: Self.clipsKey) as? [[String: Any]] ?? []).compactMap(HourlyClipMeta.init(dictionary:))
        if let data = defaults.data(forKey: Self.muteKey) { mute = try? JSONDecoder().decode(HourlyMute.self, from: data) }
        digestConfirmedAt = defaults.object(forKey: Self.digestAtKey) as? Date
    }

    /// At launch. Sets the notification delegate (actions and foreground presentation of the iPhone's hourly) and
    /// adds the hourly category next to any others, then books the hours.
    func attach(_ model: PhoneModel) {
        self.model = model
        let center = UNUserNotificationCenter.current()
        if center.delegate == nil { center.delegate = self }
        guard !ProcessInfo.processInfo.arguments.contains("-AmikaUITest") else { return }
        Task {
            // The hourly category is registered with all the others in Notifications.swift (AmikaNotifications):
            // a second setNotificationCategories call would overwrite them.
            await prepareNextHour()
        }
    }

    static var soundsDirectory: URL {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        return library.appendingPathComponent("Sounds", isDirectory: true)
    }

    /// A `watch_state` from the Watch (charging = off the wrist, docs/HOURLY.md 1d; plus its Snooze / Mute).
    func watchReported(_ report: WatchStateReport) {
        if let last = lastReport, last.timestamp > report.timestamp { return }  // an older one arrived late
        lastReport = report
        UserDefaults.standard.set(report.dictionary(), forKey: Self.reportKey)
        Task { await prepareNextHour() }
    }

    /// The iPhone's background refresh (spec 18.6): book the next one first, then run.
    func backgroundRefresh(now: Date = Date()) async {
        let runs = recentRuns().filter { now.timeIntervalSince($0) < 3600 } + [now]
        UserDefaults.standard.set(runs.map(\.timeIntervalSince1970), forKey: Self.runsKey)
        scheduleNextRefresh(now: now)
        await prepareNextHour(now: now)
    }

    func scheduleNextRefresh(now: Date = Date()) {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshIdentifier)
        request.earliestBeginDate = BackgroundRefreshPlanner.nextRefresh(
            after: now, device: .phone, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
            cellular: PhoneResilience.shared.network.isCellular,  // spec 21.4: one refresh an hour on cellular
            recentRuns: recentRuns(), calendar: .current)
        try? BGTaskScheduler.shared.submit(request)
    }

    /// Steps 1-4 above. Safe to call often: it renders an hour once and re-books the same ids.
    func prepareNextHour(now: Date = Date()) async {
        guard let model, !running else { return }
        running = true
        defer { running = false }
        await model.refreshDigest()
        // Resilience: a fetch skipped on cellular or in Low Power (spec 21.4) confirms nothing.
        let fetched = model.digestError == nil && !PhoneResilience.shared.lastDigestFetchSkipped
        digestConfirmedAt = HourlyRuntime.digestConfirmedAt(previous: digestConfirmedAt, refreshSucceeded: fetched, now: now)
        UserDefaults.standard.set(digestConfirmedAt, forKey: Self.digestAtKey)
        if fetched, let digest = model.digest { noteDigest(digest, now: now) }
        let calendar = Calendar.current
        let mute = effectiveMute()
        if let hour = HourlyRuntime.hourToRender(now: now, calendar: calendar, settings: model.settings, mute: mute, existing: clips),
           let note = HourlyNotificationPlan.notifications(after: now, hours: 1, calendar: calendar, clock: HourClock.preferred(),
                                                           settings: model.settings, mute: mute, digest: digestInfo()).first,
           note.fireDate == hour {
            await render(hour: hour, text: note.body, digestId: model.digest?.digestId ?? "", model: model)
        }
        // D-52: the PC is a laptop and sleeps. While it is awake, spare clips of her saying only the time are made
        // for the hours ahead, so the Watch and the iPhone still speak the hour in her voice when it is not.
        for spare in HourlyRuntime.spareClipsToRender(now: now, calendar: calendar, clock: HourClock.preferred(),
                                                      settings: model.settings, mute: mute, existing: clips) {
            await render(hour: spare.hour, text: spare.text, digestId: HourlyRuntime.timeOnlyDigestId, model: model)
            // No clip came back (the Bridge is asleep, or it has no voice for her): the rest would fail the same way.
            guard HourlyRuntime.clip(for: spare.hour, in: clips) != nil else { break }
        }
        let planned = await schedulePhoneHours(now: now)
        cleanUp(now: now, plannedHours: planned + HourlySchedule.hoursAhead(after: now, count: HourlyRuntime.spareHoursAhead + 1,
                                                                            calendar: calendar))
        scheduleNextRefresh(now: now)
    }

    private func digestInfo() -> HourlyDigestInfo? {
        guard let digest = model?.digest, let at = digestConfirmedAt else { return nil }
        return HourlyDigestInfo(digest: digest, receivedAt: at, newsAt: UserDefaults.standard.object(forKey: Self.newsAtKey) as? Date)
    }

    /// News or not (wrist part 1): a changed digest (by id: the iPhone keeps no digest text here) with a NEEDS REPLY.
    private func noteDigest(_ digest: DigestResponse, now: Date) {
        let defaults = UserDefaults.standard
        let at = HourlyDigestInfo.newsAt(previousSummary: defaults.string(forKey: Self.newsIdKey), summary: digest.digestId,
                                         needsReplyCount: digest.needsReplyCount,
                                         previousNewsAt: defaults.object(forKey: Self.newsAtKey) as? Date, now: now)
        defaults.set(digest.digestId, forKey: Self.newsIdKey)
        defaults.set(at, forKey: Self.newsAtKey)
    }

    /// The newer of the Watch's mute (in its report) and the iPhone's own.
    private func effectiveMute() -> HourlyMute? {
        [lastReport?.mute, mute].compactMap { $0 }.reduce(nil as HourlyMute?) { a, b in a.map { HourlyMute.latest($0, b) } ?? b }
    }

    private func render(hour: Date, text: String, digestId: String, model: PhoneModel, askAgain: Bool = true) async {
        do {
            let request = HourlyClipRequest(text: text, hour: hour, timeZone: .current)
            let response = try await model.client().hourlyClip(request)
            // A chime is not her line (review B1): no clip, so the Watch reads the line with the system voice and the
            // iPhone's notification uses the default sound. A stock clip (Kokoro) is kept, labelled "stock": it is
            // never passed off as hers (docs/briefs/own-voice.md).
            guard HourlyRuntime.isSpoken(voice: response.voice), let wav = response.wav else { return }
            let name = HourlyRuntime.clipFileName(for: hour)
            try FileManager.default.createDirectory(at: Self.soundsDirectory, withIntermediateDirectories: true)
            let url = Self.soundsDirectory.appendingPathComponent(name)
            try wav.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            // D-39: Library/Sounds is backed up by default; a clip names people and lives at most until its hour passes.
            var noBackup = URLResourceValues()
            noBackup.isExcludedFromBackup = true
            var backupURL = url
            try? backupURL.setResourceValues(noBackup)
            let meta = HourlyClipMeta(id: UUID().uuidString, timestamp: Date().timeIntervalSince1970, hourStart: hour.timeIntervalSince1970,
                                      fileName: name, text: text, durationMs: response.durationMs, voice: response.voice,
                                      digestId: digestId, ownVoicePending: response.ownVoicePending)
            clips.removeAll { $0.fileName == name }
            clips.append(meta)
            save()
            let session = WCSession.default
            if session.activationState == .activated, session.isPaired, session.isWatchAppInstalled {
                session.transferFile(url, metadata: meta.dictionary())
            }
            // Her own voice is still making the line on the Bridge: when it says it is nearly done, wait and ask once
            // more in this pass; otherwise the next pass asks (HourlyRuntime.shouldAskAgain).
            if askAgain, let delay = HourlyRuntime.askAgainDelay(response) {
                try? await Task.sleep(for: .seconds(delay))
                await render(hour: hour, text: text, digestId: digestId, model: model, askAgain: false)
            }
        } catch {
            // The Bridge is down or has no clip: the Watch's hourly still taps with the text, the iPhone's (if any)
            // uses the default sound. Nothing to show here; the Digest screen already says when the Bridge is offline.
            PhoneResilience.shared.noteWriteFailure(error)  // unless the iPhone is out of space (spec 23.5)
        }
    }

    /// For the Lab: which voice the hours ahead will be heard in ("own 9, stock 2, system 1").
    func voiceSummary(now: Date = Date(), hours: Int = 12) -> String {
        let ahead = HourlySchedule.hoursAhead(after: now, count: hours, calendar: .current)
        return HourlyVoiceLabel.summary(ahead.map { HourlyRuntime.voiceLabel(for: $0, in: clips) })
    }

    /// Books the iPhone's own hours (review B2) and removes those no longer wanted. Returns their hours.
    private func schedulePhoneHours(now: Date) async -> [Date] {
        guard let model else { return [] }
        let center = UNUserNotificationCenter.current()
        let calendar = Calendar.current
        let session = WCSession.default
        let active = session.activationState == .activated
        let planned = HourlyRuntime.phoneNotifications(
            now: now, hours: Self.hoursAhead, calendar: calendar, clock: HourClock.preferred(), settings: model.settings,
            phoneMute: mute, digest: digestInfo(), watchPaired: active && session.isPaired,
            watchAppInstalled: active && session.isWatchAppInstalled, lastReport: lastReport,
            bridge: !model.apiKey.isEmpty)  // speaks-first: no Bridge, no digest to promise
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        // iOS keeps 64 requests an app: these leave room for a hard moment's check-in (HourlyRuntime.givesWay)
        let notes = Array(planned.prefix(HourlyRuntime.phoneRoom(pending: pending, checkInWaits: SpeaksFirstPhone.checkInWaits(now: now),
                                                                 hours: planned.count)))
        let ids = notes.map { HourlyRuntime.phoneIdentifier(for: $0.fireDate) }
        center.removePendingNotificationRequests(withIdentifiers: HourlyRuntime.staleIdentifiers(pending: pending, keep: ids, phone: true))
        guard !notes.isEmpty else { return [] }
        // Not while first-run is on screen: its Notifications step asks, with why (spec 16.2). Afterwards this is the
        // fallback for a skipped step.
        if PhoneOnboarding.shared.mayAskInContext { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }
        let conditions = DeviceConditions(lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
        for (note, id) in zip(notes, ids) {
            let speaks = HourlyRuntime.speaks(note, calendar: calendar, settings: model.settings, mute: effectiveMute(),
                                              conditions: conditions)
            let content = UNMutableNotificationContent()
            content.title = note.title
            content.body = HourlyRuntime.body(for: note, clips: clips)
            // Voice at :00 (docs/VOICE.md): "Her voice on the iPhone" off = the default sound, the line as text.
            switch HourlyRuntime.sound(for: note, speaks: speaks && model.settings.phoneVoice, clips: clips, customSounds: true) {
            case .clip(let fileName): content.sound = UNNotificationSound(named: UNNotificationSoundName(fileName))
            case .systemDefault: content.sound = .default
            case .silent: content.sound = nil
            }
            content.categoryIdentifier = note.categoryIdentifier
            content.threadIdentifier = note.threadIdentifier
            content.userInfo = ["hour_start": note.fireDate.timeIntervalSince1970]
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: note.fireDate)
            try? await center.add(UNNotificationRequest(identifier: id, content: content,
                                                        trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
        return notes.map(\.fireDate)
    }

    /// The hourly's actions (Open Digest / Snooze 1h / Mute Hourly Today), added to whatever categories exist:
    /// setNotificationCategories replaces the whole set, so the others are kept.
    /// Unused since v1.5 alerts: AmikaNotifications registers every category, hourly's included, in one place. Left for
    /// the hourly piece to remove (shared files are edited additively only).
    private func addCategory() async {
        let center = UNUserNotificationCenter.current()
        let existing = await center.notificationCategories()
        guard !existing.contains(where: { $0.identifier == HourlyNotification.categoryIdentifier }) else { return }
        let actions = HourlyNotificationAction.allCases.map { action in
            UNNotificationAction(identifier: action.rawValue, title: action.title,
                                 options: action.opensApp ? [.foreground] : action == .muteToday ? [.destructive] : [])
        }
        center.setNotificationCategories(existing.union([UNNotificationCategory(identifier: HourlyNotification.categoryIdentifier,
                                                                                actions: actions, intentIdentifiers: [])]))
    }

    /// An action on the iPhone's hourly: Snooze / Mute apply here at once (spec 16.3).
    func handle(action identifier: String) async {
        guard let action = HourlyNotificationAction(rawValue: identifier) else { return }
        if action == .openDigest { await model?.refreshDigest() }
        let new = HourlyNotificationPlan.apply(action, now: Date(), calendar: .current, mute: effectiveMute())
        guard new != effectiveMute() else { return }
        mute = new
        if let data = try? JSONEncoder().encode(new) { UserDefaults.standard.set(data, forKey: Self.muteKey) }
        _ = await schedulePhoneHours(now: Date())
    }

    /// Clips are deleted once their hour has passed (docs/HOURLY.md: they live only until played).
    private func cleanUp(now: Date, plannedHours: [Date]) {
        let dir = Self.soundsDirectory
        let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        let doomed = HourlyRuntime.clipsToDelete(files: files, clips: clips, now: now, plannedHours: plannedHours)
        for name in doomed { try? FileManager.default.removeItem(at: dir.appendingPathComponent(name)) }
        let gone = Set(doomed)
        clips.removeAll { gone.contains($0.fileName) }
        save()
    }

    /// For the app's Delete All (spec 20.x, review 12): clips, their lines, the mute, the Watch report and the
    /// pending hourly notifications that carry the line.
    func wipe() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.hasPrefix(HourlyRuntime.phonePrefix) })
        try? FileManager.default.removeItem(at: Self.soundsDirectory)
        clips = []
        mute = nil
        lastReport = nil
        digestConfirmedAt = nil
        for key in [Self.reportKey, Self.clipsKey, Self.muteKey, Self.digestAtKey, Self.runsKey, Self.newsIdKey, Self.newsAtKey] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    private func recentRuns() -> [Date] {
        (UserDefaults.standard.array(forKey: Self.runsKey) as? [Double] ?? []).map(Date.init(timeIntervalSince1970:))
    }

    private func save() {
        UserDefaults.standard.set(clips.map { $0.dictionary() }, forKey: Self.clipsKey)
    }
}

extension HourlyClipRenderer: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let action = response.actionIdentifier
        let done = PhoneCompletion(completionHandler)
        guard response.notification.request.content.categoryIdentifier == HourlyNotification.categoryIdentifier else {
            done.call()
            return
        }
        Task { @MainActor in
            await HourlyClipRenderer.shared.handle(action: action)
            done.call()
        }
    }

    /// The iPhone's hourly while the app is open: shown and sounded (her clip) as when it is closed (review 8).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // Other categories keep the system's default for an open app (not shown), as before this delegate existed.
        let hourly = notification.request.content.categoryIdentifier == HourlyNotification.categoryIdentifier
        // Under a UI test: no banner over the app (UITestIsolation, AmikaCore).
        let shown = UITestIsolation.presentsInForeground(hourly, arguments: ProcessInfo.processInfo.arguments)
        completionHandler(shown ? [.banner, .list, .sound] : [])
    }
}

/// The delegate's completion handler, carried into the main-actor task that finishes the action.
private struct PhoneCompletion: @unchecked Sendable {
    // isolation: holds the framework's own completion handler as given, never a literal from @MainActor code
    let call: () -> Void
    init(_ call: @escaping () -> Void) { self.call = call }
}

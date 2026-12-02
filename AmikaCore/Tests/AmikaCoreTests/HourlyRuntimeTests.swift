import Foundation
import Testing
@testable import AmikaCore

private func meta(_ hour: Date, text: String = "It's 4pm. You have 1 that needs you: Sarah about dinner.",
                  at stamp: TimeInterval = 1, file: String? = nil) -> HourlyClipMeta {
    HourlyClipMeta(id: "c\(stamp)", timestamp: stamp, hourStart: hour.timeIntervalSince1970,
                   fileName: file ?? HourlyRuntime.clipFileName(for: hour), text: text, durationMs: 3000, voice: "amika",
                   digestId: "d1")
}

private func digest(at fetched: Date, needs: Int = 1) -> HourlyDigestSnapshot {
    HourlyDigestSnapshot(digestId: "d1", needsReply: needs, summary: "You have 1 that needs you: Sarah about dinner.",
                         fetchedAt: fetched)
}

@Suite("Hourly runtime: what is scheduled at :00 (docs/HOURLY.md)")
struct HourlyRuntimeTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00

    func plan(now: Date, calendar: Calendar? = nil, settings: AmikaSettings? = nil, mute: HourlyMute? = nil,
              conditions: DeviceConditions = DeviceConditions(), digest: HourlyDigestSnapshot? = nil,
              clips: [HourlyClipMeta] = [], customSounds: Bool = false, count: Int = HourlyRuntime.horizon) -> [HourlySlot] {
        HourlyRuntime.plan(now: now, calendar: calendar ?? cal, clock: .twelve, settings: settings ?? self.settings, mute: mute,
                           conditions: conditions, digest: digest, clips: clips, customSounds: customSounds, count: count)
    }

    @Test func daytimeHoursSpeakWithTheLineAndNeverTimeSensitiveOnAFreeAccount() {
        let now = at(2026, 12, 1, 15, 45)
        let slots = plan(now: now, digest: digest(at: now), count: 3)
        #expect(slots.map(\.fireDate) == [at(2026, 12, 1, 16), at(2026, 12, 1, 17), at(2026, 12, 1, 18)])
        #expect(slots[0].body == "It's 4pm. You have 1 that needs you: Sarah about dinner.")
        #expect(slots[0].identifier == "amika-hourly-\(Int(at(2026, 12, 1, 16).timeIntervalSince1970))")
        #expect(slots.allSatisfy { $0.action.speak && !$0.timeSensitive && $0.sound == .systemDefault })
        #expect(slots[0].action.haptics == [.alert])
    }

    @Test func aStaleDigestIsNotReadOutAsFresh() {
        let now = at(2026, 12, 1, 15, 45)
        let slots = plan(now: now, digest: digest(at: at(2026, 12, 1, 15)), count: 3)
        #expect(slots[0].body.contains("Sarah"))  // 4pm: 60 min after the fetch
        #expect(slots[1].body == "It's 5pm.")  // 5pm: 120 min, too old
        #expect(slots[1].action.haptics == [.notification])  // and no "needs you" alert from old news
    }

    @Test func quietHoursGetNoNotificationAndMorningResumes() {
        let slots = plan(now: at(2026, 12, 1, 21, 30), count: 12)
        let hours = slots.map { cal.component(.hour, from: $0.fireDate) }
        #expect(hours == [22, 7, 8, 9])  // 23:00..06:00 silent: the complication still updates on its own
    }

    @Test func focusTheaterAndOffSettingsAreSilent() {
        let now = at(2026, 12, 1, 15, 45)
        #expect(plan(now: now, conditions: DeviceConditions(focusActive: true)).isEmpty)
        #expect(plan(now: now, conditions: DeviceConditions(theaterMode: true)).isEmpty)
        var off = settings
        off.hourlyTimeVoice = false
        off.hourlyDigest = false
        #expect(plan(now: now, settings: off).isEmpty)
    }

    @Test func workoutTapsWithoutVoice() {
        let slot = plan(now: at(2026, 12, 1, 15, 45), conditions: DeviceConditions(workoutActive: true), count: 1)[0]
        #expect(!slot.action.speak && slot.action.haptics == [.notification] && slot.sound == .systemDefault)
    }

    @Test func snoozeSilencesExactlyTheNextHour() {
        let three = at(2026, 12, 1, 15)
        let mute = HourlyRuntime.snooze(from: three, now: at(2026, 12, 1, 15, 1))
        let hours = plan(now: at(2026, 12, 1, 15, 2), mute: mute, count: 3).map { cal.component(.hour, from: $0.fireDate) }
        #expect(hours == [17, 18])
    }

    @Test func muteTodayLastsUntilMidnight() {
        let now = at(2026, 12, 1, 15, 2)
        let mute = HourlyRuntime.muteToday(now: now, calendar: cal)
        var noQuiet = settings
        noQuiet.quietHours.enabled = false
        let slots = plan(now: now, settings: noQuiet, mute: mute, count: 12)
        #expect(slots.first?.fireDate == at(2026, 12, 2, 0))
    }

    @Test func springForwardAndFallBackNeitherSkipNorRepeat() {
        var noQuiet = settings
        noQuiet.quietHours.enabled = false
        let spring = plan(now: at(2026, 3, 8, 0, 30), settings: noQuiet, count: 4)
        #expect(spring.map { cal.component(.hour, from: $0.fireDate) } == [1, 3, 4, 5])
        #expect(spring.map(\.body) == ["It's 1am.", "It's 3am.", "It's 4am.", "It's 5am."])
        let fall = plan(now: at(2026, 11, 1, 0, 30), settings: noQuiet, count: 4)
        #expect(Set(fall.map(\.identifier)).count == 4)
        #expect(fall.filter { $0.body == "It's 1am." }.count == 1)
    }

    @Test func aZoneChangeMovesTheHoursAndOrphansTheOldClip() {
        let now = at(2026, 12, 1, 15, 45)
        let oldClip = meta(at(2026, 12, 1, 16))  // 4pm New York
        var kolkata = Calendar(identifier: .gregorian)
        kolkata.timeZone = TimeZone(identifier: "Asia/Kolkata")!  // now 02:15 local; :00 is a different instant
        var noQuiet = settings
        noQuiet.quietHours.enabled = false
        let slots = plan(now: now, calendar: kolkata, settings: noQuiet, clips: [oldClip], customSounds: true, count: 2)
        #expect(slots.allSatisfy { kolkata.component(.minute, from: $0.fireDate) == 0 })
        #expect(slots.allSatisfy { $0.sound == .systemDefault && !$0.body.contains("4pm") })
        let doomed = HourlyRuntime.clipsToDelete(files: [oldClip.fileName], clips: [oldClip], now: now,
                                                 plannedHours: slots.map(\.fireDate))
        #expect(doomed == [oldClip.fileName])
    }

    @Test func theClipIsTheSoundOnlyWhereCustomSoundsExist() {
        let now = at(2026, 12, 1, 15, 45)
        let clip = meta(at(2026, 12, 1, 16))
        let watch = plan(now: now, clips: [clip], count: 2)
        #expect(watch[0].sound == .systemDefault && watch[0].body == clip.text)  // watchOS: no custom sound (1a)
        let phone = plan(now: now, clips: [clip], customSounds: true, count: 2)
        #expect(phone[0].sound == .clip(fileName: clip.fileName) && phone[1].sound == .systemDefault)
        let silent = plan(now: now, conditions: DeviceConditions(workoutActive: true), clips: [clip], customSounds: true, count: 1)
        #expect(silent[0].sound == .systemDefault)  // no voice in a workout, not even a pre-made clip
    }

    @Test func theNewestClipForAnHourWins() {
        let hour = at(2026, 12, 1, 16)
        let old = meta(hour, text: "old", at: 1)
        let new = meta(hour, text: "new", at: 2, file: "amika-hourly-\(Int(hour.timeIntervalSince1970)).wav")
        #expect(HourlyRuntime.clip(for: hour, in: [old, new])?.text == "new")
        #expect(HourlyRuntime.clip(for: at(2026, 12, 1, 17), in: [old, new]) == nil)
    }

    @Test func clipsAreDeletedAfterTheirHourAndNothingElseIsTouched() {
        let now = at(2026, 12, 1, 16, 20)
        let played = meta(at(2026, 12, 1, 16))  // 20 min ago: past the 15 min grace
        let next = meta(at(2026, 12, 1, 17))
        let files = [played.fileName, next.fileName, "amika-hourly-123.wav", "someone-else.caf", "amika-hourly-x.wav"]
        let doomed = HourlyRuntime.clipsToDelete(files: files, clips: [played, next], now: now, plannedHours: [at(2026, 12, 1, 17)])
        #expect(doomed == ["amika-hourly-123.wav", played.fileName].sorted())
        let justPlayed = HourlyRuntime.clipsToDelete(files: [played.fileName], clips: [played], now: at(2026, 12, 1, 16, 10),
                                                     plannedHours: [])
        #expect(justPlayed.isEmpty)  // still inside the grace: a tap now plays it
    }

    @Test func staleIdentifiersKeepThePlanAndOtherCategories() {
        let now = at(2026, 12, 1, 15, 45)
        let slots = plan(now: now, count: 2)
        let gone = HourlyRuntime.identifier(for: at(2026, 12, 1, 23))
        let phone = HourlyRuntime.identifier(for: at(2026, 12, 1, 16), prefix: HourlyRuntime.phonePrefix)
        let pending = slots.map(\.identifier) + [gone, phone, "amika-approval-1"]
        #expect(HourlyRuntime.staleIdentifiers(pending: pending, plan: slots) == [gone])
        #expect(HourlyRuntime.staleIdentifiers(pending: pending, plan: [], prefix: HourlyRuntime.phonePrefix) == [phone])
    }

    @Test func namesRoundTrip() {
        let hour = at(2026, 12, 1, 16)
        #expect(HourlyRuntime.fireDate(fromName: HourlyRuntime.clipFileName(for: hour)) == hour)
        #expect(HourlyRuntime.fireDate(fromName: HourlyRuntime.identifier(for: hour)) == hour)
        #expect(HourlyRuntime.fireDate(fromName: HourlyRuntime.identifier(for: hour, prefix: HourlyRuntime.phonePrefix)) == hour)
        #expect(HourlyRuntime.fireDate(fromName: "amika-hourly-.wav") == nil && HourlyRuntime.fireDate(fromName: "photo.jpg") == nil)
    }

    @Test func nextRefreshIsAtQuarterToAndAlwaysInTheFuture() {
        #expect(HourlyRuntime.nextRefresh(after: at(2026, 12, 1, 15, 10), calendar: cal) == at(2026, 12, 1, 15, 45))
        #expect(HourlyRuntime.nextRefresh(after: at(2026, 12, 1, 15, 42), calendar: cal) == at(2026, 12, 1, 16, 45))
        #expect(HourlyRuntime.nextRefresh(after: at(2026, 12, 1, 15, 45), calendar: cal) == at(2026, 12, 1, 16, 45))
        let spring = HourlyRuntime.nextRefresh(after: at(2026, 3, 8, 1, 50), calendar: cal)
        #expect(spring == at(2026, 3, 8, 3, 45))  // 2:45 does not exist that night
    }

    @Test func iPhoneRendersOnlyTheNextSpokenHourOnce() {
        let now = at(2026, 12, 1, 15, 45)
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: nil, existing: []) == at(2026, 12, 1, 16))
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: nil,
                                           existing: [meta(at(2026, 12, 1, 16))]) == nil)
        #expect(HourlyRuntime.hourToRender(now: at(2026, 12, 1, 22, 45), calendar: cal, settings: settings, mute: nil,
                                           existing: []) == nil)  // 11pm: quiet hours
        var voiceOff = settings
        voiceOff.voice = false
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: voiceOff, mute: nil, existing: []) == nil)
    }
}

@Suite("Who speaks the hour: Watch, or iPhone when the Watch is off the wrist")
struct HourlySpeakerTests {
    let now = at(2026, 12, 1, 15, 50)

    func report(charging: Bool, minutesAgo: Double) -> WatchStateReport {
        WatchStateReport(id: "w", timestamp: now.timeIntervalSince1970 - minutesAgo * 60, charging: charging, batteryLevel: 0.5)
    }

    @Test func chargingStaleOrMissingWatchMeansThePhone() {
        #expect(HourlyRuntime.speaker(watchPaired: true, watchAppInstalled: true, lastReport: report(charging: true, minutesAgo: 5), now: now) == .phone)
        #expect(HourlyRuntime.speaker(watchPaired: true, watchAppInstalled: true, lastReport: report(charging: false, minutesAgo: 5), now: now) == .watch)
        #expect(HourlyRuntime.speaker(watchPaired: true, watchAppInstalled: true, lastReport: report(charging: false, minutesAgo: 121), now: now) == .phone)
        #expect(HourlyRuntime.speaker(watchPaired: true, watchAppInstalled: true, lastReport: nil, now: now) == .watch)
        #expect(HourlyRuntime.speaker(watchPaired: false, watchAppInstalled: false, lastReport: nil, now: now) == .phone)
        #expect(HourlyRuntime.speaker(watchPaired: true, watchAppInstalled: false, lastReport: nil, now: now) == .phone)
    }
}

@Suite("Hourly messages and Bridge contract")
struct HourlyContractTests {
    @Test func clipMetadataRoundTripsAndRejectsForeignFiles() {
        let m = meta(at(2026, 12, 1, 16))
        #expect(HourlyClipMeta(dictionary: m.dictionary()) == m)
        #expect(WCMessage(dictionary: m.dictionary()) == .unknown(type: "hourly_clip"))  // ignored by the old path
        var bad = m.dictionary()
        bad["file_name"] = "../../Documents/secret.wav"
        #expect(HourlyClipMeta(dictionary: bad) == nil)
        bad["file_name"] = "photo.wav"
        #expect(HourlyClipMeta(dictionary: bad) == nil)
        #expect(HourlyClipMeta(dictionary: ["type": "digest_push"]) == nil)
    }

    @Test func watchStateRoundTrips() {
        let r = WatchStateReport(id: "w1", timestamp: 100, charging: true, batteryLevel: 0.8)
        #expect(WatchStateReport(dictionary: r.dictionary()) == r)
        let unknownLevel = WatchStateReport(id: "w2", timestamp: 100, charging: false, batteryLevel: nil)
        #expect(WatchStateReport(dictionary: unknownLevel.dictionary()) == unknownLevel)
        #expect(WatchStateReport(dictionary: ["type": "watch_state"]) == nil)
    }

    @Test func requestFixtureMatchesTheBridge() throws {
        let decoded = try JSONDecoder().decode(HourlyClipRequest.self, from: try fixture("hourly_clip_request.json"))
        let built = HourlyClipRequest(text: decoded.text, hour: at(2026, 12, 1, 15), timeZone: TimeZone(identifier: "America/New_York")!)
        #expect(built == decoded)
    }

    @Test func responseFixtureDecodesToAWav() throws {
        let clip = try JSONDecoder().decode(HourlyClipResponse.self, from: try fixture("hourly_clip_response.json"))
        #expect(clip.voice == "tone" && clip.audioFormat == "wav_pcm16_24k_mono" && clip.sampleRate == 24_000 && !clip.truncated)
        #expect(clip.durationMs > 0 && clip.durationMs < 30_000)
        let wav = try #require(clip.wav)
        #expect(wav.subdata(in: 12..<16) == Data("fmt ".utf8))
        var notWav = clip
        notWav.audioBase64 = Data(repeating: 1, count: 64).base64EncodedString()
        #expect(notWav.wav == nil)
    }

    @Test func clientPostsTheLine() async throws {
        let transport = FakeTransport([HTTPResponse(status: 200, body: try fixture("hourly_clip_response.json"))])
        let client = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "K", transport: transport)
        let clip = try await client.hourlyClip(HourlyClipRequest(text: "It's 3pm.", hour: "2026-12-01T15:00:00-05:00"))
        #expect(clip.hour == "2026-12-01T15:00:00-05:00")
        let sent = try #require(transport.sent.first)
        #expect(sent.url.absoluteString == "http://192.168.1.10:8000/hourly/clip" && sent.method == "POST" && sent.headers["X-API-Key"] == "K")
        let failing = try BridgeClient(baseURL: URL(string: "http://192.168.1.10:8000")!, apiKey: "K",
                                       transport: FakeTransport([HTTPResponse(status: 401)]))
        await #expect(throws: BridgeError.unauthorized) { try await failing.hourlyClip(HourlyClipRequest(text: "x", hour: "h")) }
    }
}

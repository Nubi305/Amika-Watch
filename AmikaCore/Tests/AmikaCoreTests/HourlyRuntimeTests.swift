import Foundation
import Testing
@testable import AmikaCore

private func meta(_ hour: Date, text: String = "It's 4pm. You have 1 that needs you: Sarah about dinner.",
                  at stamp: TimeInterval = 1, file: String? = nil) -> HourlyClipMeta {
    HourlyClipMeta(id: "c\(stamp)", timestamp: stamp, hourStart: hour.timeIntervalSince1970,
                   fileName: file ?? HourlyRuntime.clipFileName(for: hour), text: text, durationMs: 3000, voice: "amika",
                   digestId: "d1")
}

@Suite("Hourly runtime: clips and sounds on top of M3's plan (docs/HOURLY.md)")
struct HourlyRuntimeTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00

    func notes(now: Date, calendar: Calendar? = nil, settings: AmikaSettings? = nil, mute: HourlyMute? = nil,
               count: Int = 3) -> [HourlyNotification] {
        HourlyNotificationPlan.notifications(after: now, hours: count, calendar: calendar ?? cal, clock: .twelve,
                                             settings: settings ?? self.settings, mute: mute, digest: nil)
    }

    @Test func theClipIsTheSoundOnlyWhereCustomSoundsExist() {
        let now = at(2026, 12, 1, 15, 45)
        let clip = meta(at(2026, 12, 1, 16))
        let n = notes(now: now, count: 2)
        // No digest: each hour is "nothing new" (wrist part 1), so no chime; her clip still plays on the iPhone.
        #expect(n.allSatisfy { $0.nothingNew })
        #expect(HourlyRuntime.sound(for: n[0], speaks: true, clips: [clip], customSounds: false) == .silent)  // watchOS (1a)
        #expect(HourlyRuntime.sound(for: n[0], speaks: true, clips: [clip], customSounds: true) == .clip(fileName: clip.fileName))
        #expect(HourlyRuntime.sound(for: n[1], speaks: true, clips: [clip], customSounds: true) == .silent)
        #expect(HourlyRuntime.sound(for: n[0], speaks: false, clips: [clip], customSounds: true) == .silent)
        var news = n[0]
        news.nothingNew = false
        #expect(HourlyRuntime.sound(for: news, speaks: true, clips: [clip], customSounds: false) == .systemDefault)
        #expect(HourlyRuntime.sound(for: news, speaks: false, clips: [clip], customSounds: true) == .systemDefault)
        var quiet = n[0]
        quiet.playsSound = false
        #expect(HourlyRuntime.sound(for: quiet, speaks: true, clips: [clip], customSounds: true) == .silent)
        #expect(HourlyRuntime.body(for: n[0], clips: [clip]) == clip.text)
        #expect(HourlyRuntime.body(for: n[1], clips: [clip]) == n[1].body)
    }

    @Test func speaksFollowsTheVoiceRules() {
        let n = notes(now: at(2026, 12, 1, 15, 45), count: 1)[0]
        #expect(HourlyRuntime.speaks(n, calendar: cal, settings: settings, mute: nil, conditions: DeviceConditions()))
        #expect(!HourlyRuntime.speaks(n, calendar: cal, settings: settings, mute: nil, conditions: DeviceConditions(workoutActive: true)))
        var off = settings
        off.voice = false
        #expect(!HourlyRuntime.speaks(n, calendar: cal, settings: off, mute: nil, conditions: DeviceConditions()))
    }

    @Test func aZoneChangeOrphansTheOldClip() {
        let now = at(2026, 12, 1, 15, 45)
        let oldClip = meta(at(2026, 12, 1, 16))  // 4pm New York
        var kolkata = Calendar(identifier: .gregorian)
        kolkata.timeZone = TimeZone(identifier: "Asia/Kolkata")!  // UTC+5:30: its :00 is a different instant
        var noQuiet = settings
        noQuiet.quietHours.enabled = false
        let planned = notes(now: now, calendar: kolkata, settings: noQuiet, count: 2)
        #expect(planned.allSatisfy { HourlyRuntime.clip(for: $0.fireDate, in: [oldClip]) == nil })
        let doomed = HourlyRuntime.clipsToDelete(files: [oldClip.fileName], clips: [oldClip], now: now,
                                                 plannedHours: planned.map(\.fireDate))
        #expect(doomed == [oldClip.fileName])
    }

    @Test func theNewestClipForAnHourWins() {
        let hour = at(2026, 12, 1, 16)
        let old = meta(hour, text: "old", at: 1)
        let new = meta(hour, text: "new", at: 2)
        #expect(HourlyRuntime.clip(for: hour, in: [old, new])?.text == "new")
        #expect(HourlyRuntime.clip(for: at(2026, 12, 1, 17), in: [old, new]) == nil)
    }

    @Test func clipsAreDeletedAfterTheirHourAndNothingElseIsTouched() {
        let now = at(2026, 12, 1, 16, 20)
        let played = meta(at(2026, 12, 1, 16))  // 20 min ago: past the 15 min grace
        let next = meta(at(2026, 12, 1, 17))
        let files = [played.fileName, next.fileName, "amika-clip-123.wav", "someone-else.caf", "amika-clip-x.wav",
                     "amika-hourly-2026-12-01T21:00:00Z"]
        let doomed = HourlyRuntime.clipsToDelete(files: files, clips: [played, next], now: now, plannedHours: [at(2026, 12, 1, 17)])
        #expect(doomed == ["amika-clip-123.wav", played.fileName].sorted())
        let justPlayed = HourlyRuntime.clipsToDelete(files: [played.fileName], clips: [played], now: at(2026, 12, 1, 16, 10),
                                                     plannedHours: [])
        #expect(justPlayed.isEmpty)  // still inside the grace: a tap now plays it
        let snoozed = HourlyRuntime.clipsToDelete(files: [next.fileName], clips: [next], now: now, plannedHours: [])
        #expect(snoozed == [next.fileName])  // its hour left the plan
    }

    @Test func idsOfTheWatchAndTheIPhoneNeverTouchEachOther() {
        let now = at(2026, 12, 1, 15, 45)
        let planned = notes(now: now, count: 2).map(\.identifier)
        let gone = HourlyNotificationPlan.identifier(for: at(2026, 12, 1, 23))
        let phone = HourlyRuntime.phoneIdentifier(for: at(2026, 12, 1, 16))
        #expect(phone == "amika-hourly-phone-2026-12-01T21:00:00Z")
        let pending = planned + [gone, phone, "amika-approval-1"]
        #expect(HourlyRuntime.staleIdentifiers(pending: pending, keep: planned, phone: false) == [gone])
        #expect(HourlyRuntime.staleIdentifiers(pending: pending, keep: [], phone: true) == [phone])
        #expect(HourlyRuntime.staleIdentifiers(pending: pending, keep: [phone], phone: true).isEmpty)
    }

    @Test func clipNamesRoundTrip() {
        let hour = at(2026, 12, 1, 16)
        #expect(HourlyRuntime.hour(fromClipName: HourlyRuntime.clipFileName(for: hour)) == hour)
        #expect(HourlyRuntime.hour(fromClipName: "amika-clip-.wav") == nil && HourlyRuntime.hour(fromClipName: "photo.jpg") == nil)
        #expect(HourlyRuntime.hour(fromClipName: "amika-clip-123.caf") == nil)
    }

    @Test func iPhoneRendersOnlyTheNextSpokenHourOnce() {
        let now = at(2026, 12, 1, 15, 45)
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: nil, existing: []) == at(2026, 12, 1, 16))
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: nil,
                                           existing: [meta(at(2026, 12, 1, 16))]) == nil)
        #expect(HourlyRuntime.hourToRender(now: at(2026, 12, 1, 22, 45), calendar: cal, settings: settings, mute: nil,
                                           existing: []) == nil)  // 11pm: quiet hours
        let snoozed = HourlyNotificationPlan.apply(.snooze1h, now: now, calendar: cal, mute: nil)
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: snoozed, existing: []) == nil)
        var voiceOff = settings
        voiceOff.voice = false
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: voiceOff, mute: nil, existing: []) == nil)
    }

    @Test func fallBackNightRendersTheRepeatedHourOnce() {
        var noQuiet = settings
        noQuiet.quietHours.enabled = false
        let first = HourlyRuntime.hourToRender(now: at(2026, 11, 1, 0, 45), calendar: cal, settings: noQuiet, mute: nil, existing: [])
        let one = try! #require(first)
        let again = HourlyRuntime.hourToRender(now: one.addingTimeInterval(30 * 60), calendar: cal, settings: noQuiet, mute: nil,
                                               existing: [meta(one)])
        #expect(again.map { cal.component(.hour, from: $0) } == 2)  // never a second 1am clip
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

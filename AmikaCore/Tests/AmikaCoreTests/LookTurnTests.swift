import Foundation
import Testing
@testable import AmikaCore

/// A Look as her turn (docs/LOOK.md): the Watch waits longer than the Bridge for every tier, says "still looking"
/// rather than "is it locked?" once the iPhone has the photo, and her answer follows a Talk's voice rule (D-57).
struct LookTurnTests {
    let base = URL(string: "http://192.168.1.10:8000")!

    @Test func theWatchWaitsLongerThanTheBridgeForEveryTier() {
        for tier in LookTiming.Tier.allCases {
            #expect(LookTiming.watchDeadline > LookTiming.bridgeTimeout(tier) + 5, "tier \(tier)")
            #expect(LookTiming.deadline(phoneIsLooking: true) > LookTiming.bridgeTimeout(tier))
        }
        #expect(LookTiming.bridgeTimeout(.intelMac) > LookTiming.bridgeTimeout(.fast))
    }

    @Test func aSilentIPhoneIsStillFoundOutQuickly() {
        #expect(LookTiming.deadline(phoneIsLooking: false) == 10)  // spec 16.5: "Phone didn't respond - is it locked?"
        #expect(LookTiming.deadline(phoneIsLooking: false) < LookTiming.deadline(phoneIsLooking: true))
    }

    @Test func theLookingNoteIsNotAnAnswerAndSaysSoHonestly() {
        let note = LookTiming.lookingNote(id: "L1", at: 100)
        #expect(LookTiming.isLooking(note) && !LookTiming.isAnsweredAsTurn(note) && !PendingLook.isWaitingForTap(note))
        #expect(note.description == LookTiming.stillLooking && !note.description.lowercased().contains("locked"))
        #expect(!LookTiming.tooSlow.lowercased().contains("locked"))
        #expect(!LookTiming.isLooking(LookAnswer(id: "L1", description: "A red mug.", timestamp: 1, photoTaken: true, error: "")))
    }

    @Test func herLookAnswerFollowsTheTalkVoiceRuleAndTheCharger() {
        var settings = AmikaSettings()
        settings.voice = true
        // noon here is 12:00 UTC: in the process's own zone it can fall inside the default quiet hours (it did under
        // Los Angeles, Kiritimati and GMT+12), so the test names its zone.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let noon = Date(timeIntervalSince1970: 1_764_590_400)  // 2025-12-01 12:00 UTC
        for charging in [true, false, nil] as [Bool?] {
            for source in [LookSource.watchButton, .phoneButton, .autoLook] {
                let look = LookVoice.phoneSpeaks(source: source, turnCharging: charging, lastReport: nil, settings: settings,
                                                 now: noon, calendar: calendar)
                let talk = TalkVoice.phoneSpeaks(origin: source == .phoneButton ? .phone : .watch, turnCharging: charging,
                                                 lastReport: nil, settings: settings, now: noon, calendar: calendar)
                #expect(look == talk, "\(source) charging \(String(describing: charging))")
            }
        }
        // A Look from the Watch: the Watch says it, unless it is on its charger (D-57)
        #expect(!LookVoice.phoneSpeaks(source: .watchButton, turnCharging: false, lastReport: nil, settings: settings, now: noon, calendar: calendar))
        #expect(LookVoice.phoneSpeaks(source: .watchButton, turnCharging: true, lastReport: nil, settings: settings, now: noon, calendar: calendar))
        settings.voice = false
        #expect(!LookVoice.phoneSpeaks(source: .watchButton, turnCharging: true, lastReport: nil, settings: settings, now: noon, calendar: calendar))
    }

    @Test func lookStreamPostsThePhotoWithTheTalkSession() async throws {
        let sse = Data(("event: look\ndata: {\"route\":\"her_eyes\"}\n\n"
                        + "event: status\ndata: {\"phase\":\"thinking\",\"detail\":\"Still looking... give me a moment.\"}\n\n"
                        + "event: done\ndata: {\"text\":\"A red mug!\",\"audio_base64\":null,\"audio_format\":\"pcm16_24k_mono\","
                        + "\"avatar_state\":\"talking\",\"fallback\":false,\"error\":\"\",\"emotion\":\"\",\"timing\":{}}\n\n").utf8)
        let transport = ChunkedTransport(chunks: [sse])
        let client = try BridgeClient(baseURL: base, apiKey: "KEY", transport: transport)
        let request = LookStreamRequest(photoBase64: "AAAA", source: .watchButton, sessionId: "s1",
                                        context: TalkContext(time: "2026-12-03T15:00:00-05:00"))
        var events: [StreamEvent] = []
        for try await event in client.lookStream(request) { events.append(event) }
        #expect(events.last?.isLast == true)  // the `look` event is skipped like any event the app does not know
        let sent = try #require(transport.sent.first)
        #expect(sent.url.path == "/look/stream" && sent.headers["Accept"] == "text/event-stream")
        let body = try jsonObject(try #require(sent.body))
        #expect(body["photo_base64"] as? String == "AAAA" && body["session_id"] as? String == "s1")
        #expect(body["source"] as? String == "watch_button" && body["mode"] as? String == "single")
    }

    @Test func herFirstSoundOnALookIsHerOwnClipUnderThePresenceRules() {
        var settings = AmikaSettings()
        settings.voice = true
        settings.presence = true
        // noon here is 12:00 UTC: in the process's own zone it can fall inside the default quiet hours (it did under
        // Los Angeles, Kiritimati and GMT+12), so the test names its zone.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let noon = Date(timeIntervalSince1970: 1_764_590_400)
        let all = Set(PresenceClipID.allCases)
        func choose(_ s: AmikaSettings, here: Bool = true, available: Set<PresenceClipID> = all,
                    last: PresenceClipID? = nil) -> PresenceClipID? {
            LookPresence.choose(settings: s, now: noon, calendar: calendar, speaksHere: here, available: available, last: last)
        }
        #expect(choose(settings) == .see)  // "Let me see.": never "Mm." (a spoken turn's) or "Let me think."
        #expect(choose(settings, available: [.mm, .hmm, .okay, .think]) == .hmm)  // until "Let me see." is made
        #expect(choose(settings, last: .see) == .hmm)  // never the same clip twice running
        #expect(choose(settings, available: [.mm, .think]) == nil)  // only these clips, made on the Bridge
        #expect(choose(settings, here: false) == nil)  // the other device says her answer (D-57)
        var off = settings
        off.presence = false
        #expect(choose(off) == nil)
        off = settings
        off.voice = false
        #expect(choose(off) == nil)
        off = settings
        off.hapticsOnly = true
        #expect(choose(off) == nil)
    }
}

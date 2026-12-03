import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/own-voice.md: every clip carries the truth about its voice ("amika" only when her own voice made it,
// "stock" for Kokoro, "system" for the device's voice) through the Bridge, the iPhone and the Watch, and the Lab.

private func clip(_ hour: Date, voice: String, pending: Bool = false, at stamp: TimeInterval = 1,
                  digestId: String = "d1") -> HourlyClipMeta {
    HourlyClipMeta(id: "c\(stamp)", timestamp: stamp, hourStart: hour.timeIntervalSince1970,
                   fileName: HourlyRuntime.clipFileName(for: hour), text: "It's 4pm.", durationMs: 600, voice: voice,
                   digestId: digestId, ownVoicePending: pending)
}

@Suite("Own voice: the label through the wire")
struct OwnVoiceLabelTests {
    let cal = newYork()
    let settings = AmikaSettings()  // quiet hours 23:00-07:00

    @Test func theBridgesAnswerCarriesTheLabelAndThePendingFlag() throws {
        let json = #"{"hour":"2026-12-01T16:00:00-05:00","audio_base64":"","audio_format":"wav_pcm16_24k_mono","sample_rate":24000,"duration_ms":2100,"voice":"stock","truncated":false,"error":"","own_voice_pending":true,"retry_after_s":12}"#
        let response = try JSONDecoder().decode(HourlyClipResponse.self, from: Data(json.utf8))
        #expect(response.voice == "stock" && response.ownVoicePending && response.retryAfterS == 12)
        #expect(HourlyVoiceLabel(clipVoice: response.voice) == .stock)
        #expect(HourlyRuntime.askAgainDelay(response) == 12)
        // An older Bridge sends neither field: not pending, never asked again.
        let old = #"{"hour":"h","audio_base64":"","audio_format":"wav_pcm16_24k_mono","sample_rate":24000,"duration_ms":1,"voice":"amika","truncated":false,"error":""}"#
        let legacy = try JSONDecoder().decode(HourlyClipResponse.self, from: Data(old.utf8))
        #expect(!legacy.ownVoicePending && legacy.retryAfterS == 0 && HourlyRuntime.askAgainDelay(legacy) == nil)
    }

    @Test func askingAgainInThePassOnlyWhenHersIsNearlyDone() {
        func response(_ voice: String, pending: Bool, retry: Int) -> HourlyClipResponse {
            HourlyClipResponse(hour: "h", audioBase64: "", audioFormat: "wav_pcm16_24k_mono", sampleRate: 24_000, durationMs: 1,
                               voice: voice, truncated: false, error: "", ownVoicePending: pending, retryAfterS: retry)
        }
        #expect(HourlyRuntime.askAgainDelay(response("stock", pending: true, retry: 15)) == 15)
        #expect(HourlyRuntime.askAgainDelay(response("stock", pending: true, retry: 40)) == nil)  // next pass
        #expect(HourlyRuntime.askAgainDelay(response("stock", pending: false, retry: 5)) == nil)
        #expect(HourlyRuntime.askAgainDelay(response("amika", pending: true, retry: 5)) == nil)
    }

    @Test func aStockClipIsPlayedButNeverCalledHers() {
        let hour = at(2026, 12, 1, 16)
        let stock = clip(hour, voice: "stock")
        #expect(HourlyRuntime.isSpoken(stock) && HourlyRuntime.clip(for: hour, in: [stock]) == stock)
        #expect(HourlyRuntime.voiceLabel(for: hour, in: [stock]) == .stock)
        #expect(HourlyRuntime.voiceLabel(for: hour, in: [clip(hour, voice: "amika")]) == .amika)
        #expect(HourlyRuntime.voiceLabel(for: hour, in: [clip(hour, voice: "tone")]) == .system)  // no clip: the device's voice
        #expect(HourlyRuntime.voiceLabel(for: hour, in: []) == .system)
        #expect(MacHourly.playsClip(voice: "stock") && MacHourly.playsClip(voice: "amika") && !MacHourly.playsClip(voice: "tone"))
        #expect(HourlyVoiceLabel(clipVoice: "tone") == nil && HourlyVoiceLabel(clipVoice: "kokoro") == nil)
    }

    @Test func theClipMetadataKeepsTheLabelAcrossTheWatchTransfer() {
        let meta = clip(at(2026, 12, 1, 16), voice: "stock", pending: true)
        let back = HourlyClipMeta(dictionary: meta.dictionary())
        #expect(back == meta && back?.voice == "stock" && back?.ownVoicePending == true)
        var legacy = meta.dictionary()
        legacy.removeValue(forKey: "own_voice_pending")
        #expect(HourlyClipMeta(dictionary: legacy)?.ownVoicePending == false)
    }

    @Test func aStockClipHerVoiceIsStillMakingIsAskedForAgainBeforeItsHour() {
        let now = at(2026, 12, 1, 15, 45)
        let next = at(2026, 12, 1, 16)
        let pending = clip(next, voice: "stock", pending: true)
        let settled = clip(next, voice: "stock", pending: false)
        #expect(HourlyRuntime.shouldAskAgain(pending, now: now))
        #expect(!HourlyRuntime.shouldAskAgain(pending, now: at(2026, 12, 1, 16, 1)))  // its hour has come
        #expect(!HourlyRuntime.shouldAskAgain(settled, now: now) && !HourlyRuntime.shouldAskAgain(clip(next, voice: "amika"), now: now))
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: nil, existing: [pending]) == next)
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: nil, existing: [settled]) == nil)
        #expect(HourlyRuntime.hourToRender(now: now, calendar: cal, settings: settings, mute: nil,
                                           existing: [clip(next, voice: "amika")]) == nil)
        // Spares: a pending stock time line is asked again too; hers is not.
        let spares = HourlyRuntime.spareClipsToRender(now: now, calendar: cal, clock: .twelve, settings: settings, mute: nil,
                                                      existing: [clip(next, voice: "stock", pending: true, digestId: HourlyRuntime.timeOnlyDigestId)])
        #expect(spares.first?.hour == next)
        let mine = HourlyRuntime.spareClipsToRender(now: now, calendar: cal, clock: .twelve, settings: settings, mute: nil,
                                                    existing: [clip(next, voice: "amika", digestId: HourlyRuntime.timeOnlyDigestId)])
        #expect(mine.first?.hour != next)
    }

    @Test func theLabSaysWhichVoiceWasHeard() {
        #expect(HourlyVoiceLabel.summary([.amika, .amika, .stock, .system]) == "own 2, stock 1, system 1")
        #expect(HourlyVoiceLabel.summary([.stock]) == "stock 1" && HourlyVoiceLabel.summary([]) == "")
        let hour = at(2026, 12, 1, 16).timeIntervalSince1970
        let samples = [VoiceAtHourSample(hour: hour, audioStart: hour + 1, route: .companion, voice: .amika),
                       VoiceAtHourSample(hour: hour + 3600, audioStart: hour + 3601, route: .companion, voice: .stock),
                       VoiceAtHourSample(hour: hour + 7200, audioStart: hour + 7202, route: .companion, voice: .system),
                       VoiceAtHourSample(hour: hour + 10800, audioStart: nil, route: .companion)]
        #expect(VoiceLab.summary(samples) == "3 spoken, 0 late, 1 missed; own 1, stock 1, system 1")
        #expect(VoiceLab.spokeAtHourResult(samples, at: hour + 20_000).label == "3 spoken, 0 late, 1 missed; own 1, stock 1, system 1")
        // Older samples have no voice: the line is what it was.
        #expect(VoiceLab.summary([VoiceAtHourSample(hour: hour, audioStart: hour, route: .companion)]) == "1 spoken, 0 late, 0 missed")
        // Two-digit counts still fit the Bridge's 60-character label.
        let many = (0..<48).map { VoiceAtHourSample(hour: hour + Double($0) * 3600, audioStart: hour + Double($0) * 3600,
                                                     route: .companion, voice: HourlyVoiceLabel.allCases[$0 % 3]) }
        #expect(VoiceLab.summary(many).unicodeScalars.count <= BatteryRun.labelMax)
        #expect(HourlyVoiceLabel.labLine("own 9, stock 2").hasPrefix("Next 12 hours: own 9, stock 2."))
    }

    @Test func aSampleWithoutAVoiceDecodesFromOlderData() throws {
        let old = #"{"hour":1,"audioStart":2,"route":"companion"}"#
        let sample = try JSONDecoder().decode(VoiceAtHourSample.self, from: Data(old.utf8))
        #expect(sample.voice == nil)
    }
}

@Suite("Own voice: Lite never calls Kokoro hers")
struct LiteVoiceLabelTests {
    @Test func liteSaysWhichVoicePlayed() {
        #expect(LiteText.heard(.stock) == "Stock voice (Kokoro)" && LiteText.heard(.system) == "System voice")
        for text in [LiteText.voiceRow, LiteText.voiceStoppedOnce, LiteText.voiceFooter, LiteText.heard(.stock)] {
            #expect(!text.lowercased().contains("her voice"))
        }
        #expect(LiteText.voiceFooter.contains("not her own"))
    }
}

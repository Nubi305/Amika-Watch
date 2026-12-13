import Foundation
import Testing
@testable import AmikaCore

@Suite("Watch voice loop: stop tail, meter warm-up, iPhone speech end, interruptions")
struct VoiceCaptureTests {
    private func pcm(seconds: Double, peak: Int16, rate: Int = AudioFormat.uploadSampleRate) -> Data {
        let frames = Int(seconds * Double(rate))
        var samples = [Int16](repeating: 0, count: frames)
        for i in stride(from: 0, to: frames, by: 2) { samples[i] = peak.littleEndian }
        return samples.withUnsafeBytes { Data($0) }
    }

    @Test func stopTailIsThreeTenths() {
        #expect(MicStop.tail == 0.3)
    }

    @Test func meterIsHeldStillForTheFirstSecond() {
        var vad = VoiceActivity(startedAt: 100)
        do { let r = vad.feed(peak: 12_000, at: 100.2); #expect(r.level == 0) }
        do { let r = vad.feed(peak: 12_000, at: 100.99); #expect(r.level == 0) }
        do { let r = vad.feed(peak: 12_000, at: 101.0); #expect(r.level == 1) }
        do { let r = vad.feed(peak: 6_000, at: 101.1); #expect(r.level == 0.5) }
    }

    @Test func speechEndsAfterSilenceFollowingSpeechOnce() {
        var vad = VoiceActivity(startedAt: 0)
        #expect(!vad.feed(peak: 100, at: 3).speechEnded)  // silence before any speech: nothing
        do { let r = vad.feed(peak: 5_000, at: 3.5); #expect(!r.speechEnded) }
        do { let r = vad.feed(peak: 100, at: 4.9); #expect(!r.speechEnded) }
        do { let r = vad.feed(peak: 100, at: 5.0); #expect(r.speechEnded) }
        #expect(!vad.feed(peak: 100, at: 6.0).speechEnded)  // once
    }

    @Test func peakReadsLittleEndianPCM() {
        #expect(VoiceActivity.peak(ofPCM16: pcm(seconds: 0.01, peak: -3_000)) == 3_000)
        #expect(VoiceActivity.peak(ofPCM16: Data()) == 0)
    }

    /// Today's peak, as it read before (each sample bound in place), for aligned input only.
    private func boundPeak(_ data: Data) -> Int32 {
        var peak: Int32 = 0
        [UInt8](data).withUnsafeBytes { raw in  // a fresh array: aligned storage
            for sample in raw.bindMemory(to: Int16.self) { peak = max(peak, abs(Int32(Int16(littleEndian: sample)))) }
        }
        return peak
    }

    /// The lead's round (an alignment find in phone-meaning's patch): a slice at an odd byte has its samples at odd
    /// addresses; each is read unaligned, an odd last byte is left out, and aligned input reads as it did.
    @Test func peakReadsASliceAtAnOddByteAndAnOddLength() {
        // made-up samples: 10,000 then -32,768 (the loudest a sample can be) then 7
        let samples: [Int16] = [10_000, -32_768, 7]
        let body = samples.withUnsafeBytes { Data($0.map { $0 }) }  // little-endian on every target here
        let parent = Data([0xEE]) + body + Data([0x7F])  // one byte before, half a sample after
        let slice = parent[1..<(1 + body.count)]
        #expect(slice.startIndex == 1)
        let odd = slice.withUnsafeBytes { Int(bitPattern: $0.baseAddress!) % 2 }
        #expect(odd == 1, "the slice's samples were not at odd addresses: the test is not testing the case")
        #expect(VoiceActivity.peak(ofPCM16: slice) == 32_768)
        #expect(VoiceActivity.peak(ofPCM16: parent[1..<5]) == 32_768)  // 10,000 and -32,768
        #expect(VoiceActivity.peak(ofPCM16: parent[1..<3]) == 10_000)
        // an odd length: the last byte is half a sample, left out (0x7F alone would read as a sample past the end)
        #expect(VoiceActivity.peak(ofPCM16: parent[5..<8]) == 7)
        #expect(VoiceActivity.peak(ofPCM16: Data([0xFF])) == 0)
        #expect(VoiceActivity.peak(ofPCM16: parent[1..<1]) == 0)
        // aligned input: the same as before
        for data in [body, pcm(seconds: 0.05, peak: -21_000), pcm(seconds: 0.03, peak: 9), Data(repeating: 0x80, count: 64)] {
            #expect(VoiceActivity.peak(ofPCM16: data) == boundPeak(data))
        }
    }

    @Test func iPhoneTellsTheWatchOnceWhenSpeechHasEnded() {
        var end = PhoneSpeechEnd()
        let speech = pcm(seconds: 0.2, peak: 8_000)
        let quiet = pcm(seconds: 0.2, peak: 50)
        var sent = 0
        var index = 0
        for data in [speech, speech, speech] + Array(repeating: quiet, count: 7) {  // 0.6 s speech, 1.4 s quiet
            if end.add(index: index, data: data) { sent += 1 }
            index += 1
        }
        #expect(sent == 0)
        if end.add(index: index, data: quiet) { sent += 1 }  // 1.6 s quiet
        index += 1
        for _ in 0..<5 { if end.add(index: index, data: quiet) { sent += 1 }; index += 1 }
        #expect(sent == 1 && end.announced)
    }

    /// D-47: the Watch uploads 16 kHz; timing those chunks as 24 kHz made 1.5 s of quiet look like 1.0 s.
    @Test func sixteenKilohertzChunksAreTimedAtTheirOwnRate() {
        var end = PhoneSpeechEnd()
        let speech = pcm(seconds: 0.2, peak: 8_000, rate: 16_000)
        let quiet = pcm(seconds: 0.2, peak: 50, rate: 16_000)
        var announcedAt: Int?
        for (index, data) in ([speech, speech, speech] + Array(repeating: quiet, count: 12)).enumerated() {
            if end.add(index: index, data: data, sampleRate: 16_000) { announcedAt = index }
        }
        #expect(announcedAt == 10)  // chunks 3-10 are 1.6 s of quiet (1.5 s needed); at 24 kHz timing it took until 14
    }

    @Test func iPhoneWaitsForAMissingChunk() {
        var end = PhoneSpeechEnd()
        let speech = pcm(seconds: 0.2, peak: 8_000)
        let quiet = pcm(seconds: 0.2, peak: 50)
        do { let r = end.add(index: 0, data: speech); #expect(!r) }
        for i in 2..<12 { let r = end.add(index: i, data: quiet); #expect(!r) }  // chunk 1 missing: nothing judged yet
        do { let r = end.add(index: 1, data: quiet); #expect(r) }  // the gap fills: 2.2 s of quiet after speech
    }

    /// Spec 16.4: a call, Siri or a timer pauses her speech, shows "Paused" and offers resume after the call.
    @Test func anInterruptionPausesHerSpeechAndOffersResume() {
        let speaking = TalkState.speaking(text: "Hi", fallback: false)
        #expect(AudioDisruptionPolicy.action(for: .interruptionBegan, talk: speaking) == .pauseSpeech)
        var machine = TalkMachine()
        machine.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        machine.handle(.recordingEnded(hadAudio: true), now: 1)
        machine.handle(.reply(text: "Hi", hasAudio: true, fallback: false), now: 2)
        machine.handle(.interrupted(reason: AudioDisruptionPolicy.pausedReason), now: 3)
        #expect(machine.state == .paused(reason: "Paused"))
        #expect(machine.state.label == "Paused")
        #expect(AudioDisruptionPolicy.action(for: .interruptionEnded, talk: machine.state) == .offerResume)
        machine.handle(.resumed(text: "Hi", fallback: false), now: 4)
        #expect(machine.state == speaking)  // she carries on; the turn is not dropped
    }

    @Test func anInterruptionWhileListeningEndsTheTurnAndNothingRestarts() {
        #expect(AudioDisruptionPolicy.action(for: .interruptionBegan, talk: .listening(startedAt: 0)) == .stopListening)
        #expect(AudioDisruptionPolicy.action(for: .interruptionBegan, talk: .idle) == .none)
        #expect(AudioDisruptionPolicy.action(for: .interruptionBegan, talk: .thinking(since: 0, slow: false)) == .none)
        #expect(AudioDisruptionPolicy.action(for: .interruptionEnded, talk: .idle) == .none)  // never restarts the mic
        #expect(AudioDisruptionPolicy.action(for: .interruptionEnded, talk: .paused(reason: "Low battery")) == .none)
        #expect(AudioDisruptionPolicy.stoppedMessage(.holdToTalk).contains("hold"))
        #expect(AudioDisruptionPolicy.stoppedMessage(.tapToTalk).contains("tap"))
    }

    /// AirPods lost mid-speech is the voice piece's SpeechRouteGuard ("Continue on Watch speaker?"), not this policy.
    @Test func routeChangesAreLeftToTheVoicePiece() {
        let speaking = TalkState.speaking(text: "Hi", fallback: false)
        #expect(AudioDisruptionPolicy.action(for: .routeLost, talk: speaking) == .none)
        #expect(AudioDisruptionPolicy.action(for: .routeLost, talk: .listening(startedAt: 0)) == .none)
        #expect(AudioDisruptionPolicy.action(for: .routeChanged, talk: speaking) == .none)
    }


    @Test func speechEndedRoundTrips() {
        let message = WCMessage.speechEnded(id: "t-1", timestamp: 3)
        #expect(WCMessage(dictionary: message.dictionary()) == message)
        #expect(message.dictionary()["type"] as? String == "speech_ended")
        #expect(WCMessage(dictionary: ["type": "speech_ended", "protocol_version": 1]) == nil)
    }
}

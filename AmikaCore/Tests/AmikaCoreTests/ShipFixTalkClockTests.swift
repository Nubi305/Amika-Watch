import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/ship-fix.md, live hearing on a real iPhone: Home's Talk stayed on "Listening... Tap to cancel".
/// Its recorder ends on sound it has counted (5 s with no speech, 10 s at most); with no sound from the microphone
/// nothing ended it. The clock does now, as Chat's Talk. The glue is Apple-only: source pins; the rule is PhoneTalk.
@Suite("ship-fix, live hearing: Home's Talk never listens past the clock")
struct ShipFixTalkClockTests {
    private func startTalk() throws -> Substring {
        let source = try AppReviewRound5FixTests.source("AmikaPhone/Models/PhoneWiring.swift")
        let start = try #require(source.range(of: "private func startTalk(_ run: Int) async {"))
        let end = try #require(source.range(of: "private func talkRecorded(", range: start.upperBound..<source.endIndex))
        return source[start.upperBound..<end.lowerBound]
    }

    @Test("A recording the clock ends is told as not heard, and only this tap's recording")
    func theClockEndsIt() throws {
        let body = try startTalk()
        let started = try #require(body.range(of: "try capture.start(.request)"))
        let after = body[started.upperBound...]
        #expect(after.contains("try? await Task.sleep(for: .seconds(AwaitBound.recording))"))
        #expect(after.contains("guard let self, run == self.talkRun, self.talk.state == .listening else { return }"))
        #expect(after.contains("await self.talkRecorded(nil)"))
        // A microphone that did not start is told as busy, and no clock is left running for it.
        let failed = try #require(after.range(of: "talk.micFailed(denied: false)"))
        let clock = try #require(after.range(of: "Task.sleep"))
        #expect(after[failed.upperBound..<clock.lowerBound].contains("return"))
    }

    @Test("Ended by the clock while listening: the line under Talk, and Talk can be tapped again")
    func notHeardIsSaid() {
        var talk = PhoneTalk()
        #expect(talk.tap() == .startRecording)
        talk.recorded(heard: false)
        #expect(talk.problem == "I didn't catch that - try again")
        #expect(talk.buttonTitle == "Talk")
        #expect(talk.canTap)
    }

    @Test("The clock is longer than the longest recording that has sound, so it never cuts one short")
    func longerThanARecording() {
        let recorder = UtteranceRecorder(sampleRate: AudioFormat.uploadSampleRate)
        // The longest: a first word just before the no-speech limit, then the most that is kept.
        #expect(AwaitBound.recording > recorder.noSpeechSeconds + recorder.maxSeconds + 1)
        #expect(AwaitBound.recording > recorder.noSpeechSeconds)
    }
}

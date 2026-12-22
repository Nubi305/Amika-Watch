import Foundation
import Testing
@testable import AmikaCore

/// Crash-hunt (release probe 50860889840): her mind finished and her turn never ended (Stop up for 600 s, her line
/// never in Chat, main free). Her turn waits for her voice to go quiet, and a sentence that never calls back held it.
/// Each sentence now has a bound (VoiceBound) kept by VoiceWatch; past it her voice stops for the turn.
@Suite("Her voice never holds her turn open")
@MainActor
struct VoiceBoundTests {
    /// A fake clock: each armed bound waits here until the test fires it.
    final class Clock {
        var pending: [(seconds: TimeInterval, fire: @MainActor () -> Void)] = []
        lazy var schedule: VoiceWatch.Schedule = { [unowned self] seconds, fire in self.pending.append((seconds, fire)) }
    }

    @Test func herRecordedSentenceMayRunItsLengthAndFiveSeconds() {
        #expect(VoiceBound.played(3) == 8)
        #expect(VoiceBound.played(0) == VoiceBound.slack)
        #expect(VoiceBound.played(-2) == VoiceBound.slack)
        #expect(VoiceBound.played(.nan) == VoiceBound.slack)
        #expect(VoiceBound.played(.infinity) == VoiceBound.slack)
    }

    @Test func theSystemVoiceGetsTwiceItsTimeTheLookupAndSlack() {
        let short = VoiceBound.read("Hi there.", rate: 0.5)
        let long = VoiceBound.read(String(repeating: "I had a long day at work today. ", count: 6), rate: 0.5)
        #expect(short >= VoiceBound.lookup + VoiceBound.slack)
        #expect(long > short)
        // 42 words, about 1.2 syllables each, 0.19 s a syllable at the default rate: about 10 s said; twice that, and 10.
        #expect(long > 2 * 42 * WordMouth.syllable + 10 && long < 60)
        #expect(VoiceBound.read("Hi there.", rate: 0.42) > short)  // Slow reads longer
        #expect(VoiceBound.read("Hi there.", rate: 0.58) < short)
        #expect(VoiceBound.read("Hi there.", rate: 0).isFinite)
        let emoji = VoiceBound.read("😀🎉❤️👍🏽", rate: 0.5)
        #expect(emoji.isFinite && emoji > VoiceBound.lookup + VoiceBound.slack)
        #expect(VoiceBound.read("", rate: 0.5) == VoiceBound.lookup + VoiceBound.slack)
    }

    @Test func aSentenceThatNeverEndsIsStuckOnce() {
        let clock = Clock()
        let watch = VoiceWatch(schedule: clock.schedule)
        var stuck = 0
        watch.start(8) { stuck += 1 }
        #expect(watch.isArmed && clock.pending.map(\.seconds) == [8])
        clock.pending[0].fire()
        #expect(stuck == 1 && !watch.isArmed)
        clock.pending[0].fire()  // a timer that fires twice counts once
        #expect(stuck == 1)
    }

    @Test func aSentenceThatEndsInTimeIsNotStuck() {
        let clock = Clock()
        let watch = VoiceWatch(schedule: clock.schedule)
        var stuck = 0
        watch.start(8) { stuck += 1 }
        watch.ended()
        clock.pending[0].fire()
        #expect(stuck == 0 && !watch.isArmed)
    }

    @Test func onlyTheSentenceNowPlayingCanBeStuck() {
        let clock = Clock()
        let watch = VoiceWatch(schedule: clock.schedule)
        var stuck: [String] = []
        watch.start(8) { stuck.append("first") }
        watch.ended()
        watch.start(9) { stuck.append("second") }  // the next sentence
        clock.pending[0].fire()  // the first sentence's bound, late
        #expect(stuck.isEmpty && watch.isArmed)
        clock.pending[1].fire()
        #expect(stuck == ["second"])
    }

    @Test func aPausedSentenceIsNotStuckAndResumeArmsItAgain() {
        let clock = Clock()
        let watch = VoiceWatch(schedule: clock.schedule)
        var stuck = 0
        watch.start(8) { stuck += 1 }
        watch.ended()  // pause
        clock.pending[0].fire()
        #expect(stuck == 0)
        watch.start(5) { stuck += 1 }  // resume: what is left of it, and slack
        clock.pending[1].fire()
        #expect(stuck == 1)
    }

    // The behaviour on a device is the release probe's (ReleaseProbeUITests); this pins the wiring on Linux.
    @Test func theIPhonesVoiceKeepsABoundOnEverySentence() throws {
        let file = try String(contentsOf: PhoneHandsTurnBeginsWiringTests.root.appendingPathComponent("AmikaPhone/Services/StreamingRelay.swift"),
                              encoding: .utf8)
        let voice = try #require(file.range(of: "final class PhoneStreamVoice"))
        let end = try #require(file.range(of: "/// One streamed turn at a time", range: voice.upperBound..<file.endIndex))
        let body = String(file[voice.lowerBound..<end.lowerBound])
        #expect(body.contains("watch.start(VoiceBound.played(next.duration)) { [weak self] in self?.stuck(\"her voice\") }"))
        #expect(body.contains("watch.start(VoiceBound.read(text, rate: speed.speechRate)) { [weak self] in self?.stuck(\"system voice\") }"))
        #expect(body.contains("watch.start(VoiceBound.read(readingText, rate: speed.speechRate))"))
        #expect(body.contains("watch.start(VoiceBound.played(player.duration - player.currentTime))"))
        #expect(body.components(separatedBy: "watch.ended()").count - 1 == 3)  // a sentence's end, stop, pause
        let stuck = try #require(body.range(of: "private func stuck(_ what: String) {"))
        let stuckBody = body[stuck.upperBound...].prefix(260)
        #expect(stuckBody.contains("TurnStages.mark(\"voice-stuck\"") && stuckBody.contains("stop()"))
        // stop() lets her turn's wait for quiet go (releaseWaiters), so the turn ends.
        let stop = try #require(body.range(of: "    func stop() {"))
        #expect(body[stop.upperBound...].prefix(500).contains("releaseWaiters()"))
        #expect(file.contains("TurnStages.mark(\"voice-idle\")"))
    }

    /// The Watch's system voice has the same bound: SpeechLine says she speaks until a callback comes, and one that never
    /// came left the Watch in Speaking until a Stop.
    @Test func theWatchsSystemVoiceKeepsTheBoundToo() throws {
        let file = try ResilienceAuditTests.source("AmikaWatch/Services/AudioManager.swift")
        let arm = try ResilienceAuditTests.body(of: "private func watchReading()", in: file)
        #expect(arm.contains("watch.start(VoiceBound.read(reading.text, rate: reading.rate))"))
        #expect(arm.contains("if self.speech.isPaused { self.watchReading() } else { self.stop() }"))
        let speak = try ResilienceAuditTests.body(of: "func speak(_ text: String, speed: VoiceSpeed)", in: file)
        let armed = try #require(speak.range(of: "watchReading()")).lowerBound
        #expect(armed < (try #require(speak.range(of: "SystemVoice.withEnglish"))).lowerBound)
        #expect(try ResilienceAuditTests.body(of: "func reset()", in: try #require(file.components(separatedBy: "final class VoicePlayer").last)).contains("watch.ended()"))
        #expect(try ResilienceAuditTests.body(of: "func pauseForRoute()", in: file).contains("watch.ended()"))
        #expect(try ResilienceAuditTests.body(of: "func resumeAfterRoute()", in: file).contains("watchReading()"))
        #expect(try ResilienceAuditTests.body(of: "func stop()", in: try #require(file.components(separatedBy: "final class VoicePlayer").last)).contains("onFinished?()"))
        #expect(file.contains("Task { @MainActor in self.readingEnded() }"))
    }

    /// Swift refuses a property default that makes this main-actor object and awaits on the main actor inside, and Linux never builds these
    /// two files, so the same mistake cost two Compiles (50884777287, 51038705817).
    @Test func neitherVoiceMakesItsWatchInAPropertyDefault() throws {
        for path in ["AmikaPhone/Services/StreamingRelay.swift", "AmikaWatch/Services/AudioManager.swift"] {
            let file = try ResilienceAuditTests.source(path)
            #expect(file.contains("private let watch: VoiceWatch\n"), "\(path)")
            #expect(!file.contains("let watch = VoiceWatch"), "\(path)")
        }
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// Review-62 MUST 1: her voice runs on a queue, so what is asked right after `speak` (Stop on the Watch, AirPods lost,
/// Continue) must hold before the queue has run the sentence. The queue here is held by the test and a fake voice
/// stands for the synthesizer: it behaves as AVSpeechSynthesizer documents (a pause it has nothing to do with is not
/// taken); the real one is not measured here.
@Suite("What was asked of her voice holds before the queue has run it")
struct SpeechLineTests {
    /// The queue, run by the test, and the voice.
    private final class Rig: @unchecked Sendable {
        private(set) var jobs: [@Sendable () -> Void] = []
        /// What the voice was given and has not ended; the first is being said.
        var said: [String] = []
        var paused = false
        /// The voice takes a pause and lands it later (a pause at a word's end).
        var pausesLate = false
        var log: [String] = []
        private var keys: [String: NSObject] = [:]
        private(set) var line: SpeechLine!

        init() { line = SpeechLine { [unowned self] job in jobs.append(job) } }

        func key(_ text: String) -> ObjectIdentifier {
            if keys[text] == nil { keys[text] = NSObject() }
            return ObjectIdentifier(keys[text]!)
        }

        func runQueue() { while !jobs.isEmpty { jobs.removeFirst()() } }

        func speak(_ text: String) {
            line.speak(key(text), start: { [self] in said.append(text); log.append("say \(text)") },
                       dropped: { [self] in log.append("dropped \(text)") })
        }
        func stop() { line.stop { [self] in said = []; paused = false; log.append("stop") } }
        func pause() { line.pause { [self] in take() } }
        func resume() { line.resume { [self] in go() } }
        private func take() -> Bool {
            guard !said.isEmpty, !paused else { return false }
            log.append("pause")
            if !pausesLate { paused = true; line.paused(again: { [self] in go() }) }
            return true
        }
        private func go() -> Bool {
            if paused { paused = false; log.append("continue"); line.continued() }
            return !said.isEmpty
        }
        func landPause() { paused = true; line.paused(again: { [self] in go() }) }
        func began(_ text: String) { line.began(key(text), pause: { [self] in take() }) }
        func finish(_ text: String) { said.removeAll { $0 == text }; line.ended(key(text)) }
    }

    @Test func stopBeforeTheQueueRanTheSentenceDropsIt() {
        let rig = Rig()
        rig.speak("one")
        rig.speak("two")
        #expect(rig.line.isSpeaking, "asked, not said yet: a Stop must see it")
        rig.stop()
        #expect(!rig.line.isSpeaking)
        rig.runQueue()
        #expect(!rig.log.contains { $0.hasPrefix("say") })
        #expect(rig.log.sorted() == ["dropped one", "dropped two", "stop"], "each owner is told once")
    }

    @Test func aSentenceAskedAfterTheStopIsSaid() {
        let rig = Rig()
        rig.speak("old")
        rig.stop()
        rig.speak("new")
        rig.runQueue()
        #expect(rig.said == ["new"] && rig.line.isSpeaking && !rig.line.isPaused)
    }

    @Test func pauseBeforeTheQueueRanTheSentenceKeepsItUnsaidUntilTheResume() {
        let rig = Rig()
        rig.speak("one")
        rig.pause()
        #expect(rig.line.isPaused && rig.line.isSpeaking)
        rig.runQueue()
        #expect(rig.said.isEmpty, "paused before its turn: not a word")
        #expect(rig.line.isPaused)
        rig.resume()
        #expect(!rig.line.isPaused)
        rig.runQueue()
        #expect(rig.said == ["one"] && !rig.paused)
        rig.finish("one")
        #expect(!rig.line.isSpeaking)
    }

    @Test func pauseAndResumeBeforeTheQueueRanTheSentenceLeaveItSpeaking() {
        let rig = Rig()
        rig.speak("one")
        rig.pause()
        rig.resume()
        rig.runQueue()
        #expect(rig.said == ["one"] && !rig.paused && !rig.line.isPaused)
        #expect(rig.log == ["say one"])
        rig.pause()
        rig.resume()
        rig.pause()
        rig.runQueue()
        #expect(rig.paused && rig.line.isPaused, "the last thing asked holds")
    }

    @Test func stopWhileAPausedSentenceWaitsDropsItAndTheNextOneIsNotPaused() {
        let rig = Rig()
        rig.speak("one")
        rig.pause()
        rig.runQueue()
        rig.stop()
        rig.speak("two")
        rig.runQueue()
        #expect(rig.log == ["stop", "dropped one", "say two"])
        #expect(!rig.line.isPaused)
    }

    // A pause at a word's end can land after the resume: she must not stay paused.
    @Test func aPauseThatLandsAfterTheResumeIsUndone() {
        let rig = Rig()
        rig.speak("one")
        rig.runQueue()
        rig.pausesLate = true
        rig.pause()
        rig.runQueue()
        rig.resume()
        rig.runQueue()
        rig.landPause()
        rig.runQueue()
        #expect(!rig.paused && !rig.line.isPaused)
    }

    // A pause the system made is not fought: she says she is paused, and goes on when asked.
    @Test func aPauseOfTheSystemsIsKeptUntilTheResume() {
        let rig = Rig()
        rig.speak("one")
        rig.runQueue()
        rig.landPause()
        rig.runQueue()
        #expect(rig.paused && rig.line.isPaused)
        rig.resume()
        rig.runQueue()
        #expect(!rig.paused && !rig.line.isPaused)
    }

    // The voice did not take the pause (it had the sentence but had not begun): paused as it begins.
    @Test func aPauseTheVoiceDidNotTakeIsAskedAgainAsTheSentenceBegins() {
        let rig = Rig()
        rig.speak("one")
        rig.runQueue()
        rig.said = []  // not begun: the voice has nothing to pause
        rig.pause()
        rig.runQueue()
        #expect(!rig.paused)
        rig.said = ["one"]
        rig.began("one")
        rig.runQueue()
        #expect(rig.paused)
    }

    // The voice lost the sentence while paused (an interruption): its owner is told, and what waits is said.
    @Test func aSentenceTheVoiceLostIsDroppedAtTheResumeAndTheNextOneSaid() {
        let rig = Rig()
        rig.speak("one")
        rig.runQueue()
        rig.pause()
        rig.speak("two")
        rig.runQueue()
        rig.said = []
        rig.resume()
        rig.runQueue()
        #expect(rig.log == ["say one", "pause", "continue", "dropped one", "say two"])
        rig.finish("two")
        #expect(!rig.line.isSpeaking)
    }

    @Test func withNothingAskedAPauseAndAResumeDoNothing() {
        let rig = Rig()
        rig.pause()
        rig.resume()
        rig.runQueue()
        #expect(!rig.line.isPaused && rig.log.isEmpty)
        rig.speak("one")
        rig.runQueue()
        #expect(rig.said == ["one"], "a pause with nothing to say never holds a later sentence")
    }
}

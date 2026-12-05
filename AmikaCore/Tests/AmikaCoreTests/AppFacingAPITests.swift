// Lead review r2 B1: the apps build these AmikaCore values. This file imports AmikaCore WITHOUT @testable (import
// access is per file), so a memberwise init that is internal to AmikaCore fails to compile here, as it does in the app.
import Foundation
import Testing
import AmikaCore

@Suite("Values the apps build use public initializers")
struct AppFacingAPITests {
    @Test func voiceCaptureValues() {
        let reading = VoiceActivity.Reading(level: 0.5, speechEnded: true)
        #expect(reading.level == 0.5 && reading.speechEnded)
        var activity = VoiceActivity(startedAt: 0)
        let first = activity.feed(peak: 0, at: 0.1)
        #expect(first.level == 0)
        var end = PhoneSpeechEnd()
        let announced = end.add(index: 0, data: Data())
        #expect(!announced)
        #expect(MicStop.tail == 0.3)
    }

    @Test func interactionValues() {
        var touch = HoldTouch()
        #expect(touch.moved(dx: 0, dy: 0, at: 0) == nil)
        #expect(touch.tick(at: HoldTouch.pressDelay) == .pressDown)
        #expect(TalkMachine().state == .idle)
    }

    @Test func pocketTurnRecordValues() {
        // PhonePocket.finishTurn rebuilds the turn's start (CI run 47510274805 failed on its internal init).
        let plan = PocketPolicy.plan(PocketConditions(app: .foreground, backends: [.foundationLite]))
        let start = PocketTurnStart(plan: plan, ready: nil)
        #expect(start.engine(answeredHere: true) == .foundationLite)
        #expect(start.engine(answeredHere: false) == PocketEngine.none)
    }
}

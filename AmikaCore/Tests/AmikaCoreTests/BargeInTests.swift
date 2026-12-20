import Foundation
import Testing
@testable import AmikaCore

/// Barge-in by voice (docs/briefs/voice-turns.md item 2): every edge of BargeIn, on a made-up clock of 0.05 s mic
/// readings. Nothing reads the real time.
@Suite("Barge-in: confirm after 1.0 s, recover within 0.4 s, 0.3 s guard, empty transcript resets")
struct BargeInTests {
    /// Mic readings every 0.05 s from `from` (exclusive) for `seconds`, all `voiced`; every action with its time.
    static func mic(_ b: inout BargeIn, voiced: Bool, from: Double, seconds: Double) -> [(Double, BargeIn.Action)] {
        var out: [(Double, BargeIn.Action)] = []
        let n = Int((seconds / 0.05).rounded())
        for i in 1...max(1, n) {
            let t = from + Double(i) * 0.05
            for a in b.mic(voiced: voiced, at: t) { out.append((t, a)) }
        }
        return out
    }

    static func speaking(at t: Double = 0) -> BargeIn {
        var b = BargeIn()
        b.herVoiceStarted(at: t)
        return b
    }

    @Test func idleVoiceIsTheirsAndDoesNothingHere() {
        var b = BargeIn()
        do { let got = Self.mic(&b, voiced: true, from: 0, seconds: 3); #expect(got.isEmpty) }
        #expect(b.state == .idle && b.voiceCounts(at: 3))
    }

    @Test func aSecondOfContinuousSpeechPausesHer() {
        var b = Self.speaking()
        let got = Self.mic(&b, voiced: true, from: 1, seconds: 1.05)
        #expect(got.count == 1)
        #expect(got[0].1 == .pauseHer)
        #expect(abs(got[0].0 - 2.05) < 1e-9)  // onset at 1.05, confirmed 1.0 s later
        #expect(b.state == .herPaused(since: 1.05, at: 2.05))
    }

    @Test func justUnderASecondIsNotABargeIn() {
        var b = Self.speaking()
        do { let got = Self.mic(&b, voiced: true, from: 1, seconds: 0.95); #expect(got.isEmpty) }  // 1.05 ... 1.95: 0.9 s
        do { let got = Self.mic(&b, voiced: false, from: 1.95, seconds: 0.05); #expect(got.isEmpty) }
        #expect(b.state == .herTurn)
    }

    @Test func aGapRestartsTheSecond() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 0.8)
        _ = Self.mic(&b, voiced: false, from: 1.8, seconds: 0.05)
        let got = Self.mic(&b, voiced: true, from: 1.85, seconds: 0.95)  // 1.9 ... 2.8: under a second again
        #expect(got.isEmpty)
        let more = Self.mic(&b, voiced: true, from: 2.8, seconds: 0.1)
        #expect(more.map(\.1) == [.pauseHer])
        #expect(abs(more[0].0 - 2.9) < 1e-9)
    }

    @Test func theyStopWithinFourTenthsSoSheResumes() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 1.05)  // paused at 2.05
        _ = Self.mic(&b, voiced: true, from: 2.05, seconds: 0.2)
        let got = Self.mic(&b, voiced: false, from: 2.25, seconds: 0.05)  // 2.30: 0.25 s after the confirmation
        #expect(got.map(\.1) == [.resumeHer])
        #expect(b.state == .herTurn)
        #expect(!b.voiceCounts(at: 2.3))
    }

    @Test func theyStopJustBeforeTheFourTenthsEnd() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 1.05)  // paused at 2.05
        _ = Self.mic(&b, voiced: true, from: 2.05, seconds: 0.3)  // to 2.35
        do { let got = Self.mic(&b, voiced: false, from: 2.35, seconds: 0.05); #expect(got.map(\.1) == [.resumeHer]) }  // 2.40: 0.35 s
    }

    @Test func theyGoOnPastFourTenthsSoHerReplyStopsAndTheirTurnKeepsItsFirstSecond() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 1.05)
        let got = Self.mic(&b, voiced: true, from: 2.05, seconds: 0.5)
        #expect(got.count == 1)
        #expect(got[0].1 == .interrupt(from: 1.05))
        #expect(abs(got[0].0 - 2.45) < 1e-9)  // 0.4 s after the confirmation
        #expect(b.state == .theirTurn(since: 1.05))
        #expect(b.voiceCounts(at: 2.5))
        do { let got = Self.mic(&b, voiced: true, from: 2.55, seconds: 2); #expect(got.isEmpty) }  // their turn: nothing more here
    }

    @Test func silenceExactlyAtFourTenthsCommits() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 1.05)  // paused at 2.05
        _ = Self.mic(&b, voiced: true, from: 2.05, seconds: 0.35)  // to 2.40
        do { let got = Self.mic(&b, voiced: false, from: 2.4, seconds: 0.05); #expect(got.map(\.1) == [.interrupt(from: 1.05)]) }  // 2.45
    }

    @Test func anEmptyTranscriptResetsToIdleWithNothingSaid() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 1.5)
        #expect(b.state == .theirTurn(since: 1.05))
        do { let got = b.transcript("  \n"); #expect(!got) }
        #expect(b.state == .idle)
    }

    @Test func wordsMakeATurnAndEndTheBargeIn() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 1.5)
        do { let got = b.transcript("wait, what time is it?"); #expect(got) }
        #expect(b.state == .idle)
    }

    @Test func aTranscriptOutsideTheirTurnDoesNothing() {
        var b = Self.speaking()
        do { let got = b.transcript("hello"); #expect(!got) }
        #expect(b.state == .herTurn)
    }

    @Test func voiceInTheGuardAfterHerIsHerEcho() {
        var b = Self.speaking()
        b.herVoiceStopped(at: 5)
        #expect(b.state == .guarded(at: 5))
        #expect(!b.voiceCounts(at: 5.25))
        do { let got = Self.mic(&b, voiced: true, from: 5, seconds: 0.25); #expect(got.isEmpty) }
        #expect(b.state == .guarded(at: 5))
        #expect(b.voiceCounts(at: 5.3))
        _ = b.mic(voiced: true, at: 5.3)
        #expect(b.state == .idle)
    }

    @Test func sheEndsWhileTheyAreStartingToTalk() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 0.5)
        b.herVoiceStopped(at: 1.55)
        #expect(b.state == .guarded(at: 1.55))
        do { let got = Self.mic(&b, voiced: true, from: 1.55, seconds: 2); #expect(got.isEmpty) }  // never a barge-in once she is done
        #expect(b.state == .idle)
    }

    @Test func herVoiceStoppingWhilePausedLeavesTheDecisionToThem() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 1.05)
        b.herVoiceStopped(at: 2.1)  // the app paused her player: not her reply's end
        #expect(b.state == .herPaused(since: 1.05, at: 2.05))
    }

    @Test func aNewReplyWhileTheyTalkDoesNotForgetThem() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 1.5)
        b.herVoiceStarted(at: 2.6)
        #expect(b.state == .theirTurn(since: 1.05))
    }

    @Test func resetForgetsEverything() {
        var b = Self.speaking()
        _ = Self.mic(&b, voiced: true, from: 1, seconds: 1.05)
        b.reset()
        #expect(b.state == .idle)
        do { let got = Self.mic(&b, voiced: true, from: 3, seconds: 2); #expect(got.isEmpty) }
    }

    @Test func herVoiceAgainAfterTheGuardIsHerTurn() {
        var b = Self.speaking()
        b.herVoiceStopped(at: 1)
        b.herVoiceStarted(at: 1.1)
        #expect(b.state == .herTurn)
    }

    @Test func theRulesAreTheBriefs() {
        #expect(BargeIn.confirmAfter == 1.0 && BargeIn.recoverWithin == 0.4 && BargeIn.guardAfterHer == 0.3)
    }
}

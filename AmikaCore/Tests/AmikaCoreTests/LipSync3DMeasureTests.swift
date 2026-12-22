import Foundation
import Testing
@testable import AmikaCore

// Her 3D mouth on the same recorded speech the art pack's mouth is judged on (LipSyncMeasureTests; take sheet live-3d
// take 2). The recording's own phoneme timings become a Kokoro plan at start 0; SpeechLayer.mouth is sampled at
// 30 fps on fixed times, and a frame is open when any mouth weight is above `openAbove`.
@Suite("3D lip-sync on recorded speech")
struct LipSync3DMeasureTests {
    static let openAbove = 0.1

    /// The recording's timings as Kokoro tokens and 25 ms frames: the gaps between them (and before the first) are
    /// spaces, which close the mouth.
    static func plan(_ rec: LipSyncRecording) -> SpeechPlan {
        var tokens: [String] = [], frames: [Int] = []
        var t = 0.0
        for token in rec.tokens {
            if token.s - t > 1e-6 { tokens.append(" "); frames.append(Int(((token.s - t) / 0.025).rounded())) }
            tokens.append(token.p)
            frames.append(Int(((token.e - token.s) / 0.025).rounded()))
            t = token.e
        }
        return SpeechPlanner.kokoro(text: "", tokens: tokens, durations: frames, audioSeconds: nil, start: 0)
    }

    @Test func theMouthHoldsTheDrawnBarsOnRecordedSpeech() throws {
        let rec = try LipSyncRecording.load()
        var audio = MouthTrack()
        audio.append(samples: rec.samples)
        audio.finish()
        let plan = Self.plan(rec)
        #expect(abs(plan.end - rec.tokens.last!.e) < 1e-9)
        var layer = SpeechLayer(seed: 1)
        layer.set(plan, now: -1)
        var most = 0.0
        let score = rec.score(levels: audio) { t in
            let w = layer.mouth(at: t)
            most = max(most, w.max()!)
            return w.max()! > Self.openAbove
        }
        print("LIPSYNC 3D on the recording: \(score), largest weight \(String(format: "%.2f", most))")
        #expect(score.openInSilence <= 0.06)
        #expect(score.closedOnLips >= 0.85)
        #expect(score.closedInVowel <= 0.045)
        #expect(most <= 0.8)
    }
}

@Suite("3D mouth from audio alone")
struct AudioMouthTests {
    func index(_ e: MotionExpression) -> Int { MotionExpression.mouth.firstIndex(of: e)! }

    @Test func airisOwnExampleGivesItsNumbers() {
        // AIRI's documented example: volume 1, {A 0.8, I 0.2}, dt 1 s → A 0.49, I ≈ 0.078.
        var mouth = MotionAudioMouth()
        let w = mouth.step(volume: 1, vowels: [.aa: 0.8, .ih: 0.2], dt: 1)
        #expect(abs(w[index(.aa)] - 0.49) < 1e-6)
        #expect(abs(w[index(.ih)] - 0.078) < 0.001)
        #expect(w.max()! <= 0.49 + 1e-9)
    }

    @Test func quietHoldsThenFallsAtThirtyASecondToZero() {
        var mouth = MotionAudioMouth()
        let open = mouth.step(volume: 1, vowels: [.oh: 1], dt: 1)[index(.oh)]
        #expect(abs(open - 0.49) < 1e-6)
        let dt = 1.0 / 30
        var frames: [Double] = []
        for _ in 0..<30 { frames.append(mouth.step(volume: 0, vowels: [:], dt: dt)[index(.oh)]) }
        // Held for 160 ms (the first four frames are under it; the fifth reaches it and lets go).
        for f in frames.prefix(4) { #expect(abs(f - open) < 1e-9) }
        // Then it falls at 30/s: each frame keeps exp(-1) of the last.
        #expect(abs(frames[5] / frames[4] - exp(-30 * dt)) < 1e-6)
        for (a, b) in zip(frames, frames.dropFirst()) { #expect(b <= a + 1e-12) }
        // And it is 0 a little after: the floor (0.01) cuts it.
        #expect(frames.last! == 0)
    }

    @Test func aQuietFrameAmidSpeechDoesNotClose() {
        var mouth = MotionAudioMouth()
        _ = mouth.step(volume: 1, vowels: [.aa: 1], dt: 1)
        let w = mouth.step(volume: 0.01, vowels: [.aa: 1], dt: 1.0 / 30)
        #expect(abs(w[index(.aa)] - 0.49) < 1e-9)
    }
}

@Suite("System voice sounds by relative length")
struct SystemVoiceLengthTests {
    @Test func eachSoundTakesItsShareAndTheWordKeepsItsLength() {
        let plan = SpeechPlanner.systemVoice(text: "skin", start: 0)
        let letter = 1 / SpeechPlanner.systemLettersPerSecond
        #expect(abs(plan.end - 4 * letter) < 1e-9)
        // s 1.23, k 1.21, i .92, n .88 of 4.24: i opens for .92/4.24 of the word.
        let i = plan.visemes.first { $0.shape == .ih && $0.weight > 0.3 }!
        #expect(abs((i.end - i.start) - 4 * letter * 0.92 / 4.24) < 1e-9)
    }
}

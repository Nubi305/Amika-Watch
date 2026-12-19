import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/live-3d.md step 4: Kokoro's tokens and durations become the visemes aa ih ou ee oh, the mouth leading
// the audio by 100-300 ms; without Kokoro the system voice's plan is estimated from the spelling. The token streams
// here are made up in Kokoro's format (misaki symbols, 25 ms frames), not recorded from it.

private let seeds: [UInt64] = [1, 7, 42, 1234, 98765]

/// "Hello world." as Kokoro tokenizes it: padding, phonemes with stress marks, a space, punctuation, padding.
private let helloTokens = ["", "h", "ə", "l", "ˈ", "O", " ", "w", "ˈ", "ɜ", "ɹ", "l", "d", ".", ""]
private let helloFrames = [2, 3, 3, 3, 0, 8, 2, 3, 0, 7, 3, 3, 3, 6, 2]

/// The five mouth weights from a director given `plan` at `planAt`, sampled at 1 kHz until `seconds`.
private func mouth(_ plan: SpeechPlan, seed: UInt64, planAt: TimeInterval, seconds: Double) -> [(TimeInterval, [Double])] {
    var director = MotionDirector(seed: seed, start: 0)
    var out: [(TimeInterval, [Double])] = []
    var planned = false
    for i in 0...Int(seconds * 1000) {
        let t = Double(i) / 1000
        if !planned, t >= planAt { director.speak(plan, now: t); planned = true }
        let frame = director.frame(at: t, input: MotionInput(state: .talking))
        out.append((t, MotionExpression.mouth.map { frame[$0] }))
    }
    return out
}

@Suite("Lip sync: Kokoro tokens and the system voice to VRM mouth shapes")
struct MotionLipSyncTests {
    @Test func eachPhonemeHasItsMouthShape() {
        #expect(SpeechPlanner.shape(of: "ɑ")?.shape == .aa)
        #expect(SpeechPlanner.shape(of: "I")?.shape == .aa)  // misaki's aɪ
        #expect(SpeechPlanner.shape(of: "ɪ")?.shape == .ih)
        #expect(SpeechPlanner.shape(of: "u")?.shape == .ou)
        #expect(SpeechPlanner.shape(of: "w")?.shape == .ou)
        #expect(SpeechPlanner.shape(of: "ɛ")?.shape == .ee)
        #expect(SpeechPlanner.shape(of: "A")?.shape == .ee)  // misaki's eɪ
        #expect(SpeechPlanner.shape(of: "O")?.shape == .oh)  // misaki's oʊ
        #expect(SpeechPlanner.shape(of: "m") == nil)
        #expect(SpeechPlanner.shape(of: "b") == nil)
        #expect(SpeechPlanner.shape(of: " ") == nil)
        #expect(SpeechPlanner.shape(of: ".") == nil)
        #expect(SpeechPlanner.shape(of: "") == nil)
        // Vowels open wider than consonants.
        #expect(SpeechPlanner.shape(of: "ɑ")!.weight > SpeechPlanner.shape(of: "t")!.weight)
    }

    @Test func kokoroTokensBecomeTimedVisemesAndStresses() {
        let plan = SpeechPlanner.kokoro(text: "Hello world.", tokens: helloTokens, durations: helloFrames,
                                        audioSeconds: nil, start: 2)
        let frame = SpeechPlanner.kokoroFrame
        #expect(plan.start == 2)
        #expect(abs(plan.end - (2 + Double(helloFrames.reduce(0, +)) * frame)) < 1e-9)
        // "O" (oʊ) starts after 2 + 3 + 3 + 3 frames, lasts 8 (200 ms, the longest a shape lasts), and overlaps its
        // neighbours by 10 ms each side.
        let oh = plan.visemes.first { $0.shape == .oh }
        #expect(oh != nil)
        #expect(abs(oh!.start - (2 + 11 * frame - SpeechPlanner.overlap)) < 1e-9)
        #expect(abs(oh!.end - (2 + 19 * frame + SpeechPlanner.overlap)) < 1e-9)
        // Every span lies inside the audio; none starts on padding or punctuation.
        for v in plan.visemes { #expect(v.start >= plan.start && v.end <= plan.end && v.end > v.start) }
        // The stress marks fall on the vowels after them: O and ɜ.
        #expect(plan.stresses.count == 2)
        #expect(abs(plan.stresses[0] - (2 + 11 * frame)) < 1e-9)
        #expect(abs(plan.stresses[1] - (2 + 24 * frame)) < 1e-9)
        // Shapes in the order spoken: ə (ee, the half-open schwa) l (aa, narrow) O (oh) w (ou) ɜ (aa) ɹ (ih) l (aa) d (ih); h has no
        // shape of its own (it holds the one before it, and here there is none), and "." holds d's.
        #expect(plan.visemes.map(\.shape) == [.ee, .aa, .oh, .ou, .aa, .ih, .aa, .ih])
        let d = plan.visemes.last!
        // d (3 frames) and the held "." (6) would last 225 ms: cut at 200, then the overlap.
        #expect(abs(d.start - (2 + 37 * frame - SpeechPlanner.overlap)) < 1e-9)
        #expect(abs(d.end - (2 + 37 * frame + SpeechPlanner.longestShape + SpeechPlanner.overlap)) < 1e-9)
    }

    @Test func theTimelineStretchesToTheRealAudio() {
        let predicted = Double(helloFrames.reduce(0, +)) * SpeechPlanner.kokoroFrame
        let plan = SpeechPlanner.kokoro(text: "Hello world.", tokens: helloTokens, durations: helloFrames,
                                        audioSeconds: predicted * 1.2, start: 0)
        #expect(abs(plan.end - predicted * 1.2) < 1e-9)
        let oh = plan.visemes.first { $0.shape == .oh }!
        #expect(abs(oh.start - (11 * SpeechPlanner.kokoroFrame * 1.2 - SpeechPlanner.overlap)) < 1e-9)
    }

    @Test func aGreetingCarriesItsGestureOnItsWord() {
        let plan = SpeechPlanner.kokoro(text: "Hello world.", tokens: helloTokens, durations: helloFrames,
                                        audioSeconds: nil, start: 0)
        #expect(plan.gestures.count == 1)
        #expect(plan.gestures.first?.gesture == ReplyIntent.greeting.gesture)
        #expect(plan.gestures.first?.wordTime == 2 * SpeechPlanner.kokoroFrame)  // "h", after the padding
    }

    @Test(arguments: seeds)
    func theMouthLeadsKokorosAudioBy100To300Ms(seed: UInt64) {
        let audio = 6.0
        let plan = SpeechPlanner.kokoro(text: "Hello world.", tokens: helloTokens, durations: helloFrames,
                                        audioSeconds: nil, start: audio)
        let samples = mouth(plan, seed: seed, planAt: 5, seconds: audio + 1.5)
        let firstSound = plan.visemes.first!.start
        // Her first opening starts moving 100-300 ms before her voice (take 2: only the plan's first opening leads).
        let onset = samples.first { $0.1.contains { $0 > 0.02 } }!.0
        let lead = firstSound - onset
        #expect((0.1...0.3).contains(lead), "the mouth started opening \(lead * 1000) ms before the sound")
        // And each later sound peaks on itself: at each span's middle, its shape is the open one.
        for v in plan.visemes.dropFirst() where v.end - v.start >= 0.06 && v.weight >= 0.7 {
            let at = (v.start + v.end) / 2
            let w = samples[Int((at * 1000).rounded())].1
            let k = MotionExpression.mouth.firstIndex(of: v.shape)!
            #expect(w[k] == w.max(), "\(v.shape) at \(at)")
        }
    }

    @Test(arguments: seeds)
    func theLipsCloseForMBeforeTheSound(seed: UInt64) {
        // "mama": m and a alternate, 6 frames each (150 ms).
        let tokens = ["m", "ˈ", "ɑ", "m", "ɑ"], frames = [6, 0, 6, 6, 6]
        let plan = SpeechPlanner.kokoro(text: "mama", tokens: tokens, durations: frames, audioSeconds: nil, start: 6)
        let samples = mouth(plan, seed: seed, planAt: 5, seconds: 7)
        // The second m sounds 6.30-6.45: the lips are shut at its middle (take 2: each sound on its own envelope).
        let at = 6.375
        let open = samples[Int((at * 1000).rounded())].1.max()!
        #expect(open < 0.35, "open \(open) on m")
    }

    @Test func theSystemVoiceFallbackIsEstimatedFromTheSpelling() {
        let plan = SpeechPlanner.systemVoice(text: "Hi there, friend.", start: 1)
        let letter = 1 / SpeechPlanner.systemLettersPerSecond
        // 2 + 5 + 6 letters and the comma's pause; the full stop is silence after her voice.
        #expect(abs(plan.end - (1 + 13 * letter + SpeechPlanner.commaPause)) < 1e-9)
        // No mouth shape during the comma's pause.
        let pause = (1 + 7 * letter)...(1 + 7 * letter + SpeechPlanner.commaPause)
        for v in plan.visemes { #expect(!(v.start >= pause.lowerBound && v.end <= pause.upperBound) || v.end - v.start < 1e-9) }
        #expect(!plan.visemes.contains { $0.start > pause.lowerBound + 1e-9 && $0.start < pause.upperBound - 1e-9 })
        // One stress a word, on its first vowel letter: i, e, i.
        #expect(plan.stresses.count == 3)
        // i comes after h's share of "Hi" (h 1, i 0.92: relative lengths, take 2).
        #expect(abs(plan.stresses[0] - (1 + 2 * letter / 1.92)) < 1e-9)
        // "Hi" greets: a gesture on the first word.
        #expect(plan.gestures.first?.wordTime == 1)
        // Every shape is one of the five.
        #expect(plan.visemes.allSatisfy { MotionExpression.mouth.contains($0.shape) })
    }

    @Test(arguments: seeds)
    func theMouthLeadsTheSystemVoiceBy100To300Ms(seed: UInt64) {
        let plan = SpeechPlanner.systemVoice(text: "Okay, see you soon.", start: 6)
        let samples = mouth(plan, seed: seed, planAt: 5, seconds: 8)
        let onset = samples.first { $0.1.contains { $0 > 0.1 } }!.0
        let lead = plan.visemes.first!.start - onset
        #expect((0.1...0.3).contains(lead), "the mouth opened \(lead * 1000) ms before the sound")
    }

    @Test func emptyInputMakesAnEmptyPlan() {
        let a = SpeechPlanner.kokoro(text: "", tokens: [], durations: [], audioSeconds: nil, start: 3)
        #expect(a.visemes.isEmpty && a.start == 3 && a.end == 3)
        let b = SpeechPlanner.systemVoice(text: "  ", start: 3)
        #expect(b.visemes.isEmpty && b.end == 3)
        // Mismatched lengths: tokens past the durations are ignored, durations past the tokens are silence.
        let c = SpeechPlanner.kokoro(text: "a", tokens: ["ɑ", "ɑ"], durations: [4], audioSeconds: nil, start: 0)
        #expect(c.visemes.count == 1)
        let d = SpeechPlanner.kokoro(text: "a", tokens: ["ɑ"], durations: [4, 4], audioSeconds: nil, start: 0)
        #expect(d.visemes.count == 1 && abs(d.end - 0.2) < 1e-9)
    }

    @Test func aPlanStretchesToAudioOfKnownLength() {
        let plan = SpeechPlanner.systemVoice(text: "Hi there, friend.", start: 2)
        let long = plan.stretched(to: (plan.end - plan.start) * 2)
        #expect(long.start == 2)
        #expect(abs(long.end - (2 + (plan.end - plan.start) * 2)) < 1e-9)
        #expect(long.visemes.count == plan.visemes.count)
        for (a, b) in zip(plan.visemes, long.visemes) {
            #expect(abs((b.start - 2) - 2 * (a.start - 2)) < 1e-9 && b.shape == a.shape)
        }
        #expect(abs((long.stresses[1] - 2) - 2 * (plan.stresses[1] - 2)) < 1e-9)
        #expect(plan.stretched(to: 0) == plan)
    }

    /// Round 4, item 2: no frame sets a single mouth weight above 0.8; aa and oh stay near 0.7 and come with a lip
    /// shape mixed in; the mouth never jumps from closed to its widest between two 30 fps frames.
    @Test(arguments: seeds)
    func noMouthWeightGoesAbove08AndTheJawNeverJumpsWideOpen(seed: UInt64) {
        let plans = [
            SpeechPlanner.kokoro(text: "Hello world.", tokens: helloTokens, durations: helloFrames, audioSeconds: nil, start: 6),
            SpeechPlanner.systemVoice(text: "Hi! I'm right here, and I'm listening to you. Tell me about your day.", start: 6),
            SpeechPlanner.systemVoice(text: "Oh wow, aah, ooh, a long open vowel: aaaaaaa.", start: 6),
        ]
        for plan in plans {
            let samples = mouth(plan, seed: seed, planAt: 5, seconds: plan.end + 1)
            var widest = 0.0
            for (t, w) in samples {
                #expect(w.allSatisfy { $0 <= 0.8 }, "a mouth weight above 0.8 at \(t): \(w)")
                widest = max(widest, w.max()!)
                let aa = MotionExpression.mouth.firstIndex(of: .aa)!, ih = MotionExpression.mouth.firstIndex(of: .ih)!
                if w[aa] > 0.3 { #expect(w[ih] > 0, "aa at \(t) with no ih mixed in") }
            }
            #expect(widest > 0.5, "the mouth barely opened (\(widest))")
            // 30 fps: the largest weight never climbs more than 0.6 between two frames 33 ms apart.
            for k in stride(from: 33, to: samples.count, by: 33) {
                #expect(samples[k].1.max()! - samples[k - 33].1.max()! <= 0.6, "the mouth jumped open at \(samples[k].0)")
            }
        }
        #expect(MotionMouth.blend([1, 1, 1, 1, 1]).allSatisfy { $0 <= MotionMouth.cap })
        #expect(MotionMouth.blend([1, 0, 0, 0, 0])[0] <= 0.7)
        #expect(MotionMouth.blend([0, 0, 0, 0, 1])[4] <= 0.7)
    }
}

/// Take sheet live-3d take 1 (HeadTTS's span rules, MIT; ideas only): stress marks take no time of their own and start
/// the sound after them, ː lengthens the sound before, and modifier letters (ˈ ˌ ː ᵊ) never make a mouth of their own.
/// The take's expected numbers assumed the old weights (aa 1.0) and no overlap; with round 4's peaks (vowels 0.6/0.9 of
/// Blair's weight), the 10 ms overlap and the 200 ms cap they are the ones below.
@Suite("Lip sync: Kokoro's marks and gaps (take 1)")
struct KokoroMarksTests {
    @Test func modifierLettersAreLettersToSwiftSoTheyAreNamedOutright() {
        // The cause the take pinned: Character.isLetter passes the marks, so without their own case they became ih 0.3.
        #expect(("ˌ" as Character).isLetter)
        #expect(("ː" as Character).isLetter)
        #expect(Viseme.of("ˌ") == .rest && Viseme.of("ː") == .rest && Viseme.of("ᵊ") == .rest && Viseme.of("ˈ") == .rest)
        #expect(Viseme.of("ᵻ") == .i && Viseme.of("j") == .i)
        // The schwa is a half-open E (HeadTTS), not AI's wide aa.
        #expect(Viseme.of("ə") == .e)
    }

    @Test func stressAndLengthMarksJoinTheirSounds() {
        let plan = SpeechPlanner.kokoro(text: "ma", tokens: ["", "m", "ˈ", "ɑ", "ˌ", "i", "ː", ".", ""],
                                        durations: [0, 2, 2, 4, 2, 4, 2, 4, 0], audioSeconds: nil, start: 0)
        let aa = SpeechPlanner.shape(of: "ɑ")!.weight, ih = SpeechPlanner.shape(of: "i")!.weight
        #expect(plan.visemes.count == 2)
        // ɑ from its stress mark (0.05) to 0.20; i from its ˌ (0.20) through its ː and the full stop's hold, capped at
        // 200 ms (0.40); then 10 ms each side.
        let expected = [(MotionExpression.aa, aa, 0.04, 0.21), (.ih, ih, 0.19, 0.41)]
        for (v, e) in zip(plan.visemes, expected) {
            #expect(v.shape == e.0 && abs(v.weight - e.1) < 1e-9 && abs(v.start - e.2) < 1e-9 && abs(v.end - e.3) < 1e-9,
                    "\(v)")
        }
        #expect(plan.stresses.count == 1 && abs(plan.stresses[0] - 0.05) < 1e-9)
        // No ih 0.3 (Blair's etc) span from a mark.
        let etc = 0.3 * SpeechPlanner.otherPeak / SpeechPlanner.lipPeak
        #expect(!plan.visemes.contains { abs($0.weight - etc) < 1e-9 })
    }

    @Test func theRecordedReplyMakesNoMouthFromAMark() throws {
        let rec = try LipSyncRecording.load()
        let tokens = rec.tokens.map(\.p)
        let frames = rec.tokens.map { Int((($0.e - $0.s) / SpeechPlanner.kokoroFrame).rounded()) }
        let plan = SpeechPlanner.kokoro(text: "", tokens: tokens, durations: frames, audioSeconds: nil, start: 0)
        let etc = 0.3 * SpeechPlanner.otherPeak / SpeechPlanner.lipPeak
        // Rebuild each token's time as kokoro() does, and look for a span that starts inside a mark's own time.
        var t = 0.0, marks: [(Double, Double)] = []
        for (p, f) in zip(tokens, frames) {
            let len = Double(f) * SpeechPlanner.kokoroFrame
            if ["ˌ", "ː", "ᵊ"].contains(p) { marks.append((t, t + len)) }
            t += len
        }
        #expect(!marks.isEmpty)
        let fromMarks = plan.visemes.filter { v in
            abs(v.weight - etc) < 1e-9 && marks.contains { v.start + SpeechPlanner.overlap >= $0.0 - 1e-9 && v.start + SpeechPlanner.overlap < $0.1 - 1e-9 }
        }
        #expect(fromMarks.isEmpty, "\(fromMarks)")
    }
}

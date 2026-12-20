import Foundation
import Testing
@testable import AmikaCore

// uLipSync port (REUSE.md §1 item 4): the MFCC plan against plain reference code, the profile maths, the shipped
// default profile against its recipe, and the phoneme-timing path.

@Suite("uLipSync port")
struct ULipSyncTests {
    static func at12k(_ x: [Double]) -> [Double] {
        stride(from: 0, to: x.count - 1, by: 2).map { (i: Int) -> Double in (x[i] + x[i + 1]) / 2 }
    }

    @Test func fftMatchesAPlainDFT() {
        var noise = AliveRandom(seed: 7)
        let x = (0..<ULipSync.frameSamples).map { _ in noise.unit() - 0.5 }
        let frame = Self.at12k(VowelSynth.vowel(.e, f0: 210, seconds: 0.2))
        for input in [x, Array(frame[300..<812])] {
            let plan = ULipSync.defaultPlan.mfcc(input)
            let reference = ULipSync.mfccReference(input, sampleRate: ULipSync.sampleRate)
            #expect(plan.count == ULipSync.mfccCount)
            for k in 0..<plan.count { #expect(abs(plan[k] - reference[k]) < 1e-6, "c\(k + 1): \(plan[k]) vs \(reference[k])") }
        }
        // Another size takes the general path and agrees too (non power of two: zero-padded).
        let odd = Array(frame[0..<400])
        let general = ULipSync.mfcc(odd)
        let reference = ULipSync.mfccReference(odd, sampleRate: ULipSync.sampleRate)
        for k in 0..<general.count { #expect(abs(general[k] - reference[k]) < 1e-6) }
        // A pure tone's spectrum peaks at its bin.
        let tone = (0..<512).map { sin(2 * .pi * 32 * Double($0) / 512) }
        let spectrum = ULipSync.magnitudeReference(tone)
        let peak: Int = spectrum.indices.max { spectrum[$0] < spectrum[$1] } ?? -1
        #expect(peak == 32 || peak == 480)
    }

    @Test func mfccIsIndependentOfVolume() {
        let frame = Array(Self.at12k(VowelSynth.vowel(.a, f0: 200, seconds: 0.2))[400..<912])
        let quiet = ULipSync.mfcc(frame.map { $0 * 0.05 })
        let loud = ULipSync.mfcc(frame)
        for k in 0..<quiet.count { #expect(abs(quiet[k] - loud[k]) < 1e-6) }
        // Silence and short input are safe.
        let silent = ULipSync.mfcc([Double](repeating: 0, count: 512))
        #expect(silent.allSatisfy { $0.isFinite })
        #expect(ULipSync.mfcc([1]) == [Double](repeating: 0, count: 12))
    }

    @Test func profileScoresAndMatches() throws {
        let a = [Double](repeating: 1, count: 12), b = [Double](repeating: -1, count: 12)
        let profile = LipSyncProfile.calibrate(name: "t", frames: [.a: [a, a], .o: [b]])
        #expect(profile.entries.map(\.phoneme) == [.a, .o])
        let scores = profile.scores(a)
        #expect(abs(scores.reduce(0, +) - 1) < 1e-12 && scores[0] > scores[1])
        #expect(profile.match(a) == .a && profile.match(b.map { $0 * 1.1 }) == .o)
        #expect(LipSyncProfile(name: "empty", entries: []).match(a) == nil)
        // Standardization keeps the matches and its sd is never 0.
        let standard = LipSyncProfile.calibrate(name: "t", frames: [.a: [a], .o: [b]], standardize: true)
        #expect(standard.match(a) == .a && standard.standardDeviations!.allSatisfy { $0 > 0 })
        // Round-trips as JSON (a profile from her voice can be shipped as data).
        let data = try JSONEncoder().encode(LipSyncProfile.default)
        let decoded = try JSONDecoder().decode(LipSyncProfile.self, from: data)
        #expect(decoded == LipSyncProfile.default)
        #expect(LipPhoneme.n.mouth == .closed && LipPhoneme.a.mouth == .a)
    }

    /// The private profile asset (Studio writes it) is checked before use; a bad one falls back to the default.
    @Test func profileAssetIsValidatedWhole() throws {
        let good = try JSONEncoder().encode(LipSyncProfile.default)
        #expect(try LipSyncProfile.decode(good) == LipSyncProfile.default)
        let plain = #"{"name":"v","entries":[{"phoneme":"A","mfcc":[1,2,3,4,5,6,7,8,9,10,11,12]},{"phoneme":"N","mfcc":[0,0,0,0,0,0,0,0,0,0,0,0]}]}"#
        let decoded = try LipSyncProfile.decode(Data(plain.utf8))
        #expect(decoded.entries.map(\.phoneme) == [.a, .n] && decoded.means == nil)
        let bad: [(String, LipSyncProfile.Problem)] = [
            ("nope", .notJSON),
            (#"{"name":"v","entries":[]}"#, .invalid("entries")),
            (#"{"name":"v","entries":[{"phoneme":"A","mfcc":[1,2]}]}"#, .invalid("entries.A")),
            (#"{"name":"v","entries":[{"phoneme":"X","mfcc":[1,2,3,4,5,6,7,8,9,10,11,12]}]}"#, .notJSON),
            (#"{"name":"v","entries":[{"phoneme":"A","mfcc":[1,2,3,4,5,6,7,8,9,10,11,12]}],"means":[0,0,0,0,0,0,0,0,0,0,0,0]}"#, .invalid("standardization")),
            (#"{"name":"v","entries":[{"phoneme":"A","mfcc":[1,2,3,4,5,6,7,8,9,10,11,12]}],"means":[0,0,0,0,0,0,0,0,0,0,0,0],"standardDeviations":[1,1,1,1,1,1,1,1,1,1,1,0]}"#, .invalid("standardization")),
        ]
        for (json, problem) in bad {
            #expect(throws: problem) { try LipSyncProfile.decode(Data(json.utf8)) }
        }
        #expect(LipSyncProfile.assetName == "amika_lipsync_profile")
    }

    /// The shipped default is reproducible: recomputed from its recipe it matches the literal in ULipSync.swift.
    @Test func defaultProfileIsTheSyntheticCalibration() {
        var frames: [LipPhoneme: [[Double]]] = [:]
        for (phoneme, vowel) in [(LipPhoneme.a, AliveMouth.a), (.i, .i), (.u, .u), (.e, .e), (.o, .o)] {
            for f0 in stride(from: 150.0, through: 290, by: 20) {
                for scale in [0.95, 1.0, 1.05] {
                    let y = Self.at12k(VowelSynth.vowel(vowel, f0: f0, seconds: 0.5, formantScale: scale))
                    for start in stride(from: 600, to: y.count - 512, by: 400) {
                        frames[phoneme, default: []].append(ULipSync.mfcc(Array(y[start..<(start + 512)])))
                    }
                }
            }
        }
        let recomputed = LipSyncProfile.calibrate(name: "synthetic-vowels-1", frames: frames, standardize: true)
        let shipped = LipSyncProfile.default
        #expect(recomputed.entries.map(\.phoneme) == shipped.entries.map(\.phoneme))
        for (r, s) in zip(recomputed.entries, shipped.entries) {
            for k in 0..<12 { #expect(abs(r.mfcc[k] - s.mfcc[k]) < 1e-3, "\(s.phoneme) c\(k + 1)") }
        }
        for k in 0..<12 {
            #expect(abs(recomputed.means![k] - shipped.means![k]) < 1e-3)
            #expect(abs(recomputed.standardDeviations![k] - shipped.standardDeviations![k]) < 1e-3)
        }
    }
}

@Suite("LipSync from phoneme timings")
struct LipSyncTimingTests {
    // "mama, fee" in misaki IPA with gaps: m a m a | f i
    static let timings = [
        PhonemeTiming(phoneme: "m", start: 0.20, end: 0.28),
        PhonemeTiming(phoneme: "a", start: 0.28, end: 0.48),
        PhonemeTiming(phoneme: "m", start: 0.48, end: 0.56),
        PhonemeTiming(phoneme: "ɑ", start: 0.56, end: 0.80),
        PhonemeTiming(phoneme: "f", start: 1.00, end: 1.10),
        PhonemeTiming(phoneme: "i", start: 1.10, end: 1.30),
    ]

    @Test func phonemesMapToThePrestonBlairSet() {
        func all(_ phonemes: [String], _ viseme: Viseme) -> Bool { phonemes.allSatisfy { Viseme.of($0) == viseme } }
        #expect(all(["m", "b", "p"], .mbp))
        #expect(all(["f", "v"], .fv))
        #expect(all(["a", "ɑ", "æ", "ʌ", "I", "W"], .ai))
        #expect(Viseme.of("ə") == .e)  // the schwa: half-open (take sheet live-3d take 1, HeadTTS)
        #expect(Viseme.of("ɛ") == .e && Viseme.of("A") == .e && Viseme.of("i") == .i && Viseme.of("ɪ") == .i)
        #expect(Viseme.of("O") == .o && Viseme.of("ɔ") == .o && Viseme.of("u") == .u && Viseme.of("ʊ") == .u)
        #expect(Viseme.of("w") == .wq && Viseme.of("l") == .l && Viseme.of("s") == .etc && Viseme.of("t") == .etc)
        #expect(Viseme.of("") == .rest && Viseme.of(" ") == .rest && Viseme.of(",") == .rest)
        // Every viseme draws a mouth the art has; closed exactly when the lips meet.
        for v in Viseme.allCases {
            #expect((v.drawn.open == 0) == (v.drawn.mouth == .closed), "\(v)")
        }
    }

    @Test func lipsCloseOnMBPAndOpenOnVowels() {
        let t = MouthTrack(timings: Self.timings)
        #expect(t.finished)
        #expect(t.shape(at: 0.1) == .closed)
        #expect(t.shape(at: 0.40).mouth == .a && t.shape(at: 0.40).open > 0.7)
        // The m between the two a's shuts the mouth (after the cross-fade).
        let mid = t.shape(at: 0.48 - MouthTrack.anticipation + MouthTrack.crossfade + 0.005)
        #expect(mid == .closed, "\(mid)")
        #expect(t.shape(at: 1.06).mouth == .i && t.shape(at: 1.06).open < 0.2, "f/v: barely open")
        #expect(t.shape(at: 1.25).mouth == .i)
        #expect(t.shape(at: 1.6) == .closed)
    }

    @Test func mouthLeadsTheSoundAndClosuresAreCentredOnTheirSound() {
        let t = MouthTrack(timings: Self.timings)
        // After a pause the f heard from 1.00 s shows 30 ms earlier.
        #expect(t.shape(at: 1.0 - MouthTrack.anticipation - 0.015) == .closed)
        #expect(t.shape(at: 1.0 - MouthTrack.anticipation + 0.005).mouth == .i)
        // The lips meet 15 ms before the m heard at 0.20 s, and part 15 ms before it ends (0.28 s).
        #expect(t.shape(at: 0.20 - MouthTrack.closureLead + 0.005) == .closed)
        let firstOpen = t.keyframes.first { $0.shape.open > 0 }!.time
        #expect(abs(firstOpen - (0.28 - MouthTrack.closureLead)) <= LipSyncAnalyzer.hop + 1e-9, "first open at \(firstOpen)")
        // The vowel then opens over the cross-fade.
        let start = 0.28 - MouthTrack.closureLead
        let opening = t.shape(at: start + MouthTrack.crossfade / 2).open
        let open = t.shape(at: start + MouthTrack.crossfade + 0.01).open
        #expect(opening > 0.2 && opening < open, "\(opening) \(open)")
        // The mouth rests when the sound before the pause ends (0.80 s), not ahead of it.
        #expect(t.shape(at: 0.795).mouth == .a)
        #expect(t.shape(at: 0.81) == .closed)
    }

    @Test func stressAndLengthMarksBelongToTheirVowelAndShortClosuresShow() {
        let spoken = MouthTrack.spoken([
            PhonemeTiming(phoneme: "m", start: 0.50, end: 0.52),
            PhonemeTiming(phoneme: "ˈ", start: 0.52, end: 0.56),
            PhonemeTiming(phoneme: "ɔ", start: 0.56, end: 0.62),
            PhonemeTiming(phoneme: "ː", start: 0.62, end: 0.66),
            PhonemeTiming(phoneme: ",", start: 0.66, end: 0.72),
            PhonemeTiming(phoneme: "n", start: 0.72, end: 0.80),
        ])
        #expect(spoken.map(\.phoneme) == ["m", "ɔ", "n"])
        #expect(spoken[1].start == 0.52 && spoken[1].end == 0.66, "the stressed vowel from its mark, long to its length")
        #expect(abs(spoken[0].start - 0.48) < 1e-9 && spoken[0].end == 0.52, "the short m lengthened into the gap before")
        #expect(spoken[1].pause && !spoken[0].pause)
        // The track never shows the stress mark as a mouth of its own, and rests at the comma.
        let t = MouthTrack(timings: spoken)
        #expect(t.shape(at: 0.55).mouth == .o)
        #expect(t.shape(at: 0.68) == .closed)
    }

    @Test func loudnessPicksHowWideVowelsOpen() {
        func track(_ db: Double) -> MouthTrack {
            var audio = MouthTrack()
            audio.append(samples: VowelSynth.pcm(VowelSynth.vowel(.a, f0: 220, seconds: 1.4, rmsDB: db)))
            audio.finish()
            return MouthTrack(timings: Self.timings, loudness: audio)
        }
        let soft = track(-34).shape(at: 0.4).open, loud = track(-16).shape(at: 0.4).open
        #expect(soft < loud && loud > 0.85, "\(soft) \(loud)")
        // Consonant shapes do not scale with loudness.
        #expect(abs(track(-34).shape(at: 1.06).open - track(-16).shape(at: 1.06).open) < 0.02)
    }

    @Test func badTimingsAreSafe() {
        #expect(MouthTrack(timings: []).shape(at: 0.5) == .closed)
        let messy = [PhonemeTiming(phoneme: "o", start: 0.5, end: 0.4), PhonemeTiming(phoneme: "o", start: 0.2, end: 0.3),
                     PhonemeTiming(phoneme: "e", start: 0.1, end: 0.2)]
        let t = MouthTrack(timings: messy)
        for ms in stride(from: 0, to: 700, by: 3) {
            let s = t.shape(at: Double(ms) / 1000)
            #expect(s.open >= 0 && s.open <= 1)
            #expect(s.open == 0 ? s.mouth == .closed : s.mouth != .closed)
        }
    }
}

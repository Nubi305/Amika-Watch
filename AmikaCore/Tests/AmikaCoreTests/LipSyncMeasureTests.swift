import Foundation
import Testing
@testable import AmikaCore

// How right the art pack's mouth is, on recorded speech (docs/briefs/motion.md step 4). The recording is Kokoro-82M's
// af_heart (the Lite voice; not her own voice) with the model's own per-phoneme durations: Fixtures/lipsync.
// The mouth is judged as the players draw it: a frame every 1/30 s holds until the next, and each millisecond of
// the recording is one sample.
//   open in silence   = of the time no phoneme sounds and the level is under the analyser's gate, how much the mouth
//                       is drawn open
//   closed in a vowel = of the time a vowel sounds, how much the mouth is drawn closed
//   closed on m/b/p   = of the time m, b or p sounds, how much the mouth is drawn closed (higher is better)
struct LipSyncRecording {
    struct Token: Decodable { var p: String; var s: Double; var e: Double }
    struct File: Decodable { var seconds: Double; var timings: [Token] }

    let seconds: Double
    let tokens: [Token]
    /// 24 kHz PCM16, as the players get it.
    let samples: [Int16]

    static func load() throws -> LipSyncRecording {
        let json = try #require(Bundle.module.url(forResource: "Fixtures/lipsync/kokoro_af_heart_timings", withExtension: "json"))
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: json))
        let audio = try #require(Bundle.module.url(forResource: "Fixtures/lipsync/kokoro_af_heart_12k", withExtension: "ulaw"))
        var samples: [Int16] = []
        for byte in try Data(contentsOf: audio) {
            let y = Double(byte) / 255 * 2 - 1
            let x = (y < 0 ? -1.0 : 1.0) * (exp(abs(y) * log(256.0)) - 1) / 255
            let v = Int16(max(-32_767, min(32_767, (x * 32_767).rounded())))
            samples.append(v)  // each 12 kHz sample twice: the analyser's pair average gives it back exactly
            samples.append(v)
        }
        return LipSyncRecording(seconds: file.seconds, tokens: file.timings, samples: samples)
    }

    var timings: [PhonemeTiming] { tokens.map { PhonemeTiming(phoneme: $0.p, start: $0.s, end: $0.e) } }

    enum Truth { case silence, vowel, lips, other }

    /// What sounds at each millisecond. Stress marks belong to the phoneme after them, length marks to the one before.
    func truth(levels: MouthTrack) -> [Truth] {
        var kinds = [Truth?](repeating: nil, count: Int(seconds * 1000))
        var carried: Double?
        var previous: Truth?
        for token in tokens {
            guard let c = token.p.first else { continue }
            var start = token.s
            let kind: Truth?
            if c == "ˈ" || c == "ˌ" { carried = carried ?? token.s; continue }
            if c == "ː" { kind = previous } else if !c.isLetter { kind = nil; carried = nil } else {
                let v = Viseme.of(token.p)
                kind = v == .mbp ? .lips : (v.isVowel ? .vowel : .other)
                if let from = carried { start = from }
                carried = nil
            }
            previous = kind
            guard let kind else { continue }
            for ms in Int((start * 1000).rounded())..<min(kinds.count, Int((token.e * 1000).rounded())) { kinds[ms] = kind }
        }
        var out: [Truth] = []
        var k = 0
        let frames = levels.keyframes
        for ms in 0..<kinds.count {
            if let kind = kinds[ms] { out.append(kind); continue }
            let t = Double(ms) / 1000
            while k + 1 < frames.count, frames[k + 1].time <= t { k += 1 }
            // A pause that still sounds (a consonant's tail) is not judged as silence.
            out.append(frames.isEmpty || frames[k].levelDB < LipSyncAnalyzer.gateDB ? .silence : .other)
        }
        return out
    }

    struct Score: CustomStringConvertible {
        var openInSilence = 0.0, closedInVowel = 0.0, closedOnLips = 0.0
        var description: String {
            func pct(_ x: Double) -> String { String(format: "%.1f%%", x * 100) }
            return "open in silence \(pct(openInSilence)), closed in a vowel \(pct(closedInVowel)), closed on m/b/p \(pct(closedOnLips))"
        }
    }

    /// `open(t)`: is the mouth drawn open by the frame computed at play time `t`.
    func score(levels: MouthTrack, fps: Double = 30, open: (TimeInterval) -> Bool) -> Score {
        let truth = truth(levels: levels)
        var counts: [Truth: (open: Int, total: Int)] = [.silence: (0, 0), .vowel: (0, 0), .lips: (0, 0), .other: (0, 0)]
        var frame = -1
        var drawn = false
        for ms in 0..<truth.count {
            let f = Int(Double(ms) / 1000 * fps)
            if f != frame {
                frame = f
                drawn = open(Double(f) / fps)
            }
            counts[truth[ms]]!.total += 1
            if drawn { counts[truth[ms]]!.open += 1 }
        }
        func share(_ kind: Truth, open: Bool) -> Double {
            let c = counts[kind]!
            return c.total == 0 ? 0 : Double(open ? c.open : c.total - c.open) / Double(c.total)
        }
        return Score(openInSilence: share(.silence, open: true), closedInVowel: share(.vowel, open: false),
                     closedOnLips: share(.lips, open: false))
    }
}

@Suite("Lip-sync on recorded speech")
struct LipSyncMeasureTests {
    /// Measured with this same file on the code before docs/briefs/motion.md (claude/epic-brown-wgr4lg at f366521).
    static let beforeAudio = (openInSilence: 0.054, closedInVowel: 0.059, closedOnLips: 0.0)
    static let beforeTimings = (openInSilence: 0.165, closedInVowel: 0.0, closedOnLips: 0.448)

    /// Open shapes the player shows for less than `MouthBlend.hold` before another open shape (flicker), per second,
    /// and how many open-to-open changes are drawn with no cross-fade (pops).
    static func flicker(_ shapes: [(mouth: AliveMouth, faded: Bool)], fps: Double) -> (perSecond: Double, pops: Int) {
        var short = 0, pops = 0, held = 0
        for i in 1..<shapes.count {
            let (a, b) = (shapes[i - 1].mouth, shapes[i].mouth)
            if a == b { held += 1; continue }
            if a != .closed, b != .closed {
                if Double(held + 1) / fps < MouthBlend.hold { short += 1 }
                if !shapes[i].faded { pops += 1 }
            }
            held = 0
        }
        return (Double(short) / (Double(shapes.count) / fps), pops)
    }

    @Test func beforeAndAfter() throws {
        let rec = try LipSyncRecording.load()
        var audio = MouthTrack()
        audio.append(samples: rec.samples)
        audio.finish()
        let timed = MouthTrack(timings: rec.timings, loudness: audio)
        let fromAudio = rec.score(levels: audio) { audio.shape(at: $0).mouth != .closed }
        let fromTimings = rec.score(levels: audio) { timed.shape(at: $0).mouth != .closed }
        let truth = rec.truth(levels: audio)
        print("LIPSYNC truth ms: silence \(truth.filter { $0 == .silence }.count) vowel \(truth.filter { $0 == .vowel }.count) lips \(truth.filter { $0 == .lips }.count) other \(truth.filter { $0 == .other }.count)")
        print("LIPSYNC before, audio only: \(LipSyncRecording.Score(openInSilence: Self.beforeAudio.openInSilence, closedInVowel: Self.beforeAudio.closedInVowel, closedOnLips: Self.beforeAudio.closedOnLips))")
        print("LIPSYNC after,  audio only: \(fromAudio)")
        print("LIPSYNC before, timings: \(LipSyncRecording.Score(openInSilence: Self.beforeTimings.openInSilence, closedInVowel: Self.beforeTimings.closedInVowel, closedOnLips: Self.beforeTimings.closedOnLips))")
        print("LIPSYNC after,  timings: \(fromTimings)")
        // The timed mouth: far fewer open frames in silence, most m/b/p closed, vowels rarely late.
        #expect(fromTimings.openInSilence <= 0.06)
        #expect(fromTimings.closedOnLips >= 0.85)
        #expect(fromTimings.closedInVowel <= 0.045)
        // The audio-only mouth is not worse than before.
        #expect(fromAudio.openInSilence <= Self.beforeAudio.openInSilence + 0.002)
        #expect(fromAudio.closedInVowel <= Self.beforeAudio.closedInVowel + 0.002)

        // As drawn: the track straight (before) and through the director's MouthBlend (after), 30 fps.
        let fps = 30.0
        for (name, track) in [("audio only", audio), ("timings", timed)] {
            let frames = Int(rec.seconds * fps)
            let raw = (0..<frames).map { (mouth: track.shape(at: Double($0) / fps).mouth, faded: false) }
            var director = AliveDirector(seed: 1, start: 0)
            var drawn: [(mouth: AliveMouth, faded: Bool)] = []
            var openDrawn: [Bool] = []
            for f in 0..<frames {
                let t = Double(f) / fps
                let frame = director.frame(at: t, state: .talking, speech: track.shape(at: t))
                drawn.append((frame.mouth, frame.mouthFrom != nil))
                let fadingOpen = frame.mouthFrom.map { $0 != .closed } ?? false
                openDrawn.append(frame.mouth != .closed || (fadingOpen && frame.mouthMix < 0.5))
            }
            let before = Self.flicker(raw, fps: fps), after = Self.flicker(drawn, fps: fps)
            let asDrawn = rec.score(levels: audio) { openDrawn[min(frames - 1, Int(($0 * fps).rounded()))] }
            print("LIPSYNC \(name): flicker \(String(format: "%.2f", before.perSecond))/s, pops \(before.pops) before; \(String(format: "%.2f", after.perSecond))/s, pops \(after.pops) after; as drawn after: \(asDrawn)")
            #expect(after.perSecond == 0 && after.pops == 0)
            if name == "timings" {
                #expect(asDrawn.openInSilence <= 0.06 && asDrawn.closedOnLips >= 0.85 && asDrawn.closedInVowel <= 0.045)
            }
        }
    }
}

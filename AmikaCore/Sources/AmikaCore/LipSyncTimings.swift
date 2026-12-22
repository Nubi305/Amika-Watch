import Foundation

// Lip-sync from phoneme timings, preferred over the audio matcher whenever the TTS reports them (the lead's preview
// does this with Kokoro's phonemes). The Preston Blair mouth set, drawn with the mouths the art has (AliveMouth):
//
//   Blair   phonemes (Kokoro/misaki IPA, first symbol)      drawn as
//   rest    silence, pauses, punctuation                    closed
//   MBP     m b p                                           closed (lips together)
//   FV      f v                                             i, barely open (no lip-under-teeth patch in the art)
//   AI      a ɑ ɐ æ ʌ ə ɚ ɜ, misaki I (aɪ) and W (aʊ)        a
//   E       e ɛ, misaki A (eɪ)                              e
//   O       o ɔ, misaki O (oʊ) and Y (ɔɪ)                   o
//   U       u ʊ                                             u
//   WQ      w                                               u, narrow
//   L       l                                               a, half open
//   etc     every other consonant (and i ɪ go to E's "i")   i
//
// Loudness picks how wide a vowel opens (from the audio analyser's level when given, else a nominal 0.8). The mouth
// leads the sound by 30 ms (lips move before the sound comes out) and each change cross-fades over two 30 fps frames.
// Only the TTS knows the timings; none of the current producers send them yet (not wired: see docs/ALIVE.md).

/// One phoneme and when it is heard, seconds from the start of the reply's audio.
public struct PhonemeTiming: Sendable, Equatable, Codable {
    public var phoneme: String
    public var start: TimeInterval
    public var end: TimeInterval
    /// Punctuation follows it (a comma, a full stop): the mouth rests in the gap after it.
    var pause = false

    enum CodingKeys: String, CodingKey { case phoneme, start, end }

    public init(phoneme: String, start: TimeInterval, end: TimeInterval) {
        self.phoneme = phoneme
        self.start = start
        self.end = end
    }
}

/// The Preston Blair mouth set.
public enum Viseme: String, Sendable, CaseIterable {
    case rest, mbp, fv, ai, e, i, o, u, wq, l, etc

    public static func of(_ phoneme: String) -> Viseme {
        guard let c = phoneme.first else { return .rest }
        switch c {
        case "m", "b", "p": return .mbp
        case "f", "v": return .fv
        // ə (schwa) is the reduced vowel: half-open, E, as HeadTTS has it (take sheet live-3d take 1), not AI's wide aa.
        case "a", "ɑ", "ɐ", "æ", "ʌ", "ɚ", "ɜ", "I", "W": return .ai
        case "e", "ɛ", "A", "ə": return .e
        // ᵻ (the reduced i of "roses") and j (the y of "yes") shape as i. ᵊ, a faint schwa, and the stress and length
        // marks are modifier letters (Character.isLetter is true for them): no mouth of their own.
        case "i", "ɪ", "ᵻ", "j": return .i
        case "ᵊ", "ˈ", "ˌ", "ː": return .rest
        case "o", "ɔ", "O", "Y": return .o
        case "u", "ʊ": return .u
        case "w": return .wq
        case "l": return .l
        default:
            return c.isLetter ? .etc : .rest
        }
    }

    public var isVowel: Bool { [.ai, .e, .i, .o, .u].contains(self) }

    /// The mouth shape and how open it is at nominal loudness 1.
    public var drawn: (mouth: AliveMouth, open: Double) {
        switch self {
        case .rest, .mbp: (.closed, 0)
        case .fv: (.i, 0.12)
        case .ai: (.a, VowelOpening.maxOpen(.a))
        case .e: (.e, VowelOpening.maxOpen(.e))
        case .i: (.i, VowelOpening.maxOpen(.i))
        case .o: (.o, VowelOpening.maxOpen(.o))
        case .u: (.u, VowelOpening.maxOpen(.u))
        case .wq: (.u, 0.3)
        case .l: (.a, 0.45)
        case .etc: (.i, 0.3)
        }
    }
}

extension MouthTrack {
    /// The mouth leads the sound by this much when it opens or changes shape (lips move before the sound comes out);
    /// it rests when the sound before a pause ends, and m/b/p closures lead by `closureLead` instead.
    public static let anticipation: TimeInterval = 0.030
    /// Openness moves to a new open shape over two frames at 30 fps; closing is at once (the players' MouthBlend
    /// fades the drawn shape out over 40 ms).
    public static let crossfade: TimeInterval = 2.0 / 30
    /// Lips meet this much before m/b/p sounds and part this much before it ends: half a 30 fps frame, so the frames
    /// that hold a closure are centred on it (measured on recorded speech: LipSyncMeasureTests).
    public static let closureLead: TimeInterval = 0.015
    /// A gap between phonemes shorter than this, while the voice still sounds, keeps the mouth on the sound before
    /// it (no snapping shut between every word).
    public static let bridgedGap: TimeInterval = 0.12
    /// Lips together (m, b, p) are shown at least this long, so a 30 fps player draws every closure.
    public static let minimumLips: TimeInterval = 0.04

    /// The timings as the mouth shows them: stress marks (ˈ ˌ) start the phoneme after them, a length mark (ː) lengthens
    /// the one before, spaces and punctuation are gaps, and m/b/p last at least `minimumLips` where a gap or a
    /// consonant gives the room.
    static func spoken(_ timings: [PhonemeTiming]) -> [PhonemeTiming] {
        var out: [PhonemeTiming] = []
        var stressFrom: TimeInterval?
        for timing in timings.filter({ $0.end > $0.start }).sorted(by: { $0.start < $1.start }) {
            guard let c = timing.phoneme.first else { continue }
            if c == "ˈ" || c == "ˌ" {
                stressFrom = stressFrom ?? timing.start
                continue
            }
            if c == "ː" {
                if let last = out.indices.last, timing.start - out[last].end < 0.02 { out[last].end = max(out[last].end, timing.end) }
                continue
            }
            guard c.isLetter else {
                stressFrom = nil
                if c != " ", let last = out.indices.last { out[last].pause = true }
                continue
            }
            var t = timing
            if let from = stressFrom { t.start = min(t.start, from) }
            stressFrom = nil
            if let last = out.indices.last, out[last].end > t.start { t.start = out[last].end }
            if t.end > t.start { out.append(t) }
        }
        // A closure too short for a 30 fps frame is lengthened into the gap before it, then into a consonant after it;
        // never into a vowel.
        for i in out.indices where Viseme.of(out[i].phoneme) == .mbp && out[i].end - out[i].start < minimumLips {
            let before = i > 0 ? out[i - 1].end : out[i].start - minimumLips
            out[i].start = max(before, out[i].end - minimumLips)
            if out[i].end - out[i].start < minimumLips, i + 1 < out.count, !Viseme.of(out[i + 1].phoneme).isVowel {
                out[i].end = min(out[i + 1].end - 0.01, out[i].start + minimumLips)
                out[i + 1].start = max(out[i + 1].start, out[i].end)
            }
        }
        return out
    }

    /// A finished track from phoneme timings. `loudness`, the audio analyser's track of the same audio, scales how wide
    /// vowels open (its level, mapped like the analyser's gate to full) and tells a pause that still sounds from
    /// silence; without it vowels open to a nominal 0.8 and every gap shorter than `bridgedGap` is bridged.
    public init(timings: [PhonemeTiming], loudness: MouthTrack? = nil) {
        self.init()
        let sorted = Self.spoken(timings)
        guard let last = sorted.last else {
            finished = true
            return
        }
        let levels = loudness?.keyframes ?? []
        func levelDB(at t: TimeInterval) -> Double? {
            guard !levels.isEmpty else { return nil }
            var lo = 0, hi = levels.count - 1
            while lo < hi {
                let mid = (lo + hi + 1) / 2
                if levels[mid].time <= t { lo = mid } else { hi = mid - 1 }
            }
            return levels[lo].levelDB
        }
        func level(at t: TimeInterval) -> Double {
            guard let db = levelDB(at: t) else { return 0.8 }
            return min(1, max(0.35, (db - LipSyncAnalyzer.gateDB) / (LipSyncAnalyzer.fullDB - LipSyncAnalyzer.gateDB)))
        }
        /// The phoneme sounding at `heard`, nil in a gap that is silence at `now` or follows punctuation.
        func phoneme(at heard: TimeInterval, now: TimeInterval) -> Int? {
            var lo = 0, hi = sorted.count - 1, found: Int?
            while lo <= hi {
                let mid = (lo + hi) / 2
                if sorted[mid].start <= heard { found = mid; lo = mid + 1 } else { hi = mid - 1 }
            }
            guard let index = found else { return nil }
            if heard < sorted[index].end { return index }
            // In a gap: bridged if short and still sounding.
            guard index + 1 < sorted.count else { return nil }
            let gap = sorted[index + 1].start - sorted[index].end
            guard gap < Self.bridgedGap, !sorted[index].pause else { return nil }
            if let db = levelDB(at: min(heard, now)), db < LipSyncAnalyzer.gateDB { return nil }
            return Viseme.of(sorted[index].phoneme) == .mbp ? nil : index
        }
        func target(_ index: Int?, at t: TimeInterval) -> (Viseme, MouthShape) {
            guard let index else { return (.rest, .closed) }
            let v = Viseme.of(sorted[index].phoneme)
            let drawn = v.drawn
            let open = v.isVowel ? drawn.open * level(at: t) : drawn.open
            return (v, open <= 0 ? .closed : MouthShape(mouth: drawn.mouth, open: open))
        }
        var out: [MouthKeyframe] = []
        let hop = LipSyncAnalyzer.hop
        var t = 0.0
        var fromOpen = 0.0
        var currentViseme = Viseme.rest
        var changedAt = -Double.infinity
        while t <= last.end + Self.crossfade + hop {
            // Opening and changing lead the sound; the mouth closes when the sound ends.
            var index = phoneme(at: t + Self.anticipation, now: t)
            var heard = t + Self.anticipation
            func shuts(_ i: Int?) -> Bool { i.map { Viseme.of(sorted[$0].phoneme) == .mbp } ?? true }
            let now = phoneme(at: t, now: t)
            if let soon = phoneme(at: t + Self.closureLead, now: t), Viseme.of(sorted[soon].phoneme) == .mbp {
                // Lips meet half a frame ahead of the m, b or p and part half a frame before it ends.
                index = soon
                heard = t + Self.closureLead
            } else if shuts(index), let now, !shuts(now) {
                // The mouth rests when the sound before ends, not ahead of it.
                index = now
                heard = t
            }
            let (v, wanted) = target(index, at: heard)
            if v != currentViseme {
                currentViseme = v
                changedAt = t
                fromOpen = out.last?.shape.open ?? 0
            }
            let shape: MouthShape
            if wanted.mouth == .closed {
                shape = .closed
            } else {
                // Openness moves from the last drawn over the cross-fade; the shape itself changes at once.
                let k = min(1, max(0, (t - changedAt) / Self.crossfade))
                shape = MouthShape(mouth: wanted.mouth, open: max(0.05, fromOpen + (wanted.open - fromOpen) * k))
            }
            let db = levelDB(at: t) ?? 0
            out.append(MouthKeyframe(time: t, shape: shape, levelDB: db))
            t += hop
        }
        keyframes = out
        finished = true
    }
}

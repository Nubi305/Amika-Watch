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
        case "a", "ɑ", "ɐ", "æ", "ʌ", "ə", "ɚ", "ɜ", "I", "W": return .ai
        case "e", "ɛ", "A": return .e
        case "i", "ɪ": return .i
        case "o", "ɔ", "O", "Y": return .o
        case "u", "ʊ": return .u
        case "w": return .wq
        case "l": return .l
        default:
            return c.isLetter ? .etc : .rest
        }
    }

    public var isVowel: Bool { [.ai, .e, .i, .o, .u].contains(self) }

    /// The drawn mouth and how open it is at nominal loudness 1.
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
    /// The mouth leads the sound by this much.
    public static let anticipation: TimeInterval = 0.030
    /// A change cross-fades over two frames at 30 fps.
    public static let crossfade: TimeInterval = 2.0 / 30

    /// A finished track from phoneme timings. `loudness`, the audio analyser's track of the same audio, scales how wide
    /// vowels open (its level, mapped like the analyser's gate to full); without it vowels open to a nominal 0.8.
    public init(timings: [PhonemeTiming], loudness: MouthTrack? = nil) {
        self.init()
        let sorted = timings.filter { $0.end > $0.start }.sorted { $0.start < $1.start }
        guard let last = sorted.last else {
            finished = true
            return
        }
        func viseme(at t: TimeInterval) -> (Viseme, start: TimeInterval) {
            // The phoneme heard at t + anticipation is shown at t.
            let heard = t + Self.anticipation
            var lo = 0, hi = sorted.count - 1, found: Int?
            while lo <= hi {
                let mid = (lo + hi) / 2
                if sorted[mid].start <= heard { found = mid; lo = mid + 1 } else { hi = mid - 1 }
            }
            guard let index = found, heard < sorted[index].end else {
                // In a gap: rest since the previous phoneme ended.
                return (.rest, (found.map { sorted[$0].end } ?? 0) - Self.anticipation)
            }
            return (Viseme.of(sorted[index].phoneme), sorted[index].start - Self.anticipation)
        }
        let levels = loudness?.keyframes ?? []
        func level(at t: TimeInterval) -> Double {
            guard !levels.isEmpty else { return 0.8 }
            let frames = levels
            var lo = 0, hi = frames.count - 1
            while lo < hi {
                let mid = (lo + hi + 1) / 2
                if frames[mid].time <= t { lo = mid } else { hi = mid - 1 }
            }
            let db = frames[lo].levelDB
            let level = (db - LipSyncAnalyzer.gateDB) / (LipSyncAnalyzer.fullDB - LipSyncAnalyzer.gateDB)
            return min(1, max(0.35, level))
        }
        func target(_ v: Viseme, at t: TimeInterval) -> MouthShape {
            let drawn = v.drawn
            let open = v.isVowel ? drawn.open * level(at: t + Self.anticipation) : drawn.open
            return open <= 0 ? .closed : MouthShape(mouth: drawn.mouth, open: open)
        }
        var out: [MouthKeyframe] = []
        let hop = LipSyncAnalyzer.hop
        var t = 0.0
        var previous = MouthShape.closed
        var current = MouthShape.closed
        var currentViseme = Viseme.rest
        var changedAt = -Double.infinity
        while t <= last.end + Self.crossfade + hop {
            let (v, start) = viseme(at: t)
            let wanted = target(v, at: t)
            if v != currentViseme {
                previous = current
                currentViseme = v
                changedAt = max(start, t - hop)
            }
            current = wanted
            // Openness blends from the old shape to the new over the cross-fade; the drawn mouth switches halfway.
            let k = min(1, max(0, (t - changedAt) / Self.crossfade))
            let open = previous.open + (wanted.open - previous.open) * k
            let mouth = k < 0.5 && previous.mouth != .closed ? previous.mouth : wanted.mouth
            let shape = open <= 0.001 ? MouthShape.closed
                : MouthShape(mouth: mouth == .closed ? (previous.mouth == .closed ? .a : previous.mouth) : mouth, open: open)
            if k >= 1 { previous = wanted }
            out.append(MouthKeyframe(time: t, shape: shape, levelDB: levels.isEmpty ? 0 : level(at: t + Self.anticipation) * (LipSyncAnalyzer.fullDB - LipSyncAnalyzer.gateDB) + LipSyncAnalyzer.gateDB))
            t += hop
        }
        keyframes = out
        finished = true
    }
}

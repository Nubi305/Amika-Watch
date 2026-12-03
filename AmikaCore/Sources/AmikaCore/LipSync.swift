import Foundation

// Lip-sync (D-27): her mouth follows her voice. Her voice reaches the Watch and the iPhone as 24 kHz mono PCM16 chunks
// (spec 22.3, V15_DESIGN 1) BEFORE it plays, so the mouth track is computed ahead from the buffered audio and looked up
// by the player's play position: the mouth is then late only by the analysis alignment (measured in LipSyncTests, under
// 50 ms) plus the device's output latency (read from AVAudioSession.outputLatency and added by the player; not measured
// on a device).
//
// Per 10 ms hop: an RMS envelope over 30 ms (fast attack, slower release) gives how open the mouth is. The vowel comes
// from uLipSync's method (ULipSync.swift, MIT, hecomi): the 12 MFCCs of a 512-sample frame (42.7 ms at 12 kHz) centred
// on the same instant, matched against a per-voice profile (A/I/U/E/O/N), then a 5-hop vote. This replaced a fixed
// formant-template matcher (LPC envelope vs five ideal vowels): a profile is calibrated on the actual voice, so one
// method covers her real voice, Lite and the Watch. Where the TTS gives phoneme timings, MouthTrack(timings:) is used
// instead (closed lips and f/v come only from timings: the audio matcher hears vowels only).
/// The mouth at one instant.
public struct MouthShape: Sendable, Equatable {
    public var mouth: AliveMouth
    /// 0 = closed, 1 = wide open.
    public var open: Double

    public init(mouth: AliveMouth, open: Double) {
        self.mouth = mouth
        self.open = min(1, max(0, open))
    }

    public static let closed = MouthShape(mouth: .closed, open: 0)
}

/// One analysed hop.
public struct MouthKeyframe: Sendable, Equatable {
    /// Seconds from the start of the stream, at the centre of the analysis window.
    public var time: TimeInterval
    public var shape: MouthShape
    /// Diagnostics for tests and the Lab: level in dBFS.
    public var levelDB: Double
}

/// How wide each vowel opens the jaw at full loudness.
public enum VowelOpening {
    public static func maxOpen(_ mouth: AliveMouth) -> Double {
        switch mouth {
        case .a: 1
        case .o: 0.8
        case .e: 0.7
        case .u: 0.5
        case .i: 0.45
        default: 0.6
        }
    }
}

/// Streaming analyser. Feed chunks in play order; it returns keyframes as soon as their window is complete.
public struct LipSyncAnalyzer: Sendable {
    public static let sampleRate = 24_000.0
    /// Analysis at 12 kHz (formants of interest are under 3.5 kHz).
    static let rate = 12_000.0
    public static let hop: TimeInterval = 0.010
    public static let window: TimeInterval = 0.030
    /// Silence gate and full-open level, dBFS.
    public static let gateDB = -45.0
    public static let fullDB = -14.0
    /// Envelope smoothing: open fast, close a little slower (a mouth that snaps shut looks robotic).
    public static let attack: TimeInterval = 0.012
    public static let release: TimeInterval = 0.050
    /// The shape is the majority of the vowels heard in the last 5 hops (50 ms): no flicker, and a frame-to-frame
    /// wobble cannot freeze it.
    public static let vowelVote = 5

    static var hopSamples: Int { Int(rate * hop) }
    static var windowSamples: Int { Int(rate * window) }
    /// The MFCC frame reaches this far before and after the RMS window's centre.
    static var halfFrame: Int { ULipSync.frameSamples / 2 }
    /// How far the MFCC frame starts before the RMS window (the analyser keeps these past samples).
    static var lookBehind: Int { max(0, halfFrame - windowSamples / 2) }

    private var buffer: [Double] = []
    /// Index (at 12 kHz) of buffer[0] in the stream.
    private var bufferStart = 0
    private var nextHopStart = 0
    private var evenSample: Double?
    private var envelope = 0.0
    private var vowel = AliveMouth.a
    private var heardRecently: [AliveMouth] = []
    public let profile: LipSyncProfile

    public init(profile: LipSyncProfile = .default) {
        self.profile = profile
    }

    /// Appends little-endian PCM16 bytes at 24 kHz. Returns the keyframes this chunk completed.
    public mutating func append(pcm16 data: Data) -> [MouthKeyframe] {
        var samples: [Int16] = []
        samples.reserveCapacity(data.count / 2)
        data.withUnsafeBytes { raw in
            var i = 0
            while i + 1 < raw.count {
                samples.append(Int16(bitPattern: UInt16(raw[i]) | UInt16(raw[i + 1]) << 8))
                i += 2
            }
        }
        return append(samples: samples)
    }

    public mutating func append(samples: [Int16]) -> [MouthKeyframe] {
        // 24 kHz -> 12 kHz: average pairs (a gentle low-pass), carrying an odd sample to the next chunk.
        for s in samples {
            let v = Double(s) / 32_768
            if let even = evenSample {
                buffer.append((even + v) / 2)
                evenSample = nil
            } else {
                evenSample = v
            }
        }
        var out: [MouthKeyframe] = []
        let w = Self.windowSamples
        let half = Self.halfFrame
        while nextHopStart + w / 2 + half <= bufferStart + buffer.count {
            let from = nextHopStart - bufferStart
            let centre = nextHopStart + w / 2
            // The MFCC frame, zero before the stream starts.
            let frameStart = centre - half
            var frame = [Double](repeating: 0, count: 2 * half)
            for k in max(0, bufferStart - frameStart)..<(2 * half) { frame[k] = buffer[frameStart + k - bufferStart] }
            out.append(analyse(Array(buffer[from..<(from + w)]), frame: frame, start: nextHopStart))
            nextHopStart += Self.hopSamples
        }
        // Keep only what the next window and frame need.
        let keepFrom = nextHopStart - Self.lookBehind - bufferStart
        if keepFrom > 0 {
            buffer.removeFirst(min(keepFrom, buffer.count))
            bufferStart += keepFrom
        }
        return out
    }

    /// Ends the stream: the mouth closes after the last sound.
    public mutating func finish() -> [MouthKeyframe] {
        var out: [MouthKeyframe] = []
        // Pad with silence so the final partial window is analysed, then let the envelope release.
        let pad = [Int16](repeating: 0, count: Int(Self.sampleRate * (Self.window + Self.release * 2)) + 2 * Self.halfFrame * 2)
        out += append(samples: pad)
        return out
    }

    private mutating func analyse(_ window: [Double], frame: [Double], start: Int) -> MouthKeyframe {
        let time = (Double(start) + Double(window.count) / 2) / Self.rate
        var energy = 0.0
        for v in window { energy += v * v }
        let rms = sqrt(energy / Double(window.count))
        let db = 20 * log10(max(rms, 1e-9))

        // Loudness -> openness, smoothed.
        let target = min(1, max(0, (db - Self.gateDB) / (Self.fullDB - Self.gateDB)))
        let tau = target > envelope ? Self.attack : Self.release
        envelope += (target - envelope) * (1 - exp(-Self.hop / tau))

        if db > Self.gateDB, let heard = profile.match(ULipSync.mfcc(frame)).map(\.mouth) {
            heardRecently.append(heard)
            if heardRecently.count > Self.vowelVote { heardRecently.removeFirst() }
            var counts: [AliveMouth: Int] = [:]
            for v in heardRecently { counts[v, default: 0] += 1 }
            let top = counts.values.max() ?? 0
            // Keep the current vowel on a tie; else the most heard one.
            if (counts[vowel] ?? 0) < top, let winner = heardRecently.last(where: { counts[$0] == top }) { vowel = winner }
        }
        let open = envelope < 0.06 ? 0 : envelope * VowelOpening.maxOpen(vowel)
        let shape = open == 0 || vowel == .closed ? MouthShape.closed : MouthShape(mouth: vowel, open: open)
        return MouthKeyframe(time: time, shape: shape, levelDB: db)
    }
}

/// The analysed mouth for a whole reply, looked up by play time.
public struct MouthTrack: Sendable, Equatable {
    public internal(set) var keyframes: [MouthKeyframe] = []
    public internal(set) var finished = false
    private var analyzer: LipSyncAnalyzer

    public init(profile: LipSyncProfile = .default) {
        analyzer = LipSyncAnalyzer(profile: profile)
    }

    public static func == (a: MouthTrack, b: MouthTrack) -> Bool { a.keyframes == b.keyframes && a.finished == b.finished }

    /// Adds her next audio chunk (in play order).
    public mutating func append(pcm16 chunk: Data) {
        keyframes += analyzer.append(pcm16: chunk)
    }

    public mutating func append(samples: [Int16]) {
        keyframes += analyzer.append(samples: samples)
    }

    public mutating func finish() {
        guard !finished else { return }
        keyframes += analyzer.finish()
        finished = true
    }

    /// The mouth at play position `t` seconds. Openness is interpolated between hops; the shape is the nearer hop's.
    /// Before the first keyframe or past the analysed audio: closed.
    public func shape(at t: TimeInterval) -> MouthShape {
        guard let first = keyframes.first, let last = keyframes.last, t >= first.time - LipSyncAnalyzer.hop else {
            return .closed
        }
        if t >= last.time { return t - last.time < LipSyncAnalyzer.hop ? last.shape : .closed }
        // Binary search for the last keyframe at or before t.
        var lo = 0
        var hi = keyframes.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if keyframes[mid].time <= t { lo = mid } else { hi = mid - 1 }
        }
        let a = keyframes[lo]
        guard lo + 1 < keyframes.count else { return a.shape }
        let b = keyframes[lo + 1]
        if t < a.time { return a.shape }
        let k = (t - a.time) / (b.time - a.time)
        // The mouth shuts on the nearer hop that is shut: closing is not smeared across a hop.
        if (k < 0.5 ? a : b).shape.mouth == .closed { return .closed }
        let open = a.shape.open + (b.shape.open - a.shape.open) * k
        let mouth = k < 0.5 ? a.shape.mouth : b.shape.mouth
        if open <= 0.001 { return .closed }
        return MouthShape(mouth: mouth == .closed ? (k < 0.5 ? b.shape.mouth : a.shape.mouth) : mouth, open: open)
    }

    /// Seconds of audio analysed so far.
    public var duration: TimeInterval { keyframes.last?.time ?? 0 }
}

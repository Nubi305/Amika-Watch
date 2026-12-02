import Foundation

// Lip-sync (D-27): her mouth follows her voice. Her voice reaches the Watch and the iPhone as 24 kHz mono PCM16 chunks
// (spec 22.3, V15_DESIGN 1) BEFORE it plays, so the mouth track is computed ahead from the buffered audio and looked up
// by the player's play position: the mouth is then late only by the analysis alignment (measured in LipSyncTests, under
// 50 ms) plus the device's output latency (read from AVAudioSession.outputLatency and added by the player; not measured
// on a device).
//
// Per 10 ms hop: an RMS envelope (fast attack, slower release) gives how open the mouth is. The vowel comes from the
// spectral envelope of a 30 ms window: a 10th-order LPC envelope (autocorrelation + Levinson-Durbin) sampled at 16
// log-spaced frequencies from 250 to 3,300 Hz, its overall tilt removed, matched against the envelopes of five ideal
// vowels built from reference formants. Envelope matching rather than picking formant peaks or roots: at a high voice
// pitch the predictor locks onto voice harmonics and a peak picker mistakes them for formants (tried first, 78% on
// the synthetic grid; this method 95%, see LipSyncTests). Foundation only, no FFT.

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

/// Reference formants (Hz) for a female voice, roughly Japanese vowels (her TTS speaks English and Japanese; the five
/// mouth shapes are the anime convention). F1 = jaw opening, F2 = tongue front/back.
public enum VowelFormants {
    public static let table: [(AliveMouth, f1: Double, f2: Double)] = [
        (.a, 850, 1_400),
        (.i, 320, 2_800),
        (.u, 380, 1_550),
        (.e, 560, 2_350),
        (.o, 560, 950),
    ]

    /// Reference F3 per vowel (the templates use three formants).
    static func f3(_ mouth: AliveMouth) -> Double {
        switch mouth {
        case .i: 3_400
        case .e: 3_000
        case .a: 2_900
        default: 2_800
        }
    }

    /// The analysis grid: 16 log-spaced frequencies, 250...3,300 Hz.
    static let grid: [Double] = (0..<16).map { 250 * pow(3_300.0 / 250, Double($0) / 15) }

    /// Removes the straight-line trend (in log frequency) so only the formant shape is compared, not the voice's tilt.
    static func detrended(_ v: [Double]) -> [Double] {
        let x = grid.map { log($0) }
        let n = Double(v.count)
        let mx = x.reduce(0, +) / n, my = v.reduce(0, +) / n
        var sxy = 0.0, sxx = 0.0
        for i in 0..<v.count {
            sxy += (x[i] - mx) * (v[i] - my)
            sxx += (x[i] - mx) * (x[i] - mx)
        }
        let slope = sxx == 0 ? 0 : sxy / sxx
        return (0..<v.count).map { v[$0] - my - slope * (x[$0] - mx) }
    }

    /// Ideal envelope (dB) of each vowel: three resonators at its formants (bandwidths 90, 110, 150 Hz), at 12 kHz.
    static let templates: [(AliveMouth, [Double])] = table.map { entry in
        let rate = LipSyncAnalyzer.rate
        let formants = [(entry.f1, 90.0), (entry.f2, 110.0), (f3(entry.0), 150.0)]
        let env = grid.map { g -> Double in
            var db = 0.0
            let w = 2 * .pi * g / rate
            for (f, bw) in formants {
                let r = exp(-.pi * bw / rate)
                let c = 2 * r * cos(2 * .pi * f / rate)
                // |1 - c z^-1 + r^2 z^-2| at z = e^{jw}
                let re = 1 - c * cos(w) + r * r * cos(2 * w)
                let im = c * sin(w) - r * r * sin(2 * w)
                db -= 10 * log10(re * re + im * im)
            }
            return db
        }
        return (entry.0, detrended(env))
    }

    /// The vowel whose ideal envelope is nearest to a measured (detrended) envelope.
    static func nearest(envelope: [Double]) -> AliveMouth {
        var best = AliveMouth.a
        var bestDistance = Double.infinity
        for (vowel, t) in templates {
            var d = 0.0
            for i in 0..<t.count { d += (envelope[i] - t[i]) * (envelope[i] - t[i]) }
            if d < bestDistance {
                bestDistance = d
                best = vowel
            }
        }
        return best
    }

    /// How wide each vowel opens the jaw at full loudness.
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

    static let order = 10
    static var hopSamples: Int { Int(rate * hop) }
    static var windowSamples: Int { Int(rate * window) }

    private var buffer: [Double] = []
    /// Index (at 12 kHz) of buffer[0] in the stream.
    private var bufferStart = 0
    private var nextHopStart = 0
    private var evenSample: Double?
    private var envelope = 0.0
    private var vowel = AliveMouth.a
    private var heardRecently: [AliveMouth] = []
    private var lastSample = 0.0

    public init() {}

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
        while nextHopStart + w <= bufferStart + buffer.count {
            let from = nextHopStart - bufferStart
            out.append(analyse(Array(buffer[from..<(from + w)]), start: nextHopStart))
            nextHopStart += Self.hopSamples
        }
        // Keep only what the next window needs.
        let keepFrom = nextHopStart - bufferStart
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
        let pad = [Int16](repeating: 0, count: Int(Self.sampleRate * (Self.window + Self.release * 2)))
        out += append(samples: pad)
        return out
    }

    private mutating func analyse(_ frame: [Double], start: Int) -> MouthKeyframe {
        let time = (Double(start) + Double(frame.count) / 2) / Self.rate
        var energy = 0.0
        for v in frame { energy += v * v }
        let rms = sqrt(energy / Double(frame.count))
        let db = 20 * log10(max(rms, 1e-9))

        // Loudness -> openness, smoothed.
        let target = min(1, max(0, (db - Self.gateDB) / (Self.fullDB - Self.gateDB)))
        let tau = target > envelope ? Self.attack : Self.release
        envelope += (target - envelope) * (1 - exp(-Self.hop / tau))

        if db > Self.gateDB, let envelope = Self.envelope(frame) {
            let heard = VowelFormants.nearest(envelope: envelope)
            heardRecently.append(heard)
            if heardRecently.count > Self.vowelVote { heardRecently.removeFirst() }
            var counts: [AliveMouth: Int] = [:]
            for v in heardRecently { counts[v, default: 0] += 1 }
            let top = counts.values.max() ?? 0
            // Keep the current vowel on a tie; else the most heard one.
            if (counts[vowel] ?? 0) < top, let winner = heardRecently.last(where: { counts[$0] == top }) { vowel = winner }
        }
        let open = envelope < 0.06 ? 0 : envelope * VowelFormants.maxOpen(vowel)
        let shape = open == 0 ? MouthShape.closed : MouthShape(mouth: vowel, open: open)
        return MouthKeyframe(time: time, shape: shape, levelDB: db)
    }

    /// The detrended LPC envelope (dB) on VowelFormants.grid. nil for a silent frame.
    static func envelope(_ frame: [Double]) -> [Double]? {
        let n = frame.count
        // Pre-emphasis and a Hamming window.
        var x = [Double](repeating: 0, count: n)
        var prev = 0.0
        for i in 0..<n {
            let w = 0.54 - 0.46 * cos(2 * .pi * Double(i) / Double(n - 1))
            x[i] = (frame[i] - 0.97 * prev) * w
            prev = frame[i]
        }
        var r = [Double](repeating: 0, count: order + 1)
        for lag in 0...order {
            var sum = 0.0
            for i in lag..<n { sum += x[i] * x[i - lag] }
            r[lag] = sum
        }
        guard r[0] > 1e-12 else { return nil }
        r[0] *= 1.0001  // a touch of white-noise conditioning
        // Levinson-Durbin.
        var a = [Double](repeating: 0, count: order + 1)
        a[0] = 1
        var err = r[0]
        for i in 1...order {
            var acc = r[i]
            for j in 1..<i { acc += a[j] * r[i - j] }
            let k = -acc / err
            var next = a
            for j in 1..<i { next[j] = a[j] + k * a[i - j] }
            next[i] = k
            a = next
            err *= (1 - k * k)
            guard err > 0 else { return nil }
        }
        let env = VowelFormants.grid.map { g -> Double in
            let w = 2 * .pi * g / rate
            var re = 0.0, im = 0.0
            for k in 0...order {
                re += a[k] * cos(Double(k) * w)
                im -= a[k] * sin(Double(k) * w)
            }
            return -10 * log10(max(re * re + im * im, 1e-24))
        }
        return VowelFormants.detrended(env)
    }
}

/// The analysed mouth for a whole reply, looked up by play time.
public struct MouthTrack: Sendable, Equatable {
    public private(set) var keyframes: [MouthKeyframe] = []
    public private(set) var finished = false
    private var analyzer = LipSyncAnalyzer()

    public init() {}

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
        let open = a.shape.open + (b.shape.open - a.shape.open) * k
        let mouth = k < 0.5 ? a.shape.mouth : b.shape.mouth
        if open <= 0.001 { return .closed }
        return MouthShape(mouth: mouth == .closed ? (k < 0.5 ? b.shape.mouth : a.shape.mouth) : mouth, open: open)
    }

    /// Seconds of audio analysed so far.
    public var duration: TimeInterval { keyframes.last?.time ?? 0 }
}

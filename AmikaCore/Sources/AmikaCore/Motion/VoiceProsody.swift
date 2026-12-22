import Foundation

/// How her voice moves over one line, measured from its audio (docs/briefs/voice-motion.md step 4): how loud and how
/// high she is every 10 ms, each against her own usual in that line. Her brows, head and hands follow it
/// (VoicePerformance). Pure arithmetic on samples, no model; it reads the whole line at once, so call it off the main
/// thread when the audio is ready, before the line plays.
public struct VoiceProsody: Sendable, Equatable {
    /// Between two values.
    public static let step: TimeInterval = 0.01
    /// The pitch looked for, Hz: low voices to high ones.
    static let pitchRange: ClosedRange<Double> = 75...450
    /// The rate the pitch is read at, or just above: a voice's pitch needs no more.
    static let workingRate = 8000.0
    static let window: TimeInterval = 0.04
    /// A frame is voiced when it repeats itself at least this well one pitch period on (0...1).
    static let voicedOver = 0.55
    /// The shortest period within this share of the best match wins, so a doubled period is not read as a low voice.
    static let octaveShare = 0.88
    /// Loudness from `floor` dB under her loud moments (0) up to them (1).
    static let floor = 35.0
    /// This many semitones from her middle pitch is all the way up or down.
    static let semitones = 6.0

    /// When the first value is, on the director's clock (0 as measured; SpeechPlan moves it to the audio's start).
    public var start: TimeInterval
    /// 0 (silent) ... 1 (her loud moments in this line).
    public var loudness: [Double]
    /// -1 (low for her) ... 1 (high), smooth; carried across the unvoiced stretches between.
    public var pitch: [Double]
    /// The share of the line that is voiced; under a few hundredths the pitch says nothing (a whisper, noise).
    public var voiced: Double

    public init(start: TimeInterval = 0, loudness: [Double], pitch: [Double], voiced: Double = 1) {
        self.start = start
        self.loudness = loudness
        self.pitch = pitch
        self.voiced = voiced
    }

    /// Measures 16-bit samples at `rate` (one channel).
    public static func measure(_ samples: [Int16], rate: Double) -> VoiceProsody? {
        measure(samples.map { Float($0) / 32768 }, rate: rate)
    }

    /// Nil: too short to say anything (under a tenth of a second), or silent.
    public static func measure(_ samples: [Float], rate: Double) -> VoiceProsody? {
        guard rate >= 6000, Double(samples.count) >= rate / 10 else { return nil }
        // Averaged down to about 8 kHz: a cheap low pass, enough for the pitch.
        let k = max(1, Int(rate / workingRate))
        let low = rate / Double(k)
        var x = [Float](repeating: 0, count: samples.count / k)
        for i in x.indices {
            var sum: Float = 0
            for j in 0..<k { sum += samples[i * k + j] }
            x[i] = sum / Float(k)
        }
        let size = Int(window * low), shortest = Int(low / pitchRange.upperBound), longest = Int(low / pitchRange.lowerBound)
        let frames = Int(Double(x.count) / low / step)
        var level = [Double](repeating: -120, count: frames)
        var hertz = [Double](repeating: 0, count: frames)
        var match = [Double](repeating: 0, count: longest + 2)
        x.withUnsafeBufferPointer { x in
            for f in 0..<frames {
                // The window's middle is the frame's own time.
                let from = Int((Double(f) + 0.5) * step * low) - size / 2
                var power: Float = 0
                for i in max(0, from)..<max(0, min(x.count, from + size)) { power += x[i] * x[i] }
                level[f] = 10 * log10(Double(power) / Double(size) + 1e-12)
                guard level[f] > -55, from >= 0, from + size + longest + 1 < x.count else { continue }
                var later: Float = 0
                for i in from + shortest..<(from + shortest + size) { later += x[i] * x[i] }
                var best = 0.0
                for lag in shortest...longest + 1 {
                    var dot: Float = 0
                    for i in from..<(from + size) { dot += x[i] * x[i + lag] }
                    match[lag] = Double(dot) / (Double(power) * Double(max(later, 1e-9))).squareRoot()
                    if lag <= longest { best = max(best, match[lag]) }
                    later += x[from + lag + size] * x[from + lag + size] - x[from + lag] * x[from + lag]
                }
                guard best >= voicedOver else { continue }
                for lag in (shortest + 1)...longest where match[lag] >= octaveShare * best
                    && match[lag] >= match[lag - 1] && match[lag] >= match[lag + 1] {
                    // The peak between samples, by a parabola through the three around it.
                    let a = match[lag - 1], b = match[lag], c = match[lag + 1], bend = a - 2 * b + c
                    hertz[f] = low / (Double(lag) + (bend < 0 ? 0.5 * (a - c) / bend : 0))
                    break
                }
            }
        }
        let loud = level.sorted()[Int(0.95 * Double(frames - 1))]
        guard loud > -55 else { return nil }
        let loudness = smooth(level.map { min(1, max(0, 1 + ($0 - loud) / floor)) }, over: 3)
        return VoiceProsody(loudness: loudness, pitch: contour(hertz),
                            voiced: Double(hertz.filter { $0 > 0 }.count) / Double(frames))
    }

    /// Hertz (0: unvoiced) as -1...1 about her middle pitch: stray readings dropped, gaps bridged, smoothed over 70 ms.
    static func contour(_ hertz: [Double]) -> [Double] {
        let known = hertz.filter { $0 > 0 }.sorted()
        guard known.count >= 5 else { return [Double](repeating: 0, count: hertz.count) }
        let middle = known[known.count / 2]
        var points: [(at: Int, value: Double)] = []
        for i in hertz.indices where hertz[i] > 0 {
            // The middle of the five around it: one wrong octave among them does not show.
            let near = hertz[max(0, i - 2)...min(hertz.count - 1, i + 2)].filter { $0 > 0 }.sorted()
            guard near.count >= 3 else { continue }
            points.append((i, min(1, max(-1, 12 * log2(near[near.count / 2] / middle) / semitones))))
        }
        guard let first = points.first, let last = points.last else { return [Double](repeating: 0, count: hertz.count) }
        var out = [Double](repeating: 0, count: hertz.count)
        for i in 0...first.at { out[i] = first.value }
        for i in last.at..<hertz.count { out[i] = last.value }
        for (a, b) in zip(points, points.dropFirst()) {
            for i in a.at...b.at { out[i] = a.value + (b.value - a.value) * Double(i - a.at) / Double(b.at - a.at) }
        }
        return smooth(out, over: 7)
    }

    /// A running mean over `count` values, centred.
    static func smooth(_ x: [Double], over count: Int) -> [Double] {
        let half = count / 2
        return x.indices.map { i in
            let part = x[max(0, i - half)...min(x.count - 1, i + half)]
            return part.reduce(0, +) / Double(part.count)
        }
    }

    public func loudness(at t: TimeInterval) -> Double { Self.read(loudness, (t - start) / Self.step - 0.5) ?? 0 }
    public func pitch(at t: TimeInterval) -> Double { Self.read(pitch, (t - start) / Self.step - 0.5) ?? 0 }

    /// The mean loudness and the highest pitch between two times.
    func over(_ from: TimeInterval, _ to: TimeInterval) -> (loudness: Double, pitch: Double) {
        let a = max(0, Int((from - start) / Self.step)), b = min(loudness.count, Int((to - start) / Self.step) + 1)
        guard a < b else { return (0, 0) }
        return (loudness[a..<b].reduce(0, +) / Double(b - a), pitch[a..<b].max() ?? 0)
    }

    /// Between two values, a straight line; past the ends, nil.
    private static func read(_ x: [Double], _ at: Double) -> Double? {
        guard at > -1, at < Double(x.count), !x.isEmpty else { return nil }
        let i = Int(max(0, at)), f = max(0, at) - Double(i)
        return x[i] + (x[min(x.count - 1, i + 1)] - x[i]) * f
    }
}

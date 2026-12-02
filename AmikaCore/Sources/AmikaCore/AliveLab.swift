import Foundation

// Amika Lab check for alive Amika (D-27, docs/LAB.md "Alive Amika"): she talks for 10 s with lip-sync on a synthetic,
// muted test voice while the screen draws her; the Lab records the gap between drawn frames (ms) and the app's CPU
// (process user + system time over wall time, % of one core). No spec budget: reported as Measured.

public struct AliveLabRun: Sendable, Equatable {
    public static let duration: TimeInterval = 10
    /// Frames closer than this are the same frame seen twice (SwiftUI may evaluate a body more than once).
    static let duplicate: TimeInterval = 0.002

    public let device: LabDevice
    public private(set) var frameTimes: [TimeInterval] = []

    public init(device: LabDevice) {
        self.device = device
    }

    /// The player drew a frame at `t` (seconds, monotonic).
    public mutating func frame(at t: TimeInterval) {
        if let last = frameTimes.last, t - last < Self.duplicate { return }
        frameTimes.append(t)
    }

    /// Gaps between frames in ms (the first frame has no gap).
    public var intervalsMs: [Double] {
        zip(frameTimes, frameTimes.dropFirst()).map { ($1 - $0) * 1000 }
    }

    /// The two results. `cpuSeconds`/`wallSeconds` come from getrusage and a monotonic clock around the run.
    public func results(cpuSeconds: Double?, wallSeconds: Double, at now: TimeInterval) -> [LabResult] {
        let frameCheck: LabCheck = device == .phone ? .aliveFramePhone : .aliveFrameWatch
        let cpuCheck: LabCheck = device == .phone ? .aliveCPUPhone : .aliveCPUWatch
        let cpu = cpuSeconds.flatMap { wallSeconds > 0 && $0 >= 0 ? $0 / wallSeconds * 100 : nil }
        return [
            LabResult.timings(frameCheck, intervalsMs, at: now),
            LabResult.number(cpuCheck, cpu, samples: frameTimes.count, at: now),
        ]
    }

    /// A speech-like test voice: syllables of the five vowels with a loudness envelope, 24 kHz mono PCM16 (the format
    /// her voice arrives in). Played muted by the Lab; only the lip-sync reads it.
    public static func testVoice(seconds: Double = duration, f0: Double = 210) -> Data {
        let rate = Double(AudioFormat.sampleRate)
        let n = Int(rate * seconds)
        let vowels: [(Double, Double, Double)] = [(850, 1_400, 2_900), (320, 2_800, 3_400), (380, 1_550, 2_800),
                                                  (560, 2_350, 3_000), (560, 950, 2_800)]
        var out = Data(capacity: n * 2)
        var phase = 0.0
        var prevSource = 0.0
        // Three resonators' state.
        var y1 = [0.0, 0.0, 0.0], y2 = [0.0, 0.0, 0.0]
        let syllable = 0.22
        for i in 0..<n {
            let t = Double(i) / rate
            let index = Int(t / syllable)
            let formants = vowels[index % vowels.count]
            let within = (t - Double(index) * syllable) / syllable
            // A syllable: rise, hold, fall, short gap.
            let env = within < 0.15 ? within / 0.15 : within < 0.7 ? 1 : within < 0.85 ? (0.85 - within) / 0.15 : 0
            phase += f0 / rate
            if phase >= 1 { phase -= 1 }
            let source = phase < 0.6 ? pow(sin(.pi * phase / 0.6), 2) : 0
            var x = source - prevSource
            prevSource = source
            for (k, (f, bw)) in [(formants.0, 90.0), (formants.1, 110.0), (formants.2, 150.0)].enumerated() {
                let r = exp(-.pi * bw / rate)
                let c = 2 * r * cos(2 * .pi * f / rate)
                let d = -r * r
                let y = (1 - c - d) * x + c * y1[k] + d * y2[k]
                y2[k] = y1[k]
                y1[k] = y
                x = y
            }
            let sample = Int16(max(-32_767, min(32_767, (x * env * 4 * 32_767).rounded())))
            withUnsafeBytes(of: sample.littleEndian) { out.append(contentsOf: $0) }
        }
        return out
    }
}

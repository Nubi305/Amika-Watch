import Foundation
#if canImport(Accelerate)
import Accelerate
#endif

// Smart Turn v3.2's input on the phone (docs/briefs/voice-turns.md item 1): the same features as
// amika-brain/amika_brain/smart_turn.py, which matches Whisper's feature extractor (transformers 4.57.1) to 1e-6. The
// turn's last 8 s of 16 kHz audio, zeros in front when shorter, scaled to zero mean and unit variance; an 80-bin
// Slaney log-mel of 25 ms Hann windows every 10 ms (centred, reflect-padded), log10 floored 8 below the peak, then
// (x + 4) / 4; 800 frames. Plain Swift (the Linux tests); Accelerate's matrix product on Apple platforms.

public enum SmartTurnFeatures {
    public static let sampleRate = 16_000
    public static let seconds = 8
    public static let nFFT = 400
    public static let hop = 160
    public static let mels = 80
    public static let frames = 800
    static let bins = nFFT / 2 + 1

    /// Row-major [80][800] (the model's [1, 80, 800] input) from little-endian 16-bit PCM at 16 kHz.
    public static func logMel(pcm16 data: Data) -> [Float] {
        var audio = [Float](repeating: 0, count: data.count / 2)
        data.withUnsafeBytes { raw in
            for i in 0..<audio.count {
                audio[i] = Float(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))) / 32_768
            }
        }
        return logMel(audio)
    }

    /// Row-major [80][800] from float audio in -1...1 at 16 kHz.
    public static func logMel(_ audio: [Float]) -> [Float] {
        let keep = seconds * sampleRate
        var x = [Double](repeating: 0, count: keep)
        let tail = audio.suffix(keep)
        for (i, v) in tail.enumerated() { x[keep - tail.count + i] = Double(v) }
        let mean = x.reduce(0, +) / Double(keep)
        let variance = x.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(keep)
        let scale = 1 / (variance + 1e-7).squareRoot()
        // reflect padding by nFFT / 2 each side (numpy's "reflect": the edge sample is not repeated)
        let half = nFFT / 2
        var padded = [Float](repeating: 0, count: keep + nFFT)
        for i in 0..<padded.count {
            var j = i - half
            if j < 0 { j = -j }
            if j >= keep { j = 2 * (keep - 1) - j }
            padded[i] = Float((x[j] - mean) * scale)
        }
        let allFrames = 1 + (padded.count - nFFT) / hop  // 801; the last is dropped, as Whisper does
        // windowed frames [allFrames][nFFT]
        var framed = [Float](repeating: 0, count: allFrames * nFFT)
        for f in 0..<allFrames {
            for n in 0..<nFFT { framed[f * nFFT + n] = padded[f * hop + n] * Tables.window[n] }
        }
        let re = product(framed, Tables.cos, rows: allFrames, inner: nFFT, cols: bins)
        let im = product(framed, Tables.sin, rows: allFrames, inner: nFFT, cols: bins)
        var power = [Float](repeating: 0, count: allFrames * bins)
        for i in 0..<power.count { power[i] = re[i] * re[i] + im[i] * im[i] }
        let mel = product(power, Tables.filters, rows: allFrames, inner: bins, cols: mels)  // [allFrames][mels]
        var out = [Float](repeating: 0, count: mels * frames)
        var peak = -Float.infinity
        for m in 0..<mels {
            for f in 0..<frames {
                let v = log10(max(mel[f * mels + m], 1e-10))
                out[m * frames + f] = v
                peak = max(peak, v)
            }
        }
        for i in 0..<out.count { out[i] = (max(out[i], peak - 8) + 4) / 4 }
        return out
    }

    /// [rows][inner] x [inner][cols], row-major.
    static func product(_ a: [Float], _ b: [Float], rows: Int, inner: Int, cols: Int) -> [Float] {
        var c = [Float](repeating: 0, count: rows * cols)
        #if canImport(Accelerate)
        vDSP_mmul(a, 1, b, 1, &c, 1, vDSP_Length(rows), vDSP_Length(cols), vDSP_Length(inner))
        #else
        a.withUnsafeBufferPointer { a in
            b.withUnsafeBufferPointer { b in
                c.withUnsafeMutableBufferPointer { c in
                    for r in 0..<rows {
                        for k in 0..<inner {
                            let v = a[r * inner + k]
                            if v == 0 { continue }
                            let row = k * cols
                            let out = r * cols
                            for j in 0..<cols { c[out + j] += v * b[row + j] }
                        }
                    }
                }
            }
        }
        #endif
        return c
    }

    enum Tables {
        /// Periodic Hann.
        static let window: [Float] = (0..<nFFT).map { Float(0.5 - 0.5 * Foundation.cos(2 * Double.pi * Double($0) / Double(nFFT))) }
        /// [nFFT][bins] DFT tables.
        static let cos: [Float] = table { Foundation.cos($0) }
        static let sin: [Float] = table { -Foundation.sin($0) }
        static func table(_ f: (Double) -> Double) -> [Float] {
            var t = [Float](repeating: 0, count: nFFT * bins)
            for n in 0..<nFFT {
                for k in 0..<bins {
                    // n * k reduced mod nFFT keeps the angle small, so Double rounding stays tiny
                    t[n * bins + k] = Float(f(2 * Double.pi * Double((n * k) % nFFT) / Double(nFFT)))
                }
            }
            return t
        }

        /// [bins][mels] Slaney mel filters, 0 to 8 kHz, area-normalised (librosa's, as Whisper uses).
        static let filters: [Float] = {
            func hzToMel(_ f: Double) -> Double { f >= 1000 ? 15 + 27 * log(f / 1000) / log(6.4) : 3 * f / 200 }
            func melToHz(_ m: Double) -> Double { m >= 15 ? 1000 * exp(log(6.4) * (m - 15) / 27) : 200 * m / 3 }
            let nyquist = Double(sampleRate) / 2
            let top = hzToMel(nyquist)
            let edges = (0..<(mels + 2)).map { melToHz(top * Double($0) / Double(mels + 1)) }
            var out = [Float](repeating: 0, count: bins * mels)
            for b in 0..<bins {
                let hz = nyquist * Double(b) / Double(bins - 1)
                for m in 0..<mels {
                    let down = (hz - edges[m]) / (edges[m + 1] - edges[m])
                    let up = (edges[m + 2] - hz) / (edges[m + 2] - edges[m + 1])
                    let weight = max(0, min(down, up)) * 2 / (edges[m + 2] - edges[m])
                    out[b * mels + m] = Float(weight)
                }
            }
            return out
        }()
    }
}

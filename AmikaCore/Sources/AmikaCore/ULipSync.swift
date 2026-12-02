import Foundation

// MFCC vowel matching, ported from uLipSync (https://github.com/hecomi/uLipSync, Runtime/Core/Algorithm.cs,
// LipSyncJob.cs and Profile.cs) to pure Swift so it builds on Linux (no Accelerate). The apps may later swap the FFT for
// vDSP; the numbers must stay the same.
//
// Port notes (what differs from uLipSync's defaults, and why):
// - Input: our analyser already averages 24 kHz down to 12 kHz, so the analysis rate is 12 kHz with a 512-sample frame
//   (42.7 ms) instead of 16 kHz and 1,024 samples (64 ms): a shorter frame keeps the mouth closer to the sound and is
//   cheaper on the Watch. uLipSync's 149-tap low-pass before downsampling is replaced by that pair average.
// - FFT: iterative radix-2 with precomputed twiddles instead of the recursive one; same magnitude spectrum (checked
//   against a plain DFT in ULipSyncTests).
// - Profile: same shape (12 MFCCs per phoneme, averaged calibration frames, L2 distance, optional standardization),
//   stored as JSON-compatible Codable instead of a Unity ScriptableObject. uLipSync's sample profiles are not copied.
//
// uLipSync's license:
//
// The MIT License (MIT)
//
// Copyright (c) 2021 hecomi
//
// Permission is hereby granted, free of charge, to any person obtaining a copy of
// this software and associated documentation files (the "Software"), to deal in
// the Software without restriction, including without limitation the rights to
// use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
// the Software, and to permit persons to whom the Software is furnished to do so,
// subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
// FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
// COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
// IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
// CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

public enum ULipSync {
    public static let mfccCount = 12
    public static let melChannels = 30
    public static let frameSamples = 512
    public static let sampleRate = 12_000.0

    /// The 12 MFCCs of one frame (`frameSamples` long, at `sampleRate`), as uLipSync computes them: pre-emphasis 0.97,
    /// Hamming window, peak-normalised, FFT magnitude, mel filter bank, 10 log10, DCT-II, coefficients 1...12.
    public static func mfcc(_ frame: [Double], sampleRate: Double = sampleRate) -> [Double] {
        guard frame.count >= 2 else { return [Double](repeating: 0, count: mfccCount) }
        let plan = frame.count == frameSamples && sampleRate == Self.sampleRate
            ? defaultPlan : Plan(size: frame.count, sampleRate: sampleRate)
        return plan.mfcc(frame)
    }

    static let defaultPlan = Plan(size: frameSamples, sampleRate: sampleRate)

    /// Everything that depends only on the frame size and rate, computed once: window, FFT twiddles and bit reversal,
    /// mel filter weights, DCT cosines.
    struct Plan: Sendable {
        let size: Int
        let fftSize: Int
        let window: [Double]
        let bitReverse: [Int]
        let cosTable: [Double]
        let sinTable: [Double]
        /// Per mel channel: first spectrum bin and its weights.
        let mel: [(first: Int, weights: [Double])]
        /// dct[i][j] for the coefficients 1...mfccCount only (0 is never used).
        let dct: [[Double]]

        init(size: Int, sampleRate: Double) {
            self.size = size
            var n = 1
            while n < size { n <<= 1 }
            fftSize = n
            window = (0..<size).map { 0.54 - 0.46 * cos(2 * .pi * Double($0) / Double(size - 1)) }
            var bits = 0
            while 1 << bits < n { bits += 1 }
            bitReverse = (0..<n).map { i in
                var r = 0
                for b in 0..<bits where i & (1 << b) != 0 { r |= 1 << (bits - 1 - b) }
                return r
            }
            cosTable = (0..<(n / 2)).map { cos(-2 * .pi * Double($0) / Double(n)) }
            sinTable = (0..<(n / 2)).map { sin(-2 * .pi * Double($0) / Double(n)) }
            // uLipSync's triangular filters over the first half of the spectrum, each divided by half its width.
            let fMax = sampleRate / 2
            let nMax = n / 2
            let df = fMax / Double(nMax)
            let dMel = ULipSync.toMel(fMax) / Double(melChannels + 1)
            mel = (0..<melChannels).map { c in
                let fBegin = ULipSync.toHz(dMel * Double(c))
                let fCenter = ULipSync.toHz(dMel * Double(c + 1))
                let fEnd = ULipSync.toHz(dMel * Double(c + 2))
                let iBegin = Int((fBegin / df).rounded(.up))
                let iCenter = Int((fCenter / df).rounded())
                let iEnd = min(Int((fEnd / df).rounded(.down)), n - 1)
                guard iBegin + 1 <= iEnd else { return (0, []) }
                let weights = ((iBegin + 1)...iEnd).map { i -> Double in
                    let f = df * Double(i)
                    let a = i < iCenter ? (f - fBegin) / (fCenter - fBegin) : (fEnd - f) / (fEnd - fCenter)
                    return a / ((fEnd - fBegin) * 0.5)
                }
                return (iBegin + 1, weights)
            }
            let a = Double.pi / Double(melChannels)
            dct = (1...mfccCount).map { i in (0..<melChannels).map { j in cos((Double(j) + 0.5) * Double(i) * a) } }
        }

        func mfcc(_ frame: [Double]) -> [Double] {
            // Pre-emphasis, window, peak normalisation, into the bit-reversed FFT input.
            var data = [Double](repeating: 0, count: size)
            data[0] = frame[0] * window[0]
            var peak = abs(data[0])
            for i in 1..<size {
                let v = (frame[i] - 0.97 * frame[i - 1]) * window[i]
                data[i] = v
                peak = max(peak, abs(v))
            }
            let scale = peak > 1e-9 ? 1 / peak : 1
            var re = [Double](repeating: 0, count: fftSize)
            var im = [Double](repeating: 0, count: fftSize)
            for i in 0..<size { re[bitReverse[i]] = data[i] * scale }
            // Iterative radix-2.
            var length = 2
            while length <= fftSize {
                let half = length / 2, step = fftSize / length
                var start = 0
                while start < fftSize {
                    for k in 0..<half {
                        let wr = cosTable[k * step], wi = sinTable[k * step]
                        let a = start + k, b = a + half
                        let tr = re[b] * wr - im[b] * wi
                        let ti = re[b] * wi + im[b] * wr
                        re[b] = re[a] - tr
                        im[b] = im[a] - ti
                        re[a] += tr
                        im[a] += ti
                    }
                    start += length
                }
                length <<= 1
            }
            var logMel = [Double](repeating: 0, count: melChannels)
            for (c, filter) in mel.enumerated() {
                var sum = 0.0
                for (k, w) in filter.weights.enumerated() {
                    let i = filter.first + k
                    sum += w * (re[i] * re[i] + im[i] * im[i]).squareRoot()
                }
                logMel[c] = 10 * log10(max(sum, 1e-12))
            }
            return dct.map { row in
                var sum = 0.0
                for j in 0..<melChannels { sum += row[j] * logMel[j] }
                return sum
            }
        }
    }

    // The straightforward versions, kept for the tests that check the plan against them.

    /// |FFT| of a real frame, zero-padded to a power of two (naive DFT; reference only).
    static func magnitudeReference(_ x: [Double]) -> [Double] {
        var n = 1
        while n < x.count { n <<= 1 }
        return (0..<n).map { k in
            var re = 0.0, im = 0.0
            for (t, v) in x.enumerated() {
                let a = -2 * Double.pi * Double(k * t % n) / Double(n)
                re += v * cos(a)
                im += v * sin(a)
            }
            return (re * re + im * im).squareRoot()
        }
    }

    /// uLipSync's MFCC written plainly from its Algorithm.cs steps (reference only).
    static func mfccReference(_ frame: [Double], sampleRate: Double) -> [Double] {
        let n = frame.count
        var data = frame
        for i in stride(from: n - 1, through: 1, by: -1) { data[i] = frame[i] - 0.97 * frame[i - 1] }
        for i in 0..<n { data[i] *= 0.54 - 0.46 * cos(2 * .pi * Double(i) / Double(n - 1)) }
        let peak = data.reduce(0) { max($0, abs($1)) }
        if peak > 1e-9 { for i in 0..<n { data[i] /= peak } }
        let spectrum = magnitudeReference(data)
        let fMax = sampleRate / 2
        let nMax = spectrum.count / 2
        let df = fMax / Double(nMax)
        let dMel = toMel(fMax) / Double(melChannels + 1)
        var mel = (0..<melChannels).map { c -> Double in
            let fBegin = toHz(dMel * Double(c)), fCenter = toHz(dMel * Double(c + 1)), fEnd = toHz(dMel * Double(c + 2))
            let iBegin = Int((fBegin / df).rounded(.up)), iCenter = Int((fCenter / df).rounded())
            let iEnd = min(Int((fEnd / df).rounded(.down)), spectrum.count - 1)
            var sum = 0.0
            if iBegin + 1 <= iEnd {
                for i in (iBegin + 1)...iEnd {
                    let f = df * Double(i)
                    var a = i < iCenter ? (f - fBegin) / (fCenter - fBegin) : (fEnd - f) / (fEnd - fCenter)
                    a /= (fEnd - fBegin) * 0.5
                    sum += a * spectrum[i]
                }
            }
            return sum
        }
        for i in 0..<mel.count { mel[i] = 10 * log10(max(mel[i], 1e-12)) }
        let a = Double.pi / Double(mel.count)
        return (1...mfccCount).map { i in
            var sum = 0.0
            for j in 0..<mel.count { sum += mel[j] * cos((Double(j) + 0.5) * Double(i) * a) }
            return sum
        }
    }

    static func toMel(_ hz: Double) -> Double { 1_127 * log(hz / 700 + 1) }
    static func toHz(_ mel: Double) -> Double { 700 * (exp(mel / 1_127) - 1) }
}

/// The phonemes a profile tells apart (uLipSync's usual set): five vowels and N (nasal, mouth nearly shut).
public enum LipPhoneme: String, Codable, Sendable, CaseIterable {
    case a = "A", i = "I", u = "U", e = "E", o = "O", n = "N"

    /// The mouth shape it shows; N shows the closed mouth.
    public var mouth: AliveMouth {
        switch self {
        case .a: .a
        case .i: .i
        case .u: .u
        case .e: .e
        case .o: .o
        case .n: .closed
        }
    }
}

/// A voice's profile: the average MFCCs of each phoneme in that voice (uLipSync Profile). Matching a frame = the
/// nearest average by L2 distance; scores are uLipSync's 10^-distance, normalised to sum to 1.
public struct LipSyncProfile: Codable, Sendable, Equatable {
    public struct Entry: Codable, Sendable, Equatable {
        public var phoneme: LipPhoneme
        public var mfcc: [Double]
    }

    public var name: String
    public var entries: [Entry]
    /// uLipSync's optional standardization (per-coefficient mean and standard deviation over all calibration frames).
    public var means: [Double]?
    public var standardDeviations: [Double]?

    public init(name: String, entries: [Entry], means: [Double]? = nil, standardDeviations: [Double]? = nil) {
        self.name = name
        self.entries = entries
        self.means = means
        self.standardDeviations = standardDeviations
    }

    /// A profile from calibration frames (MFCCs) per phoneme: each phoneme's average. With `standardize`, also the
    /// means and standard deviations used to weigh the coefficients equally.
    public static func calibrate(name: String, frames: [LipPhoneme: [[Double]]], standardize: Bool = false) -> LipSyncProfile {
        let count = ULipSync.mfccCount
        var entries: [Entry] = []
        var all: [[Double]] = []
        for phoneme in LipPhoneme.allCases {
            guard let list = frames[phoneme], !list.isEmpty else { continue }
            var mean = [Double](repeating: 0, count: count)
            for f in list { for k in 0..<count { mean[k] += f[k] / Double(list.count) } }
            entries.append(Entry(phoneme: phoneme, mfcc: mean))
            all += list
        }
        guard standardize, !all.isEmpty else { return LipSyncProfile(name: name, entries: entries) }
        var means = [Double](repeating: 0, count: count)
        for f in all { for k in 0..<count { means[k] += f[k] / Double(all.count) } }
        var sd = [Double](repeating: 0, count: count)
        for f in all { for k in 0..<count { sd[k] += (f[k] - means[k]) * (f[k] - means[k]) / Double(all.count) } }
        return LipSyncProfile(name: name, entries: entries, means: means, standardDeviations: sd.map { max($0.squareRoot(), 1e-6) })
    }

    /// The private catalog's data asset holding a profile calibrated on her voice (Studio's `amika-studio lipsync`
    /// writes it); the players fall back to `default` without it.
    public static let assetName = "amika_lipsync_profile"

    public enum Problem: Error, Equatable {
        case notJSON
        case invalid(String)
    }

    /// Decodes and checks a profile: at least one entry, 12 finite MFCCs each, and means with standard deviations
    /// (both or neither, 12 each, deviations above 0). A profile the analyser cannot use is rejected whole.
    public static func decode(_ data: Data) throws -> LipSyncProfile {
        let profile: LipSyncProfile
        do {
            profile = try JSONDecoder().decode(LipSyncProfile.self, from: data)
        } catch {
            throw Problem.notJSON
        }
        let n = ULipSync.mfccCount
        guard !profile.entries.isEmpty else { throw Problem.invalid("entries") }
        for entry in profile.entries where entry.mfcc.count != n || !entry.mfcc.allSatisfy({ $0.isFinite }) {
            throw Problem.invalid("entries.\(entry.phoneme.rawValue)")
        }
        switch (profile.means, profile.standardDeviations) {
        case (nil, nil):
            break
        case let (means?, sd?):
            guard means.count == n, sd.count == n, means.allSatisfy({ $0.isFinite }), sd.allSatisfy({ $0.isFinite && $0 > 0 }) else {
                throw Problem.invalid("standardization")
            }
        default:
            throw Problem.invalid("standardization")
        }
        return profile
    }

    /// Scores per entry (sum 1), in `entries` order.
    public func scores(_ mfcc: [Double]) -> [Double] {
        let n = Double(mfcc.count)
        let raw = entries.map { entry -> Double in
            var d = 0.0
            for k in 0..<mfcc.count {
                let m = means?[k] ?? 0, s = standardDeviations?[k] ?? 1
                let x = (mfcc[k] - m) / s, y = (entry.mfcc[k] - m) / s
                d += (x - y) * (x - y)
            }
            return pow(10, -(d / n).squareRoot())
        }
        let sum = raw.reduce(0, +)
        return raw.map { sum > 0 ? $0 / sum : 0 }
    }

    /// The best-matching phoneme.
    public func match(_ mfcc: [Double]) -> LipPhoneme? {
        let s = scores(mfcc)
        guard let best = s.indices.max(by: { s[$0] < s[$1] }) else { return nil }
        return entries[best].phoneme
    }

    /// The default profile until one is calibrated on her voice: averages of the five vowels synthesised by
    /// LipSyncTests' VowelSynth (source-filter, pitch 150...290 Hz, formants scaled 0.95 / 1.0 / 1.05), standardized.
    /// Not her voice and not the Kokoro stand-in (installing Kokoro was refused in the build container): a profile from
    /// a real voice replaces it (LipSyncProfile.calibrate). No N entry: nothing nasal was synthesised.
    /// LipSyncTests.defaultProfileIsTheSyntheticCalibration recomputes it.
    public static let `default` = LipSyncProfile(
        name: "synthetic-vowels-1",
        entries: [
            .init(phoneme: .a, mfcc: [117.0813, -63.6581, -57.5599, -23.5850, -12.0100, -17.8346, -17.5842, -8.4944, -16.5380, -20.5734, -8.8370, -9.2541]),
            .init(phoneme: .i, mfcc: [70.2838, 24.0003, -4.8852, -34.3322, -30.6846, -26.8105, -25.5439, -13.9970, -14.4850, -13.3894, -9.2028, -10.8755]),
            .init(phoneme: .u, mfcc: [81.2342, 7.7647, -20.1194, -27.9991, -36.5579, -33.9546, -17.4997, -7.9085, -11.2687, -11.9848, -6.8181, -8.3033]),
            .init(phoneme: .e, mfcc: [96.6611, -14.2679, -17.3059, -57.5437, -44.8208, -7.3502, -11.3965, -3.2155, 0.2364, -14.6327, -17.6447, -15.0870]),
            .init(phoneme: .o, mfcc: [113.8408, -3.2646, -57.1715, -54.2760, -25.7070, -9.4216, -6.6378, -6.8987, -6.0557, -8.3804, -12.8903, -16.2931]),
        ],
        means: [95.8202, -9.8851, -31.4084, -39.5472, -29.9561, -19.0743, -15.7324, -8.1028, -9.6222, -13.7921, -11.0786, -11.9626],
        standardDeviations: [35.6965, 34.1791, 25.4833, 17.6514, 13.7543, 14.5771, 11.3040, 10.3289, 10.7742, 10.3457, 10.4383, 9.3838]
    )
}

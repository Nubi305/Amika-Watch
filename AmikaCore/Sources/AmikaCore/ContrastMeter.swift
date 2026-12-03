// Contrast measured from pixels (WCAG 2.x): the Mac UI tests' answer to Apple's audit saying "Contrast failed" on
// text their screenshots show as dark on light pink (Mac app run 47039783714). The lead's rule: a contrast finding is
// ignored only when this measures the element's own screenshot at 4.5:1 or better, and the ratio is logged.
// .github/scripts/measure_contrast.py is the same method, for screenshots already in a CI log.
import Foundation

public enum ContrastMeter {
    /// What one element's screenshot measured.
    public struct Measurement: Sendable, Equatable {
        /// The background's relative luminance (0 black ... 1 white).
        public let background: Double
        /// The worst text line's colour, as relative luminance.
        public let text: Double
        /// The worst text line's contrast ratio against the background (1 ... 21).
        public let ratio: Double
        /// How many text lines were found.
        public let lines: Int
    }

    /// WCAG relative luminance of an sRGB colour, channels 0...255.
    public static func luminance(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Double {
        func linear(_ c: UInt8) -> Double {
            let s = Double(c) / 255
            return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    /// WCAG contrast ratio of two relative luminances.
    public static func ratio(_ a: Double, _ b: Double) -> Double {
        (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// The least ratio a pixel needs against the background to count as text ("ink"), not background noise.
    static let inkThreshold = 1.5

    /// Measures an element's screenshot: `rgb` holds width*height pixels, 3 bytes each (red, green, blue), row by row.
    /// The background is the most common colour (channels rounded to 16 levels). Pixels at least 1.5:1 from it are
    /// ink; rows with ink, touching, make one text line. Each line's text colour is the mean luminance of its
    /// farthest 5 % of ink pixels (at least 3): the glyphs' cores, not their anti-aliased edges. The result is the
    /// worst line. Nil when there is no text.
    public static func measure(width: Int, height: Int, rgb: [UInt8]) -> Measurement? {
        guard width > 0, height > 0, rgb.count >= width * height * 3 else { return nil }
        var lum = [Double](repeating: 0, count: width * height)
        var buckets: [Int: (count: Int, sum: Double)] = [:]
        for i in 0..<(width * height) {
            let r = rgb[3 * i], g = rgb[3 * i + 1], b = rgb[3 * i + 2]
            let l = luminance(r, g, b)
            lum[i] = l
            let key = (Int(r) >> 4) << 8 | (Int(g) >> 4) << 4 | (Int(b) >> 4)
            let old = buckets[key] ?? (0, 0)
            buckets[key] = (old.count + 1, old.sum + l)
        }
        guard let mode = buckets.max(by: { $0.value.count < $1.value.count || ($0.value.count == $1.value.count && $0.key > $1.key) })
        else { return nil }
        let background = mode.value.sum / Double(mode.value.count)

        // Group the rows that carry ink into lines.
        var lines: [[Double]] = []
        var current: [Double] = []
        for y in 0..<height {
            var row: [Double] = []
            for x in 0..<width {
                let l = lum[y * width + x]
                if ratio(l, background) >= inkThreshold { row.append(l) }
            }
            if row.isEmpty {
                if !current.isEmpty { lines.append(current); current = [] }
            } else {
                current += row
            }
        }
        if !current.isEmpty { lines.append(current) }
        guard !lines.isEmpty else { return nil }

        var worst: (text: Double, ratio: Double)?
        for ink in lines {
            let sorted = ink.sorted { ratio($0, background) > ratio($1, background) }
            let take = min(sorted.count, max(3, sorted.count / 20))
            let text = sorted.prefix(take).reduce(0, +) / Double(take)
            let r = ratio(text, background)
            if worst == nil || r < worst!.ratio { worst = (text, r) }
        }
        return Measurement(background: background, text: worst!.text, ratio: worst!.ratio, lines: lines.count)
    }

    /// WCAG AA: 4.5:1 for body text. The audit does not say a text's size, so large text gets no easier rule here.
    public static let required = 4.5
}

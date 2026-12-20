import Foundation

// MARK: - What her phone mind sees (docs/briefs/phone-look.md)

/// A photo as her phone mind reads it: RGB pixels and nothing else. The app decodes the person's photo on the phone
/// (ImageIO), turns it upright and draws it into plain pixels; only those pixels reach the model (MindLook). No
/// container, so no EXIF, no GPS, no capture date, no camera model, no colour profile name: a LookPixels has nowhere
/// to keep metadata (D-009, PRIVACY.md). It lives in memory for the turn and is never written to disk.
public struct LookPixels: Sendable, Equatable {
    public let width: Int
    public let height: Int
    /// width x height x 3 bytes, row by row, R G B.
    public let rgb: [UInt8]

    /// Gemma 3's vision encoder (SigLIP) reads a 896 x 896 image: llama.cpp's projector resizes to that. A photo
    /// downscaled on the phone first, so the longer side is at most this, costs the model nothing in what it sees
    /// and keeps a 48-megapixel photo (144 MB of RGB) out of her memory.
    public static let modelSide = 896

    public init?(width: Int, height: Int, rgb: [UInt8]) {
        guard width > 0, height > 0, width <= 16_384, height <= 16_384, rgb.count == width * height * 3 else { return nil }
        self.width = width
        self.height = height
        self.rgb = rgb
    }

    /// RGBA pixels (CoreGraphics' premultiplied-last, or any 4-byte layout with alpha last) to RGB. Alpha is dropped:
    /// a transparent pixel reads as the colour under it.
    public init?(width: Int, height: Int, rgba: [UInt8], bytesPerRow: Int? = nil) {
        let stride = bytesPerRow ?? width * 4
        guard width > 0, height > 0, stride >= width * 4, rgba.count >= stride * (height - 1) + width * 4 else { return nil }
        var out = [UInt8](repeating: 0, count: width * height * 3)
        for y in 0..<height {
            let row = y * stride
            for x in 0..<width {
                let i = row + x * 4
                let o = (y * width + x) * 3
                out[o] = rgba[i]
                out[o + 1] = rgba[i + 1]
                out[o + 2] = rgba[i + 2]
            }
        }
        self.init(width: width, height: height, rgb: out)
    }

    /// The size the photo is drawn at so its longer side is at most `maxSide`, aspect kept; never upscaled.
    public static func fittedSize(width: Int, height: Int, maxSide: Int = modelSide) -> (width: Int, height: Int) {
        let longer = max(width, height)
        guard longer > maxSide, maxSide > 0 else { return (width, height) }
        let scale = Double(maxSide) / Double(longer)
        return (max(1, Int((Double(width) * scale).rounded())), max(1, Int((Double(height) * scale).rounded())))
    }

    /// This image with its longer side at most `maxSide` (an area average: every source pixel counts once, so a
    /// fine pattern does not alias). The same image when it is already small enough.
    public func downscaled(maxSide: Int = modelSide) -> LookPixels {
        let (w, h) = Self.fittedSize(width: width, height: height, maxSide: maxSide)
        guard w != width || h != height else { return self }
        var out = [UInt8](repeating: 0, count: w * h * 3)
        let sx = Double(width) / Double(w)
        let sy = Double(height) / Double(h)
        for y in 0..<h {
            let y0 = Int((Double(y) * sy).rounded(.down))
            let y1 = max(y0 + 1, min(height, Int((Double(y + 1) * sy).rounded(.up))))
            for x in 0..<w {
                let x0 = Int((Double(x) * sx).rounded(.down))
                let x1 = max(x0 + 1, min(width, Int((Double(x + 1) * sx).rounded(.up))))
                var r = 0, g = 0, b = 0
                for yy in y0..<y1 {
                    var i = (yy * width + x0) * 3
                    for _ in x0..<x1 {
                        r += Int(rgb[i]); g += Int(rgb[i + 1]); b += Int(rgb[i + 2])
                        i += 3
                    }
                }
                let n = (y1 - y0) * (x1 - x0)
                let o = (y * w + x) * 3
                out[o] = UInt8((r + n / 2) / n)
                out[o + 1] = UInt8((g + n / 2) / n)
                out[o + 2] = UInt8((b + n / 2) / n)
            }
        }
        return LookPixels(width: w, height: h, rgb: out)!
    }

    /// Mean brightness, 0...1 (Rec. 601 luma): the Bridge's too-dark check (bridge/vision.py DARK_THRESHOLD) reads the
    /// same number.
    public var brightness: Double {
        guard !rgb.isEmpty else { return 0 }
        var sum = 0.0
        var i = 0
        while i + 2 < rgb.count {
            sum += 0.299 * Double(rgb[i]) + 0.587 * Double(rgb[i + 1]) + 0.114 * Double(rgb[i + 2])
            i += 3
        }
        return sum / Double(width * height) / 255
    }
}

/// Made-up pictures drawn from shapes, for tests, the bench and the UI tests' seeded states: never a photo of anyone
/// (the lead's rule for fixtures). Each has the words a model that sees it should use.
public enum LookMadeUp {
    /// A sunny meadow: a blue sky over green grass, a yellow sun top right. 640 x 480.
    public static func meadow(width: Int = 640, height: Int = 480) -> LookPixels {
        var rgb = [UInt8](repeating: 0, count: width * height * 3)
        let horizon = height * 3 / 5
        let sun = (x: Double(width) * 0.75, y: Double(height) * 0.22, r: Double(min(width, height)) * 0.12)
        for y in 0..<height {
            for x in 0..<width {
                let o = (y * width + x) * 3
                var c: (UInt8, UInt8, UInt8) = y < horizon ? (74, 144, 217) : (60, 154, 60)
                let dx = Double(x) - sun.x, dy = Double(y) - sun.y
                if dx * dx + dy * dy <= sun.r * sun.r { c = (250, 214, 40) }
                rgb[o] = c.0; rgb[o + 1] = c.1; rgb[o + 2] = c.2
            }
        }
        return LookPixels(width: width, height: height, rgb: rgb)!
    }

    /// Words a description of `meadow` should hold at least one of.
    public static let meadowWords = ["sun", "sky", "grass", "field", "meadow", "landscape", "yellow", "green", "blue"]

    /// All black: too dark to see (the Bridge's too-dark route).
    public static func dark(width: Int = 64, height: Int = 48) -> LookPixels {
        LookPixels(width: width, height: height, rgb: [UInt8](repeating: 0, count: width * height * 3))!
    }
}

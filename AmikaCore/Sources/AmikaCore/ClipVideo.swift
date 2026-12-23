import Foundation

// Video clips (alive-body step 7b): real motion drawn by a video model from her drawings, one .mov per gesture, HEVC
// with alpha, played on the iPhone and the Mac through the same draw path as PNG clips with her live head on top.
// This reads the file's QuickTime boxes in plain Swift (so the importer checks it on Linux and the iPhone before
// anything is staged): the video track's codec, size, frame count and length. It decodes no pixels; the app does that
// (AVFoundation). The Watch keeps PNG clips.

/// What a clip video's boxes say about its video track.
public struct ClipVideoInfo: Sendable, Equatable {
    /// The sample entry's four-character code: "hvc1" or "hev1" for HEVC.
    public var codec: String
    public var width: Int
    public var height: Int
    /// Video samples (frames).
    public var frames: Int
    /// The track's length, seconds.
    public var seconds: Double
}

public enum ClipVideo {
    /// A clip video is at most 6 s and 8 MB (the lead's limits).
    public static let maxSeconds = 6.0
    public static let maxBytes = 8 * 1024 * 1024
    public static let hevcCodes: Set<String> = ["hvc1", "hev1"]
    /// No clip video is wider or taller than this, whatever its clip's canvas says (review-49 M2: a decoded frame is
    /// width x height x 4 bytes, so the size is what bounds the memory a video takes).
    public static let maxSide = 4096

    /// The video track's facts, or nil when the file is not a QuickTime / MP4 file with one video track this reads.
    /// Every read is checked against its own box's end, not only the file's (review-49 M1: an empty `mdhd` at the
    /// file's end was read past it), so no file, cut short or made up, can trap here.
    public static func info(_ data: Data) -> ClipVideoInfo? {
        let bytes = [UInt8](data)
        guard let moov = box("moov", in: bytes, 0..<bytes.count) else { return nil }
        for trak in boxes("trak", in: bytes, moov) {
            guard let mdia = box("mdia", in: bytes, trak), let hdlr = box("hdlr", in: bytes, mdia),
                  fourCC(bytes, hdlr.lowerBound + 8, in: hdlr) == "vide",
                  let mdhd = box("mdhd", in: bytes, mdia), let minf = box("minf", in: bytes, mdia),
                  let stbl = box("stbl", in: bytes, minf), let stsd = box("stsd", in: bytes, stbl),
                  let stsz = box("stsz", in: bytes, stbl) else { continue }
            // mdhd: version 0 has 32-bit times, version 1 64-bit; the time scale sits after the two dates.
            guard let version = u8(bytes, mdhd.lowerBound, in: mdhd) else { return nil }
            let scaleAt = mdhd.lowerBound + (version == 1 ? 20 : 12)
            guard let rawScale = u32(bytes, scaleAt, in: mdhd),
                  let duration = version == 1 ? u64(bytes, scaleAt + 4, in: mdhd).map(Double.init)
                                              : u32(bytes, scaleAt + 4, in: mdhd).map(Double.init),
                  rawScale > 0 else { return nil }
            // stsz: version and flags, the one size for all (or 0), then the count.
            guard let rawCount = u32(bytes, stsz.lowerBound + 8, in: stsz), let count = Int(exactly: rawCount) else {
                return nil
            }
            // stsd: version and flags, the entry count, then the first entry: its size, its code, 6 reserved bytes,
            // the data reference index (2), 16 bytes, then width and height (2 each).
            let entry = stsd.lowerBound + 8
            guard let code = fourCC(bytes, entry + 4, in: stsd), let width = u16(bytes, entry + 32, in: stsd),
                  let height = u16(bytes, entry + 34, in: stsd) else { return nil }
            return ClipVideoInfo(codec: code, width: Int(width), height: Int(height), frames: count,
                                 seconds: duration / Double(rawScale))
        }
        return nil
    }

    /// Why `data` cannot be `clip`'s video, in a few words; nil when it can: HEVC, at most 6 s and 8 MB, exactly its
    /// clip's canvas in size (and at most 4096 pixels on a side), one frame per neck_track point, played at 24 fps (its length within a frame of the count at 24 fps).
    public static func problem(_ data: Data, clip: AliveManifest.BodyClip) -> String? {
        guard data.count <= maxBytes else { return "clip \(clip.name): video over 8 MB" }
        guard let info = info(data) else { return "clip \(clip.name): not a video file" }
        guard hevcCodes.contains(info.codec) else { return "clip \(clip.name): video is \(info.codec), not HEVC" }
        guard info.width <= maxSide, info.height <= maxSide else {
            return "clip \(clip.name): video over \(maxSide) pixels on a side"
        }
        guard Double(info.width) == clip.canvas.width, Double(info.height) == clip.canvas.height else {
            return "clip \(clip.name): video is \(info.width)x\(info.height), its canvas \(WholeNumber.of(clip.canvas.width))x\(WholeNumber.of(clip.canvas.height))"
        }
        guard info.seconds <= maxSeconds + 1e-6 else { return "clip \(clip.name): video over 6 s" }
        guard info.frames == clip.neckTrack.count else {
            return "clip \(clip.name): \(info.frames) video frames, \(clip.neckTrack.count) neck_track points"
        }
        let expected = Double(info.frames) / AliveManifest.BodyClip.fps
        guard abs(info.seconds - expected) <= 1 / AliveManifest.BodyClip.fps + 1e-6 else {
            return "clip \(clip.name): video is not 24 frames a second"
        }
        return nil
    }

    // MARK: boxes

    /// The payloads of the boxes of `type` directly inside `range` (a box: a 32-bit size, a code, then its payload; a
    /// size of 1 has a 64-bit size after the code, 0 runs to the end). A box past its parent ends the walk.
    static func boxes(_ type: String, in b: [UInt8], _ range: Range<Int>) -> [Range<Int>] {
        var out: [Range<Int>] = []
        var at = range.lowerBound
        while at + 8 <= range.upperBound {
            guard let small = u32(b, at, in: range) else { break }
            var header = 8
            var size: UInt64 = UInt64(small)
            if small == 1 {
                guard let big = u64(b, at + 8, in: range) else { break }
                size = big
                header = 16
            } else if small == 0 {
                size = UInt64(range.upperBound - at)
            }
            guard size >= UInt64(header), size <= UInt64(range.upperBound - at), let length = Int(exactly: size) else { break }
            if fourCC(b, at + 4, in: range) == type { out.append((at + header)..<(at + length)) }
            at += length
        }
        return out
    }

    static func box(_ type: String, in b: [UInt8], _ range: Range<Int>) -> Range<Int>? {
        boxes(type, in: b, range).first
    }

    /// The bytes at `at`, only when all of them lie inside `range` (a box's payload) and the file.
    static func read(_ b: [UInt8], _ at: Int, _ n: Int, in range: Range<Int>) -> ArraySlice<UInt8>? {
        guard at >= range.lowerBound, at >= 0, n >= 0, at <= range.upperBound - n, at + n <= b.count else { return nil }
        return b[at..<(at + n)]
    }

    static func fourCC(_ b: [UInt8], _ at: Int, in range: Range<Int>) -> String? {
        read(b, at, 4, in: range).flatMap { String(bytes: $0, encoding: .ascii) }
    }

    static func u8(_ b: [UInt8], _ at: Int, in range: Range<Int>) -> UInt8? { read(b, at, 1, in: range)?.first }

    static func u16(_ b: [UInt8], _ at: Int, in range: Range<Int>) -> UInt16? {
        read(b, at, 2, in: range).map { $0.reduce(UInt16(0)) { $0 << 8 | UInt16($1) } }
    }

    static func u32(_ b: [UInt8], _ at: Int, in range: Range<Int>) -> UInt32? {
        read(b, at, 4, in: range).map { $0.reduce(UInt32(0)) { $0 << 8 | UInt32($1) } }
    }

    static func u64(_ b: [UInt8], _ at: Int, in range: Range<Int>) -> UInt64? {
        read(b, at, 8, in: range).map { $0.reduce(UInt64(0)) { $0 << 8 | UInt64($1) } }
    }
}

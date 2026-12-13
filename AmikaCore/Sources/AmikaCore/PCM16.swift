import Foundation

/// PCM16 (WakeWord.swift) as Float samples (-1 ..< 1), as the Watch's voice player schedules them
/// (AmikaWatch/Services/AudioManager.swift floatBuffer). Read unaligned: a Data slice can start at an odd address,
/// and binding its bytes as Int16 assumed a 2-byte alignment it does not promise (undefined behaviour). The same read
/// as LiteAmika and Lab. An odd last byte is left out.
extension PCM16 {
    /// Whole samples in `pcm`.
    public static func frames(in pcm: Data) -> Int { pcm.count / 2 }

    /// Writes the first `frames` samples of `pcm` (at most the whole samples it holds) into `out`.
    public static func copyFloats(from pcm: Data, into out: UnsafeMutablePointer<Float>, frames: Int) {
        pcm.withUnsafeBytes { raw in
            for i in 0..<min(frames, raw.count / 2) {
                out[i] = Float(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))) / 32_768
            }
        }
    }

    /// Every whole sample of `pcm` as Float.
    public static func floats(_ pcm: Data) -> [Float] {
        let n = frames(in: pcm)
        return [Float](unsafeUninitializedCapacity: n) { buffer, count in
            if let base = buffer.baseAddress { copyFloats(from: pcm, into: base, frames: n) }
            count = n
        }
    }
}

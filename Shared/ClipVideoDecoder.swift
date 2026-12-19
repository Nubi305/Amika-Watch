// A video clip's frames (alive-body step 7b): HEVC with alpha (.mov) read in order with AVAssetReader as BGRA, each
// a CGImage, into the same clip cache and draw path as PNG clip frames (BodySprites, AliveClipCache). iPhone and Mac
// only: the Watch keeps PNG clips (it draws the bust and never plays a clip), so this is not built for watchOS.
#if !os(watchOS)
import AVFoundation
import CoreVideo
import Foundation
import VideoToolbox
import AmikaCore

/// One video read in order, one frame at a time. Asking for a frame before the last one read starts it again.
final class ClipVideoDecoder {
    let url: URL
    private var reader: AVAssetReader?
    private var output: AVAssetReaderTrackOutput?
    /// The index of the next frame the reader gives.
    private var next = 0

    init(url: URL) { self.url = url }

    /// Frame `index` (its premultiplied BGRA image), or nil when the file has no such frame or will not decode.
    func frame(_ index: Int) -> CGImage? {
        if index < next || reader == nil { guard start() else { return nil } }
        while next < index {
            guard output?.copyNextSampleBuffer() != nil else { return finish() }
            next += 1
        }
        guard let sample = output?.copyNextSampleBuffer(), let pixels = CMSampleBufferGetImageBuffer(sample) else {
            return finish()
        }
        next += 1
        var image: CGImage?
        guard VTCreateCGImageFromCVPixelBuffer(pixels, options: nil, imageOut: &image) == noErr else { return nil }
        return image
    }

    private func start() -> Bool {
        reader?.cancelReading()
        (reader, output, next) = (nil, nil, 0)
        let asset = AVURLAsset(url: url)
        // The synchronous track list: the clip cache asks for a frame now, on the draw (a clip is ≤ 6 s and 8 MB,
        // local, so this reads only its boxes).
        guard let track = asset.tracks(withMediaType: .video).first, let reading = try? AVAssetReader(asset: asset) else {
            return false
        }
        let out = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ])
        out.alwaysCopiesSampleData = false
        guard reading.canAdd(out) else { return false }
        reading.add(out)
        guard reading.startReading() else { return false }
        (reader, output) = (reading, out)
        return true
    }

    private func finish() -> CGImage? {
        reader?.cancelReading()
        (reader, output, next) = (nil, nil, 0)
        return nil
    }

    deinit { reader?.cancelReading() }
}
#endif

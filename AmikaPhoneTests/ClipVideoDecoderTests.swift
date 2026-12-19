// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import AVFoundation
import UIKit
import XCTest
import AmikaCore
@testable import Amika

/// Video clips (alive-body step 7b): a made-up 8-frame 64x64 HEVC-with-alpha .mov written here with AVAssetWriter
/// (a teal square on clear, its left half clear), never art, then read back through the clip cache the way her body
/// draws a clip. Prints CLIP-VIDEO lines for the report.
@MainActor
final class ClipVideoDecoderTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("clip-video-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        AliveClipCache.clear()
    }

    override func tearDown() async throws {
        AliveClipCache.clear()
        try? FileManager.default.removeItem(at: folder)
    }

    /// Writes the made-up video; skips (with the reason printed) where this device cannot encode HEVC with alpha.
    private func writeVideo(to url: URL, frames: Int = 8, side: Int = 64) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevcWithAlpha, AVVideoWidthKey: side, AVVideoHeightKey: side,
        ])
        input.expectsMediaDataInRealTime = false
        guard writer.canAdd(input) else {
            print("CLIP-VIDEO encode hevcWithAlpha: not offered here")
            throw XCTSkip("HEVC with alpha cannot be written on this device")
        }
        writer.add(input)
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: side, kCVPixelBufferHeightKey as String: side,
        ])
        guard writer.startWriting() else {
            print("CLIP-VIDEO encode hevcWithAlpha: \(writer.error.map { "\($0)" } ?? "did not start")")
            throw XCTSkip("HEVC with alpha cannot be written on this device")
        }
        writer.startSession(atSourceTime: .zero)
        for i in 0..<frames {
            // Bounded poll for the input (R-97200): at most 600 s, in 10 ms steps.
            var waited = 0
            while !input.isReadyForMoreMediaData && waited < 60_000 {
                try await Task.sleep(nanoseconds: 10_000_000)
                waited += 1
            }
            let pool = try XCTUnwrap(adaptor.pixelBufferPool)
            var made: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
            let buffer = try XCTUnwrap(made)
            CVPixelBufferLockBaseAddress(buffer, [])
            let row = CVPixelBufferGetBytesPerRow(buffer)
            let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
            for y in 0..<side {
                for x in 0..<side {
                    let p = base + y * row + x * 4
                    // Left half clear; right half opaque teal, its green moving with the frame (premultiplied BGRA).
                    let on = x >= side / 2
                    p[0] = on ? 200 : 0
                    p[1] = on ? UInt8(80 + i * 10) : 0
                    p[2] = on ? 20 : 0
                    p[3] = on ? 255 : 0
                }
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            XCTAssertTrue(adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 24)))
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else {
            print("CLIP-VIDEO encode hevcWithAlpha: \(writer.error.map { "\($0)" } ?? "status \(writer.status.rawValue)")")
            throw XCTSkip("HEVC with alpha cannot be written on this device")
        }
    }

    private func alpha(_ image: CGImage, x: Int, y: Int) -> UInt8 {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: -x, y: -(image.height - 1 - y), width: image.width, height: image.height))
        return pixel[3]
    }

    func testAnHEVCAlphaClipIsCheckedAndDecodedIntoTheClipCacheWithItsAlpha() async throws {
        let url = folder.appendingPathComponent("clip_wave.mov")
        try await writeVideo(to: url)
        let data = try Data(contentsOf: url)
        let info = try XCTUnwrap(ClipVideo.info(data), "the boxes AVAssetWriter writes are read")
        print("CLIP-VIDEO file \(data.count) bytes codec \(info.codec) \(info.width)x\(info.height) frames \(info.frames) seconds \(info.seconds)")
        XCTAssertEqual(info.frames, 8)
        XCTAssertTrue(ClipVideo.hevcCodes.contains(info.codec))

        let track = (0..<8).map { _ in #"{"x": 32, "y": 10, "angle": 0}"# }.joined(separator: ", ")
        let clip = try JSONDecoder().decode(AliveManifest.BodyClip.self, from: Data("""
        {"name": "wave", "canvas": {"width": 64, "height": 64}, "video": "clip_wave.mov", "neck_track": [\(track)]}
        """.utf8))
        XCTAssertNil(clip.problem())
        XCTAssertNil(ClipVideo.problem(data, clip: clip))

        // In order, then back to the start (the reader starts again), as the cache asks while her body plays it.
        for index in [0, 1, 2, 5, 7, 0] {
            let images = try XCTUnwrap(AliveClipCache.frame(clip: "wave", index: index, frames: clip.frames, folder: folder),
                                       "frame \(index)")
            let image = try XCTUnwrap(images.frame.cgImage)
            XCTAssertEqual(image.width, 64)
            XCTAssertEqual(image.height, 64)
            XCTAssertNil(images.front)
            let clear = alpha(image, x: 8, y: 32), solid = alpha(image, x: 56, y: 32)
            if index == 0 { print("CLIP-VIDEO decode alpha clear-half \(clear) solid-half \(solid)") }
            XCTAssertLessThan(clear, 16, "the clear half stays clear: the alpha survives")
            XCTAssertGreaterThan(solid, 240)
            if index == 7 { AliveClipCache.clear() }  // a clip ends; it plays again from its first frame
        }
        XCTAssertTrue(AliveClipCache.holdsFrames)
        AliveClipCache.clear()
        XCTAssertFalse(AliveClipCache.holdsFrames)
    }
}

// Runs on the macOS CI runner, hosted in the iPhone app (project.yml AmikaPhoneTests); not compiled on Linux.
import AVFoundation
import XCTest
@testable import Amika

/// OnDeviceTranscriber.floatBuffer read Data's bytes as bound Int16, which assumes 2-byte alignment; a Data slice can
/// start at an odd address. It now loads each sample unaligned. A slice that starts at index 1 with an odd length
/// must give the same samples as the aligned buffer, the odd last byte left out.
final class WakeVerifierBufferTests: XCTestCase {
    func testASliceThatStartsAtAnOddByteGivesTheAlignedSamples() throws {
        let samples: [Int16] = [0, 1, -1, 12_345, -32_768, 32_767, 200]
        var aligned = Data()
        for sample in samples { withUnsafeBytes(of: sample.littleEndian) { aligned.append(contentsOf: $0) } }
        var padded = Data([0xAB])
        padded.append(aligned)
        padded.append(0xCD)
        let slice = padded[1...]
        XCTAssertEqual(slice.startIndex, 1)
        XCTAssertEqual(slice.count % 2, 1, "odd length: the last byte is no whole sample")
        let wanted = try XCTUnwrap(OnDeviceTranscriber.floatBuffer(aligned, sampleRate: 16_000))
        let got = try XCTUnwrap(OnDeviceTranscriber.floatBuffer(slice, sampleRate: 16_000))
        XCTAssertEqual(Int(got.frameLength), samples.count)
        XCTAssertEqual(got.frameLength, wanted.frameLength)
        let a = try XCTUnwrap(wanted.floatChannelData?[0])
        let b = try XCTUnwrap(got.floatChannelData?[0])
        for i in 0..<samples.count {
            XCTAssertEqual(b[i], a[i], "sample \(i)")
            XCTAssertEqual(b[i], Float(samples[i]) / 32_768, "sample \(i)")
        }
    }
}

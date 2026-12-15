// watch-real: the Watch's voice player reads 16-bit PCM unaligned (a Data slice can start at an odd address).
// Every sample is made up.
import Foundation
import Testing
@testable import AmikaCore

@Suite("watch-real: 16-bit PCM read unaligned")
struct PCM16Tests {
    /// Made-up samples, the extremes included.
    static let samples: [Int16] = [0, 1, -1, 12_345, -12_345, Int16.max, Int16.min, 256, -256, 7]

    static func bytes(_ samples: [Int16]) -> [UInt8] {
        samples.flatMap { s -> [UInt8] in
            let u = UInt16(bitPattern: s)
            return [UInt8(u & 0xff), UInt8(u >> 8)]  // little-endian
        }
    }

    @Test func aSliceStartingAtAnOddIndexGivesTheAlignedBuffersValues() {
        let pcm = Self.bytes(Self.samples)
        let aligned = PCM16.floats(Data(pcm))
        #expect(aligned == Self.samples.map { Float($0) / 32_768 })
        // One byte in front and one odd byte behind: the slice starts at index 1 and has an odd length.
        let backing = Data([0xAB] + pcm + [0xCD])
        let slice = backing[1..<backing.count]
        #expect(slice.startIndex == 1 && slice.count % 2 == 1)
        #expect(PCM16.frames(in: slice) == Self.samples.count)  // the odd last byte is left out
        #expect(PCM16.floats(slice) == aligned)
        // The same through the pointer the player writes into.
        var out = [Float](repeating: .nan, count: Self.samples.count)
        out.withUnsafeMutableBufferPointer { PCM16.copyFloats(from: slice, into: $0.baseAddress!, frames: $0.count) }
        #expect(out == aligned)
    }

    @Test func noWholeSampleGivesNothing() {
        #expect(PCM16.floats(Data()).isEmpty)
        #expect(PCM16.floats(Data([0x01])).isEmpty)
        let backing = Data([0x00, 0x7F])
        #expect(PCM16.floats(backing[1..<2]).isEmpty)
    }

    /// The Watch's player takes its samples from here: no Int16 binding of Data's bytes is left in it.
    @Test func theWatchsPlayerReadsThroughIt() throws {
        let player = try WatchRealSourceTests.source("AmikaWatch/Services/AudioManager.swift")
        #expect(player.contains("PCM16.copyFloats(from: pcm, into: channel, frames: frames)"))
        #expect(!player.contains("bindMemory(to: Int16.self)"))
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// docs/briefs/crash-proof.md: each case here trapped (or ran for billions of steps) before its fix, and now ends with
/// a safe answer. A trap kills the whole test run, so a regression shows as a crashed `swift test`, not a failed case.
@Suite("Crash-proof: wire values, outside numbers and text that used to trap")
struct CrashProofTests {
    // MARK: Voice chunks from the other device (every voice turn on both sides)

    @Test("a chunk index of Int.max from the Watch is dropped, not added to (max() + 1 overflowed)")
    func assemblerDropsAnIndexPastTheLimit() {
        var a = ChunkAssembler.iPhone(startedAt: 0)
        a.add(index: Int.max, data: Data([1]), isFinal: false, total: -1, at: 0)
        #expect(a.missing.isEmpty)  // the end unknown: (keys.max() ?? -1) + 1 overflowed here
        #expect(a.next(at: 0.1) == .wait)
        a.add(index: AudioChunker.maxChunks, data: Data([1]), isFinal: true, total: -1, at: 0.2)
        #expect(a.receivedCount == 0)
    }

    @Test("a total_chunks of two billion is not believed (0..<total ran for billions of steps)")
    func assemblerIgnoresAnImpossibleTotal() {
        var a = ChunkAssembler.iPhone(startedAt: 0)
        a.add(index: 0, data: Data([1]), isFinal: false, total: 2_000_000_000, at: 0)
        #expect(a.expectedCount == nil)
        #expect(a.missing.isEmpty)
        a.add(index: 1, data: Data([2]), isFinal: true, total: Int.max, at: 0.1)
        #expect(a.next(at: 0.2) == .complete(Data([1, 2])))
    }

    @Test("the last index the limit allows still works")
    func assemblerKeepsTheLastValidIndex() {
        var a = ChunkAssembler(startedAt: 0)
        let last = AudioChunker.maxChunks - 1
        a.add(index: last, data: Data([9]), isFinal: true, total: AudioChunker.maxChunks, at: 0)
        #expect(a.expectedCount == AudioChunker.maxChunks)
        #expect(a.missing.count == last)
    }

    @Test("her voice on the Watch: an index of Int.max is dropped (missingChunks overflowed or looped)")
    func playbackDropsAnIndexPastTheLimit() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Data([1]), isFinal: false, total: -1, at: 0)
        b.add(index: Int.max, data: Data([2]), isFinal: true, total: -1, at: 0)
        #expect(b.missingChunks(at: 5).isEmpty)
        #expect(!b.isFinished)
    }

    @Test("her voice on the Watch: an audio_total_chunks past the limit asks for nothing it can't have")
    func playbackIgnoresAnImpossibleTotal() {
        var b = PlaybackBuffer()
        b.add(index: 0, data: Data([1]), isFinal: false, total: 2_000_000_000, at: 0)
        #expect(b.missingChunks(at: 5).isEmpty)  // was Array(1...1_999_999_999): gigabytes, then a jetsam kill
        b.add(index: 1, data: Data([2]), isFinal: false, total: 3, at: 5)
        #expect(b.missingChunks(at: 10) == [2])
    }

    // MARK: Numbers from outside (the weather server, Health)

    @Test("a weather server's 1e300 degrees is a line, not Int(1e300)")
    func hugeTemperaturesDoNotTrap() {
        #expect(HandsWeather.deg(1e300) == "\(Int(WholeNumber.limit)) degrees")
        #expect(HandsWeather.whole(-1e300) == -Int(WholeNumber.limit))
        #expect(HandsWeather.deg(.nan) == "0 degrees")
        #expect(HandsWeather.deg(21.6) == "22 degrees")
        let wild = MorningWeather(code: 0, minC: -1e300, maxC: 1e300)
        #expect(MorningDay.weather(wild, fahrenheit: true) != nil)
        #expect(Recap.weather(MorningWeather(code: 0, minC: .nan, maxC: .infinity), fahrenheit: false).hasPrefix("Tomorrow:"))
        #expect(HomeHands.Lines.degrees(1e300, fahrenheit: true).hasSuffix("\u{00B0}F"))
        #expect(HomeHands.Lines.degrees(.infinity, fahrenheit: false).hasSuffix("\u{00B0}C"))
    }

    @Test("Health's averages are whole numbers whatever arrives")
    func healthNumbersDoNotTrap() {
        let line = HandsHealth.heartLine(average: .nan, low: -.infinity, high: 1e300, span: .today)
        #expect(line.contains("beats a minute"))
    }

    @Test("WholeNumber rounds as .rounded() did inside the range")
    func wholeNumberMatchesRounded() {
        for x in [-2.5, -0.4, 0, 0.5, 1.49, 72.5, 1e9] { #expect(WholeNumber.of(x) == Int(x.rounded())) }
        #expect(WholeNumber.of(2.9, .down) == 2)
    }

    // MARK: Text

    @Test("a card line whose pronoun carries a skin-tone mark keeps going (range(of:)! was nil)")
    func cardLineWithAJoinedMark() {
        let line = Soul.cardLine("they\u{1F3FB} came over")
        #expect(line.contains("came over"))
        #expect(Soul.cardLine("they said their bit") == "you said your bit")
    }
}

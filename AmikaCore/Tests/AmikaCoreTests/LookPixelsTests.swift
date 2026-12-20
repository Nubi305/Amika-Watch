import Foundation
import Testing
@testable import AmikaCore

// What her phone mind sees (docs/briefs/phone-look.md): RGB pixels only, downscaled on the phone. Made-up pictures
// only (LookMadeUp: shapes), never a photo of anyone.
@Suite("LookPixels: pixels only, downscaled on the phone")
struct LookPixelsTests {
    @Test func onlyAWholeRGBBufferMakesAPicture() {
        #expect(LookPixels(width: 2, height: 2, rgb: [UInt8](repeating: 0, count: 12)) != nil)
        #expect(LookPixels(width: 2, height: 2, rgb: [UInt8](repeating: 0, count: 11)) == nil)
        #expect(LookPixels(width: 0, height: 2, rgb: []) == nil)
        #expect(LookPixels(width: 20_000, height: 1, rgb: [UInt8](repeating: 0, count: 60_000)) == nil)
    }

    @Test func rgbaDropsAlphaAndHonoursRowPadding() throws {
        // 2 x 2, rows padded to 12 bytes (CoreGraphics may pad rows).
        let rgba: [UInt8] = [1, 2, 3, 255, 4, 5, 6, 0, 9, 9, 9, 9,
                             7, 8, 9, 255, 10, 11, 12, 128, 9, 9, 9, 9]
        let p = try #require(LookPixels(width: 2, height: 2, rgba: rgba, bytesPerRow: 12))
        #expect(p.rgb == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
        #expect(LookPixels(width: 2, height: 2, rgba: rgba, bytesPerRow: 7) == nil)  // a row shorter than its pixels
    }

    @Test func theLongerSideFitsTheModelAndAspectIsKept() {
        #expect(LookPixels.modelSide == 896)
        #expect(LookPixels.fittedSize(width: 4032, height: 3024) == (896, 672))  // a 12 MP photo
        #expect(LookPixels.fittedSize(width: 3024, height: 4032) == (672, 896))
        #expect(LookPixels.fittedSize(width: 8064, height: 6048) == (896, 672))  // 48 MP
        #expect(LookPixels.fittedSize(width: 640, height: 480) == (640, 480))  // never upscaled
        #expect(LookPixels.fittedSize(width: 10_000, height: 1) == (896, 1))
    }

    @Test func aBigPictureIsDownscaledByAreaAndASmallOneIsKept() throws {
        let meadow = LookMadeUp.meadow(width: 1792, height: 1344)
        let small = meadow.downscaled()
        #expect(small.width == 896 && small.height == 672 && small.rgb.count == 896 * 672 * 3)
        // Each output pixel is the mean of its 2 x 2 block: the sky stays sky, the grass grass.
        #expect(Array(small.rgb[0..<3]) == [74, 144, 217])
        let lastRow = (small.height - 1) * small.width * 3
        #expect(Array(small.rgb[lastRow..<lastRow + 3]) == [60, 154, 60])
        // A checkerboard averages to grey, not to one of its colours (no aliasing).
        var board = [UInt8](repeating: 0, count: 4 * 4 * 3)
        for y in 0..<4 { for x in 0..<4 where (x + y) % 2 == 0 { for c in 0..<3 { board[(y * 4 + x) * 3 + c] = 254 } } }
        let grey = try #require(LookPixels(width: 4, height: 4, rgb: board)).downscaled(maxSide: 2)
        #expect(grey.rgb == [UInt8](repeating: 127, count: 12))
        let kept = LookMadeUp.meadow()
        #expect(kept.downscaled() == kept)
    }

    @Test func brightnessReadsDarkAndLight() {
        #expect(LookMadeUp.dark().brightness == 0)
        let white = LookPixels(width: 2, height: 1, rgb: [UInt8](repeating: 255, count: 6))!
        #expect(abs(white.brightness - 1) < 1e-9)
        #expect(LookMadeUp.meadow().brightness > 0.3)
    }

    @Test func theMadeUpMeadowIsDrawnNotPhotographed() {
        let m = LookMadeUp.meadow()
        #expect(m.width == 640 && m.height == 480)
        // Three colours and nothing else: sky, grass and the sun.
        var colours = Set<[UInt8]>()
        for i in stride(from: 0, to: m.rgb.count, by: 3) { colours.insert(Array(m.rgb[i..<i + 3])) }
        #expect(colours == [[74, 144, 217], [60, 154, 60], [250, 214, 40]])
        #expect(LookMadeUp.meadowWords.contains("sun"))
    }
}

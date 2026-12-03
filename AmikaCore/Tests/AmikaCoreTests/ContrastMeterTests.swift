import Testing
@testable import AmikaCore

// The Mac UI tests ignore Apple's "Contrast failed" only when these measurements say 4.5:1 or better.

/// A width x height image of `background` with text-like bars of `ink` on the given rows (columns 2..<width-2).
private func image(width: Int = 40, height: Int = 20, background: [UInt8], ink: [UInt8], rows: [Range<Int>],
                   edge: [UInt8]? = nil) -> [UInt8] {
    var pixels = [UInt8]()
    for y in 0..<height {
        for x in 0..<width {
            let inBar = rows.contains { $0.contains(y) } && x >= 2 && x < width - 2
            let atEdge = edge != nil && rows.contains { $0.lowerBound - 1 == y || $0.upperBound == y } && x >= 2 && x < width - 2
            pixels += inBar ? ink : atEdge ? edge! : background
        }
    }
    return pixels
}

@Test func luminanceAndRatioMatchWCAG() {
    #expect(abs(ContrastMeter.luminance(255, 255, 255) - 1) < 1e-9)
    #expect(ContrastMeter.luminance(0, 0, 0) == 0)
    #expect(abs(ContrastMeter.ratio(1, 0) - 21) < 1e-9)
    // #767676 on white is the classic 4.54:1.
    let grey = ContrastMeter.luminance(0x76, 0x76, 0x76)
    #expect(abs(ContrastMeter.ratio(grey, 1) - 4.54) < 0.01)
}

@Test func blackTextOnWhiteMeasuresTwentyOne() throws {
    let m = try #require(ContrastMeter.measure(width: 40, height: 20, rgb: image(background: [255, 255, 255], ink: [0, 0, 0], rows: [5..<9])))
    #expect(abs(m.ratio - 21) < 0.01)
    #expect(m.lines == 1)
    #expect(m.background > 0.99)
}

@Test func theWorstLineDecides() throws {
    // Line one black, line two #767676: the element measures as its weaker line.
    var pixels = image(background: [255, 255, 255], ink: [0, 0, 0], rows: [2..<5])
    let second = image(background: [255, 255, 255], ink: [0x76, 0x76, 0x76], rows: [10..<13])
    for y in 10..<13 { for i in (y * 40 * 3)..<((y + 1) * 40 * 3) { pixels[i] = second[i] } }
    let m = try #require(ContrastMeter.measure(width: 40, height: 20, rgb: pixels))
    #expect(m.lines == 2)
    #expect(abs(m.ratio - 4.54) < 0.01)
}

@Test func antiAliasedEdgesDoNotLowerTheMeasure() throws {
    // Light grey fringes around black bars (what a downscaled glyph looks like) leave the core's ratio standing.
    let m = try #require(ContrastMeter.measure(width: 40, height: 20, rgb: image(background: [255, 255, 255], ink: [0, 0, 0],
                                                                                  rows: [5..<9], edge: [170, 170, 170])))
    #expect(m.ratio > 15)
}

@Test func lightTextOnDarkWorksTheSameWay() throws {
    let m = try #require(ContrastMeter.measure(width: 40, height: 20, rgb: image(background: [30, 20, 25], ink: [250, 240, 245], rows: [4..<8])))
    #expect(m.ratio > ContrastMeter.required)
    #expect(m.text > m.background)
}

@Test func lowContrastTextFails() throws {
    // #AAAAAA on white is about 2.3:1.
    let m = try #require(ContrastMeter.measure(width: 40, height: 20, rgb: image(background: [255, 255, 255], ink: [0xAA, 0xAA, 0xAA], rows: [4..<8])))
    #expect(m.ratio < ContrastMeter.required)
}

@Test func noTextMeasuresNothing() {
    #expect(ContrastMeter.measure(width: 10, height: 10, rgb: [UInt8](repeating: 200, count: 300)) == nil)
    #expect(ContrastMeter.measure(width: 10, height: 10, rgb: []) == nil)
}

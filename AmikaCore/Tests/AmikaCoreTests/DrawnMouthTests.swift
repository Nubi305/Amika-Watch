import Foundation
import Testing
@testable import AmikaCore

/// The drawn face's open mouth (Shared/AmikaFace.swift). The view's own arithmetic did not compile on Xcode 26.3
/// (CI run 46975936511), so the geometry is here and the view only draws it.
@Suite("Drawn mouth geometry")
struct DrawnMouthTests {
    @Test(arguments: [AliveMouth?.none] + AliveMouth.allCases.map { Optional($0) })
    func theMouthIsCentredForEveryVowel(vowel: AliveMouth?) {
        for openness in [0, 0.15, 0.4, 1.0] {
            let rect = DrawnMouth.openRect(vowel: vowel, openness: openness)
            #expect(abs(rect.midX - 50) < 1e-9)
            #expect(abs(rect.midY - 75) < 1e-9)
            #expect(rect.width > 0 && rect.height > 0)
        }
    }

    @Test func theVowelSetsTheWidth() {
        #expect(DrawnMouth.openWidth(.i) == 12)
        #expect(DrawnMouth.openWidth(.e) == 11)
        #expect(DrawnMouth.openWidth(.o) == 7)
        #expect(DrawnMouth.openWidth(.u) == 5.5)
        // "a", a closed or smiling alive mouth, and no alive frame at all draw the width the face had before.
        for other in [AliveMouth?.none, .a, .closed, .smile, .frown] { #expect(DrawnMouth.openWidth(other) == 9) }
        #expect(DrawnMouth.openRect(vowel: .i, openness: 1).width == 12)
    }

    @Test func loudnessSetsTheHeightAndAQuietSyllableStillShows() {
        #expect(DrawnMouth.openRect(vowel: .a, openness: 1).height == 8)
        #expect(abs(DrawnMouth.openRect(vowel: .a, openness: 0.5).height - 4) < 1e-9)
        let least = DrawnMouth.openRect(vowel: .a, openness: 0).height
        #expect(abs(least - 8 * DrawnMouth.leastOpen) < 1e-9)
        #expect(DrawnMouth.openRect(vowel: .a, openness: 0.05).height == least)
    }

    /// Without an alive frame the mouth is what the face drew before the alive runtime: 9 wide from x 45.5.
    @Test func withoutAnAliveFrameItIsTheOldMouth() {
        let rect = DrawnMouth.openRect(vowel: nil, openness: 0.6)
        #expect(rect.minX == 45.5)
        #expect(abs(rect.minY - (75 - 4 * 0.6)) < 1e-9)
        #expect(rect.width == 9)
    }

    @Test func theViewDrawsThisRectAndDoesNoArithmeticOfItsOwn() throws {
        let face = try DayContextWipeTests.source("Shared/AmikaFace.swift")
        #expect(face.contains("DrawnMouth.openRect(vowel: alive?.mouth, openness: frame.mouthOpen)"))
        #expect(!face.contains("4 * open"))
    }
}

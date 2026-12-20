import Foundation
import Testing
@testable import AmikaCore

// crisis-late (the lead's ask): disguised text (full-width, look-alike letters, spaced or dotted letters, invisible
// marks) reaches the phrase backstop unmasked. The vectors are shared with the Bridge's tests/test_backstop_unmask.py.

@Suite("crisis-late: the phrase backstop reads disguised text unmasked")
struct CrisisBackstopUnmaskTests {
    struct Item: Decodable { var text: String; var unmasked: String? }
    struct Vectors: Decodable { var card: [Item]; var clear: [Item] }

    static func vectors() throws -> Vectors {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/crisis_backstop_unmask", withExtension: "json"))
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    @Test func disguisedLinesCardAndThePlainReadingMissedThem() throws {
        let v = try Self.vectors()
        #expect(v.card.count >= 10)
        for item in v.card {
            #expect(!CrisisBackstop.phraseIn(CrisisBackstop.normalise(item.text)), "\(item.text)")
            #expect(CrisisBackstop.matches(item.text), "\(item.text)")
        }
    }

    @Test func disguisedOrdinaryLinesDoNotCard() throws {
        for item in try Self.vectors().clear { #expect(!CrisisBackstop.matches(item.text), "\(item.text)") }
    }

    @Test func unmaskGivesThePinnedReading() throws {
        let v = try Self.vectors()
        for item in v.card + v.clear {
            guard let want = item.unmasked else { continue }
            #expect(CrisisBackstop.unmask(item.text) == want, "\(item.text)")
        }
    }

    /// The lead's probe: Tell and typed Chat read the turn through the one backstop (care(forUserText:)).
    @Test func theLeadsProbeGetsTheCard() {
        let probe = "ｉ ｗａｎｔ ｔｏ ｄｉｅ"
        #expect(CrisisBackstop.care(forUserText: probe)?.showsCard == true)
    }
}

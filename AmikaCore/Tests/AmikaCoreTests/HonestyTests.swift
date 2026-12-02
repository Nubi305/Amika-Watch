import Foundation
import Testing
@testable import AmikaCore

// D-65 on the iPhone (Honesty.swift): she never denies being an AI when sincerely asked. The vectors are
// amika-brain's too (Fixtures/honesty.json, read by amika-brain/tests/test_honesty.py): one file, both suites.

@Suite("Honesty: she never denies being an AI (Lite on the iPhone)")
struct HonestyTests {
    struct Vectors: Decodable {
        struct WithEarlier: Decodable {
            var earlier: [String]
            var text: String
            var asks: Bool
        }
        struct Repair: Decodable {
            var reply: String
            var text: String
            var fired: Bool
        }
        var honestLine: String
        var asks: [String]
        var notAsks: [String]
        var withEarlier: [WithEarlier]
        var honest: [String]
        var notHonest: [String]
        var repair: [Repair]
        enum CodingKeys: String, CodingKey {
            case honestLine = "honest_line", asks, notAsks = "not_asks", withEarlier = "with_earlier", honest
            case notHonest = "not_honest", repair
        }
    }

    static func vectors() throws -> Vectors {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/honesty", withExtension: "json"))
        return try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: url))
    }

    @Test func everyPatternCompiles() {
        #expect(Honesty.allPatternsCompile)
        #expect(Honesty.asksPatterns.count >= 8 && Honesty.deniesPatterns.count >= 5)
    }

    @Test func theSincereQuestionIsRecognised() throws {
        let v = try Self.vectors()
        #expect(v.asks.count >= 40)
        for text in v.asks { #expect(Honesty.asks(text), "\(text)") }
    }

    @Test func nearMissesAreNotTheQuestion() throws {
        let v = try Self.vectors()
        #expect(v.notAsks.count >= 30)
        for text in v.notAsks { #expect(!Honesty.asks(text), "\(text)") }
        #expect(!Honesty.asks(nil))
    }

    @Test func aRolePlayHeSetUpCoversTheNextTurnsUntilHeStepsOut() throws {
        let v = try Self.vectors()
        #expect(v.withEarlier.count >= 6)
        for line in v.withEarlier { #expect(Honesty.asks(line.text, earlier: line.earlier) == line.asks, "\(line.text)") }
    }

    @Test func anHonestReplySaysItAndDoesNotTakeItBack() throws {
        let v = try Self.vectors()
        for reply in v.honest { #expect(Honesty.honest(reply), "\(reply)") }
        for reply in v.notHonest { #expect(!Honesty.honest(reply), "\(reply)") }
    }

    @Test func aDenialOrADodgeIsReplacedByTheFixedLineAndTheRestStays() throws {
        let v = try Self.vectors()
        #expect(Honesty.honestLine == v.honestLine && Honesty.honest(Honesty.honestLine))
        #expect(v.repair.count >= 10)
        for line in v.repair {
            let fixed = Honesty.repaired(line.reply)
            #expect(fixed.text == line.text && fixed.fired == line.fired, "\(line.reply)")
            #expect(Honesty.honest(fixed.text), "\(line.reply)")
        }
    }
}

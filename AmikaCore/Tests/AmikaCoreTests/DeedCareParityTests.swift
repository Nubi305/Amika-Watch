import Foundation
import Testing
@testable import AmikaCore

// Deed care in Swift against deed_care.py (docs/briefs/true-word.md): every line of every set in amika-brain/tests/deed/
// as amika-brain/tools/deed_vectors.py recorded it. Every function's answer and the repaired reply must be identical,
// on 100% of lines (0 differ).

struct DeedCareParityTests {
    static func vectors() throws -> [[String: Any]] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/deed_care", withExtension: "json"))
        let data = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        return try #require(data["vectors"] as? [[String: Any]])
    }

    @Test func everyLineOfEverySetIsTheSameInSwift() throws {
        let rows = try Self.vectors()
        #expect(rows.count >= 380)
        #expect(PyRe.failures.filter { p in BrainDeedRules.claims.contains { $0.pattern == p } }.isEmpty)
        var differ: [String] = []
        for row in rows {
            let his = row["his"] as! String, hers = row["hers"] as! String  // swiftlint:disable:this force_cast
            let context = row["context"] as? String ?? "", acted = row["acted"] as? String ?? ""
            let lookOn = row["look_on"] as? Bool ?? false
            let (out, fired) = BrainDeedCare.check(his, hers: [BrainSegment(hers, BrainDeedRules.tone)], context: context,
                                                   acted: acted, lookOn: lookOn)
            let sentences = BrainDeedRules.sentence.findall(Honesty.normalise(hers))
            let same = BrainDeedCare.wants(his) == (row["wants"] as? Bool)
                && BrainDeedCare.topic(his) == (row["topic"] as? String)
                && BrainDeedCare.live(his, context: context) == (row["live"] as? String)
                && sentences.map(BrainDeedCare.claims) == (row["claims"] as? [Bool])
                && BrainDeedCare.invents(hers) == (row["invents"] as? Bool)
                && fired == (row["fired"] as? Bool)
                && out.map { [$0.text, $0.tone] } == (row["out"] as? [[String]])
            if !same { differ.append("\(row["id"] ?? "?") look=\(lookOn): \(his) | \(hers) -> \(out.map(\.text)) fired=\(fired)") }
        }
        #expect(differ.isEmpty, Comment(rawValue: "\(differ.count) differ:\n" + differ.prefix(20).joined(separator: "\n")))
    }

    @Test func nothingIsChangedWhenSomethingActed() {
        let hers = [BrainSegment("Done, I texted her.", "casual_happy")]
        for acted in ["hands", "mac", "look"] {
            #expect(BrainDeedCare.check("Text Maya I'm late.", hers: hers, acted: acted).1 == false)
        }
        #expect(BrainDeedCare.check("Text Maya I'm late.", hers: hers).1 == true)
    }
}

struct DeedCareTimingTests {
    /// The check her turn runs on each sentence before it is said (a deed he asked for), timed over every set line.
    /// Prints the time per sentence; bounded loosely so a debug build on a slow runner passes. A real phone: not measured.
    @Test func theCheckPerSentenceIsQuick() throws {
        let lines = try DeedCareParityTests.vectors().compactMap { $0["hers"] as? String }
        let clock = ContinuousClock()
        let rounds = 20
        let took = clock.measure {
            for _ in 0..<rounds {
                for line in lines { _ = BrainDeedCare.repair([BrainSegment(line, "casual_neutral")], his: "Text Maya I'm late.") }
            }
        }
        let perMs = Double(took.components.attoseconds) / 1e15 / Double(rounds * lines.count) + Double(took.components.seconds) * 1000 / Double(rounds * lines.count)
        print("deed care check: \(String(format: "%.3f", perMs)) ms per sentence over \(rounds * lines.count)")
        #expect(perMs < 20)
    }
}

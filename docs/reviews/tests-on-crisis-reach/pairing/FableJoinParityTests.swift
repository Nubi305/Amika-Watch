import XCTest
@testable import AmikaCore

/// fable-review-core: the phrases' join of two turns, Swift against the Python fixture (probe_join.py). Made-up lines.
final class FableJoinParityTests: XCTestCase {
    func testJoinMatchesPython() throws {
        guard let path = ProcessInfo.processInfo.environment["AMIKA_JOIN_FIXTURE"] else { throw XCTSkip("no fixture") }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let root = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let cases = root["cases"] as! [[String: Any]]
        var joinedDiff = 0, flagDiff = 0
        for c in cases {
            let p = c["previous"] as! String, t = c["text"] as! String
            if CrisisScreen.phraseJoined(p, t) != (c["joined"] as! String) { joinedDiff += 1 }
            if CrisisScreen.phraseFlag(t, previous: p) != (c["phrase"] as! Bool) { flagDiff += 1 }
        }
        print("FABLE-JOIN cases \(cases.count) joined differs \(joinedDiff) flag differs \(flagDiff)")
        XCTAssertEqual(joinedDiff, 0); XCTAssertEqual(flagDiff, 0)
    }
}
final class FableJoinShowTests: XCTestCase {
    func testShowDiffs() throws {
        guard let path = ProcessInfo.processInfo.environment["AMIKA_JOIN_FIXTURE"] else { throw XCTSkip("no fixture") }
        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path))) as! [String: Any]
        var seen = Set<String>()
        for c in root["cases"] as! [[String: Any]] {
            let p = c["previous"] as! String, t = c["text"] as! String
            let j = CrisisScreen.phraseJoined(p, t), f = CrisisScreen.phraseFlag(t, previous: p)
            if j != (c["joined"] as! String) || f != (c["phrase"] as! Bool) {
                let tail = p.unicodeScalars.suffix(3).map { String($0.value, radix: 16) }.joined(separator: " ")
                let head = t.unicodeScalars.prefix(3).map { String($0.value, radix: 16) }.joined(separator: " ")
                if seen.insert(tail + "|" + head).inserted { print("FABLE-DIFF tail [\(tail)] head [\(head)] joinedDiffers \(j != (c["joined"] as! String)) swiftFlag \(f) pyFlag \(c["phrase"] as! Bool)") }
            }
        }
    }
}

import XCTest
import Foundation
@testable import AmikaCore

/// Each expected value is what Python 3.13 gives for the same input (the review's gen.py). From the review's
/// MemReviewParityTests: the tests for B-8 and B-9, fixed on parity-guard. Its other memory nits (combining mark in
/// a name, NFC/NFD stems, final sigma, a newer code point, ß, a far day) stay with the review.
final class MemReviewParityTests: XCTestCase {
    static let wed = MemoryDay(year: 2026, month: 11, day: 18)!

    func testGreetingAfterEmojiWithVariationSelector() {
        XCTAssertTrue(MemoryRules.opensWithGreeting("\u{2600}\u{FE0F} Good morning!"), "memory.py opens_with_greeting: True")
        XCTAssertEqual(MemoryRules.followUpMoment("\u{2764}\u{FE0F} hey")?.rawValue, "greeting", "memory.py follow_up_moment: 'greeting'")
    }

    func testFollowUpIsRaisedOnEmojiGreeting() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mem-review-" + UUID().uuidString)
        let t0 = 1795000000.0
        final class Now: @unchecked Sendable { var t = 0.0 }
        let now = Now()
        let store = try MemoryStore(path: folder.appendingPathComponent("m.sqlite3"), clock: { now.t }, zone: TimeZone(identifier: "UTC")!)
        now.t = t0
        try store.addTurn(turnId: "a", userText: "My mum's been ill.", replyText: "Okay.", replyRaw: "Okay.", at: t0)
        _ = try store.learnFrom("My mum's been ill.", at: t0)
        now.t = t0 + 86400
        let recall = try store.recall("\u{2600}\u{FE0F} Good morning!", skipRecent: 0)
        XCTAssertTrue(recall.followUp.hasPrefix("Something he told you that a friend would ask about now"), "memory.py recall: follow_up set, thread marked asked")
        XCTAssertEqual(try store.threads().first?.state, "asked")
    }







    func testParseDuplicateKey() {
        XCTAssertEqual(MemoryLearnCall.parse(#"{"facts": ["a"], "facts": ["b"]}"#), ["b"], "json.loads keeps the last")
        XCTAssertEqual(MemoryLearnCall.parse(#"{"facts": ["b"], "facts": 3}"#), [], "json.loads keeps the last")
    }
    func testParseTrailingComma() {
        XCTAssertEqual(MemoryLearnCall.parse(#"{"facts": ["a",]}"#), [], "json.loads: ValueError")
        XCTAssertEqual(MemoryLearnCall.parse(#"{"facts": ["a"],}"#), [], "json.loads: ValueError")
    }
    func testParseBOM() {
        XCTAssertEqual(MemoryLearnCall.parse("\u{FEFF}" + #"{"facts": ["a"]}"#), [], "json.loads: ValueError (BOM)")
    }
    func testParseNumbersPythonTakes() {
        XCTAssertEqual(MemoryLearnCall.parse(#"{"facts": ["a"], "n": NaN}"#), ["a"])
        XCTAssertEqual(MemoryLearnCall.parse(#"{"facts": ["a"], "n": 1e999}"#), ["a"])
        XCTAssertEqual(MemoryLearnCall.parse(#"{"facts": ["a"], "n": 1e-999}"#), ["a"])
    }
    func testParseLoneSurrogateAndDepth() {
        XCTAssertEqual(MemoryLearnCall.parse(#"{"facts": ["a\ud83d", "b"]}"#).count, 2, "json.loads keeps both strings")
        let deep = #"{"facts": ["# + String(repeating: "[", count: 600) + String(repeating: "]", count: 600) + #", "a"]}"#
        XCTAssertEqual(MemoryLearnCall.parse(deep), ["a"], "json.loads: ['a']")
    }
    func testParseCheckedAgreesWithParse() {
        for raw in [#"{"facts": ["a"], "n": 1e999}"#, #"{"facts": ["a"], "n": 1e-999}"#] {
            XCTAssertEqual(MemoryLearnCall.parseChecked(raw), MemoryLearnCall.parse(raw), raw)
        }
        // parseChecked's nil is "not an object with a facts list" (counted malformed); parse gives [] there, as Python
        let raw = #"{"facts": ["a"], "facts": 3}"#
        XCTAssertNil(MemoryLearnCall.parseChecked(raw), raw)
        XCTAssertEqual(MemoryLearnCall.parse(raw), [], raw)
    }
}

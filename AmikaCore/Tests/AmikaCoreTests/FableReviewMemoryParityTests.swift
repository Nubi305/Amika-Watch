import XCTest
import Foundation
@testable import AmikaCore

/// Each expected value is what Python 3.13 gives for the same input (gen.py / cases.json in this folder).
final class MemReviewParityTests: XCTestCase {
    static let wed = MemoryDay(year: 2026, month: 11, day: 18)!

    func testGreetingAfterEmojiWithVariationSelector() {
        XCTAssertTrue(MemoryRules.opensWithGreeting("\u{2600}\u{FE0F} Good morning!"), "memory.py opens_with_greeting: True")
        XCTAssertEqual(MemoryRules.followUpMoment("\u{2764}\u{FE0F} hey")?.rawValue, "greeting", "memory.py follow_up_moment: 'greeting'")
    }

    func testFollowUpIsRaisedOnEmojiGreeting() throws {
        let folder = URL(fileURLWithPath: "/tmp/claude-0/s/730671473914/scratchpad/mem-review/swtmp/" + UUID().uuidString)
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

    func testNameWithCombiningMark() {
        XCTAssertEqual(MemoryRules.statedName("call me zoe\u{308} please"), "Zoe", "memory.py stated_name: 'Zoe'")
    }

    func testStemsOfDecomposedTextAfterPrecomposed() {
        XCTAssertEqual(MemoryRules.stems("Caf\u{E9} dinner booked").sorted(), ["book", "caf", "dinner"])  // as memory.py
        XCTAssertEqual(MemoryRules.stems("Cafe\u{301} dinner booked").sorted(), ["book", "cafe", "dinner"], "memory.py stems: cafe (a different string)")
    }

    func testFinalSigma() {
        XCTAssertEqual(MemoryRules.bare("\u{39F}\u{394}\u{39F}\u{3A3}"), "\u{3BF}\u{3B4}\u{3BF}\u{3C2}", "Python 'ΟΔΟΣ'.lower() ends in final sigma")
    }

    func testOneLineNewerCodePoint() {
        XCTAssertEqual(MemoryRules.oneLine("new emoji \u{1FAE9} here"), "new emoji here", "Python 3.13 (Unicode 15.1): U+1FAE9 is not printable")
    }

    func testEszettInDistress() {
        XCTAssertFalse(MemoryRules.distress.test("hopele\u{DF}"), "memory.py _DISTRESS.search: None")
    }

    func testFarDay() {
        let day = MemoryRules.eventDate("in 5000000 days the comet returns", said: Self.wed)
        XCTAssertNil(day, "memory.py event_date raises OverflowError; Swift gives \(day?.iso ?? "nil")")
        if let day { XCTAssertNotNil(MemoryDay.fromISO(day.iso), "the day it stores as event_on cannot be read back: \(day.iso)") }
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
        for raw in [#"{"facts": ["a"], "n": 1e999}"#, #"{"facts": ["a"], "n": 1e-999}"#, #"{"facts": ["a"], "facts": 3}"#] {
            XCTAssertEqual(MemoryLearnCall.parseChecked(raw), MemoryLearnCall.parse(raw), raw)
        }
    }
}

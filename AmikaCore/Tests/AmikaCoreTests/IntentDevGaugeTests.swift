import Foundation
import Testing
@testable import AmikaCore

// The intent dev gauge (F-intent-1702): how the word rules (Hands.intent, MacNeed.of) read 406 made-up lines labelled
// talk / hands / mac, as counts. RULE AUTHORS (phone-hands, phone-turn and anyone writing Hands.intent or MacNeed.of):
// DO NOT OPEN Fixtures/intent_dev_gauge.json; read the INTENT_DEV_GAUGE lines this test prints. It prints counts and
// line numbers only, never a line's text, and its checks hold for any rules, so a rule change never fails it.
// The same counts in Python: amika-watch-bridge/tools/intent_gauge.py on a verdict file this test writes when
// INTENT_DEV_GAUGE_VERDICTS names one.

struct IntentDevGauge {
    struct Line: Decodable { var label: String; var text: String }
    struct File: Decodable { var lines: [Line] }

    struct Counts: Equatable {
        var talk = 0, talkByHands = 0, talkByMac = 0, talkTaken = 0
        var hands = 0, handsRight = 0, handsWrong = 0, handsNobody = 0
        var mac = 0, macRight = 0, macWrong = 0, macNobody = 0
        var talkTakenLines: [Int] = []
    }

    /// Per line: does Hands.intent take it, does MacNeed.of take it.
    static func count(_ lines: [Line], verdict: (String) -> (hands: Bool, mac: Bool)) -> Counts {
        var c = Counts()
        for (n, line) in lines.enumerated() {
            let v = verdict(line.text)
            switch line.label {
            case "talk":
                c.talk += 1
                if v.hands { c.talkByHands += 1 }
                if v.mac { c.talkByMac += 1 }
                if v.hands || v.mac { c.talkTaken += 1; c.talkTakenLines.append(n + 1) }
            case "hands":
                c.hands += 1
                if v.hands { c.handsRight += 1 } else if v.mac { c.handsWrong += 1 } else { c.handsNobody += 1 }
            default:
                c.mac += 1
                if v.mac { c.macRight += 1 } else if v.hands { c.macWrong += 1 } else { c.macNobody += 1 }
            }
        }
        return c
    }

    static func load() throws -> [Line] {
        let url = try #require(Bundle.module.url(forResource: "Fixtures/intent_dev_gauge", withExtension: "json"))
        return try JSONDecoder().decode(File.self, from: Data(contentsOf: url)).lines
    }
}

@Suite struct IntentDevGaugeTests {
    @Test func printsTheRulesCountsOnTheDevLines() throws {
        let lines = try IntentDevGauge.load()
        let c = IntentDevGauge.count(lines) { (Hands.intent($0) != nil, MacNeed.of($0) != nil) }
        print("INTENT_DEV_GAUGE talk taken \(c.talkTaken) of \(c.talk) (by Hands.intent \(c.talkByHands), by MacNeed.of \(c.talkByMac)); lines \(c.talkTakenLines.map(String.init).joined(separator: ","))")
        print("INTENT_DEV_GAUGE hands requests \(c.hands): right family \(c.handsRight), wrong family \(c.handsWrong), nobody \(c.handsNobody)")
        print("INTENT_DEV_GAUGE mac requests \(c.mac): right family \(c.macRight), wrong family \(c.macWrong), nobody \(c.macNobody)")
        if let out = ProcessInfo.processInfo.environment["INTENT_DEV_GAUGE_VERDICTS"] {
            let rows = lines.map { ["hands": Hands.intent($0.text) != nil, "mac": MacNeed.of($0.text) != nil] }
            try JSONSerialization.data(withJSONObject: rows).write(to: URL(fileURLWithPath: out))
        }
        // Loose: true for any rules (the gauge reports, it never gates a rule change).
        #expect(c.talk + c.hands + c.mac == lines.count)
        #expect(c.handsRight + c.handsWrong + c.handsNobody == c.hands)
        #expect(c.macRight + c.macWrong + c.macNobody == c.mac)
        #expect(c.talkTaken <= c.talkByHands + c.talkByMac)
    }

    @Test func theFixtureIsTheDevSetItSaysItIs() throws {
        let lines = try IntentDevGauge.load()
        #expect(lines.count == 406)
        #expect(Dictionary(grouping: lines, by: \.label).mapValues(\.count) == ["talk": 141, "hands": 123, "mac": 142])
    }

    @Test func countingFollowsTheFamilies() {
        let lines = [IntentDevGauge.Line(label: "talk", text: "a"), .init(label: "talk", text: "b"),
                     .init(label: "hands", text: "a"), .init(label: "hands", text: "c"), .init(label: "hands", text: "b"),
                     .init(label: "mac", text: "b"), .init(label: "mac", text: "a"), .init(label: "mac", text: "c")]
        let c = IntentDevGauge.count(lines) { text in (text == "a", text == "b") }  // "a": hands, "b": mac, "c": none
        #expect(c.talkByHands == 1 && c.talkByMac == 1 && c.talkTaken == 2 && c.talkTakenLines == [1, 2])
        #expect(c.handsRight == 1 && c.handsNobody == 1 && c.handsWrong == 1)
        #expect(c.macRight == 1 && c.macWrong == 1 && c.macNobody == 1)
    }
}

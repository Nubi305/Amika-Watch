import Foundation
import Testing
@testable import AmikaCore

// Round 30 (phone-turn's turn door): what the hands did with a turn, by its id. The lines are made up here.
@Suite struct HandsOutcomeTests {
    let clock = HandsClock(now: Date(timeIntervalSince1970: 1_800_000_000), timeZone: TimeZone(identifier: "UTC")!)

    func reply(_ said: String, _ ledger: HandsLedger = HandsLedger()) -> (HandsReply, HandsIntent)? {
        guard let intent = Hands.intent(said), let r = Hands.reply(to: said, intent: intent, clock: clock, ledger: ledger, id: "x")
        else { return nil }
        return (r, intent)
    }

    func two() -> HandsLedger {
        var l = HandsLedger()
        for (id, m) in [("a", 5.0), ("b", 9.0)] {
            l.add(HandsBooking(id: id, kind: .timer, fireAt: clock.now.timeIntervalSince1970 + m * 60, text: "", lasts: m * 60), now: clock.now)
        }
        return l
    }

    @Test func eachOutcome() throws {
        let (booked, i1) = try #require(reply("set a timer for 10 minutes"))
        #expect(HandsOutcome.of(booked, intent: i1) == .acted)
        let (list, i2) = try #require(reply("what timers do I have?"))
        #expect(HandsOutcome.of(list, intent: i2) == .acted)
        let (which, i3) = try #require(reply("cancel a timer", two()))
        #expect(HandsOutcome.of(which, intent: i3) == .asked)
        let (confirm, i4) = try #require(reply("cancel all my timers", two()))
        #expect(HandsOutcome.of(confirm, intent: i4) == .asked)
        let (none, i5) = try #require(reply("cancel my timer"))
        #expect(HandsOutcome.of(none, intent: i5) == .nothing)
        #expect(HandsOutcome.of(HandsReply(text: HandsAfter.declinedLine, undoable: false), intent: nil) == .nothing)
    }

    @Test func readOnceAndOnlyTheLastThree() {
        var o = HandsOutcomes()
        o.record(nil, .acted)
        for (i, x) in [HandsOutcome.acted, .asked, .refused, .nothing].enumerated() { o.record("t\(i)", x) }
        #expect(o.take("t0") == nil)
        #expect(o.take("t2") == .refused)
        #expect(o.take("t2") == nil)
        #expect(o.take("t3") == .nothing)
    }

    @Test func phoneHandsRecordsTheRefusedPathToo() throws {
        let s = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("AmikaPhone/Services/PhoneHands.swift"), encoding: .utf8)
        // needs-you: a refused booking also lists a couldNot item, from a defer before the unchanged line (noteCouldNot).
        // the lead's review, SHOULD 2: `finish` files a refusal as refused, and an errand's answer as acted
        #expect(s.contains("if let failed = acted.failed {\n            outcomes.record(turnId, .refused)"))
        #expect(s.contains("outcomes.record(turnId, HandsOutcome.of(reply, intent: intent))"))
        #expect(s.contains("PhoneNeedsYou.shared.couldNot(turn: turn, asked: text, line: line, wipes: wipes)"))  // needs-you: noteCouldNot
        #expect(s.contains("func outcome(turnId: String) -> HandsOutcome? { outcomes.take(turnId) }"))
        #expect(s.contains("outcomes = HandsOutcomes()"))
    }

    /// Compile 47710801478: the button uses AmikaSpacing, which is AmikaCore's.
    @Test func theUndoButtonImportsAmikaCore() throws {
        let s = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("AmikaPhone/Views/HandsUndoButton.swift"), encoding: .utf8)
        #expect(s.contains("\nimport AmikaCore\n"))
    }
}

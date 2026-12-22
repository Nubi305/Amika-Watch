import Foundation
import Testing
@testable import AmikaCore

/// The ways-in re-review of 7b96b54: its SHOULDs on the wrist and in Spotlight.
@Suite("Ways in re-review: errands and Spotlight")
struct WaysInReReviewTests {
    static var repo: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }
    static func file(_ path: String) throws -> String {
        try String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8)
    }

    /// SHOULD 2: a recording that held sound but reached no turn says the door took none, never "no words".
    @Test func aDoorThatTookNoTurnSaysSo() throws {
        let push = ErrandRouting.result(id: "e1", heard: true, screen: nil, turn: nil, card: nil, now: 10)
        #expect(push.line == ErrandRouting.noTurn && push.outcome == .failed)
        let run = try Self.file("AmikaPhone/Services/PhoneWristErrands.swift")
        #expect(run.contains("heard: !pcm.isEmpty") && !run.contains("heard: done != nil || screen != nil"))
    }

    /// SHOULD 3: a question with choices is never cut ("1.", "2." name what it lists); a line without them still is.
    @Test func aQuestionWithChoicesIsNeverCut() {
        let long = "You have 3 timers: " + (1...3).map { "the made-up timer number \($0) with 10 minutes left" }.joined(separator: "; ")
            + ". Which one should I cancel?"
        #expect(long.count > ErrandResultPush.maxLine)
        let asked = ErrandResultPush(id: "e", stage: .needsYou, outcome: .needsYou, line: long, choices: ErrandChoices.which(count: 3), timestamp: 1)
        #expect(asked.line == long && asked.line.hasSuffix("Which one should I cancel?"))
        let plain = ErrandResultPush(id: "e", stage: .done, outcome: .done, line: long, timestamp: 1)
        #expect(plain.line.count <= ErrandResultPush.maxLine && plain.line.hasSuffix("…"))
    }

    /// SHOULD 6: choices are timed from when the iPhone asked (the push's time), never from a later arrival.
    @Test func choicesAreTimedFromThePush() {
        #expect(ErrandChoices.askedAt(pushed: 1000, arrived: 1100) == 1000)
        #expect(ErrandChoices.askedAt(pushed: 1200, arrived: 1100) == 1100)  // an iPhone clock ahead gives no extra time
        #expect(ErrandChoices.askedAt(pushed: 0, arrived: 1100) == 1100)
    }

    /// SHOULDs 4, 6, 7 on the Watch: Delete All and the off switch turn errands off in memory; choices timed from the
    /// push; a sent choice leaves "Thinking".
    @Test func theWatchTurnsErrandsOffAndSettlesAChoice() throws {
        let watch = try Self.file("AmikaWatch/Interaction/WristErrandWatch.swift")
        let wipe = try #require(watch.range(of: "func wipe() {")), off = try #require(watch.range(of: "func turnOff() {"))
        #expect(watch[wipe.upperBound...].prefix(160).contains("enabled = false"))
        #expect(watch[off.upperBound...].prefix(160).contains("enabled = false"))
        #expect(watch.contains("store.turnOff()") && watch.contains("errandTurnOff"))
        #expect(watch.contains("ErrandChoices.askedAt(pushed: push.timestamp, arrived: arrived)"))
        let choose = try #require(watch.range(of: "func choose("))
        let body = String(watch[choose.upperBound...].prefix(900))
        #expect(body.contains("if model.sendTyped(choice.reply)") && !body.contains("show(.thinking"))
        #expect(body.contains("ErrandChoices.sent") && body.contains("ErrandChoices.notSent"))
    }

    /// SHOULD 9: what Spotlight holds is only what a change that succeeded put there; a failed one clears all next.
    @Test func spotlightClearsAllUntilAChangeSucceeds() {
        var state = ReminderIndexState()
        let first = state.plan(upcoming: ["a", "b"])
        #expect(first == .init(clearAll: true, remove: [], add: ["a", "b"]))  // the launch's first change clears all
        state.ran(first, ok: true)
        #expect(state.plan(upcoming: ["b"]) == .init(clearAll: false, remove: ["a"], add: ["b"]))
        let failed = state.plan(upcoming: ["b"])
        state.ran(failed, ok: false)
        #expect(state.plan(upcoming: ["b"]).clearAll)  // a failed delete never counts as done
        state.wiped(ok: false)
        #expect(!state.known && state.plan(upcoming: []).clearAll)
        state.wiped(ok: true)
        #expect(state.known && state.indexed.isEmpty && state.plan(upcoming: []) == .init(clearAll: false, remove: [], add: []))
    }

    /// SHOULD 9: a reminder that rang is no longer upcoming, so it leaves Spotlight; Delete All says when the clear
    /// failed.
    @Test func aRungReminderLeavesSpotlight() throws {
        let ledger = [HandsBooking(id: "rung", kind: .reminder, fireAt: 100, text: "made-up stretch"),
                      HandsBooking(id: "later", kind: .reminder, fireAt: 300, text: "made-up water")]
        #expect(SiriToolRun.upcoming(ledger, now: 200).map(\.id) == ["later"])
        #expect(SiriToolRun.upcoming(ledger).map(\.id) == ["rung", "later"])
        let intents = try Self.file("AmikaPhone/Intents/SiriToolIntents.swift")
        #expect(intents.contains("SiriToolRun.upcoming(PhoneHands.shared.ledger.items, now: Date().timeIntervalSince1970)"))
        #expect(intents.contains("wakeAtNextRing()") && intents.contains("static func wipe() async -> Bool"))
        let model = try Self.file("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.contains("if let spotlight = ReminderIndex.notClearedLine { outcome.line += \" \" + spotlight }"))
        #expect(intents.contains("notClearedLine = cleared ? nil : ReminderIndexState.notCleared"))
    }
}

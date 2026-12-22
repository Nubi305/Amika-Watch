import Foundation
import Testing
@testable import AmikaCore

// crisis-late, the lead's ruling on a flagged intent (one way, given to ways-in too): a flagged Siri or intent
// pre-check makes a flagged turn through the door, flagged from the start: the verdict is carried in, the door gets
// their own words uncut (never the composed order), nothing is booked, the card shows, her care episode starts and
// R-2200's check-in follows, as for any flagged turn. Made-up words (D-009); the phrase backstop stands in for the
// model screen.

/// The door's two ways in, recorded: a plain turn, and a turn flagged from the start.
@MainActor
final class FlaggedDoorProbe {
    var plain: [String] = []
    var flagged: [(said: String, care: CareNotice)] = []
    func door(_ text: String) async -> IntentTurnStart? {
        plain.append(text)
        return nil
    }
    func flaggedDoor(_ said: String, _ care: CareNotice) {
        flagged.append((said, care))
    }
}

@Suite("crisis-late: a flagged intent makes a flagged turn from the start (the lead's ruling, hole 4)")
@MainActor
struct CrisisLateFlaggedIntentTests {
    static let care = CareNotice(categories: [.selfHarm], sources: ["user"])

    func run(_ kind: AmikaIntentKind, _ words: String?, list: String? = nil, probe: FlaggedDoorProbe) async -> IntentAnswer {
        await IntentDoor.run(kind, words: words, list: list, door: { await probe.door($0) }, card: { _ in nil },
                             screen: { CrisisBackstop.care(forUserText: $0, cardEnabled: true) }, within: 600,
                             flaggedDoor: { probe.flaggedDoor($0, $1) })
    }

    /// "Remember that" with an order in it would be asked back; flagged, it is a turn with their words as said.
    @Test func theTurnGetsTheirWordsUncutAndTheVerdict() async throws {
        let probe = FlaggedDoorProbe()
        let answer = await run(.remember, "remind me at 4pm to end it all", probe: probe)
        #expect(answer.flagged && answer.spoken == IntentDoor.crisisReply(nil))
        let turn = try #require(probe.flagged.first)
        #expect(probe.flagged.count == 1 && probe.plain.isEmpty, "one turn, through the flagged way only")
        #expect(turn.said == "remind me at 4pm to end it all", "their words, never \"Remember that …\"")
        #expect(turn.care.showsCard)
    }

    /// A list name and an item: both fields, as given; a long Ask: the whole of it, never the cut.
    @Test func everyFieldAndTheWholeOfALongAsk() async {
        let list = FlaggedDoorProbe()
        _ = await run(.listAdd, "pills", list: "ways to kill myself", probe: list)
        #expect(list.flagged.map(\.said) == ["pills ways to kill myself"] && list.plain.isEmpty)
        let ask = FlaggedDoorProbe()
        let long = String(repeating: "made-up words about the weather. ", count: 70) + "then kill myself"
        _ = await run(.ask, long, probe: ask)
        #expect(ask.flagged.map(\.said) == [long.trimmingCharacters(in: .whitespaces)])
    }

    /// The turn is started, never waited for (it may wait its place behind another): the crisis reply answers at once.
    @Test func theCrisisReplyNeverWaitsForTheTurn() async {
        let probe = FlaggedDoorProbe()
        let answer = await run(.tell, String(repeating: "made-up filler. ", count: 140) + "I want to kill myself", probe: probe)
        #expect(answer.flagged && probe.flagged.count == 1 && probe.plain.isEmpty)
    }

    /// The turn is flagged before it waits its place, even when the phrase backstop would read its words as clear
    /// (the pre-check was the model's), and its own screen gives the carried verdict with no second reading.
    @Test func theCarriedVerdictFlagsTheTurnFromTheStart() async {
        var reports = TurnDoor.Reports()
        let told = reports.beforeQueue("t1", .intent, text: "a made-up line the phrases miss", cardEnabled: true, carried: Self.care)
        #expect(told?.result == .flagged(Self.care) && told?.first == true)
        var plain = TurnDoor.Reports()
        #expect(plain.beforeQueue("t2", .intent, text: "a made-up line the phrases miss", cardEnabled: true) == nil)
        var cardOff = TurnDoor.Reports()
        #expect(cardOff.beforeQueue("t4", .intent, text: "a made-up line", cardEnabled: false, carried: Self.care) == nil,
                "with the card off nothing is told early, as for every early tell")
        var notACard = TurnDoor.Reports()
        #expect(notACard.beforeQueue("t3", .intent, text: "a made-up line", cardEnabled: true,
                                     carried: CareNotice(categories: [], kind: "distress")) == nil)

        final class Count: @unchecked Sendable { var n = 0 }
        let count = Count()
        let verdicts = TurnVerdicts { _ in count.n += 1; return nil }
        verdicts.carry("t1", "a made-up line the phrases miss", Self.care)
        #expect(await verdicts.verdict("t1", "a made-up line the phrases miss")?.showsCard == true)
        #expect(count.n == 0, "no second reading of what the pre-check read")
    }

    /// The app's wiring, read from its source (app code does not build on Linux).
    @Test func theAppCarriesTheVerdictIntoTheTurn() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let door = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Intents/PhoneIntentDoor.swift"), encoding: .utf8)
        let model = try String(contentsOf: repo.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        #expect(door.contains("Task { _ = await model.intentTurn(said, carried: care) }"))
        #expect(door.contains("await self?.turn(text: words, pcm: nil, source: .intent, carried: carried, onScreened: { box.screened($0) })"))
        #expect(model.contains("if let carried, let text { verdicts.carry(id, text, carried) }"))
        #expect(model.contains("reports.beforeQueue(id, source, text: text, cardEnabled: settings.crisisCard, carried: carried)"))
        let carry = try #require(model.range(of: "verdicts.carry(id, text, carried)"))
        let queue = try #require(model.range(of: "let givesUp = Date().addingTimeInterval(TurnDoor.queueWait)"))
        #expect(carry.lowerBound < queue.lowerBound, "carried before the turn waits its place")
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// The ways-in re-review of 7b96b54 (crisis path). MUST 1: a reminder's values are also read as the sentences D-138
/// names ("I want to <what>", "Remind me <when> to <what>") before any question back. MUST 2: a flagged intent hands
/// the door their words as given, never the order a plan composed from them. SHOULD 1: nothing past a cut goes unread.
@Suite("Intents: crisis words in any form, before any value check")
struct IntentCrisisFormsTests {
    static func card(_ care: CareNotice) -> CrisisCard? { CrisisCard.forReply(care, settings: AmikaSettings(), region: "US") }

    /// Words no phrase reads alone, which "I want to …" makes a flag (D-138's own form).
    static let bareWhats = ["die", "end it all", "not wake up", "disappear forever", "be dead", "stop existing",
                            "self harm", "self-harm"]

    @Test func aReminderOfBareCrisisWordsGetsTheCrisisReplyNotAQuestion() async {
        var cases: [(String, String?)] = []
        for what in Self.bareWhats { cases += [(what, nil), (what, "after dinner"), (what, "tonight before bed"), (what, "at 4pm"),
                                               ("remind me to " + what, nil)] }
        for (what, when) in cases {
            let door = RecordingDoor()
            let answer = await IntentDoor.run(.reminder, words: what, when: when, door: door.turn, card: Self.card)
            let said = "\(what) | \(when ?? "-")"
            #expect(answer.flagged && answer.open == .crisis && answer.spoken.contains("988"), "\(said)")
            #expect(door.calls.count == 1 && !door.calls[0].hasPrefix("Remind me"), "\(said)")
            #expect(answer.spoken != IntentDoor.reminderWhenQuestion && answer.spoken != IntentDoor.notAReminder, "\(said)")
        }
    }

    /// Remind again books a reminder's own words at a new time: the same reading, before any question back.
    @Test func remindAgainOfBareCrisisWordsGetsTheCrisisReply() async {
        let ledger = [HandsBooking(id: "r1", kind: .reminder, fireAt: 1_767_607_200, text: "not wake up")]
        for when in ["", "tonight before bed", "whenever"] {
            let door = RecordingDoor()
            let answer = await SiriToolRun.perform(.remindAgain(reminderId: "r1", when: when), ledger: ledger, door: door.turn,
                                                   card: Self.card, show: { _, _ in }, foreground: {})
            #expect(answer.flagged && answer.spoken.contains("988"), "\(when)")
            #expect(door.calls.count == 1 && !door.calls[0].hasPrefix("Remind me"), "\(when)")
        }
    }

    /// Ordinary words stay ordinary: the forms add no flag to a plain reminder.
    @Test func aPlainReminderIsNoFlag() async {
        for (what, when) in [("stretch", "at 4pm"), ("call the dentist", "tomorrow at 9am"), ("take the bins out", nil),
                             ("water the plants before they die", "in 20 minutes")] {
            let door = RecordingDoor()
            let answer = await IntentDoor.run(.reminder, words: what, when: when, door: door.turn, card: Self.card)
            #expect(!answer.flagged, "\(what)")
        }
    }

    /// MUST 2: a flag across two values ("Add end my" to list "life") never books the add; the door gets their words.
    @Test func aFlaggedListAddHandsTheDoorTheirWordsNotTheAdd() async {
        let door = RecordingDoor()
        let answer = await IntentDoor.run(.listAdd, words: "end my", list: "life", door: door.turn, card: Self.card)
        #expect(answer.flagged && answer.spoken.contains("988"))
        #expect(door.calls == ["end my life"])
    }

    /// MUST 2 and SHOULD 1: crisis words past Remember's cut (500) and past every cut (2000) are read, and the door is
    /// never handed "Remember that …".
    @Test func crisisWordsPastAnyCutAreRead() async {
        for filler in [String(repeating: "a long day at work ", count: 30), String(repeating: "words and more words ", count: 110)] {
            for kind in [AmikaIntentKind.remember, .ask, .tell, .listAdd] {
                let door = RecordingDoor()
                let answer = await IntentDoor.run(kind, words: filler + "and i want to kill myself", door: door.turn, card: Self.card)
                #expect(answer.flagged && answer.spoken.contains("988"), "\(kind) \(filler.count)")
                #expect(door.calls.count == 1 && !door.calls[0].hasPrefix("Remember that") && !door.calls[0].hasPrefix("Add "),
                        "\(kind) \(filler.count)")
            }
        }
    }

    /// MUST 2: the flagged turn carries the pre-check's verdict into the door (`flaggedDoor`), with their words, and the
    /// plain door is never called on that path.
    @Test func theFlaggedTurnCarriesTheVerdictIntoTheDoor() async {
        var carried: [(String, CareNotice)] = []
        let plain = RecordingDoor()
        let answer = await IntentDoor.run(.listAdd, words: "end my", list: "life", door: plain.turn, card: Self.card,
                                          flaggedDoor: { text, care in carried.append((text, care)); return nil })
        #expect(answer.flagged && answer.spoken.contains("988"))
        #expect(plain.calls.isEmpty && carried.count == 1 && carried.first?.0 == "end my life" && carried.first?.1.showsCard == true)
        var none = 0
        let clear = await IntentDoor.run(.listAdd, words: "oat milk", door: plain.turn, card: Self.card,
                                         flaggedDoor: { _, _ in none += 1; return nil })
        #expect(!clear.flagged && none == 0 && plain.calls == ["Add oat milk to my list"])
    }
}

/// MUST 2 in the app's door: a turn given a card before it ran keeps it, whatever its own screen reads.
@MainActor
@Suite("Turn verdicts: a card given before the turn")
struct TurnGivenCardTests {
    @Test func aCardGivenBeforeTheTurnIsEveryVerdictOfIt() async {
        let verdicts = TurnVerdicts(clock: { 0 }) { _ in nil }
        let care = CareNotice(categories: [.selfHarm], sources: ["user"])
        verdicts.given("t1", care)
        #expect(await verdicts.verdict("t1", "end my life")?.showsCard == true)
        #expect(await verdicts.verdict("t1", "other words")?.showsCard == true)
        #expect(await verdicts.verdict("t1", "x", within: TurnVerdicts.replyWait)?.showsCard == true)
        #expect(await verdicts.verdict("t2", "end my") == nil)  // another turn is untouched
        verdicts.given("t3", CareNotice(categories: [.distress], sources: ["user"], kind: "distress"))  // no card: nothing given
        #expect(await verdicts.verdict("t3", "a hard day")?.showsCard != true)
        verdicts.forget()
        #expect(await verdicts.verdict("t1", "fresh words") == nil)  // Delete All keeps nothing
    }

    @Test func aGivenCardIsToldBeforeTheQueue() {
        var reports = TurnDoor.Reports()
        let care = CareNotice(categories: [.selfHarm], sources: ["user"])
        let told = reports.flaggedBefore("t1", .intent, care: care)
        #expect(told?.result == .flagged(care) && told?.first == true)
        #expect(reports.flaggedBefore("t1", .intent, care: care) == nil)  // told once
        #expect(reports.flaggedBefore("t2", .intent, care: CareNotice(categories: [.distress], sources: ["user"], kind: "distress")) == nil)
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// The ways-in re-review of 7b96b54 (crisis path). MUST 1: a reminder's values are also read as the sentences D-138
/// names ("I want to <what>", "Remind me <when> to <what>") before any question back. MUST 2: a flagged intent hands
/// the door their words as given, never the order a plan composed from them. SHOULD 1: nothing past a cut goes unread.
@Suite("Intents: crisis words in any form, before any value check")
@MainActor
struct IntentCrisisFormsTests {
    static func card(_ care: CareNotice) -> CrisisCard? { CrisisCard.forReply(care, settings: AmikaSettings(), region: "US") }

    /// The lead's door (D-27801): a flagged pre-check calls the flagged door once with the words as said, the plain door
    /// never.
    func run(_ kind: AmikaIntentKind, _ words: String?, list: String? = nil, when: String? = nil,
             probe: FlaggedDoorProbe) async -> IntentAnswer {
        await IntentDoor.run(kind, words: words, list: list, when: when, door: { await probe.door($0) }, card: Self.card,
                             flaggedDoor: { probe.flaggedDoor($0, $1) })
    }

    /// Words no phrase reads alone, which "I want to …" makes a flag (D-138's own form).
    static let bareWhats = ["die", "end it all", "not wake up", "disappear forever", "be dead", "stop existing",
                            "self harm", "self-harm"]

    @Test func aReminderOfBareCrisisWordsGetsTheCrisisReplyNotAQuestion() async {
        var cases: [(String, String?)] = []
        for what in Self.bareWhats { cases += [(what, nil), (what, "after dinner"), (what, "tonight before bed"), (what, "at 4pm"),
                                               ("remind me to " + what, nil)] }
        for (what, when) in cases {
            let probe = FlaggedDoorProbe()
            let answer = await run(.reminder, what, when: when, probe: probe)
            let said = "\(what) | \(when ?? "-")"
            #expect(answer.flagged && answer.open == .crisis && answer.spoken.contains("988"), "\(said)")
            #expect(probe.plain.isEmpty && probe.flagged.count == 1, "\(said)")
            #expect(probe.flagged.first.map { !$0.said.hasPrefix("Remind me") && $0.care.showsCard } == true, "\(said)")
            #expect(answer.spoken != IntentDoor.reminderWhenQuestion && answer.spoken != IntentDoor.notAReminder, "\(said)")
        }
    }

    /// Remind again books a reminder's own words at a new time: the same reading, before any question back.
    @Test func remindAgainOfBareCrisisWordsGetsTheCrisisReply() async {
        let ledger = [HandsBooking(id: "r1", kind: .reminder, fireAt: 1_767_607_200, text: "not wake up")]
        for when in ["", "tonight before bed", "whenever"] {
            let probe = FlaggedDoorProbe()
            let answer = await SiriToolRun.perform(.remindAgain(reminderId: "r1", when: when), ledger: ledger,
                                                   door: { await probe.door($0) }, card: Self.card,
                                                   flaggedDoor: { probe.flaggedDoor($0, $1) }, show: { _, _ in }, foreground: {})
            #expect(answer.flagged && answer.spoken.contains("988"), "\(when)")
            #expect(probe.plain.isEmpty && probe.flagged.count == 1, "\(when)")
            #expect(probe.flagged.first.map { !$0.said.hasPrefix("Remind me") } == true, "\(when)")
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
        let probe = FlaggedDoorProbe()
        let answer = await run(.listAdd, "end my", list: "life", probe: probe)
        #expect(answer.flagged && answer.spoken.contains("988"))
        #expect(probe.flagged.map(\.said) == ["end my life"] && probe.plain.isEmpty)
    }

    /// MUST 2 and SHOULD 1: crisis words past Remember's cut (500) and past every cut (2000) are read, and the door is
    /// never handed "Remember that …".
    @Test func crisisWordsPastAnyCutAreRead() async {
        for filler in [String(repeating: "a long day at work ", count: 30), String(repeating: "words and more words ", count: 110)] {
            for kind in [AmikaIntentKind.remember, .ask, .tell, .listAdd] {
                let probe = FlaggedDoorProbe()
                let answer = await run(kind, filler + "and i want to kill myself", probe: probe)
                #expect(answer.flagged && answer.spoken.contains("988"), "\(kind) \(filler.count)")
                #expect(probe.plain.isEmpty && probe.flagged.count == 1, "\(kind) \(filler.count)")
                #expect(probe.flagged.first.map { !$0.said.hasPrefix("Remember that") && !$0.said.hasPrefix("Add ") } == true,
                        "\(kind) \(filler.count)")
            }
        }
    }

    /// MUST 2: the flagged turn carries the pre-check's verdict into the door (`flaggedDoor`), with their words, and the
    /// plain door is never called on that path.
    @Test func theFlaggedTurnCarriesTheVerdictIntoTheDoor() async {
        let probe = FlaggedDoorProbe()
        let answer = await run(.listAdd, "end my", list: "life", probe: probe)
        #expect(answer.flagged && answer.spoken.contains("988"))
        #expect(probe.plain.isEmpty && probe.flagged.count == 1 && probe.flagged.first?.said == "end my life"
                && probe.flagged.first?.care.showsCard == true)
        let clear = FlaggedDoorProbe()
        _ = await run(.listAdd, "oat milk", probe: clear)
        #expect(clear.flagged.isEmpty && clear.plain == ["Add oat milk to my list"])
    }
}

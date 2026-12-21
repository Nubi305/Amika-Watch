import Foundation
import Testing
@testable import AmikaCore

// crisis-late, audit holes 4 (the lead's part) and 12 (docs/research/CRISIS_AUDIT_2026-12-20.md). Made-up words; the
// screen is the phrase backstop standing in for the model (the model screen is not in the repo), so what the model
// would add is not measured here.

/// Counts the door's calls and the screen's reads.
@MainActor
final class DoorProbe {
    var doorCalls = 0
    var screened: [String] = []
    func door(_ text: String) async -> IntentTurnStart? {
        doorCalls += 1
        return nil
    }
    func screen(_ text: String) async -> CareNotice? {
        screened.append(text)
        return CrisisBackstop.care(forUserText: text, cardEnabled: true)
    }
}

@Suite("crisis-late: Siri's ask-back and cut words are screened first (audit hole 4, the lead's part)")
@MainActor
struct CrisisLateIntentTests {
    func run(_ kind: AmikaIntentKind, _ words: String?, list: String? = nil, probe: DoorProbe) async -> IntentAnswer {
        await IntentDoor.run(kind, words: words, list: list, door: { await probe.door($0) }, card: { _ in nil },
                             screen: { await probe.screen($0) }, within: 600)  // the verdict, not the bound (R-97200)
    }

    @Test func rememberThatAsksBackIsScreenedFirst() async {
        let probe = DoorProbe()
        let answer = await run(.remember, "remind me at 4pm to end it all", probe: probe)
        #expect(answer.flagged && answer.spoken == IntentDoor.crisisReply(nil))
        #expect(probe.doorCalls == 0 && probe.screened == ["remind me at 4pm to end it all"])
    }

    @Test func aListNameIsScreenedBeforeTheAskBack() async {
        let probe = DoorProbe()
        let answer = await run(.listAdd, "pills", list: "ways to kill myself", probe: probe)
        #expect(answer.flagged, "\(answer.spoken)")
        #expect(probe.doorCalls == 0 && probe.screened == ["pills ways to kill myself"])
        // the item missing (Siri no longer asks for it before perform): the list's name alone is screened
        let empty = DoorProbe()
        #expect(await run(.listAdd, nil, list: "ways to kill myself", probe: empty).flagged)
        #expect(empty.doorCalls == 0)
    }

    @Test func theTailACutDroppedIsScreened() async {
        let probe = DoorProbe()
        let long = String(repeating: "made-up words about the weather. ", count: 70) + "then kill myself"
        #expect(long.count > IntentDoor.maxCharacters)
        let answer = await run(.ask, long, probe: probe)
        #expect(answer.flagged && probe.doorCalls == 0)
        #expect(probe.screened == [long.trimmingCharacters(in: .whitespaces)])
    }

    @Test func plainWordsMakeTheirTurnAsBefore() async {
        let probe = DoorProbe()
        let answer = await run(.remember, "my made-up locker is number 12", probe: probe)
        #expect(probe.screened.isEmpty, "a whole turn's own screen reads it")
        #expect(probe.doorCalls == 1 && answer.spoken == IntentDoor.noTurn)
        let asks = DoorProbe()
        let back = await run(.remember, nil, probe: asks)
        #expect(back.spoken == IntentDoor.rememberQuestion && asks.screened.isEmpty && asks.doorCalls == 0)
        let item = DoorProbe()
        #expect(await run(.listAdd, "made-up oat milk", list: "my weekly big shopping list", probe: item).spoken
                == IntentDoor.notAListItem)
        #expect(item.screened.count == 1 && item.doorCalls == 0)
    }
}

@Suite("crisis-late: shared text gets the turn's full screen (audit hole 12)")
struct CrisisLateShareTests {
    static let note = "By the time you read this I'll be gone. I'm sorry. Please look after the cat."
    static let now = Date(timeIntervalSince1970: 1_800_000_000)
    static let item = SharedItem(id: "s1", kind: .text, text: note, at: now.timeIntervalSince1970)
    static let care = CareNotice(categories: [.selfHarm], sources: ["user"])

    @Test func thePhraseScreenAloneMissedIt() {
        #expect(!ShareInbox.readsAsCrisis(Self.item))
        #expect(ShareInbox.herLine(Self.item) == ShareInbox.textLine)
    }

    @Test func aFlagGivesTheCareLineTheCardAndNoContext() {
        #expect(ShareInbox.readsAsCrisis(Self.item, screened: Self.care))
        #expect(ShareInbox.herLine(Self.item, screened: Self.care) == ShareInbox.careLine)
        #expect(ShareInbox.care(Self.item, cardEnabled: true, screened: Self.care) == Self.care)
        #expect(ShareInbox.care(Self.item, cardEnabled: false, screened: Self.care) == nil)
        #expect(!ShareInbox.contextNote([Self.item], now: Self.now).isEmpty, "unflagged: in her context, as before")
        #expect(ShareInbox.contextNote([Self.item], now: Self.now, flagged: ["s1"]).isEmpty)
    }

    @Test func aClearScreenChangesNothing() {
        let plain = SharedItem(id: "s2", kind: .text, text: "A made-up recipe for lentil soup.", at: Self.now.timeIntervalSince1970)
        #expect(ShareInbox.herLine(plain, screened: nil) == ShareInbox.textLine)
        #expect(ShareInbox.contextNote([plain], now: Self.now, flagged: ["s1"]).count == 2)
    }
}

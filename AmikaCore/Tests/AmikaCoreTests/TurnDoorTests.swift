import Foundation
import Testing
@testable import AmikaCore

/// The iPhone's one turn door (ways-in's App Intents, the Talk button, Send) and the hands' line filed in her history
/// (HandsHistory). Made-up lines.
struct TurnDoorTests {
    struct Line: Equatable { let id: Int; let hers: Bool; let text: String }

    func reply(_ lines: [Line], after mark: Int?) -> Line? {
        TurnDoor.reply(lines, after: mark, id: \.id, hers: \.hers)
    }

    @Test func herLastLineAfterTheMarkIsTheTurnsReply() {
        let lines = [Line(id: 1, hers: false, text: "hi"), Line(id: 2, hers: true, text: "Hey."),
                     Line(id: 3, hers: false, text: "Ask Amika how long pasta takes"), Line(id: 4, hers: true, text: "About ten minutes.")]
        #expect(reply(lines, after: 2)?.text == "About ten minutes.")
        #expect(reply(lines, after: nil)?.text == "About ten minutes.")
    }

    @Test func nothingOfHersAfterTheMarkIsNil() {
        let lines = [Line(id: 1, hers: true, text: "Hey."), Line(id: 2, hers: false, text: "hello?")]
        #expect(reply(lines, after: 1) == nil)
        #expect(reply([], after: nil) == nil)
    }

    @Test func deleteAllDuringTheTurnHandsNothingBack() {  // the mark is gone: Chat was emptied
        #expect(reply([Line(id: 9, hers: true, text: "Sure.")], after: 4) == nil)
    }

    @Test func theAppHasOneDoorAndFilesTheHandsLine() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        #expect(model.contains("func turn(text: String?, pcm: Data?, source: TurnDoor.Source) async -> ChatLine?"))
        #expect(model.contains("TurnDoor.reply(chat, after: mark"))
        // queued behind a running turn as Send is, never dropped; the person's draft is not this door's
        let door = try #require(model.range(of: "func turn(text: String?, pcm: Data?, source: TurnDoor.Source)"))
        let body = String(model[door.lowerBound...].prefix(1800))
        #expect(body.contains("while phoneTurnActive || streaming.isBusy"))
        #expect(!body.contains("streaming.input"))
        // HandsHistory: the hands get the turn's id, and her history keeps their line (titles quoted) over the spoken one
        #expect(model.contains("screened: verdict, turnId: id)"))
        #expect(model.contains("amika: PhoneHands.shared.history(turnId: id) ?? line.text"))
    }
}

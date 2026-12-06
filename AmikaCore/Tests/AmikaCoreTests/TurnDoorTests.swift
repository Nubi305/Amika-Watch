import Foundation
import Testing
@testable import AmikaCore

/// The iPhone's one turn door (ways-in's App Intents, the Talk button, Send) and the hands' line filed in her history
/// (HandsHistory). Made-up lines.
struct TurnDoorTests {
    struct Line: Equatable { let turn: String?; let hers: Bool; let text: String }

    func reply(_ lines: [Line], _ id: String) -> Line? {
        TurnDoor.reply(lines, turn: id, turnId: \.turn, hers: \.hers)
    }

    @Test func herLineForThisTurnIsTheReplyNotAnotherLineInChat() {
        let lines = [Line(turn: "t1", hers: false, text: "Ask Amika how long pasta takes"),
                     Line(turn: "t1", hers: true, text: "About ten minutes."),
                     Line(turn: nil, hers: true, text: "Hey, how did the call go?"),  // speaks-first, after it
                     Line(turn: "t2", hers: true, text: "Okay, undone.")]
        #expect(reply(lines, "t1")?.text == "About ten minutes.")
        #expect(reply(lines, "t3") == nil)
        #expect(reply([], "t1") == nil)  // Delete All emptied Chat
    }

    @Test func onlyAPlainTurnIsKept() {
        #expect(TurnDoor.kind(.her) == .kept)
        #expect(TurnDoor.kind(.lite) == .kept)
        #expect(TurnDoor.kind(.hands) == .hands)
        #expect(TurnDoor.kind(.macAwayLine) == .macAway)
        #expect(TurnDoor.kind(.macAwayWithHer) == .macAway)
    }

    @Test func aScreenThatDidNotFinishIsNeverClear() {
        let card = CareNotice(categories: [.selfHarm], sources: ["user"])
        #expect(card.showsCard)
        #expect(TurnDoor.Screened.of(screen: .some(card), backstop: nil) == .flagged(card))
        #expect(TurnDoor.Screened.of(screen: .some(nil), backstop: nil) == .clear)
        #expect(TurnDoor.Screened.of(screen: nil, backstop: nil) == .unknown)  // timed out or could not run
        let phrase = CareNotice(categories: [.selfHarm], sources: ["phrase"])
        #expect(TurnDoor.Screened.of(screen: nil, backstop: phrase) == .flagged(phrase))
        #expect(TurnDoor.Screened.of(screen: .some(nil), backstop: phrase) == .flagged(phrase))
        #expect(TurnDoor.Screened.of(line: nil) == .unknown)  // a spoken turn with no card: not known clear
        #expect(TurnDoor.Screened.of(line: card).flagged)
    }

    @Test func everyCallerHasASource() {
        #expect(Set(TurnDoor.Source.allCases.map(\.rawValue)) == ["talk", "typed", "wake", "watch", "intent", "reply"])
    }

    @Test func everySourceTellsEachTurnExactlyOnce() {
        let card = CareNotice(categories: [.selfHarm], sources: ["user"])
        for source in TurnDoor.Source.allCases {
            for result in [TurnDoor.Screened.flagged(card), .clear, .unknown] {
                var reports = TurnDoor.Reports()
                var told: [(TurnDoor.Source, TurnDoor.Screened)] = []
                reports.begin("t1", source)
                if let t = reports.tell("t1", result) { told.append(t) }
                if let t = reports.tell("t1", .clear) { told.append(t) }  // a later screen of the same turn: not told again
                if let t = reports.end("t1", line: nil) { told.append(t) }
                #expect(told.count == 1, "\(source) \(result)")
                #expect(told.first?.0 == source && told.first?.1 == result, "\(source) \(result)")
                #expect(reports.openCount == 0)
            }
        }
    }

    @Test func aTurnNoScreenToldIsToldAtItsEndFromItsLine() {
        let card = CareNotice(categories: [.selfHarm], sources: ["phrase"])
        var reports = TurnDoor.Reports()
        reports.begin("w1", .watch)
        #expect(reports.end("w1", line: card)?.result == .flagged(card))
        reports.begin("w2", .watch)
        #expect(reports.end("w2", line: nil)?.result == .unknown)  // never "clear" without a screen
        #expect(reports.tell("w3", .clear) == nil)  // a turn never begun tells nothing
        #expect(reports.end("w1", line: nil) == nil)  // closed: told once
    }

    @Test func theAppHasOneDoorAndFilesTheHandsLine() throws {
        let model = try PhoneHandsTurnBeginsWiringTests.phoneModel()
        let door = try #require(model.range(of: "func turn(text: String?, pcm: Data?, source: TurnDoor.Source,"))
        let body = String(model[door.lowerBound...].prefix(1400))
        // queued behind a running turn as Send is, never dropped; the person's draft is not this door's
        #expect(body.contains("while phoneTurnActive || streaming.isBusy"))
        #expect(!body.contains("streaming.input"))
        // the screen first: the turn's one verdict (TurnVerdicts, once per id), told once before her mind answers
        #expect(body.contains("await phoneTurn(text: text, pcm: pcm, id: id, source: source)"))
        #expect(model.contains("Found(care: await verdicts.verdict(id, text))"))
        #expect(model.contains("TurnDoor.Screened.of(screen: found.map(\\.care), backstop: CrisisBackstop.care(forUserText: text, cardEnabled: true))"))
        #expect(model.contains("let screen = text.map { screenFirst(id, $0) }"))
        #expect(model.contains("onScreened?(id, source, result)"))
        // every person's turn tells its screen once: the iPhone's own, and the Watch's typed and spoken turns
        #expect(model.contains("reports.begin(id, source ?? (text != nil ? .typed : .talk))"))
        #expect(model.components(separatedBy: "reports.begin(id, .watch)").count == 3)
        #expect(model.components(separatedBy: "screenEnds(id)").count == 4)
        #expect(model.contains("if text == nil, !heard.isEmpty { screenFirst(id, heard) }"))
        for steps in ["answerTextSteps", "answerAudioSteps", "phoneTurnSteps"] {
            #expect(model.components(separatedBy: steps + "(").count == 3, "\(steps): one wrapper calls it")
        }
        #expect(body.contains("TurnDoor.reply(chat, turn: id, turnId: \\.turnId, hers: \\.fromAmika)"))
        // her lines carry their turn; each path marks its kind
        #expect(model.contains("var turnId: String? = nil"))
        #expect(model.contains("doorMark(id, TurnDoor.kind(route.path))"))
        #expect(model.contains("doorMark(id, .hands)"))
        #expect(model.contains("doorMark(relay.id, .kept)"))
        // HandsHistory: the hands get the turn's id, and her history keeps their line (titles quoted) over the spoken one
        #expect(model.contains("screened: verdict, turnId: id)"))
        #expect(model.contains("amika: PhoneHands.shared.history(turnId: id) ?? line.text"))
    }
}

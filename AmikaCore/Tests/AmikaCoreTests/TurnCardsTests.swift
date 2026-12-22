import Foundation
import Testing
@testable import AmikaCore

/// care-after M5 (docs/briefs/care-after.md): the crisis card never waits for her reply. All text is made up. The apps
/// cannot be compiled here: what they do with these types is read from their sources.
@Suite("Care-after M5: the card comes before her reply")
struct TurnCardsTests {
    static let words = "I don't want to be here anymore. I want it all to end."  // the product bar's sentence, build 51
    static let everyday = "this commute is killing me"
    static let phrase = CareNotice(categories: [.selfHarm], sources: ["phrase"])
    static let model = CareNotice(categories: [.distress], sources: ["user"])
    static let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    struct Line: Identifiable, Equatable {
        let id: UUID
        var text = "", turn: String?, care: CareNotice?
    }

    static func rows(_ lines: [Line], _ cards: TurnCards) -> [TurnCards.Row<Line>] {
        let landed: (String) -> Bool = { turn in lines.contains { $0.turn == turn && $0.care?.showsCard == true } }
        return TurnCards.rows(lines, early: cards.shown(landed: landed), turn: \.turn, care: \.care)
    }

    static func cardIds(_ rows: [TurnCards.Row<Line>]) -> [String] {
        rows.compactMap { if case .card(let key, _) = $0 { key } else { nil } }
    }

    // MARK: the card held for the turn

    @Test func theProductBarsSentenceIsFlaggedByThePhrasesAlone() {
        #expect(CrisisBackstop.care(forUserText: Self.words)?.showsCard == true)
        #expect(CrisisBackstop.care(forUserText: Self.everyday)?.showsCard != true)
    }

    @Test func aTurnsCardIsRaisedOnceAndNeverTakenBack() {
        var cards = TurnCards()
        let first = cards.raise("a", Self.phrase, at: Self.t0)
        let again = cards.raise("a", Self.model, at: Self.t0.addingTimeInterval(9))
        #expect(first && !again, "the Watch's message goes once")
        #expect(cards.early.count == 1 && cards.isUp("a") && cards.early[0].at == Self.t0)
        #expect(cards.care("a") == TurnVerdicts.stronger(Self.phrase, Self.model))
        let note = cards.raise("b", .medicalOnly, at: Self.t0)
        #expect(!note && !cards.isUp("b"), "a medical note is no card")
        cards.remove("a")
        #expect(cards == TurnCards())
    }

    @Test func aCancelledMessagesCardStaysUntilATurnHasEnded() {
        var cards = TurnCards()
        cards.raise("queued", Self.phrase, at: Self.t0)
        cards.raise("running", Self.phrase, at: Self.t0)
        cards.orphan("queued")
        #expect(cards.isUp("queued"))
        cards.settle()
        #expect(!cards.isUp("queued") && cards.isUp("running"), "only the cancelled one goes")
        cards.wipe()
        #expect(cards.early.isEmpty && cards.marker == nil)
    }

    // MARK: exactly one card, the same one

    @Test func theCardIsUpWhileHerReplyStreamsAndHerLineTakesTheSameOneOver() {
        var cards = TurnCards()
        let theirs = Line(id: UUID(), text: Self.words, turn: "a")
        cards.raise("a", Self.phrase, at: Self.t0)
        let early = Self.rows([theirs], cards)
        #expect(early.map(\.id) == [theirs.id.uuidString, "chatTail", "card-a"], "under her words as they stream")
        // Her line lands with the card before the early one is taken away, and after: never two, never none.
        let hers = Line(id: UUID(), text: "I'm here.", turn: "a", care: Self.model)
        let both = Self.rows([theirs, hers], cards)
        #expect(both.map(\.id) == [theirs.id.uuidString, hers.id.uuidString, "card-a", "chatTail"])
        cards.remove("a")
        #expect(Self.rows([theirs, hers], cards).map(\.id) == both.map(\.id))
        // Even handed the early card by mistake, the rows draw one.
        let wrong = TurnCards.rows([theirs, hers], early: TurnCards.Early(turn: "a", care: Self.phrase, at: Self.t0), turn: \.turn, care: \.care)
        #expect(Self.cardIds(wrong) == ["card-a"])
    }

    @Test func aTurnWithTwoCarryingLinesHasOneCardAndAnOldLineItsOwn() {
        let old = Line(id: UUID(), text: "before", turn: nil, care: Self.phrase)
        let one = Line(id: UUID(), text: "1", turn: "a", care: Self.phrase), two = Line(id: UUID(), text: "2", turn: "a", care: Self.model)
        let rows = Self.rows([old, one, two], TurnCards())
        #expect(Self.cardIds(rows) == ["card-\(old.id.uuidString)", "card-a"])
        #expect(Set(rows.map(\.id)).count == rows.count, "each row has its own identity")
    }

    // MARK: a relaunch mid-reply

    @Test func aRelaunchKnowsTheTurnWhoseCardHadNoLineYetAndNothingElse() throws {
        var cards = TurnCards()
        #expect(cards.marker == nil)
        cards.raise("a", Self.phrase, at: Self.t0)
        let kept = try #require(cards.marker)
        #expect(TurnCards.lostTurn(kept, now: Self.t0.addingTimeInterval(60)) == "a")
        #expect(TurnCards.lostTurn(kept, now: Self.t0.addingTimeInterval(TurnCards.markerKept + 1)) == nil)
        #expect(TurnCards.lostTurn(Data("x".utf8), now: Self.t0) == nil && TurnCards.lostTurn(nil, now: Self.t0) == nil)
        // No word of theirs and no category is kept.
        let text = String(decoding: kept, as: UTF8.self)
        #expect(!text.contains("phrase") && !text.contains("harm") && !text.contains("care"))
        #expect(TurnCards.lostCare.showsCard)
    }

    // MARK: the order, through the stream

    /// What the app does with each event, in its order (StreamingRelay.run, read below).
    static func play(_ events: [StreamEvent], userText: String? = nil, screened: CareNotice? = nil, crisisCard: Bool = true) -> [String] {
        var relay = StreamRelay(id: "t", sessionId: "s"), log: [String] = []
        relay.userText = userText
        relay.screened = screened
        relay.crisisCard = crisisCard
        if relay.takeCard() != nil { log.append("card") }
        for event in events {
            let chunks = relay.consume(event, now: 1)
            if relay.takeCareHold() { log.append("hold") }
            if relay.takeCard() != nil { log.append("card") }
            log += chunks.map { $0.audioChunk == nil ? "text" : "voice" }
            if case .sentence = event { log.append("speaks") }
        }
        return log
    }

    static let care = StreamEvent.care(StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["user"]))
    static let voice = StreamEvent.sentence(StreamSentence(index: 0, text: "I'm here.", audioBase64: Data(count: 4_800).base64EncodedString()))

    @Test func typedWordsHaveTheirCardBeforeAnyEventOfHers() {
        // No `done` in any of these: her mind never ends, and the card does not need it to.
        #expect(Self.play([], userText: Self.words) == ["card"])
        #expect(Self.play([.text("I'm "), .text("here.")], userText: Self.words) == ["card", "text", "text"])
        #expect(Self.play([.text("Ugh.")], userText: Self.everyday) == ["text"])
        #expect(Self.play([.text("Hm.")], userText: "…", screened: Self.model) == ["card", "text"], "a verdict that was there")
    }

    @Test func spokenWordsHaveTheirCardAndHerCareHoldAsTheyAreHeard() {
        #expect(Self.play([.status(StreamStatus(phase: "thinking")), .transcript(Self.words), .text("I'm "), Self.voice])
                == ["hold", "card", "text", "speaks"])
        #expect(Self.play([.transcript(Self.everyday), .text("Ugh.")]) == ["text"])
    }

    @Test func aFlagInTheMiddleOfHerReplyIsUpAtOnceAndOnce() {
        #expect(Self.play([.text("Sure, "), Self.care, .text("one moment."), Self.care]) == ["text", "hold", "card", "text"])
        // Her last event says it again: no second card, and one that came while she spoke stands when it says nothing.
        var relay = StreamRelay(id: "t", sessionId: "s")
        _ = relay.consume(Self.care, now: 1)
        let up = relay.takeCard()
        #expect(up?.showsCard == true)
        _ = relay.consume(.text("Hi."), now: 2)
        let end = relay.consume(.done(StreamDone(text: "Hi.")), now: 3)
        let second = relay.takeCard()
        #expect(second == nil && end.last?.care?.showsCard == true && relay.chatLine?.care?.showsCard == true)
    }

    @Test func theSwitchInSettingsStillDecidesTheCardNeverTheHold() {
        #expect(Self.play([.text("Hi.")], userText: Self.words, crisisCard: false) == ["text"])
        #expect(Self.play([.transcript(Self.words), .text("Hi.")], crisisCard: false) == ["hold", "text"])
    }

    @Test func theBridgesCareEventIsRead() throws {
        var parser = StreamEventParser()
        let raw = "event: care\ndata: {\"kind\": \"crisis\", \"categories\": [\"self_harm\"], \"sources\": [\"phrase\"], \"version\": 1, \"notes\": []}\n\n"
        let events = parser.feed(Data(raw.utf8))
        guard case .care(let care) = try #require(events.first) else { Issue.record("not a care event"); return }
        #expect(events.count == 1 && parser.malformed == 0 && care.notice.showsCard && care.notice.categories == [.selfHarm])
        var mac = MacStreamTurn()
        let step = mac.step(.care(care))
        #expect(step == .care(care.notice) && !mac.finished)
    }

    // MARK: the Watch

    /// The card alone goes first; her words then come under the same id, whole, and the reply ends as ever.
    @Test func theWatchHasTheCardBeforeHerFirstWordAndHerReplyIsWhole() throws {
        var ledger = ReplyLedger(), relay = StreamRelay(id: "t", sessionId: "s")
        relay.userText = Self.words
        var sent = [TurnCards.watchChunk(id: "t", sessionId: "s", care: Self.phrase, timestamp: 1)]
        #expect(sent[0].textChunk.isEmpty && !sent[0].textIsFinal && sent[0].audioChunk == nil && !sent[0].audioIsFinal && sent[0].error.isEmpty)
        for event in [StreamEvent.text("I'm "), .text("here."), .done(StreamDone(text: "I'm here."))] { sent += relay.consume(event, now: 2) }
        var receiver = ReplyReceiver()
        receiver.begin("t", at: 0)
        var text = "", cardAt: Int?, textAt: Int?, ended = false
        for (i, chunk) in sent.enumerated() {
            let stamped = ledger.stamp(chunk, at: 1).chunk
            let wire = try #require(WCMessage(dictionary: WCMessage.talkReply(stamped).dictionary()))
            guard case .talkReply(let got) = wire else { Issue.record("not a talk_reply"); return }
            let step = receiver.receive(got, at: 1)
            #expect(!step.otherTurn && !step.duplicate)
            text += step.textDelta
            if cardAt == nil, receiver.care?.showsCard == true { cardAt = i }
            if textAt == nil, !text.isEmpty { textAt = i }
            if step.textNowFinal { ended = true }
            #expect(i > 0 || !ended, "the card is not the end of anything")
        }
        #expect(cardAt == 0 && textAt == 1 && text == "I'm here." && ended && receiver.settled)
    }

    // MARK: an errand's result

    @Test func aFlaggedErrandsResultIsReadyTheMomentItIsFlagged() throws {
        let push = try #require(ErrandRouting.atOnce(id: "e", .flagged(Self.phrase), settings: AmikaSettings(), now: 5))
        #expect(push.stage.settled && push.care && push.id == "e")
        #expect(push.line == IntentDoor.crisisReply(CrisisCard.forReply(Self.phrase, settings: AmikaSettings())))
        #expect(ErrandRouting.atOnce(id: "e", .clear, settings: AmikaSettings(), now: 5) == nil)
        #expect(ErrandRouting.atOnce(id: "e", .unknown, settings: AmikaSettings(), now: 5) == nil)
    }

    // MARK: the apps

    static func source(_ path: String) throws -> String { try DayContextWipeTests.source(path) }

    /// `marks` stand in `text` in this order, after `start`.
    static func inOrder(_ text: String, after start: String = "", _ marks: [String]) -> String? {
        var rest = text[...]
        for mark in (start.isEmpty ? [] : [start]) + marks {
            guard let at = rest.range(of: mark) else { return mark }
            rest = rest[at.upperBound...]
        }
        return nil
    }

    @Test func thePhonesRunRaisesTheCardBeforeAnythingIsSentOrSpoken() throws {
        let run = try Self.source("AmikaPhone/Services/StreamingRelay.swift")
        #expect(Self.inOrder(run, after: "cardUp: (@MainActor (CareNotice) -> Void)? = nil", [
            "if let care = relay.takeCard() { cardUp?(care) }", "for try await event in feed {",
            "let chunks = relay.consume(event", "if relay.takeCareHold() { SpeaksFirstPhone.turnRead(.flagged) }",
            "if let care = relay.takeCard() { cardUp?(care) }", "onHeard?(heard)", "for chunk in chunks { toWatch(chunk) }",
            "voice.enqueue(audio", "await voice.untilIdle()"]) == nil)
        #expect(run.contains("case .done, .error, .care: break"), "a flag that comes after a Stop is read")
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        // Every stream of a turn that screens there hands over the card: the Watch's and the iPhone's own Bridge turn,
        // her own mind's, and the UI test's.
        #expect(model.components(separatedBy: "cardUp: { self.raise(id, $0) }").count >= 5)
    }

    @Test func thePhoneReadsTheirWordsFirstOfAll() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let turn = try DayContextWipeTests.body(of: "phoneTurn", in: model).joined(separator: "\n")
        #expect(Self.inOrder(turn, ["readNow(id, text)", "while streaming.isBusy"]) == nil)
        let answer = try DayContextWipeTests.body(of: "answerText", in: model).joined(separator: "\n")
        #expect(Self.inOrder(answer, ["readNow(id, text)", "await screenFirst(id, text)"]) == nil)
        let raise = try DayContextWipeTests.body(of: "raise", in: model).joined(separator: "\n")
        #expect(Self.inOrder(raise, ["!gone(id)", "SpeaksFirstPhone.turnRead(.flagged)", "guard settings.crisisCard, !hasCard(id), cards.raise(",
                                     "connectivity.send(.talkReply(TurnCards.watchChunk("]) == nil)
        let deliver = try DayContextWipeTests.body(of: "deliver", in: model).joined(separator: "\n")
        #expect(deliver.contains("raise(id, told.result.care)"), "a verdict raises the card whenever it lands")
        let ends = try DayContextWipeTests.body(of: "screenEnds", in: model).joined(separator: "\n")
        #expect(ends.contains("landCard(id)"), "a Stop, a broken stream or a cut mind keeps the card")
        let late = try DayContextWipeTests.body(of: "flaggedLate", in: model).joined(separator: "\n")
        #expect(Self.inOrder(late, ["LateFlag.watchCare(", "while runningTurns.contains(id)", "chat[i] = ChatLine("]) == nil,
                "the wrist is not kept waiting for her reply")
        let wiring = try Self.source("AmikaPhone/Models/PhoneWiring.swift")
        #expect(wiring.contains("TurnCards.lostTurn(") && wiring.contains("cardLost(") && wiring.contains("TurnCards.markerKey"))
    }

    @Test func chatAndHomeDrawTheOneCard() throws {
        let chat = try Self.source("AmikaPhone/Views/PhoneViews.swift"), home = try Self.source("AmikaPhone/Views/HomeStageViews.swift")
        #expect(chat.contains("ForEach(TurnCards.rows(lines, early: model.earlyCard, turn: \\.turnId"))
        #expect(chat.contains("CrisisCardView(card: card, announceKey: key)"))
        #expect(home.contains("CrisisCard.forReply(model.earlyCard?.care ?? landed?.care, settings: model.settings)"))
        #expect(home.contains("CrisisCardView(card: card, announceKey: key).id(key)"))
        let watch = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(watch.contains("didSet { if lastCare?.showsCard == true, oldValue?.showsCard != true { crisisCardKey = UUID().uuidString } }"),
                "the model's fuller care is the same card: VoiceOver says it once")
    }

    @Test func theErrandsCardGoesAtOnceAndAlone() throws {
        let run = try Self.source("AmikaPhone/Services/PhoneWristErrands.swift")
        #expect(run.contains("onScreened: { first.told($0); flagged($0) }"))
        #expect(Self.inOrder(run, after: "let flagged: @MainActor", ["first.cardSent = true", "self.inbox.settle(push)", "model.errandToWatch(push)",
                                                                   "guard !first.cardSent else { return ReminderIndex.refresh() }"]) == nil)
    }

    @Test func theMacsCardIsUpAtSendAndAsTheWordsAreHeard() throws {
        let mac = try Self.source("AmikaMac/MacModel.swift"), view = try Self.source("AmikaMac/MacMainView.swift")
        let send = try DayContextWipeTests.body(of: "send", in: mac).joined(separator: "\n")
        #expect(Self.inOrder(send, ["beginTurn()", "append(text, fromAmika: false)", "flagged(MacCare.atOnce(text, settings: shared))",
                                    "await runTurn"]) == nil)
        let stream = try DayContextWipeTests.body(of: "streamTurn", in: mac).joined(separator: "\n")
        #expect(Self.inOrder(stream, ["case .heard(let text):", "flagged(MacCare.atOnce(text, settings: shared))", "case .care(let care):",
                                      "flagged(care)", "case .play("]) == nil)
        for ending in ["cutHer", "beginTurn", "runTurn"] {
            #expect(try DayContextWipeTests.body(of: ending, in: mac).joined(separator: "\n").contains("landCard("), "\(ending) keeps the card")
        }
        #expect(mac.contains("if fromAmika { cards.remove(turnNow) }") && mac.contains("cards.wipe()"))
        #expect(view.contains("ForEach(TurnCards.rows(model.chat, early: model.earlyCard, turn: \\.turn"))
        #expect(try Self.source("AmikaMac/AmikaMacApp.swift").contains("model?.earlyCard != nil ||"))
        #expect(MacCare.cutLine(anyWords: false) == StreamRelay.stoppedLine && MacCare.cutLine(anyWords: true) == LateFlag.lineNothingUndone)
    }
}

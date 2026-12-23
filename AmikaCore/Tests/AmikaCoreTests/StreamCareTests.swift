import Foundation
import Testing
@testable import AmikaCore

/// Crisis care on streamed turns (D-31, D-60). Streaming and the crisis card were built on two branches: the Bridge
/// sent `care` on a streamed turn's last event and StreamRelay kept it, but nothing showed it. These tests hold the
/// join: the card rides on the Watch's closing message and on the iPhone's chat line, on every way a turn can end.
@Suite("Crisis care on streamed turns")
struct StreamCareTests {
    static let plain = "I'm going to kill myself tonight"   // made-up text
    static let everyday = "this commute is killing me"
    static let flagged = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["phrase"])

    private func done(_ text: String, care: StreamCare? = nil, error: String = "") -> StreamEvent {
        var done = StreamDone(text: text, error: error)
        done.care = care
        return .done(done)
    }

    // MARK: the object

    @Test func theBridgeObjectBecomesTheNoticeTheCardReads() {
        let notice = StreamCare(kind: "crisis", categories: ["self_harm", "something_new"], sources: ["user", "phrase"],
                                version: 1, notes: ["medical"]).notice
        #expect(notice.kind == "crisis" && notice.showsCard && notice.showsMedicalNote)
        #expect(notice.categories == [.selfHarm])  // a category this app does not know is dropped
        #expect(notice.sources == ["user", "phrase"])
        // Only unknown categories: still a crisis notice, and the card still shows.
        #expect(StreamCare(categories: ["something_new"]).notice.showsCard)
        // The medical note alone is not a card.
        let medical = StreamCare(kind: "medical", notes: ["medical"]).notice
        #expect(!medical.showsCard && medical.showsMedicalNote)
    }

    // MARK: a turn that ends the usual way

    @Test func theBridgeVerdictRidesOnTheClosingMessageToTheWatch() throws {
        var relay = StreamRelay(id: "t", sessionId: "s")
        var sent = relay.consume(.text("I'm here."), now: 1)
        sent += relay.consume(done("I'm here.", care: Self.flagged), now: 2)
        let last = try #require(sent.last)
        #expect(last.textIsFinal && last.care?.showsCard == true && last.care?.categories == [.selfHarm])
        #expect(sent.first?.care == nil && relay.text.hasPrefix("I'm here. "))  // and help is named after it (message E)
        #expect(relay.careNotice == last.care)
        // Through Watch Connectivity and back: the Watch reads the card from this message (WatchViewModel.lastCare).
        let received = try #require(WCMessage(dictionary: WCMessage.talkReply(last).dictionary()))
        guard case .talkReply(let chunk) = received else { Issue.record("not a talk_reply"); return }
        #expect(chunk.care?.showsCard == true && chunk.textIsFinal)
    }

    @Test func nothingFlaggedMeansNoCard() throws {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.userText = Self.everyday
        var sent = relay.consume(.text("Ugh, traffic."), now: 1)
        sent += relay.consume(done("Ugh, traffic."), now: 2)
        let last = try #require(sent.last)
        #expect(last.care == nil && relay.careNotice == nil)
    }

    @Test func aBridgeThatDoesNotScreenStillGetsTheCardFromThePhrasesHere() throws {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.userText = Self.plain
        var sent = relay.consume(.text("Hey."), now: 1)
        sent += relay.consume(done("Hey."), now: 2)  // no `care` at all on the last event
        let last = try #require(sent.last)
        let care = try #require(last.care)
        #expect(care.showsCard && care.sources == ["phrase"])
    }

    // MARK: turns that end another way

    @Test func aTurnHeStoppedKeepsTheBridgeVerdict() throws {
        var relay = StreamRelay(id: "t", sessionId: "s")
        var sent = relay.consume(.text("I'm"), now: 1)
        sent += relay.consume(done("I'm", care: Self.flagged, error: "interrupted"), now: 2)
        let last = try #require(sent.last)
        #expect(last.care?.showsCard == true && last.textChunk == CareReply.line)  // "I'm" alone does not stand beside the card
    }

    @Test func stoppedHereBeforeTheBridgeAnsweredReadsHisWordsOnTheIPhone() throws {
        // Typed turn: the words are what he typed.
        var typed = StreamRelay(id: "t", sessionId: "s")
        typed.userText = Self.plain
        let closing = typed.stoppedHere(now: 1)
        let typedLast = try #require(closing.last)
        #expect(typedLast.care?.sources == ["phrase"])
        #expect(typed.careNotice?.showsCard == true)
        // Spoken turn: the words are what speech to text heard.
        var spoken = StreamRelay(id: "t", sessionId: "s")
        _ = spoken.consume(.transcript(Self.plain), now: 1)
        let spokenLast = try #require(spoken.stoppedHere(now: 2).last)
        #expect(spokenLast.care?.showsCard == true)
        // Everyday words: no card.
        var calm = StreamRelay(id: "t", sessionId: "s")
        calm.userText = Self.everyday
        let calmLast = try #require(calm.stoppedHere(now: 1).last)
        #expect(calmLast.care == nil)
    }

    @Test func aStreamThatBrokeOffStillGetsTheCard() throws {
        var relay = StreamRelay(id: "t", sessionId: "s")
        _ = relay.consume(.transcript(Self.plain), now: 1)
        _ = relay.consume(.text("I"), now: 2)
        let closing = relay.streamBroke(now: 3)
        let last = try #require(closing.last)
        #expect(last.error == "stream_broke" && last.care?.showsCard == true)
    }

    @Test func herBrainFailingAfterSheBeganKeepsTheBridgeVerdict() throws {
        var relay = StreamRelay(id: "t", sessionId: "s")
        _ = relay.consume(.text("I"), now: 1)
        var failure = StreamFailure(error: "openamika_down", fallbackText: "Amika can't talk right now")
        failure.care = Self.flagged
        let closing = relay.consume(.error(failure), now: 2)
        let last = try #require(closing.last)
        #expect(last.care?.categories == [.selfHarm])
    }

    @Test func nothingOfHersWentOutTheVerdictIsStillThereForTheErrorLine() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        var failure = StreamFailure(error: "openamika_down", fallbackText: "Amika can't talk right now")
        failure.care = Self.flagged
        #expect(relay.consume(.error(failure), now: 1).isEmpty)  // the caller answers the old way
        #expect(relay.care?.notice.showsCard == true)
    }

    // MARK: the user's switch

    @Test func withTheCardOffHisWordsAreNotReadHere() throws {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.userText = Self.plain
        relay.crisisCard = false
        let last = try #require(relay.stoppedHere(now: 1).last)
        #expect(last.care == nil)
        // The Bridge's own verdict is carried as it is; CrisisCard.forReply then keeps the card off (its own test).
        var settings = AmikaSettings()
        settings.crisisCard = false
        #expect(CrisisCard.forReply(Self.flagged.notice, settings: settings) == nil)
    }

    // MARK: the apps use it (their targets cannot be compiled here: the sources are read)

    @Test func theIPhonePutsTheCardOnTheStreamedLineAndHandsHisWordsToTheRelay() throws {
        let model = try DayContextWipeTests.source("AmikaPhone/Models/PhoneModel.swift")
        let finish = try DayContextWipeTests.body(of: "finishStreamedTurn", in: model).joined(separator: "\n")
        // Which line and which care is StreamRelay.chatLine's (tested below); the iPhone only appends it.
        #expect(finish.contains("if let line = relay.chatLine"))
        #expect(finish.contains("ChatLine(fromAmika: true, text: line.text, at: Date(), care: line.care, turnId: relay.id)"))
        // Both streamed turns (the Watch's and the iPhone's own) hand over the typed words and the switch.
        #expect(model.components(separatedBy: "userText: text").count >= 3)
        // ... and so does the turn the iPhone's own mind answers (docs/PHONE_BRAIN.md), and the two Looks answered as
        // her turn (docs/LOOK.md: the Watch's button and "Amika, look"), and the Mac's Look for a picture sent in Chat
        // (phone-look, lookElsewhere): seven in all, with batch68's.
        #expect(model.components(separatedBy: "crisisCard: settings.crisisCard").count == 8)
        // The iPhone's own turn: an error line is screened too.
        let turn = try DayContextWipeTests.body(of: "phoneTurnSteps", in: model).joined(separator: "\n")
        #expect(turn.components(separatedBy: "errorLine(").count == 3 && turn.contains("bridgeCare = relay.care?.notice"))
        let runner = try DayContextWipeTests.source("AmikaPhone/Services/StreamingRelay.swift")
        #expect(runner.contains("relay.userText = userText") && runner.contains("relay.crisisCard = crisisCard"))
    }

    @Test func theWatchKeepsTheCardOnAStoppedTurn() throws {
        let watch = try DayContextWipeTests.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        let stopped = try #require(watch.range(of: #"if let r, r.error == "interrupted", r.textIsFinal, !replyTextFinal {"#))
        let after = watch[stopped.upperBound...]
        let end = try #require(after.range(of: "event(.replyCancelled)"))
        // Round 34: the card is the reply's (any part, ReplyReceiver.care), not only the stopping chunk's.
        #expect(after[..<end.lowerBound].contains("if let care = receiver.care { lastCare = care }"))
    }

    // MARK: her line in Chat (StreamRelay.chatLine)

    private func stoppedWithNothing(userText: String, care: StreamCare? = nil, cardOn: Bool = true) -> StreamRelay {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.userText = userText
        relay.crisisCard = cardOn
        _ = relay.consume(done("", care: care, error: "interrupted"), now: 1)
        return relay
    }

    @Test func aTurnWhereSheSaidSomethingAddsHerLineWithItsCare() throws {
        var relay = StreamRelay(id: "t", sessionId: "s")
        _ = relay.consume(.text("I'm here."), now: 1)
        _ = relay.consume(done("I'm here.", care: Self.flagged), now: 2)
        let line = try #require(relay.chatLine)
        #expect(line.text == "I'm here. " + BrainCrisisCare.flaggedHelp("").text && line.care?.showsCard == true)

        var plain = StreamRelay(id: "t", sessionId: "s")
        plain.userText = Self.everyday
        _ = plain.consume(.text("Traffic again?"), now: 1)
        _ = plain.consume(done("Traffic again?"), now: 2)
        let other = try #require(plain.chatLine)
        #expect(other.text == "Traffic again?" && other.care == nil)
    }

    @Test func stoppedOnAFlaggedTurnTheLineIsAFixedOneWithTheCard() throws {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.userText = Self.plain
        _ = relay.consume(.text("I'm here. Tell me more about"), now: 1)
        _ = relay.consume(done("I'm here.", error: "interrupted"), now: 2)
        let line = try #require(relay.chatLine)
        #expect(line.text == StreamRelay.stoppedLine && line.care?.showsCard == true)  // her words were held (message E); the phrase rule's card
    }

    @Test func stoppedBeforeSheSaidAnythingTheCardStillGetsALine() throws {
        let fromBridge = try #require(stoppedWithNothing(userText: Self.everyday, care: Self.flagged).chatLine)
        #expect(fromBridge.text == StreamRelay.stoppedLine && fromBridge.care?.showsCard == true)
        let fromPhrases = try #require(stoppedWithNothing(userText: Self.plain).chatLine)
        #expect(fromPhrases.text == StreamRelay.stoppedLine && fromPhrases.care?.sources == ["phrase"])
    }

    @Test func stoppedBeforeSheSaidAnythingAMedicalNoteAloneAddsNoLine() {
        let medical = StreamCare(kind: "medical", notes: ["medical"])
        #expect(stoppedWithNothing(userText: "is this rash normal", care: medical).chatLine == nil)
        #expect(stoppedWithNothing(userText: Self.everyday).chatLine == nil)  // nothing due at all
    }

    @Test func stoppedBeforeSheSaidAnythingWithTheCardOffAddsNoLine() {
        #expect(stoppedWithNothing(userText: Self.plain, cardOn: false).chatLine == nil)
        // The Bridge's verdict too: with the card off in Settings there is nothing to show beside the line.
        #expect(stoppedWithNothing(userText: Self.plain, care: Self.flagged, cardOn: false).chatLine == nil)
    }
}

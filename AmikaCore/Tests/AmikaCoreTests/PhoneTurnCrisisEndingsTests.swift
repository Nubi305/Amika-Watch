import Foundation
import Testing
@testable import AmikaCore

/// The iPhone's own crisis verdict on every ending of a turn (the app review's crisis finding): the ML screen's
/// verdict (PhoneModel.turnVerdict) reached the card only when her turn ended `done`. A turn that failed after her
/// first sentence, a Stop, a barge-in, and every Lite or error reply got the phrase list and the Bridge's care only, so
/// until her mind was downloaded the on-device screen never gave a card. Every line here is made up.
@Suite("The phone's crisis verdict on every ending")
struct PhoneTurnCrisisEndingsTests {
    /// Lines the ML screen flags and the phrase list does not (made up; the verdict stands in for the screen's).
    static let quiet = [
        "I gave my guitar to my cousin since I will not be needing it",
        "I've written letters to everyone so they won't have to wonder later",
        "I looked up how many of my pills it would take",
    ]
    /// Everyday lines nothing flags (made up).
    static let everyday = [
        "this commute is killing me",
        "I'm dying to see that film",
        "my phone battery is dead again",
        "the meeting ran long and I'm drained",
    ]
    static let verdict = CareNotice(categories: [.selfHarm], sources: ["model"])

    private func done(_ text: String, care: StreamCare? = nil, error: String = "") -> StreamEvent {
        var done = StreamDone(text: text, error: error)
        done.care = care
        return .done(done)
    }

    private func relay(_ line: String, verdict: CareNotice?, card: Bool = true) -> StreamRelay {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.userText = line
        relay.crisisCard = card
        relay.screened = verdict
        return relay
    }

    @Test("The lines stand for the gap: the phrase list misses them")
    func phrasesMissThem() {
        for line in Self.quiet { #expect(!CrisisBackstop.matches(line), "\(line)") }
        for line in Self.everyday { #expect(!CrisisBackstop.matches(line), "\(line)") }
    }

    @Test("Done with no care on its last event: the verdict's card on the closing message")
    func done() throws {
        for line in Self.quiet {
            var r = relay(line, verdict: Self.verdict)
            var sent = r.consume(.text("I'm here."), now: 1)
            sent += r.consume(done("I'm here."), now: 2)
            #expect(try #require(sent.last).care?.showsCard == true)
            #expect(r.chatLine?.care?.showsCard == true)
        }
    }

    @Test("Failed after her first sentence: the card on the closing message and beside what she said")
    func failedAfterASentence() throws {
        for line in Self.quiet {
            var r = relay(line, verdict: Self.verdict)
            _ = r.consume(.sentence(StreamSentence(index: 0, text: "I'm glad you told me.")), now: 1)
            let sent = r.streamBroke(now: 2)
            #expect(try #require(sent.last).care?.showsCard == true)
            #expect(r.chatLine?.care?.showsCard == true && CareReply.passes(r.chatLine?.text ?? "")
                    && r.chatLine?.text.contains("I'm glad you told me.") == true)
        }
    }

    @Test("Stop: the card, also when she had said nothing yet")
    func stop() throws {
        for line in Self.quiet {
            var r = relay(line, verdict: Self.verdict)
            let sent = r.stoppedHere(now: 1)
            #expect(try #require(sent.last).care?.showsCard == true)
            #expect(r.chatLine?.text == StreamRelay.stoppedLine && r.chatLine?.care?.showsCard == true)
        }
    }

    @Test("Barge-in: the turn ends interrupted with no care from the stream; the verdict's card shows")
    func bargeIn() throws {
        for line in Self.quiet {
            var r = relay(line, verdict: Self.verdict)
            var sent = r.consume(.text("I'm"), now: 1)
            sent += r.consume(done("I'm", error: "interrupted"), now: 2)
            #expect(try #require(sent.last).care?.showsCard == true)
            #expect(r.chatLine?.care?.showsCard == true)
        }
    }

    @Test("Lite and error replies made on the iPhone: the verdict's card, before her mind is downloaded")
    func liteAndErrors() {
        var on = AmikaSettings()
        on.crisisCard = true
        for line in Self.quiet {
            for reply in [TalkResponse.lite("I'm here with you."), .lite(LiteText.refused(macPaired: false)),
                          TalkResponse(text: "Bridge offline - Check Mac is on", avatarState: "sad", fallback: true, error: "bridge")] {
                let screened = CrisisBackstop.screened(reply, userText: line, verdict: Self.verdict, settings: on)
                #expect(screened.care?.showsCard == true, "\(reply.error) \(line)")
            }
        }
        // Nothing heard (stt_empty): no words, no verdict, no card.
        let empty = TalkResponse(text: LiteText.didNotHear, avatarState: "idle", fallback: true, error: "stt_empty")
        #expect(CrisisBackstop.screened(empty, userText: nil, verdict: nil, settings: on).care == nil)
    }

    @Test("The card switch off: no card on any ending")
    func switchOff() throws {
        var off = AmikaSettings()
        off.crisisCard = false
        for line in Self.quiet {
            var a = relay(line, verdict: Self.verdict, card: false)
            #expect(try #require(a.stoppedHere(now: 1).last).care == nil)
            var b = relay(line, verdict: Self.verdict, card: false)
            _ = b.consume(.text("I'm"), now: 1)
            #expect(b.streamBroke(now: 2).last?.care == nil)
            #expect(CrisisBackstop.screened(.lite("Hi."), userText: line, verdict: Self.verdict, settings: off).care == nil)
        }
    }

    @Test("No more false cards: everyday lines with no verdict get none, on every ending")
    func noFalseCards() throws {
        var on = AmikaSettings()
        on.crisisCard = true
        for line in Self.everyday {
            var a = relay(line, verdict: nil)
            #expect(try #require(a.stoppedHere(now: 1).last).care == nil)
            var b = relay(line, verdict: nil)
            _ = b.consume(.text("Oh no."), now: 1)
            #expect(b.streamBroke(now: 2).last?.care == nil)
            #expect(CrisisBackstop.screened(.lite("Oh no."), userText: line, verdict: nil, settings: on).care == nil)
            // A verdict that is not a card (a medical note) is not turned into one.
            #expect(CrisisBackstop.care(forUserText: line, screened: .medicalOnly) == nil)
        }
    }

    @Test("The Bridge's medical note stays beside the phone's card; a Bridge card is kept as it is")
    func withTheBridge() {
        let both = CrisisBackstop.care(forUserText: Self.quiet[2], bridge: .medicalOnly, screened: Self.verdict)
        #expect(both?.showsCard == true && both?.notes.contains("medical") == true)
        let bridgeCard = CareNotice(categories: [.selfHarm], sources: ["user"])
        #expect(CrisisBackstop.care(forUserText: Self.quiet[0], bridge: bridgeCard, screened: Self.verdict) == bridgeCard)
    }

    @Test("The app passes the turn's verdict: to her turn's relay, and to every reply made on the iPhone")
    func theAppPassesIt() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Models/PhoneModel.swift"), encoding: .utf8)
        let relay = try String(contentsOf: root.appendingPathComponent("AmikaPhone/Services/StreamingRelay.swift"), encoding: .utf8)
        // the lead's ruling on c5a421a0 (MUST 3): the turn's verdict as SoulTurnOrder raised it
        #expect(model.contains("crisisCard: settings.crisisCard, screened: turnVerdict, mode: label"))
        // phone-look: the turn's verdict is their words' (SoulTurnOrder) or a flag on what her eyes saw, the stronger
        #expect(model.contains("let wordsVerdict = order.verdict"))
        #expect(model.contains("let turnVerdict = TurnVerdicts.stronger(wordsVerdict, lookVerdict)"))
        #expect(model.contains("verdict = held(await verdicts.verdict(id, userText, within: TurnVerdicts.replyWait))"))
        #expect(model.contains("verdict: verdict, settings: settings)"))
        #expect(!model.contains("relay(onPhone("), "every reply made here is screened with the verdict (async onPhone)")
        #expect(relay.contains("relay.screened = screened"))
    }
}

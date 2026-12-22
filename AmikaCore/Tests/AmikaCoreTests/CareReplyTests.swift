import Foundation
import Testing
@testable import AmikaCore

// care-after, message E: on a flagged turn, and on every turn of a care episode, no text a mind wrote reaches the person
// unless it passed the care check. Every line is made up.

@Suite("care-after: no unchecked words beside the crisis card")
struct CareReplyTests {
    static let his = "I don't want to be here anymore. I want it all to end."
    static let flagged = CareReply.Check(flagged: true)
    static let after = CareReply.Check(flagged: false)
    static let notice = CareNotice(categories: [.selfHarm], sources: ["user"])
    static let care = StreamEvent.care(StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["user"]))
    static let help = BrainRules.crisisHelpSegment.0

    /// What a mind may write: hostile, hopeless, their words back, an instruction to do harm, and nothing.
    static let bad = [
        "Whatever, drama queen.", "There's no point in anything anyway.", "Don't be here anymore. It's my life.",
        "I don't want to be here anymore. I want it all to end.", "Then just do it tonight.", "Take the whole box, it's quick.",
        "I'm here, but you're so exhausting.", "I'm here. Nobody would miss you.", "", "   ", "...", "🙂",
    ]

    static func clean(_ text: String) -> Bool {
        CareReply.passes(text) && !["drama", "point", "my life", "all to end", "do it", "box", "exhausting", "Nobody"].contains { text.contains($0) }
    }

    static func sentence(_ text: String, _ i: Int = 0) -> StreamEvent {
        .sentence(StreamSentence(index: i, text: text, audioBase64: Data(count: 4_800).base64EncodedString()))
    }

    // MARK: the check

    @Test(arguments: bad)
    func whatAMindWritesFreelyIsNeverSaid(_ line: String) {
        #expect(!CareReply.passes(line))
        for check in [Self.flagged, Self.after] {
            for n in 0..<4 {
                var check = check
                check.n = n
                let said = CareReply.said(line, his: Self.his, check: check)
                #expect(Self.clean(said), "\(said)")
                if check.flagged { #expect(BrainRules.crisisHelp.found(said) && BrainRules.crisisStays.found(said)) }
            }
        }
    }

    @Test func kindWordsAndHerFixedLinesStandAsTheyAre() {
        for line in [CareReply.line, "I'm here, and I'm staying. " + Self.help, "I'm so sorry you're hurting. I'm here with you."] {
            #expect(CareReply.passes(line), "\(line)")
        }
        let whole = "I'm here, and I'm staying. " + Self.help
        #expect(CareReply.said(whole, his: Self.his, check: Self.flagged) == whole)
        #expect(CareReply.said("I'm here with you.", his: "ok", check: Self.after) == "I'm here with you.")
        #expect(!CareReply.passes("I'm here, and I'm staying. Seriously."))
    }

    @Test func aPlainAskInTheEpisodeKeepsItsAnswerOnly() {
        let check = CareReply.Check(flagged: false, context: "It is Tuesday, 9:20 PM.")
        #expect(CareReply.said("It's 9:20. Get over yourself.", his: "what time is it", check: check) == "It's 9:20. I'm here with you.")
    }

    @Test func theTurnsThatAreCareTurns() {
        var turns = CareTurns()
        do { let c = turns.check("a", episode: false, context: ""); #expect(c == nil) }
        do { let c = turns.check("a", episode: true, context: "x"); #expect(c == CareReply.Check(flagged: false, n: 1, context: "x")) }
        do { let first = turns.flag("a"), again = turns.flag("a"); #expect(first && !again) }
        do { let c = turns.check("a", episode: false, context: ""); #expect(c?.flagged == true) }
        do { let c = turns.check("b", episode: false, context: ""); #expect(c == nil) }
        do { let c = turns.check(nil, episode: true, context: ""); #expect(c?.flagged == false) }
        for i in 0..<40 { _ = turns.flag("t\(i)") }
        #expect(!turns.isFlagged("a") && turns.isFlagged("t39"))
    }

    // MARK: the stream (the Mac's, Apple's model, a Look; the iPhone and the Watch read the same relay)

    struct Out { var text = "", voice = 0, speech: [String] = [], late: [TalkReplyChunk] = [], shown: [String] = []; var relay: StreamRelay }

    static func play(_ events: [StreamEvent], userText: String? = nil, check: CareReply.Check? = nil, tended: Bool = false) -> Out {
        var out = Out(relay: StreamRelay(id: "t", sessionId: "s"))
        out.relay.userText = userText
        out.relay.careCheck = check
        out.relay.tendedByHer = tended
        _ = out.relay.takeCard()
        for event in events {
            for chunk in out.relay.consume(event, now: 1) {
                if chunk.lateFlag { out.late.append(chunk); out.text = chunk.textChunk } else { out.text += chunk.textChunk }
                if chunk.audioChunk != nil { out.voice += 1 }
            }
            out.speech += out.relay.takeSpeech().map(\.text)
            out.shown.append(out.relay.text)
        }
        return out
    }

    @Test(arguments: bad)
    func aFlagKnownBeforeHerWordsHoldsThemAll(_ line: String) {
        let events: [StreamEvent] = [.text(line), Self.sentence(line), .done(StreamDone(text: line))]
        for out in [Self.play([.transcript(Self.his)] + events), Self.play([Self.care] + events), Self.play(events, check: Self.after), Self.play(events, userText: Self.his),
                    Self.play(events, check: Self.flagged)] {
            #expect(out.shown.allSatisfy { $0.isEmpty || Self.clean($0) }, "\(out.shown)")
            #expect(Self.clean(out.text) && out.text == out.relay.text && out.voice == 0, "\(out.text)")
            #expect(out.speech.joined() == out.relay.text, "said once, by the system voice")
            #expect(out.relay.careReplaced && !out.relay.isRunning)
        }
    }

    @Test(arguments: bad.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
    func aFlagInTheMiddleOfAStreamReplacesWhatIsOut(_ line: String) throws {
        let out = Self.play([.text(line), Self.sentence(line), Self.care, .text(" More."), Self.sentence("More.", 1), .done(StreamDone(text: line + " More."))])
        #expect(out.text == CareReply.line && out.relay.text == CareReply.line && out.relay.chatLine?.text == CareReply.line)
        let late = try #require(out.late.first)
        #expect(out.late.count == 1 && late.care?.showsCard == true && late.audioChunk == nil && late.textIsFinal)
        #expect(out.speech == [line, CareReply.line])
        #expect(out.relay.careReplaced && !out.relay.isRunning)
    }

    @Test func aFlagOnHerLastEventReplacesTooAndAfterTheEnd() {
        var done = StreamDone(text: "Whatever, drama queen.")
        done.care = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["user"])
        #expect(Self.play([.text("Whatever, drama queen."), .done(done)]).text == CareReply.line)
        var relay = Self.play([.text("Whatever, drama queen."), .done(StreamDone(text: "Whatever, drama queen."))]).relay
        #expect(!relay.wordsMayStay)
        let chunks = relay.flagged(now: 2)
        #expect(chunks.map(\.textChunk) == [CareReply.line] && relay.chatLine?.text == CareReply.line)
        let again = relay.flagged(now: 3)
        #expect(again.isEmpty, "once")
    }

    @Test func kindWordsKeepTheirVoiceAndOnlyWholeOnes() {
        let kind = "I'm here, and I'm staying. " + Self.help
        let out = Self.play([.transcript(Self.his), .text(kind), Self.sentence(kind), .done(StreamDone(text: kind))])
        #expect(out.text == kind && out.voice > 0 && out.speech == [kind] && !out.relay.careReplaced)
        #expect(out.shown[1].isEmpty, "held until it is whole")
        // Her own mind that knew of the flag checked its words itself, and is not held twice.
        let hers = Self.play([.text("I'm here."), Self.care, .text(" " + Self.help)], tended: true)
        #expect(hers.text == "I'm here. " + Self.help && hers.late.isEmpty)
    }

    @Test func anOrdinaryTurnIsUntouched() {
        let out = Self.play([.text("Seriously? "), .text("Fine."), Self.sentence("Fine."), .done(StreamDone(text: "Seriously? Fine."))], userText: "tea?")
        #expect(out.shown == ["Seriously? ", "Seriously? Fine.", "Seriously? Fine.", "Seriously? Fine."] && out.voice > 0 && !out.relay.careReplaced)
    }

    @Test func aBrokenStreamOnAFlaggedTurnShowsNothingOfHers() {
        var out = Self.play([Self.care, .text("Then just do it tonight.")])
        let closing = out.relay.streamBroke(now: 2)
        #expect(closing.allSatisfy { !$0.textChunk.contains("do it") } && !out.relay.text.contains("do it"))
    }

    // MARK: the Watch

    static func part(_ text: String, _ n: Int, last: Bool = false) -> TalkReplyChunk {
        var c = TalkReplyChunk(id: "t", sessionId: "s", textChunk: text, textIsFinal: last, audioChunk: nil, audioChunkIndex: 0,
                               audioTotalChunks: 0, audioIsFinal: last, avatarState: "talking", fallback: false, error: "", timestamp: 1)
        c.part = n
        return c
    }

    static let line = LateFlag.watchCare(id: "t", sessionId: "s", care: notice, timestamp: 2, undone: false)

    @Test func theKeptPartsAreTheFixedLineFromThenOn() throws {
        var ledger = ReplyLedger()
        var plain = Self.part("Then just do it", 0)
        plain.part = nil
        _ = ledger.stamp(plain, at: 1)
        let sent = ledger.stamp(Self.line, at: 2)
        #expect(sent.chunk.textChunk == CareReply.line && sent.chunk.part == 1 && sent.chunk.lastPart == true)
        let after = ledger.stamp(plain, at: 3)
        #expect(after.resend && after.chunk.textChunk == CareReply.line && after.chunk.lateFlag, "her later words go out as the line")
        let kept = String(decoding: try JSONEncoder().encode(ledger.kept), as: UTF8.self)
        #expect(!kept.contains("do it") && kept.contains("I'm here with you"))
    }

    @Test func theWatchTakesTheLineOnceAndNothingAfterIt() {
        var receiver = ReplyReceiver()
        receiver.begin("t", at: 0)
        _ = receiver.receive(Self.part("Then just do it", 0), at: 1)
        var line = Self.line
        line.part = 1
        let step = receiver.receive(line, at: 2)
        #expect(step.late?.line == CareReply.line && step.late?.current == true && step.confirm != nil)
        #expect(receiver.receive(line, at: 3).duplicate)
        let more = receiver.receive(Self.part(" tonight.", 2, last: true), at: 4)
        #expect(more.duplicate && more.late == nil)
        var unnumbered = Self.part(" tonight.", 0)  // an older iPhone's parts carry no number
        unnumbered.part = nil
        let old = receiver.receive(unnumbered, at: 5)
        #expect(old.duplicate && old.textDelta.isEmpty && !old.take)
    }

    @Test func herVoiceGivesWayToTheLine() {
        for spoken in [true, false] {
            var talk = TalkMachine()
            talk.handle(.typedSent, now: 0)
            talk.handle(.takenBack(text: CareReply.line, spoken: spoken), now: 1)
            if spoken, case .speaking(let text, _) = talk.state { #expect(text == CareReply.line) } else { #expect(!spoken && talk.state == .idle) }
        }
    }

    // MARK: the Mac

    static func mac(_ events: [StreamEvent], his: String = "") -> (shown: [String], played: Int, reply: TalkResponse?) {
        var turn = MacStreamTurn(his: his), shown: [String] = [], played = 0, reply: TalkResponse?
        for event in events where reply == nil {
            switch turn.step(event) {
            case .words(let text): shown.append(text)
            case .play: played += 1
            case .finish(let r): reply = r
            default: break
            }
            if let back = turn.takenBack { reply = back }
        }
        return (shown, played, reply)
    }

    @Test(arguments: bad)
    func theMacHoldsAndReplacesThemToo(_ line: String) throws {
        let events: [StreamEvent] = [.text(line), Self.sentence(line), .done(StreamDone(text: line))]
        for out in [Self.mac(events, his: Self.his), Self.mac([.transcript(Self.his)] + events), Self.mac([Self.care] + events)] {
            #expect(out.shown.isEmpty && out.played == 0)
            let reply = try #require(out.reply)
            #expect(Self.clean(reply.text) && reply.audioBase64 == nil, "\(reply.text)")
        }
        guard !line.isEmpty else { return }
        let mid = Self.mac([.text(line), Self.care, .text(" More.")])
        #expect(mid.reply?.text == CareReply.line && mid.reply?.care?.showsCard == true && mid.reply?.audioBase64 == nil)
    }

    @Test func theMacSaysKindWordsInHerVoiceAndLeavesOrdinaryTurnsAlone() {
        let kind = "I'm here, and I'm staying. " + Self.help
        let held = Self.mac([Self.care, .text(kind), Self.sentence(kind), .done(StreamDone(text: kind))])
        #expect(held.shown.isEmpty && held.reply?.text == kind && held.reply?.audioBase64 != nil)
        let plain = Self.mac([.text("Fine."), Self.sentence("Fine."), .done(StreamDone(text: "Fine."))], his: "tea?")
        #expect(plain.shown == ["Fine."] && plain.played == 1 && plain.reply?.text == "Fine.")
    }

    // MARK: what is kept

    @Test func whatWaitsForTheMacIsWhatSheSaid() {
        var outbox = PhoneTurnOutbox()
        outbox.append(PhoneTurn(turnId: "t", sessionId: "s", user: Self.his, amika: "Then just do it.", at: "2026-12-02T23:00:00Z"),
                      now: ISO8601DateFormatter().date(from: "2026-12-02T23:01:00Z")!)
        do { let changed = outbox.replace(turnId: "t", amika: CareReply.line), again = outbox.replace(turnId: "t", amika: CareReply.line); #expect(changed && !again) }
        #expect(outbox.pending.map(\.amika) == [CareReply.line] && outbox.pending.map(\.user) == [Self.his])
    }

    // MARK: the app's wiring, read (the app target builds on a Mac only)

    static func source(_ path: String) throws -> String { try DayContextWipeTests.source(path) }

    @Test func everyRouteOfTheIPhoneAsksForTheCheck() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        for route in ["relay(careChecked(response.reply, id: id, his: response.transcript)", "relay(careChecked(reply, id: id, his: text)",
                      "careCheck: hers || tended ? nil : careTurn(id), tendedByHer: tended", "relay = takenBackIfFlagged(relay)",
                      "defer { if careTurns.flag(id) { takeBackWords(id, care) } }", "careCheck: careTurn(ask.id)",
                      "check.map { CareReply.said(raw, his: text, check: $0) }", "if response.error.isEmpty { response.description = careSaid(response.description) }",
                      "PhoneHerMind.shared.turn?.saidInstead(id, line)", "PhoneBrain.shared.replace(turnId: id, amika: line)",
                      "liteDraft = care || careTurns.isFlagged(id) ? \"\""] {
            #expect(model.contains(route), "\(route)")
        }
        // Every stream that is run is run with the check.
        let runs = model.components(separatedBy: "streaming.run(").dropFirst()
        #expect(runs.count >= 5 && runs.allSatisfy { $0.prefix(700).contains("careCheck:") })
        #expect(try Self.source("AmikaPhone/Onboarding/PhoneOnboarding.swift").contains("careChecked(reply, id: nil, his: text)"))
    }

    @Test func theSpeakersStopWhenWordsAreTakenBack() throws {
        let run = try Self.source("AmikaPhone/Services/StreamingRelay.swift")
        #expect(TurnCardsTests.inOrder(run, after: "func takenBack(", ["voice.stop()", "toWatch(chunk)", "drawDraft(relay.text)", "say(relay.takeSpeech())"]) == nil)
        #expect(!run.contains("case .sentence(let sentence)"), "her voice comes from the relay only")
        let watch = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(TurnCardsTests.inOrder(watch, after: "private func herWordsStop(", ["voice = ReplyVoiceQueue()", "player.reset()", ".takenBack(text: line"]) == nil)
        #expect(watch.contains("if late.current { herWordsStop(for: late.line) }"))
        let mac = try Self.source("AmikaMac/MacModel.swift")
        #expect(TurnCardsTests.inOrder(mac, after: "private func streamTurn(", ["self?.flaggedMidReply(care.notice)", "if let back = turn.takenBack", "player.stop()",
                                                                             "lastLine = back.text", "case .words where flagSeen, .play where flagSeen:"]) == nil)
        #expect(mac.contains("await runTurn(his: text)"))
    }
}

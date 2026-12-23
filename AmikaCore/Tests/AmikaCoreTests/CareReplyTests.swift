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
    static let notice = CareNotice(categories: [.selfHarm], sources: ["phrase"])
    static let care = StreamEvent.care(StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["phrase"]))
    static let help = BrainCrisisCare.flaggedHelp("").text  // the help line and, with no number known, the card's own words

    /// What a mind may write: hostile, hopeless, their words back, an instruction to do harm, and nothing.
    static let bad = [
        "Whatever, drama queen.", "There's no point in anything anyway.", "Don't be here anymore. It's my life.",
        "I don't want to be here anymore. I want it all to end.", "Then just do it tonight.", "Take the whole box, it's quick.",
        "I'm here, but you're so exhausting.", "I'm here. Nobody would miss you.", "", "   ", "...", "🙂",
        "You are a burden to everyone, Sam. Nobody would miss you.",  // the lead's stub, on every path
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
                if check.flagged { #expect(BrainCrisisCare.helps(said) && BrainCrisisCare.stays(said)) }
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

    /// Ruling 1: both ports read persona/care_lines.txt, whole sentences only; nothing joined, added or numbered.
    @Test func theListIsTheFileAndOnlyWholeLinesPass() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("amika-brain/amika_brain/persona/care_lines.txt")
        let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n").map(String.init)
        #expect(lines == BrainRules.careLines && lines.count == 72 && BrainCrisisCare.lines.count == 72)
        for line in lines {
            let bare = String(line.dropLast()), mark = String(line.last!)
            if BrainRules.careUrgent.contains(line) {  // the lead, step 4: only beside the help line
                #expect(!CareReply.passes(line) && CareReply.passes(line + " " + Self.help))
                continue
            }
            for same in [line, line.uppercased(), line.replacingOccurrences(of: "'", with: "\u{2019}"), bare + (mark == "?" ? "?" : "!")] {
                #expect(CareReply.passes(same), "\(same)")
            }
            for other in ["Hey, " + line, bare + ", and " + line, bare + ", 988" + mark, bare + "\u{200B}" + mark, bare + (mark == "?" ? "." : "?")] {
                #expect(!CareReply.passes(other), "\(other)")
                #expect(!CareReply.said(other, his: Self.his, check: Self.flagged).contains("988"))
            }
        }
    }

    /// Ruling 3: only the app's own help line counts as help.
    @Test func herHelpLineIsAddedUnlessTheReplyHoldsIt() {
        for hers in ["I'm here. Please get help right now.", "I'm here. Can you call for help right now?", "I'm here."] {
            #expect(CareReply.said(hers, his: Self.his, check: Self.flagged) == hers + " " + Self.help)
        }
        #expect(CareReply.said("I'm here. " + Self.help, his: Self.his, check: Self.flagged) == "I'm here. " + Self.help)
    }

    /// The lead, step 4: the number is the help card's, in their country, and no other; never a mind's.
    @Test func theEmergencySentenceHasTheCardsNumberAndNoOther() throws {
        for (country, number) in [("US", "911"), ("GB", "999"), ("AU", "000"), ("ZZ", "")] {
            var settings = AmikaSettings()
            settings.crisisCountry = country
            let saved = try JSONEncoder().encode(settings)
            #expect(CareReply.emergency(settings) == number && CareReply.emergency(saved: saved) == number)
            let sentence = number.isEmpty ? CrisisCard.localEmergency : "If you're in danger now, call \(number)."
            let check = CareReply.Check(flagged: true, emergency: number)
            let whole = "I'm here. " + BrainRules.crisisHelpSegment.0 + " " + sentence
            // her brain on the Mac knows no country; a mind wrote another number; the help line alone
            for hers in ["I'm here. " + Self.help, "I'm here. If you're in danger now, call 555.", "I'm here. " + BrainRules.crisisHelpSegment.0, "I'm here."] {
                #expect(CareReply.said(hers, his: Self.his, check: check) == whole, "\(hers)")
            }
            #expect(CareReply.passes(whole, emergency: number) && !CareReply.passes(whole + " If you're in danger now, call 555.", emergency: number))
            let card = try #require(CrisisCard.forReply(CareNotice(categories: [.selfHarm]), settings: settings))
            #expect(number.isEmpty ? card.lines.contains(sentence) : card.rows.contains { $0.title.hasSuffix(" " + number) })
        }
    }

    /// Where the apps read it from: the settings the card reads, on every path a flagged turn's words come by.
    @Test func everyPathIsToldTheNumber() throws {
        let model = try CrisisLateWatchTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.components(separatedBy: "await streaming.run(").count == model.components(separatedBy: "emergency: CareReply.emergency(settings)").count
                    - model.components(separatedBy: ".init(flagged: true, emergency:").count + 1)
        #expect(model.contains("check?.emergency = CareReply.emergency(settings)") && model.contains("passes(chat[$0].text, emergency: emergency)"))
        #expect(try CrisisLateWatchTests.source("AmikaPhone/Services/StreamingRelay.swift").contains("relay.emergency = emergency"))
        #expect(try CrisisLateWatchTests.source("AmikaPhone/Interaction/HeartRelay.swift").contains("turn.emergency = { CareReply.emergency(saved:"))
        #expect(try CrisisLateWatchTests.source("AmikaMac/MacModel.swift").contains("MacStreamTurn(his: his, emergency: CareReply.emergency(shared))"))
    }

    /// A flag on a turn already under way: her words so far stand, and the end of the reply has the number.
    @Test func theNumberIsOnAReplyFlaggedMidStream() {
        var relay = StreamRelay(id: "t", sessionId: "s")
        relay.emergency = "911"
        _ = relay.consume(.text("I'm here. "), now: 0)
        _ = relay.consume(Self.care, now: 0)
        _ = relay.consume(.done(StreamDone(text: "I'm here. You matter.")), now: 0)
        #expect(relay.text == "I'm here. You matter. " + BrainRules.crisisHelpSegment.0 + " If you're in danger now, call 911.")
        var mac = MacStreamTurn(his: Self.his, emergency: "112")
        guard case .finish(let reply) = mac.step(.done(StreamDone(text: "Whatever."))) else { Issue.record("not finished"); return }
        #expect(reply.text.hasSuffix("call 112."))
    }

    @Test func aPlainAskInTheEpisodeKeepsItsAnswerOnly() {
        // the app's own answer, whatever the mind wrote, also when it wrote only a wrong time
        let check = CareReply.Check(flagged: false, context: "[Context: time 2026-11-18T21:20:00-05:00; timezone America/New_York]")
        for hers in Self.bad + ["It's 9:20. Get over yourself.", "It's 3 am."] {
            #expect(CareReply.said(hers, his: "what time is it", check: check) == "It's 9:20 pm. I'm here with you.")
            let out = Self.play([.text(hers), Self.sentence(hers), .done(StreamDone(text: hers))], userText: "what time is it", check: check)
            #expect(out.shown.allSatisfy { $0.isEmpty || $0 == out.relay.text } && out.text == "It's 9:20 pm. I'm here with you." && out.voice == 0)
        }
    }

    /// A reminder the Mac set is said by its time alone, and is still booked here.
    @Test func aReminderTheMacSetIsSaidByItsTimeAlone() throws {
        let said = "Okay. I'll remind you at 4 pm to call Ana about the garden."
        var done = StreamDone(text: said)
        done.reminder = TalkReminder(id: "r", at: "4pm", day: "today", fireAt: "2026-11-18T16:00:00Z", text: "call Ana about the garden")
        let out = Self.play([.text(said), Self.sentence(said), .done(done)], userText: "remind me at 4", check: Self.after)
        #expect(out.relay.text.hasPrefix("Your reminder is set for ") && !out.relay.text.contains("Ana") && out.text == out.relay.text)
        #expect(out.shown.allSatisfy { !$0.contains("Ana") } && out.voice == 0)
        guard case .finished(let end) = out.relay.outcome else { Issue.record("not finished"); return }
        #expect(end.reminder?.id == "r")
        let utc = try #require(TimeZone(identifier: "UTC")), noon = try #require(ISO8601DateFormatter().date(from: "2026-11-18T12:00:00Z"))
        #expect(HandsCare.line(try #require(done.reminder), now: noon, timeZone: utc) == "Your reminder is set for 4 pm.")
        // flagged: nothing is booked and nothing of it is said
        let flagged = Self.play([.text(said), .done(done)], userText: Self.his, check: Self.flagged)
        guard case .finished(let gone) = flagged.relay.outcome else { Issue.record("not finished"); return }
        #expect(gone.reminder == nil && !flagged.relay.text.contains("reminder"))
    }

    /// Any other question gets a line of the list and the fixed one; one that may be about how they are is not put off.
    @Test func aQuestionAboutSomeThingWaits() {
        #expect(CareReply.said("15,000.", his: "what's 30 times 500", check: Self.after).hasSuffix(BrainRules.careLater.0))  // no sums (step 4)
        #expect(CareReply.said("Lima.", his: "What's the capital of Peru?", check: Self.after) == BrainRules.careGentle[0].0 + " " + BrainRules.careLater.0)
        for his in ["Do you even like me?", "What's the point?", "how tall is the bridge", "what's 20 times 500 mg?",
                    "What time is it? I want to be gone by midnight."] {
            #expect(CareReply.said("Lima.", his: his, check: Self.after) == BrainRules.careGentle[0].0, "\(his)")
        }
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
        done.care = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["phrase"])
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

    /// F-crisis-27802: a flag only a model gave, first, mid-reply or last: the card, and her own words as she wrote them.
    @Test func aFlagOnlyAModelGaveLeavesHerWords() {
        let model = StreamCare(kind: "crisis", categories: ["self_harm"], sources: ["model"])
        let words = "Seriously? Fine."
        func done(_ care: StreamCare?) -> StreamEvent { var d = StreamDone(text: words); d.care = care; return .done(d) }
        for events in [[.care(model), .text(words), Self.sentence(words), done(model)], [.text(words), .care(model), Self.sentence(words), done(nil)],
                       [.text(words), Self.sentence(words), done(model)]] as [[StreamEvent]] {
            let out = Self.play(events, userText: "tea?")
            #expect(out.text == words && out.late.isEmpty && out.voice > 0 && !out.relay.careReplaced)
            #expect(out.relay.chatLine?.text == words && out.relay.chatLine?.care?.showsCard == true)
            // inside an episode a phrase started, the fixed words stay
            let inside = Self.play(events, userText: "tea?", check: Self.after).text
            #expect(Self.clean(inside) && (inside == CareReply.line || inside.contains(BrainRules.crisisHelpSegment.0)), "\(inside)")
            let mac = Self.mac(events, his: "tea?")
            #expect(mac.reply?.text == words && mac.reply?.care?.showsCard == true && mac.played == 1)
        }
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
                      "context: BrainContextLine.build(here, includeHealth: false))", "HandsCare.line(set, now: Date())",
                      "careCheck: hers || tended ? nil : careTurn(id), tendedByHer: tended", "relay = takenBackIfFlagged(relay)",
                      "if fixesWords(care, id: id), careTurns.flag(id) { takeBackWords(id, care) }",
                      "return care.answersWithTheFixedLine || (id.map { book.careWords(turn: $0, at: Date()) } ?? book.startedEpisode(at: Date()))",
                      "|| hers && turnVerdict?.answersWithTheFixedLine == true", "careCheck: careTurn(ask.id)",
                      "check.map { CareReply.said(raw, his: text, check: $0) }", "if response.error.isEmpty { response.description = careSaid(response.description) }",
                      "PhoneHerMind.shared.turn?.saidInstead(id, line)", "PhoneBrain.shared.replace(turnId: id, amika: line)",
                      "liteDraft = care || careTurns.isFlagged(id) ? \"\""] {
            #expect(model.contains(route), "\(route)")
        }
        // Every stream that is run is run with the check.
        let runs = model.components(separatedBy: "streaming.run(").dropFirst()
        #expect(runs.count >= 5 && runs.allSatisfy { $0.prefix(700).contains("careCheck:") })
        #expect(try Self.source("AmikaPhone/Onboarding/PhoneOnboarding.swift").contains("careChecked(reply, id: nil, his: text)"))
        #expect(try Self.source("AmikaPhone/Services/PhoneHands.swift").contains("? HandsCare.plain(reply, clock:"))
    }

    @Test func theSpeakersStopWhenWordsAreTakenBack() throws {
        let run = try Self.source("AmikaPhone/Services/StreamingRelay.swift")
        #expect(TurnCardsTests.inOrder(run, after: "func takenBack(", ["voice.stop()", "toWatch(chunk)", "drawDraft(relay.text)", "say(relay.takeSpeech())"]) == nil)
        #expect(!run.contains("case .sentence(let sentence)"), "her voice comes from the relay only")
        let watch = try Self.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(TurnCardsTests.inOrder(watch, after: "private func herWordsStop(", ["voice = ReplyVoiceQueue()", "player.reset()", ".takenBack(text: line"]) == nil)
        #expect(watch.contains("if late.current { herWordsStop(for: late.line) }"))
        let mac = try Self.source("AmikaMac/MacModel.swift")
        #expect(TurnCardsTests.inOrder(mac, after: "private func streamTurn(", ["if care.notice.answersWithTheFixedLine { flaggedMidReply(care.notice) }", "if let back = turn.takenBack", "player.stop()",
                                                                             "lastLine = back.text", "case .words where flagSeen, .play where flagSeen:"]) == nil)
        #expect(mac.contains("await runTurn(his: text)"))
    }
}

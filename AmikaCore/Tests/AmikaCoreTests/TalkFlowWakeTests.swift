import Foundation
import Testing
@testable import AmikaCore

// talk-flow item 1 (docs/briefs/talk-flow.md): with no Bridge configured, a wake request reaches her mind on the
// iPhone, and no string with "Mac" or "Bridge" is shown or spoken. The app does not compile on Linux: its route is read
// from its source (as SeamLitePathTests does), and the decisions it calls are tested here directly.

struct TalkFlowWakeTests {
    static func source(_ path: String) throws -> String {
        try String(contentsOf: DeleteAllTests.repo.appendingPathComponent(path), encoding: .utf8)
    }

    @Test("The wake request takes Chat's Talk route, never the Bridge first")
    func wakeTakesTheTalkRoute() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let wake = try SeamLitePathTests.body(of: "answerWakeOnPhone", in: model)
        #expect(wake.contains("await turn(text: nil, pcm: pcm, source: .wake)"))  // the turn door (phone-turn)
        #expect(!wake.contains("client()"), "the wake route asks the Bridge itself")
        #expect(!wake.contains("Mac") && !wake.contains("Bridge"))
        // phoneTurn asks her mind on the iPhone before anything of the Mac's.
        let turn = try SeamLitePathTests.body(of: "phoneTurnSteps", in: model)
        let phone = try #require(turn.range(of: "answerOnIPhone("))
        let bridge = try #require(turn.range(of: "try? client()"))
        #expect(phone.lowerBound < bridge.lowerBound)
        // Both Talk buttons and the iPhone's own wake land on it.
        let wiring = try Self.source("AmikaPhone/Models/PhoneWiring.swift")
        #expect(wiring.contains("model.answerWakeOnPhone(pcm: pcm)"))
        // The wake turn's old Bridge-error line is gone (Settings' connection status keeps its own words).
        #expect(!model.contains("wakeErrorReply"))
    }

    @Test("Never paired: the Mac is away and, with her mind ready, the iPhone answers with her mind")
    func unpairedGoesToHerMind() {
        let presence = MacPresence.of(paired: false, lite: LiteSwitch(), now: 1_000)
        #expect(presence == .away)
        for setting in BrainSetting.allCases {
            let answerer = TurnAnswerer.decide(setting: setting, need: nil, herMindReady: true, liteAvailable: false,
                                               macAway: presence == .away, speed: BrainSpeed(), now: 1_000)
            #expect(answerer.choice.brain == .iPhone && answerer.mind == .her, "\(setting)")
        }
    }

    @Test("Never paired: every Mac or Bridge line the iPhone could show becomes her own line")
    func noMacLineWhenUnpaired() {
        var lines = [BridgeError.unreachable("").userMessage, BridgeError.unauthorized.userMessage,
                     BridgeError.rateLimited.userMessage, BridgeError.badStatus(500).userMessage,
                     BridgeError.invalidResponse.userMessage]
        lines += [LiteReason.pcAsleep, .brainDown, .turnFailed].map(\.fallbackText)
        for line in lines {
            #expect(NoMacText.mentionsMac(line), "\(line)")
            let shown = NoMacText.shown(line, paired: false)
            #expect(!NoMacText.mentionsMac(shown) && !shown.lowercased().contains("mac") && !shown.lowercased().contains("bridge"))
            #expect(NoMacText.shown(line, paired: true) == line)  // paired: the line says what is wrong, as before
        }
        #expect(NoMacText.shown("I'm here. What's up?", paired: false) == "I'm here. What's up?")
        #expect(!NoMacText.mentionsMac("I love macaroni and the Brooklyn bridges"))  // whole words only
    }

    @Test("The iPhone's made-here lines and error lines pass through NoMacText")
    func appCallsNoMacText() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(try SeamLitePathTests.body(of: "onPhone", in: model).contains("NoMacText.shown(reply, original: original, paired: macPaired, why: noAnswerWhy)"))
        #expect(try SeamLitePathTests.body(of: "errorLine", in: model).contains("NoMacText.shown(message, paired: macPaired, why: noAnswerWhy)"))
    }

    @Test("One macPaired on PhoneModel, phone-ship's (a UI test's stand-in Bridge counts as paired)")
    func oneMacPaired() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(model.components(separatedBy: "var macPaired: Bool").count == 2, "a second macPaired is an invalid redeclaration on macOS")
        let after = try #require(model.range(of: "var macPaired: Bool {"))
        #expect(model[after.upperBound...].prefix(120).contains("DeleteAll.macPaired(savedBridgeURL:"))
    }

    @Test("The consent text no longer says the request goes to the Mac")
    func consentText() throws {
        let views = try Self.source("AmikaPhone/Views/AlwaysListeningViews.swift")
        #expect(!views.contains("your request goes to your own Mac's Bridge"))
        #expect(views.contains("as when you tap Talk"))
    }

    @Test("A stop phrase is read after the screen and the hands, and a taken turn ends quietly")
    func stopHookOrder() throws {
        let model = try Self.source("AmikaPhone/Models/PhoneModel.swift")
        let turn = try SeamLitePathTests.body(of: "answerOnIPhone", in: model)
        let screen = try #require(turn.range(of: "await verdicts.verdict("))  // speaks-first wraps it: held(await …)
        let hands = try #require(turn.range(of: "PhoneHands.shared.line("))
        let stop = try #require(turn.range(of: "StopPhrase.take(heard, verdicts: verdicts"))
        let mind = try #require(turn.range(of: "PhoneTurnRoute.of("))
        #expect(screen.lowerBound < hands.lowerBound && hands.lowerBound < stop.lowerBound && stop.lowerBound < mind.lowerBound)
        let end = try SeamLitePathTests.body(of: "endTalkQuietly", in: model)
        #expect(!end.contains("chat.append") && !end.contains("herMind") && !end.contains("relay("))
    }

    @Test("The Watch's end of a stopped turn: final, empty, interrupted, naming the phrase")
    func watchEnding() {
        for stop in [StopPhrase.Outcome.stopVoice, .endTalk] {
            let m = StopEnding.watchMessage(stop, id: "t1", sessionId: "s1", timestamp: 5)
            #expect(m.textIsFinal && m.audioIsFinal && m.textChunk.isEmpty && m.audioChunk == nil && m.error == "interrupted")
            #expect(m.stopPhrase == stop)
        }
    }
}

struct NoMacTextFireTests {
    // Other tests swap lines in parallel, so only a rise is asserted, never an exact count.
    @Test("Each swap is counted")
    func counts() {
        let before = NoMacText.fires
        _ = NoMacText.shown(BridgeError.unreachable("").userMessage, paired: false)
        #expect(NoMacText.fires >= before + 1)
    }
}

// The lead's ruling on 7368574: the net is for lines the app made, never for a model's words (D-431). A phone-only
// person talking to Amika Lite about a bridge or a Big Mac gets her answer, not "I can't answer just now".
struct NoMacTextModelWordsTests {
    @Test("A Lite answer naming a bridge and a Mac comes through unchanged with no Mac paired, and nothing fires")
    func liteAnswerUntouched() {
        let answer = TalkResponse.lite("The Brooklyn Bridge opened in 1883, and a Big Mac has two patties. Your Mac question next?")
        // Not an app-made line, so the net never looks at its words and never fires (fires is global and other
        // suites swap lines in parallel, so the guard is pinned rather than an exact count).
        #expect(!NoMacText.appMade(answer, original: nil))
        #expect(NoMacText.shown(answer, original: nil, paired: false) == answer)
        #expect(NoMacText.mentionsMac(answer.text))  // the words are there: only the guard keeps them
    }

    @Test("App-made lines are still swapped: an error line, and the Bridge's own fallback carried as original")
    func appMadeLinesSwapped() {
        let error = TalkResponse(text: BridgeError.unreachable("").userMessage, avatarState: "sad", fallback: true, error: "bridge")
        #expect(NoMacText.shown(error, original: nil, paired: false).text == NoMacText.line)
        let bridgeFallback = TalkResponse(text: "Your Mac is asleep.", avatarState: "sad", fallback: true, error: "")
        #expect(NoMacText.shown(bridgeFallback, original: bridgeFallback, paired: false).text == NoMacText.line)
        #expect(NoMacText.shown(error, original: nil, paired: true) == error)
    }

    @Test("onPhone calls the reply-level net, never the bare text swap")
    func onPhoneGuard() throws {
        let model = try TalkFlowWakeTests.source("AmikaPhone/Models/PhoneModel.swift")
        let body = try SeamLitePathTests.body(of: "onPhone", in: model)
        #expect(body.contains("NoMacText.shown(reply, original: original, paired: macPaired, why: noAnswerWhy)"))
        #expect(!body.contains("NoMacText.shown(reply.text"))
    }
}

struct WakeDoorTests {
    @Test("The wake enters by the door: bounded by its queue wait, no wait loop of its own")
    func wakeUsesTheDoor() throws {
        let model = try TalkFlowWakeTests.source("AmikaPhone/Models/PhoneModel.swift")
        let wake = try SeamLitePathTests.body(of: "answerWakeOnPhone", in: model)
        #expect(!wake.contains("while phoneTurnActive") && !wake.contains("phoneTurns("))
        let door = try SeamLitePathTests.body(of: "turn", in: model)
        #expect(door.contains("TurnDoor.queueWait") && door.contains("phoneTurn(text: text, pcm: pcm, id: id, source: source)"))
        #expect(TurnDoor.queueWait <= BridgeClient.turnTimeout)
    }
}

// Reviewer 38-9: "stop" and "that's all" do as their names say on a Watch talk. The phrase rides the stopped turn's one
// message (`stop_phrase`); StopEnding.talkInput tells the Watch's TalkModeController what follows.
struct StopEndingTalkTests {
    @Test("stop_phrase goes over the wire and back; absent on every other reply")
    func wire() throws {
        for stop in [StopPhrase.Outcome.stopVoice, .endTalk] {
            let d = WCMessage.talkReply(StopEnding.watchMessage(stop, id: "t1", sessionId: "s1", timestamp: 5)).dictionary()
            #expect(d["stop_phrase"] as? String == stop.rawValue)
            guard case .talkReply(let back) = try #require(WCMessage(dictionary: d)) else { Issue.record("not a talk_reply"); return }
            #expect(back.stopPhrase == stop)
        }
        let plain = TalkReplyChunk(id: "t2", sessionId: "s1", textChunk: "", textIsFinal: true, audioChunk: nil, audioChunkIndex: 0,
                                   audioTotalChunks: 0, audioIsFinal: true, avatarState: "idle", fallback: false,
                                   error: "interrupted", timestamp: 5)
        let d = WCMessage.talkReply(plain).dictionary()
        #expect(d["stop_phrase"] == nil)
        guard case .talkReply(let back) = try #require(WCMessage(dictionary: d)) else { Issue.record("not a talk_reply"); return }
        #expect(back.stopPhrase == nil)
        #expect(StopEnding.talkInput(after: plain) == nil)  // a Watch Stop tap's end: nothing told, as before
        var odd = d
        odd["stop_phrase"] = "dance"
        guard case .talkReply(let unknown) = try #require(WCMessage(dictionary: odd)) else { Issue.record("not a talk_reply"); return }
        #expect(unknown.stopPhrase == nil)
    }

    @Test("\"Stop\" in Voice Chat: her voice stops and she listens again")
    func stopVoiceListensAgain() throws {
        var c = TalkFlowEmptyListenTests.started()
        let input = try #require(StopEnding.talkInput(after: StopEnding.watchMessage(.stopVoice, id: "t", sessionId: "s", timestamp: 1)))
        #expect(c.handle(input, talk: .idle, now: 10).action == .startListening)
        #expect(c.conversationActive)
    }

    @Test("\"That's all\" in Voice Chat: the talk ends, the mic stays off")
    func endTalkEnds() throws {
        var c = TalkFlowEmptyListenTests.started()
        let input = try #require(StopEnding.talkInput(after: StopEnding.watchMessage(.endTalk, id: "t", sessionId: "s", timestamp: 1)))
        #expect(c.handle(input, talk: .idle, now: 10).action != .startListening)
        #expect(!c.conversationActive)
        #expect(c.handle(.replyFinished, talk: .idle, now: 11) == .nothing)  // nothing reopens it
    }

    @Test("Outside Voice Chat neither opens the mic")
    func otherModes() throws {
        for mode in [TalkMode.holdToTalk, .tapToTalk] {
            for stop in [StopPhrase.Outcome.stopVoice, .endTalk] {
                var c = TalkModeController(mode: mode)
                let input = try #require(StopEnding.talkInput(after: StopEnding.watchMessage(stop, id: "t", sessionId: "s", timestamp: 1)))
                #expect(c.handle(input, talk: .idle, now: 1).action != .startListening)
            }
        }
    }
}

// Reviewer 38-10: words that may be a stop are not recorded as talk (the pocket's "answered here") or as a turn she
// decided on (MailTurnMemory) until the stop rule has declined them; a stopped Watch turn's pocket record is a stop.
struct StopNotATurnTests {
    @Test("answerOnIPhone books the pocket and brain.decided only for words the stop rule did not take")
    func order() throws {
        let model = try TalkFlowWakeTests.source("AmikaPhone/Models/PhoneModel.swift")
        let turn = try SeamLitePathTests.body(of: "answerOnIPhone", in: model)
        let may = try #require(turn.range(of: "let mayStop = text == nil && StopPhrase.take(heard, verdict: nil) != nil"))
        let pocket = try #require(turn.range(of: "if !mayStop { PhonePocket.shared.answeredHere(id) }"))
        let decided = try #require(turn.range(of: "if !mayStop { brain.decided(heard) }"))
        let stop = try #require(turn.range(of: "StopPhrase.take(heard, verdicts: verdicts"))
        let later = try #require(turn.range(of: "if mayStop {", range: stop.upperBound..<turn.endIndex))
        let mind = try #require(turn.range(of: "PhoneTurnRoute.of("))
        #expect(may.lowerBound < pocket.lowerBound && pocket.lowerBound < decided.lowerBound)
        #expect(decided.lowerBound < stop.lowerBound && stop.upperBound <= later.lowerBound && later.lowerBound < mind.lowerBound)
        #expect(turn.components(separatedBy: "PhonePocket.shared.answeredHere(id)").count == 3)  // once each way
        #expect(turn.components(separatedBy: "brain.decided(heard)").count == 3)
    }

    @Test("The pocket closes a stopped turn as interrupted, not as an error")
    func pocketMiss() throws {
        let pocket = try TalkFlowWakeTests.source("AmikaPhone/Services/PhonePocket.swift")
        #expect(pocket.contains("chunk.error == \"interrupted\" ? .interrupted : .error"))
    }

    @Test("The grammar alone is the pre-check: a stop phrase parses, ordinary talk does not")
    func preCheck() {
        #expect(StopPhrase.take("that's all", verdict: nil) == .endTalk)
        #expect(StopPhrase.take("stop", verdict: nil) == .stopVoice)
        #expect(StopPhrase.take("stop reading my mail", verdict: nil) == nil)
    }
}

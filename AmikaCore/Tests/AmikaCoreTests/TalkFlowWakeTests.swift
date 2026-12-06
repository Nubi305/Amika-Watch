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
        #expect(wake.contains("await phoneTurns(text: nil, pcm: pcm)"))
        #expect(!wake.contains("client()"), "the wake route asks the Bridge itself")
        #expect(!wake.contains("Mac") && !wake.contains("Bridge"))
        // phoneTurn asks her mind on the iPhone before anything of the Mac's.
        let turn = try SeamLitePathTests.body(of: "phoneTurn", in: model)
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
        #expect(try SeamLitePathTests.body(of: "onPhone", in: model).contains("NoMacText.shown(reply.text, paired: macPaired)"))
        #expect(try SeamLitePathTests.body(of: "errorLine", in: model).contains("NoMacText.shown(message, paired: macPaired)"))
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
        let screen = try #require(turn.range(of: "let verdict = await verdicts.verdict("))
        let hands = try #require(turn.range(of: "PhoneHands.shared.line("))
        let stop = try #require(turn.range(of: "StopPhrase.take(heard, verdict: verdict)"))
        let mind = try #require(turn.range(of: "PhoneTurnRoute.of("))
        #expect(screen.lowerBound < hands.lowerBound && hands.lowerBound < stop.lowerBound && stop.lowerBound < mind.lowerBound)
        let end = try SeamLitePathTests.body(of: "endTalkQuietly", in: model)
        #expect(!end.contains("chat.append") && !end.contains("herMind") && !end.contains("relay("))
    }

    @Test("The Watch's end of a stopped turn: final, empty, interrupted")
    func watchEnding() {
        let m = StopEnding.watchMessage(id: "t1", sessionId: "s1", timestamp: 5)
        #expect(m.textIsFinal && m.audioIsFinal && m.textChunk.isEmpty && m.audioChunk == nil && m.error == "interrupted")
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

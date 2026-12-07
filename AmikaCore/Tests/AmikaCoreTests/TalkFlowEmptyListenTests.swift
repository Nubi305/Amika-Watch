import Testing
@testable import AmikaCore

// talk-flow: N listens in a row with no speech end the talk (the lead's ruling). TalkModeController decides; the
// Watch sends `.heardNothing` for a listen that ended `.failed(.didNotHear)` (watch-real's WatchViewModel).
struct TalkFlowEmptyListenTests {
    static func started() -> TalkModeController {
        var c = TalkModeController(mode: .voiceChat)
        #expect(c.handle(.tap, talk: .idle, now: 0).action == .startListening)
        #expect(c.conversationActive)
        return c
    }

    @Test("One empty listen: she listens again, quietly")
    func oneEmptyListensAgain() {
        var c = Self.started()
        let step = c.handle(.heardNothing, talk: .failed(.didNotHear), now: 15)
        #expect(step == TalkStep(.startListening))
        #expect(c.conversationActive && c.emptyListens == 1)
    }

    @Test("Two empty listens in a row end Voice Chat, with the mic off")
    func twoEmptyEnd() {
        var c = Self.started()
        _ = c.handle(.heardNothing, talk: .failed(.didNotHear), now: 15)
        let step = c.handle(.heardNothing, talk: .failed(.didNotHear), now: 30)
        #expect(step == .nothing)
        #expect(!c.conversationActive && c.emptyListens == 0)
        #expect(TalkModeController.emptyListensToEnd == 2)
        // After the end, her reply finishing (or another empty listen) opens nothing.
        #expect(c.handle(.replyFinished, talk: .speaking(text: "", fallback: false), now: 32) == .nothing)
        #expect(c.handle(.heardNothing, talk: .failed(.didNotHear), now: 33) == .nothing)
    }

    @Test("A turn with speech between them resets the count")
    func speechResets() {
        var c = Self.started()
        _ = c.handle(.heardNothing, talk: .failed(.didNotHear), now: 15)
        #expect(c.handle(.silenceDetected, talk: .listening(startedAt: 16), now: 20).action == .sendTurn)
        #expect(c.emptyListens == 0)
        #expect(c.handle(.heardNothing, talk: .failed(.didNotHear), now: 40).action == .startListening)
        #expect(c.conversationActive)
    }

    @Test("Any other failure still ends the talk at once; hold and tap modes never reopen the mic")
    func otherModes() {
        var c = Self.started()
        _ = c.handle(.turnFailed, talk: .failed(.tooSlow), now: 10)
        #expect(!c.conversationActive)
        for mode in [TalkMode.holdToTalk, .tapToTalk] {
            var m = TalkModeController(mode: mode)
            #expect(m.handle(.heardNothing, talk: .failed(.didNotHear), now: 1) == .nothing)
        }
    }
}

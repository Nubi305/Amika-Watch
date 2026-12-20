import Foundation
import Testing
@testable import AmikaCore

/// swiftui-pro round 1: the apps tick their state machines on a timer, on a copy, and write the copy back to the
/// observed model only when it changed (an @Observable write re-renders its readers even when the value is equal).
/// That needs the machines to be Equatable and an idle tick to leave them equal.
@Suite("Quiet ticks: an idle tick changes nothing")
struct QuietTickTests {
    @Test func idleTalkTickLeavesTheMachineEqual() {
        var talk = TalkMachine()
        let before = talk
        _ = talk.handle(.tick, now: 1_000)
        #expect(talk == before)
    }

    @Test func aRealTalkChangeIsSeen() {
        var talk = TalkMachine()
        let before = talk
        _ = talk.handle(.tapTalk(reachable: true, micAllowed: true), now: 1_000)
        #expect(talk != before)
    }

    @Test func listeningTickBeforeTheCapLeavesTheMachineEqual() {
        var talk = TalkMachine()
        _ = talk.handle(.tapTalk(reachable: true, micAllowed: true), now: 1_000)
        let before = talk
        _ = talk.handle(.tick, now: 1_001)
        #expect(talk == before)
    }

    @Test func idleReplyTrackerAndReplayTicksLeaveThemEqual() {
        var replies = ReplyTracker()
        var replay = ReplyReplay()
        let (r0, p0) = (replies, replay)
        #expect(replies.tick(now: 1_000) == false)
        #expect(replay.expire(now: 1_000) == false)
        #expect(replies == r0)
        #expect(replay == p0)
    }

    @Test func setupHelloTickBeforeItsTimeoutLeavesItEqual() {
        let since = Date(timeIntervalSince1970: 1_000)
        var hello = SetupHello(state: .waiting(id: "a", since: since))
        let before = hello
        hello.tick(now: since.addingTimeInterval(SetupHello.timeout - 1))
        #expect(hello == before)
        hello.tick(now: since.addingTimeInterval(SetupHello.timeout))
        #expect(hello != before)
    }
}

@Suite("Mind download progress: kept a tenth of a percent at a time")
struct MindProgressStepTests {
    @Test func smallStepsAreNotKept() {
        #expect(!MindProgressStep.moved(from: 1_000_000, to: 1_000_500, total: 1_000_000_000))
    }

    @Test func aTenthOfAPercentIsKept() {
        #expect(MindProgressStep.moved(from: 1_000_000, to: 2_000_000, total: 1_000_000_000))
    }

    @Test func theEndAndARestartAreAlwaysKept() {
        #expect(MindProgressStep.moved(from: 999_999_500, to: 1_000_000_000, total: 1_000_000_000))
        #expect(MindProgressStep.moved(from: 500_000, to: 0, total: 1_000_000_000))
    }

    @Test func anUnknownTotalKeepsEveryChange() {
        #expect(MindProgressStep.moved(from: 10, to: 11, total: 0))
        #expect(!MindProgressStep.moved(from: 10, to: 10, total: 0))
    }
}

@Suite("Hold to Talk with VoiceOver: the hint says what a double-tap does")
struct TalkVoiceOverHintTests {
    @Test func holdModeHintNamesTheDoubleTapNotTheHold() {
        #expect(TalkMode.holdToTalk.voiceOverHint == "Double-tap to talk, double-tap again to send.")
        #expect(!TalkMode.holdToTalk.voiceOverHint.localizedCaseInsensitiveContains("hold"))
    }

    @Test func aDoubleTapInHoldModeStartsThenSends() {
        var c = TalkModeController(mode: .holdToTalk)
        #expect(c.handle(.tap, talk: .idle, now: 0).action == .startListening)
        #expect(c.handle(.tap, talk: .listening(startedAt: 0), now: 1).action == .sendTurn)
    }

    @Test func otherModesKeepTheirDetail() {
        #expect(TalkMode.tapToTalk.voiceOverHint == TalkMode.tapToTalk.detail)
        #expect(TalkMode.voiceChat.voiceOverHint == TalkMode.voiceChat.detail)
    }
}

@Suite("A moment on the Watch: its sheet keeps the push it was opened with")
struct MomentSheetIdentityTests {
    @Test("A moment's identity is its push id, so a resent push for the same moment keeps its sheet")
    func identityIsThePushId() {
        let first = MomentPush(id: "m1", kind: .stress, allowed: true, reason: "", text: "a", timestamp: 1)
        var resent = first
        resent.text = "b"
        resent.timestamp = 2
        #expect(first.id == "m1")
        #expect(resent.id == first.id)
        #expect(MomentPush(id: "m2", kind: .stress, allowed: true, reason: "", text: "a", timestamp: 1).id != first.id)
    }
}

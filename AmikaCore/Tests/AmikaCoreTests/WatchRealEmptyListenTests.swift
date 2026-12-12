// watch-real, wiring talk-flow's `.heardNothing` (TalkModeController.emptyListensToEnd = 2) on the Watch: two empty
// listens in a row end Voice Chat, the Watch says so in one line, Talk's hold on the audio session is let go once per
// turn by its one owner, and the session is never deactivated while another holder (the wake mic) is in.
import Foundation
import Testing
@testable import AmikaCore

@Suite("watch-real: two empty listens end Voice Chat on the Watch")
struct WatchRealEmptyListenTests {
    static let endedLine = "Voice Chat ended - I didn't hear anything"

    /// WatchViewModel's path for Voice Chat, mirrored: talkInput (controller), beginListening (TalkMachine
    /// .tapTalk, Talk's hold), the listen's end (.recordingEnded), finishTalk (the hold let go at the turn's end), and
    /// afterTalkEvent (`.heardNothing` on `.failed(.didNotHear)`, `.turnFailed` on any other failure).
    struct Watch {
        var talk = TalkMachine()
        var modes = TalkModeController(mode: .voiceChat)
        var owner = AudioSessionOwner()
        var turnEnds = TurnEndWatch()
        var holdsTalk = false
        var banner: String?
        var listens = 0
        var now: TimeInterval = 0

        mutating func input(_ i: TalkInput) {
            let step = modes.handle(i, talk: talk.state, now: now)
            if step.action == .startListening { beginListening() }
        }

        mutating func beginListening() {
            event(.tapTalk(reachable: true, micAllowed: true))
            guard case .listening = talk.state else { return }
            listens += 1
            _ = owner.acquire(.talk)
            holdsTalk = true
        }

        mutating func listenEnds(heardSpeech: Bool) {
            now += 15
            event(.recordingEnded(hadAudio: heardSpeech))
        }

        mutating func event(_ e: TalkEvent) {
            let before = talk.state
            _ = talk.handle(e, now: now)
            if turnEnds.ended(from: before, to: talk.state), holdsTalk {
                holdsTalk = false
                _ = owner.release(.talk)
            }
            afterTalkEvent(before: before)
        }

        mutating func afterTalkEvent(before: TalkState) {
            if case .failed = before { return }
            switch talk.state {
            case .failed(.didNotHear):
                let wasTalking = modes.conversationActive
                let bannerBefore = banner
                input(.heardNothing)
                if wasTalking, !modes.conversationActive, banner == bannerBefore { banner = WatchRealEmptyListenTests.endedLine }
            case .failed:
                input(.turnFailed)
            default:
                break
            }
        }
    }

    @Test func twoEmptyListensInARowEndVoiceChatWithOneLine() {
        var w = Watch()
        w.input(.tap)
        #expect(w.modes.conversationActive && w.listens == 1)
        w.listenEnds(heardSpeech: false)  // the first empty listen: she listens again, quietly
        #expect(w.modes.conversationActive && w.listens == 2 && w.banner == nil)
        #expect(w.talk.state == .listening(startedAt: w.now))
        w.listenEnds(heardSpeech: false)  // the second in a row: Voice Chat ends, the mic stays off
        #expect(!w.modes.conversationActive && w.listens == 2)
        #expect(w.banner == Self.endedLine)
        #expect(w.talk.state == .failed(.didNotHear))
        #expect(!w.holdsTalk && w.owner.holders.isEmpty && !w.owner.active)
        #expect(w.owner.activations == 2 && w.owner.deactivations == 2)  // one hold per turn, let go once each
    }

    @Test func aTurnWithSpeechBetweenResetsTheCount() {
        var w = Watch()
        w.input(.tap)
        w.listenEnds(heardSpeech: false)
        w.input(.silenceDetected)  // he spoke: the VAD sends the turn
        #expect(w.modes.emptyListens == 0)
        w.listenEnds(heardSpeech: true)
        w.event(.reply(text: "A made-up answer.", hasAudio: false, fallback: false))
        w.input(.replyFinished)
        w.listenEnds(heardSpeech: false)  // one empty listen after a heard turn: still talking
        #expect(w.modes.conversationActive && w.banner == nil)
    }

    @Test func theWakeMicKeepsTheSessionUpAcrossEmptyListens() {
        var w = Watch()
        _ = w.owner.acquire(.wakeMic)  // Always Listening holds the session
        let before = w.owner.deactivations
        w.input(.tap)
        w.listenEnds(heardSpeech: false)
        w.listenEnds(heardSpeech: false)
        #expect(w.banner == Self.endedLine)
        #expect(w.owner.deactivations == before && w.owner.active && w.owner.holders == [.wakeMic])
    }

    @Test func holdToTalkIsNotAVoiceChatAndGetsNoLine() {
        var w = Watch()
        w.modes.mode = .holdToTalk
        w.input(.pressDown)
        w.now += 1
        w.input(.release)
        w.listenEnds(heardSpeech: false)
        #expect(w.listens == 1 && w.banner == nil && !w.owner.active)
    }

    /// The app's lines, pinned: the didNotHear case comes before the general failure, and the line is the one tested.
    @Test func theWatchSendsHeardNothingForAListenThatHeardNothing() throws {
        let model = try WatchRealSourceTests.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(model.contains("""
                case .failed(.didNotHear) where !Self.isFailed(before):
        """))
        #expect(model.contains("talkInput(.heardNothing)\n            if wasTalking, !talkModes.conversationActive, banner == bannerBefore { banner = Self.voiceChatEndedOnSilence }"))
        let heard = try #require(model.range(of: "talkInput(.heardNothing)"))
        let failed = try #require(model.range(of: "talkInput(.turnFailed)\n"))
        #expect(heard.lowerBound < failed.lowerBound)
        #expect(model.contains("static let voiceChatEndedOnSilence = \"\(Self.endedLine)\""))
    }
}

import Foundation
import Testing
@testable import AmikaCore

// watch-alive step 3 (docs/briefs/watch-alive.md): talk from the wrist, with honest outcomes when the iPhone is away.
// The clock is a number passed in (R-024).

@Suite("Talk from the wrist: may it start")
struct WristTalkStartTests {
    private func link(_ activated: Bool, _ reachable: Bool, failed: Bool = false) -> WatchLinkReading {
        WatchLinkReading(activated: activated, activationFailed: failed, reachable: reachable)
    }

    /// Her line was tapped with the app not running: the session has not activated yet. That is not "not connected".
    @Test func aColdLaunchMaySpeakWhileTheLinkComesUp() {
        #expect(WristTalk.mayStart(link(false, false), link: .waiting, frontFor: 0.2))
        #expect(WristTalk.mayStart(link(true, false), link: .waiting, frontFor: nil))  // a drop inside the grace
        #expect(WristTalk.mayStart(link(true, true), link: .reachable, frontFor: nil))
    }

    /// The Watch slept with the link down long ago: a raised wrist gets a fresh grace, and no more than that.
    @Test func aRaisedWristGetsItsOwnGrace() {
        #expect(WristTalk.mayStart(link(true, false), link: .notReachable, frontFor: 1))
        #expect(!WristTalk.mayStart(link(true, false), link: .notReachable, frontFor: LinkGrace.grace))
        #expect(!WristTalk.mayStart(link(true, false), link: .notReachable, frontFor: nil))
        #expect(!WristTalk.mayStart(link(true, false), link: .notReachable, frontFor: -3))  // the clock was set back
    }

    @Test func aFailedActivationIsSaidAtOnce() {
        #expect(!WristTalk.mayStart(link(false, false, failed: true), link: .waiting, frontFor: 0.1))
    }
}

@Suite("Talk from the wrist: its words on the way")
struct TalkUplinkTests {
    /// What the Watch does with the uplink, against the iPhone's own chunk assembler.
    private struct Turn {
        var uplink = TalkUplink()
        var kept = SentVoiceChunks()
        var phone = ChunkAssembler.iPhone(startedAt: 0)
        var order: [Int] = []

        mutating func send(_ index: Int, _ data: Data, isFinal: Bool, up: Bool, at now: TimeInterval) {
            if index != TalkUplink.start { kept.record(index: index, data: data, isFinal: isFinal) }
            handOver(index, up: up, at: now)
        }

        mutating func handOver(_ index: Int, up: Bool, at now: TimeInterval) {
            uplink.sending(index)
            guard up else { return uplink.failed(index, at: now) }
            order.append(index)
            guard let c = kept.resend(index: index, id: "t", sessionId: "s", timestamp: now, context: WatchContext()) else { return }
            phone.add(index: c.chunkIndex, data: c.audioData, isFinal: c.isFinal, total: c.totalChunks, at: now)
        }

        mutating func pump(up: Bool, at now: TimeInterval) -> ActionOutcome? {
            for index in uplink.due(reachable: up) { handOver(index, up: up, at: now) }
            return uplink.gaveUp(at: now)
        }
    }

    private func words(_ i: Int) -> Data { Data(repeating: UInt8(i + 1), count: 320) }

    @Test func wordsSaidBeforeTheLinkIsUpAllArriveInOrder() {
        var turn = Turn()
        turn.send(TalkUplink.start, Data(), isFinal: false, up: false, at: 0)
        for i in 0..<4 { turn.send(i, words(i), isFinal: false, up: false, at: 0.5 * Double(i + 1)) }
        #expect(turn.pump(up: false, at: 2.2) == nil)
        #expect(turn.order.isEmpty)
        #expect(turn.pump(up: true, at: 2.5) == nil)
        turn.send(4, words(4), isFinal: true, up: true, at: 3)
        #expect(turn.order == [TalkUplink.start, 0, 1, 2, 3, 4])
        #expect(!turn.uplink.isHolding)
        let next = turn.phone.next(at: 3.1)
        #expect(next == .complete((0..<5).reduce(Data()) { $0 + words($1) }))
        #expect(turn.pump(up: false, at: 60) == nil)  // nothing is held: a later drop changes nothing here
    }

    @Test func nothingLeftTheWatchIsNotSentAndSaidOnce() {
        var turn = Turn()
        turn.send(TalkUplink.start, Data(), isFinal: false, up: true, at: 0)  // the start alone carries no words
        turn.send(0, words(0), isFinal: false, up: false, at: 1)
        #expect(turn.pump(up: false, at: 1 + LinkGrace.grace - 0.1) == nil)
        #expect(turn.pump(up: false, at: 1 + LinkGrace.grace) == .notSent)
        #expect(turn.pump(up: false, at: 20) == nil)
        #expect(turn.uplink.due(reachable: true).isEmpty)  // given up: it does not go out behind the person's back
    }

    @Test func someOfItMayHaveArrivedIsNotCalledUnsent() {
        var turn = Turn()
        turn.send(0, words(0), isFinal: false, up: true, at: 1)
        turn.send(1, words(1), isFinal: true, up: false, at: 2)
        #expect(turn.pump(up: false, at: 2 + LinkGrace.grace) == .unknown)
    }

    @Test func aLinkThatOnlyLooksUpEnds() {
        var turn = Turn()
        turn.send(0, words(0), isFinal: true, up: false, at: 0)
        var said: ActionOutcome?
        var tries = 0
        for step in 1...8 where said == nil {
            tries += turn.uplink.due(reachable: true).count
            turn.handOver(0, up: false, at: 0.5 * Double(step))
            said = turn.uplink.gaveUp(at: 0.5 * Double(step))
        }
        #expect(said == .notSent)
        #expect(tries == TalkUplink.maxRounds)
    }

    /// The wrist went down for a minute: the time asleep is not the link's.
    @Test func aSuspensionDoesNotUseUpTheGrace() {
        var turn = Turn()
        turn.send(0, words(0), isFinal: true, up: false, at: 0)
        turn.uplink.resumed(at: 60)
        #expect(turn.pump(up: false, at: 61) == nil)
        #expect(turn.pump(up: false, at: 60 + LinkGrace.grace) == .notSent)
    }

    @Test func aFailureOfAnotherTurnIsNotHeld() {
        var uplink = TalkUplink()
        uplink.failed(3, at: 0)
        #expect(!uplink.isHolding)
    }
}

@Suite("Talk from the wrist: what the Talk screen says")
struct TalkLinkLostTests {
    private func listening() -> TalkMachine {
        var m = TalkMachine()
        m.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        return m
    }

    @Test func lostWhileListeningStopsTheMicAndDropsTheRest() {
        var m = listening()
        let stop = m.handle(.linkLost(.notSent), now: 5)
        #expect(stop && m.recorderStop(mustStop: stop) == .discard)
        #expect(m.state == .failed(.linkLost(.notSent)))
        #expect(m.state.label == WatchLinkText.notSent)
        #expect(m.state.failureAction == .retry)
        m.handle(.reply(text: "Hi", hasAudio: false, fallback: false), now: 6)
        #expect(m.state == .failed(.linkLost(.notSent)))  // nothing was sent, so nothing answers it
    }

    /// Not sure: the iPhone may answer what it has, and her answer (with its crisis card) is still taken.
    @Test func anAnswerAfterNotSureIsStillHers() {
        for event in [TalkEvent.reply(text: "Hi", hasAudio: true, fallback: false), .audioPlaying(playsUntil: 9), .replyProgress,
                      .wholeTextShown(text: "Hi")] {
            var m = listening()
            m.handle(.recordingEnded(hadAudio: true), now: 2)
            let stop = m.handle(.linkLost(.unknown), now: 7)
            #expect(!stop)
            #expect(m.state.label == WatchLinkText.unsure)
            m.handle(event, now: 8)
            if case .failed = m.state { Issue.record("\(event) was not taken") }
        }
    }

    @Test func aLongWaitWithTheIPhoneAwayIsNotBlamedOnHer() {
        for (away, says) in [(true, TalkFailure.linkLost(.unknown)), (false, .tooSlow)] {
            var m = listening()
            m.handle(.recordingEnded(hadAudio: true), now: 1)
            m.iPhoneAway = away
            m.handle(.tick, now: 1 + TalkMachine.giveUpAfter)
            #expect(m.state == .failed(says))
        }
    }

    @Test func aRestingTurnDoesNotFailOnTheLink() {
        var m = TalkMachine()
        let stop = m.handle(.linkLost(.notSent), now: 0)
        #expect(!stop)
        #expect(m.state == .idle)
    }
}

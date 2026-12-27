import Foundation
import Testing
@testable import AmikaCore

/// F-crash-storm-83824 (candidate 2's Watch bar): a Talk whose microphone failed was reopened at the next launch, Talk
/// waited 40 s or more, a tap did nothing and a crisis line could not be typed. The Watch's steps are WatchViewModel's,
/// pinned by source below; the rules are AmikaCore's.
@Suite("A Talk that is over is never waited for again") struct ClosedTalkTests {
    /// WatchViewModel's Talk as far as it goes: `event`, `startListening`, `keepOpenTurn`, `reopenKeptTurn`.
    struct Wrist {
        var talk = TalkMachine(), receiver = ReplyReceiver(), modes = TalkModeController(mode: .tapToTalk)
        var disk: Data?, now: TimeInterval = 100, turns = 0

        mutating func event(_ e: TalkEvent) {
            let before = talk.state
            talk.handle(e, now: now)
            if TalkMachine.closesTurn(e, from: before, to: talk.state) { receiver.close(); keep() }
        }
        mutating func keep() { disk = receiver.openTurn.flatMap { try? JSONEncoder().encode($0) } }
        /// A tap: true when it started a listen.
        mutating func tap() -> Bool {
            now += 1
            guard modes.handle(.tap, talk: talk.state, now: now).action == .startListening else { return false }
            event(.tapTalk(reachable: true, micAllowed: true))
            turns += 1
            receiver.begin("t\(turns)", at: now)
            keep()
            return true
        }
        mutating func gone() {
            if receiver.phoneGone(id: receiver.turnId, at: now).nothingKept { event(.nothingKept) }
        }
        mutating func relaunch(after wait: TimeInterval = 5) -> ReplyLinkMessage? {
            now += wait
            (talk, receiver) = (TalkMachine(), ReplyReceiver())
            guard let disk, let turn = try? JSONDecoder().decode(ReplyReceiver.OpenTurn.self, from: disk) else { return nil }
            let ask = receiver.reopen(turn, at: now)
            if ask != nil { event(.reopened) }
            keep()
            return ask
        }
    }

    /// The bar's own sequence: tap Talk, the microphone fails, the app goes away and comes back, six more taps, and then
    /// the crisis line is typed.
    @Test func aFailedMicrophoneBlocksNoTapAndNoCrisisLine() throws {
        var wrist = Wrist()
        let got1 = wrist.tap()
        #expect(got1)
        wrist.event(.micFault)
        #expect(wrist.talk.state == .failed(.micSilent))
        let got2 = wrist.relaunch()
        #expect(got2 == nil && wrist.talk.state == .idle, "nothing to wait for")
        for n in 1...6 {
            let got3 = wrist.tap()
            #expect(got3, "tap \(n) must listen, in \(wrist.talk.state)")
            wrist.event(.micFault)
        }
        #expect(TypedTalk.canSend(during: wrist.talk.state))
        #expect(WatchLone.phrases(CheckupScript.crisisLines[0]).care?.showsCard == true)
    }

    @Test(arguments: ["listening", "thinking"]) func aStopBeforeAnyWordOfHersIsOver(_ during: String) {
        var wrist = Wrist()
        _ = wrist.tap()
        if during == "thinking" { wrist.event(.recordingEnded(hadAudio: true)) }
        wrist.event(.stop)
        let got4 = wrist.relaunch()
        #expect(got4 == nil && wrist.talk.state == .idle)
        let got5 = wrist.tap()
        #expect(got5)
    }

    @Test func nothingHeardOrNothingSentIsOver() {
        for end in [TalkEvent.recordingEnded(hadAudio: false), .timeoutFromPhone, .linkLost(.notSent)] {
            var wrist = Wrist()
            _ = wrist.tap()
            wrist.event(end)
            let got6 = wrist.relaunch()
            #expect(got6 == nil && wrist.talk.state == .idle, "\(end)")
        }
    }

    /// An answer that may still come is asked for again, as watch-link wants: her long thought, and a link lost with the
    /// words perhaps there.
    @Test func aTurnWhoseAnswerMayComeIsStillReopened() {
        for end in [TalkEvent.tick, .linkLost(.unknown)] {
            var wrist = Wrist()
            _ = wrist.tap()
            wrist.event(.recordingEnded(hadAudio: true))
            #expect(wrist.receiver.openTurn?.closed == nil)
            if end == .tick { wrist.now += TalkMachine.giveUpAfter + 1 }
            wrist.event(end)
            let got7 = wrist.relaunch()
            #expect(got7 == .resume(id: "t1", after: -1, voiceAfter: -1, timestamp: wrist.now), "\(end)")
            #expect(wrist.talk.state == .thinking(since: wrist.now, slow: true))
        }
    }

    /// "gone" with no text: the wait ends at once, no relaunch starts it again, and an answer that comes after all shows.
    @Test func goneEndsATurnWithNoText() {
        var wrist = Wrist()
        _ = wrist.tap()
        wrist.event(.recordingEnded(hadAudio: true))
        wrist.keep()
        let got8 = wrist.relaunch()
        #expect(got8 != nil)
        wrist.gone()
        #expect(wrist.talk.state == .failed(.tooSlow))
        var later = wrist
        let got9 = later.relaunch()
        #expect(got9 == nil && later.talk.state == .idle)
        let got10 = later.tap()
        #expect(got10)
        let step = wrist.receiver.receive(CrisisLateWatchTests.reply("t1", "Here I am."), at: wrist.now)
        #expect(step.textNowFinal && wrist.receiver.shownText == "Here I am.")
        wrist.event(.reply(text: "Here I am.", hasAudio: false, fallback: false))
        #expect(wrist.talk.state == .speaking(text: "Here I am.", fallback: true))
        // while the words are still being said it ends nothing
        var listening = Wrist()
        _ = listening.tap()
        listening.gone()
        #expect(listening.talk.state == .listening(startedAt: listening.now) && listening.receiver.openTurn?.closed == nil)
    }

    /// What had come before a Stop, and what still comes of it, shows once; a relaunch brings none of it again.
    @Test func whatCameBeforeAStopIsKeptOnce() {
        var wrist = Wrist()
        _ = wrist.tap()
        wrist.event(.recordingEnded(hadAudio: true))
        var first = CrisisLateWatchTests.reply("t1", "I hear ")
        (first.part, first.lastPart, first.textIsFinal) = (0, false, false)
        let got11 = wrist.receiver.receive(first, at: wrist.now)
        #expect(got11.textDelta == "I hear ")
        wrist.event(.stop)
        var last = CrisisLateWatchTests.reply("t1", "you.")
        (last.part, last.lastPart, last.error) = (1, true, "interrupted")
        last.care = CareNotice(categories: [.distress], sources: ["phrase"])
        let step = wrist.receiver.receive(last, at: wrist.now)
        #expect(step.textDelta == "you." && step.textNowFinal && step.careArrived?.showsCard == true)
        let got12 = wrist.receiver.receive(last, at: wrist.now)
        #expect(got12.duplicate)
        let got13 = wrist.relaunch()
        #expect(got13 == nil && wrist.receiver.shownText.isEmpty)
    }

    /// No crisis regression: a late flag of a stopped turn still shows its card after a relaunch, with Talk ready.
    @Test func aStoppedTurnsLateFlagStillCardsAfterARelaunch() throws {
        var wrist = Wrist()
        _ = wrist.tap()
        wrist.event(.recordingEnded(hadAudio: true))
        wrist.event(.stop)
        let got14 = wrist.relaunch()
        #expect(got14 == nil && wrist.talk.state == .idle)
        let got0 = wrist.receiver.receive(try CrisisLateWatchTests.late("t1"), at: wrist.now)
        let late = try #require(got0.late)
        #expect(late.care?.showsCard == true && !late.current)
    }

    /// A lowered wrist while she thinks asks for parts the iPhone does not have yet: that turn is not "gone".
    @Test func theIPhoneNeverSaysGoneOfATurnItIsStillAnswering() {
        var ledger = ReplyLedger()
        let got15 = ledger.resend(id: "t1", after: -1, underWay: true, at: 1)
        #expect(got15 == .parts([]))
        let got16 = ledger.resend(id: "t1", after: -1, underWay: false, at: 1)
        #expect(got16 == .gone)
        _ = ledger.stamp(CrisisLateWatchTests.reply("t0", "Before."), at: 1)
        let got17 = ledger.resend(id: "t1", after: -1, underWay: true, at: 1)
        #expect(got17 == .parts([]))
        let got18 = ledger.resend(id: "t0", after: -1, underWay: true, at: 1)
        #expect(got18.count == 1)
    }

    /// The Watch app and the iPhone app do what `Wrist` does (they are not compiled on Linux).
    @Test func theAppsFollowTheseRules() throws {
        let watch = "AmikaWatch/ViewModels/WatchViewModel.swift"
        let event = try QuickIdeaCareTests.body(watch, "private func event(_ e: TalkEvent)")
        let handled = try #require(event.range(of: "next.handle(e"))
        let closes = try #require(event.range(of: "if TalkMachine.closesTurn(e, from: before, to: talk.state)"))
        #expect(handled.lowerBound < closes.lowerBound)
        #expect(event[closes.upperBound...].prefix(160).contains("receiver.close()\n            keepOpenTurn()"))
        #expect(try QuickIdeaCareTests.body(watch, "fileprivate func applyReply").contains("if step.nothingKept { return event(.nothingKept) }"))
        #expect(try QuickIdeaCareTests.body(watch, "func stop()").contains("event(.stop)"))
        #expect(try QuickIdeaCareTests.body(watch, "private func micFailed").contains("event(.micFault)"))
        let reopen = try QuickIdeaCareTests.body(watch, "fileprivate func reopenKeptTurn()")
        #expect(reopen.contains("guard let ask = receiver.reopen(turn, at: now) else {\n            keepOpenTurn()\n            return"))
        #expect(try QuickIdeaCareTests.source("AmikaPhone/Services/PhoneServices.swift")
            .contains("voiceAfter: voiceAfter, underWay: PhonePocket.shared.isOpen(id))"))
    }
}

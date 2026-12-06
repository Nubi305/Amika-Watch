import Foundation
import Testing
@testable import AmikaCore

// watch-real (docs/briefs/watch-real.md): the Watch audio session's one owner, the mic watchdog, and her reply
// surviving a lowered wrist. Made-up words only.

@Suite("watch-real: one owner for the Watch audio session")
struct AudioSessionOwnerTests {
    /// The Watch's tick as it now runs: a turn's end releases Talk once; the tick itself never touches the session.
    /// Over a scripted hour of idle ticks (0.5 s) with the wake mic on for half of it, nothing is deactivated.
    @Test func anHourOfIdleTicksDeactivatesNothing() {
        var owner = AudioSessionOwner()
        var talk = TalkMachine()
        var turnEnds = TurnEndWatch()
        var actions: [AudioSessionAction] = []
        actions += owner.acquire(.wakeMic)
        for i in 0..<7_200 {
            let now = Double(i) * 0.5
            let before = talk.state
            talk.handle(.tick, now: now)
            if turnEnds.ended(from: before, to: talk.state) { actions += owner.release(.talk) }
            if i == 3_600 { actions += owner.release(.wakeMic) }  // the person turns listening off half way
        }
        // One deactivation: the wake mic's own release at the half hour. The idle tick made none.
        #expect(owner.deactivations == 1)
        #expect(actions.filter { $0 == .deactivate }.count == 1)
        var idleOnly = AudioSessionOwner()
        var idleTalk = TalkMachine()
        var idleEnds = TurnEndWatch()
        for i in 0..<7_200 {
            let before = idleTalk.state
            idleTalk.handle(.tick, now: Double(i) * 0.5)
            if idleEnds.ended(from: before, to: idleTalk.state) { _ = idleOnly.release(.talk) }
        }
        #expect(idleOnly.deactivations == 0 && idleOnly.activations == 0)
    }

    @Test func endingATalkUnderTheWakeMicNeverDeactivates() {
        var owner = AudioSessionOwner()
        _ = owner.acquire(.wakeMic)
        for _ in 0..<50 {
            do { let r = owner.acquire(.talk); #expect(!r.contains(.deactivate)) }
            do { let r = owner.release(.talk); #expect(r.isEmpty) }
            #expect(owner.active)
        }
        #expect(owner.deactivations == 0)
        do { let r = owner.release(.wakeMic); #expect(r == [.deactivate]) }
    }

    /// Every order in which four holders come and go: the session is active from the first acquire and inactive
    /// exactly after the last release, with one activation and one deactivation.
    @Test func everyOrderOfFourHoldersEndsInactiveExactlyAtTheEnd() {
        let four: [AudioHolder] = [.talk, .wakeMic, .clip, .hourLine]
        let orders = permutations(four)
        #expect(orders.count == 24)
        var runs = 0
        for acquireOrder in orders {
            for releaseOrder in orders {
                var owner = AudioSessionOwner()
                for (i, holder) in acquireOrder.enumerated() {
                    let actions = owner.acquire(holder)
                    #expect(actions.contains(.activate) == (i == 0))
                    #expect(!actions.contains(.deactivate))
                }
                for (i, holder) in releaseOrder.enumerated() {
                    let actions = owner.release(holder)
                    let last = i == releaseOrder.count - 1
                    #expect(actions == (last ? [.deactivate] : []))
                    #expect(owner.active == !last)
                }
                #expect(owner.activations == 1 && owner.deactivations == 1)
                runs += 1
            }
        }
        #expect(runs == 576)
    }

    @Test func aClipUnderTheOpenWakeMicKeepsItsCategory() {
        var owner = AudioSessionOwner()
        do { let r = owner.acquire(.wakeMic); #expect(r == [.setCategory(.listen), .activate]) }
        #expect(owner.acquire(.clip).isEmpty)  // plays through the recording session unchanged
        #expect(owner.release(.clip).isEmpty)  // and its end neither deactivates nor switches to playback
        #expect(owner.config == .listen && owner.active)
        do { let r = owner.acquire(.hourLine); #expect(r.isEmpty) }
        do { let r = owner.release(.hourLine); #expect(r.isEmpty) }
        #expect(owner.config == .listen)
    }

    @Test func aRecorderJoiningPlaybackGetsTheMic() {
        var owner = AudioSessionOwner()
        do { let r = owner.acquire(.clip); #expect(r == [.setCategory(.playback), .activate]) }
        do { let r = owner.acquire(.talk); #expect(r == [.setCategory(.talk)]) }
        do { let r = owner.release(.clip); #expect(r.isEmpty) }
        do { let r = owner.release(.talk); #expect(r == [.deactivate]) }
        // The next turn alone: Talk's config is already set; only activation.
        do { let r = owner.acquire(.talk); #expect(r == [.activate]) }
    }

    @Test func aReleaseByAHolderThatHoldsNothingDoesNothing() {
        var owner = AudioSessionOwner()
        do { let r = owner.release(.talk); #expect(r.isEmpty) }
        _ = owner.acquire(.lab)
        do { let r = owner.release(.look); #expect(r.isEmpty) }
        #expect(owner.active)
    }

    @Test func warmUpSetsTheCategoryOnlyWhileNothingHoldsTheSession() {
        var owner = AudioSessionOwner()
        do { let r = owner.prepare(for: .talk); #expect(r == [.setCategory(.talk)]) }
        do { let r = owner.prepare(for: .talk); #expect(r.isEmpty) }
        do { let r = owner.acquire(.talk); #expect(r == [.activate]) }  // the tap only activates
        _ = owner.release(.talk)
        _ = owner.acquire(.wakeMic)
        do { let r = owner.prepare(for: .talk); #expect(r.isEmpty) }  // never under the open wake mic
        #expect(owner.config == .listen || owner.config == .talk)
        #expect(!owner.holds(.talk))
    }

    @Test func theMicFaultEndsListeningWithTypingOffered() {
        var talk = TalkMachine()
        talk.handle(.tapTalk(reachable: true, micAllowed: true), now: 0)
        let stop = talk.handle(.micFault, now: 1)
        #expect(stop && talk.state == .failed(.micSilent))
        #expect(talk.state.label == "I can't hear the microphone - type instead")
        #expect(talk.state.failureAction == .typeInstead)
        var idle = TalkMachine()
        #expect(!idle.handle(.micFault, now: 0) && idle.state == .idle)
    }

    @Test func afterAnInterruptionTheNextAcquireActivatesAgain() {
        var owner = AudioSessionOwner()
        _ = owner.acquire(.wakeMic)
        owner.systemDeactivated()
        do { let r = owner.acquire(.talk); #expect(r == [.setCategory(.talk), .activate]) }
        owner.systemDeactivated()
        do { let r = owner.acquire(.lab); #expect(r == [.activate]) }
    }

    private func permutations(_ items: [AudioHolder]) -> [[AudioHolder]] {
        guard items.count > 1 else { return [items] }
        return items.indices.flatMap { i -> [[AudioHolder]] in
            var rest = items
            let first = rest.remove(at: i)
            return permutations(rest).map { [first] + $0 }
        }
    }
}

@Suite("watch-real: a turn ends once")
struct TurnEndWatchTests {
    @Test func aTurnEndsOnceAndIdleNeverEndsOne() {
        var ends = TurnEndWatch()
        let steps: [(TalkState, TalkState, Bool)] = [
            (.idle, .idle, false),
            (.idle, .listening(startedAt: 0), false),
            (.listening(startedAt: 0), .thinking(since: 1, slow: false), false),
            (.speaking(text: "Hi.", fallback: false), .idle, true),
            (.idle, .idle, false),
            (.thinking(since: 0, slow: false), .failed(.tooSlow), true),
            (.failed(.tooSlow), .failed(.tooSlow), false),
            (.failed(.tooSlow), .idle, false),  // the turn had already ended
            (.speaking(text: "Hi.", fallback: false), .replayOffered(text: "Hi."), true),
        ]
        for (before, after, expected) in steps {
            let ended = ends.ended(from: before, to: after)
            #expect(ended == expected)
        }
        #expect(ends.count == 3)
    }
}

@Suite("watch-real: the mic watchdog")
struct MicWatchdogTests {
    /// A fake buffer source: the tap's buffers every 1024 frames at 16 kHz (64 ms), with a chosen peak.
    private func run(peaks: (Int) -> Int32?, start: TimeInterval = 100, until: TimeInterval = 5)
        -> (verdict: MicWatchdog.Verdict, at: TimeInterval?, liveAt: TimeInterval?) {
        var dog = MicWatchdog(startedAt: start)
        let step = 1_024.0 / 16_000.0
        var t = start
        var n = 0
        var liveAt: TimeInterval?
        while t - start <= until {
            if let peak = peaks(n), dog.buffer(peak: peak, at: t) { liveAt = t }
            if case .fault = dog.check(at: t) { return (dog.check(at: t), t, liveAt) }
            // the Watch's own tick between buffers
            if case .fault = dog.check(at: t + step / 2) { return (dog.check(at: t + step / 2), t + step / 2, liveAt) }
            t += step
            n += 1
        }
        return (dog.check(at: t), nil, liveAt)
    }

    @Test func aSilentTapIsReportedWithinOneAndAHalfSeconds() {
        let result = run(peaks: { _ in 0 })
        #expect(result.verdict == .fault(.allZero))
        let at = try? #require(result.at)
        #expect((at ?? 99) - 100 <= MicWatchdog.silentLimit + 0.07)  // within one buffer of 1.5 s
        #expect(result.liveAt == nil)  // no start haptic for a dead mic
    }

    @Test func noBuffersAtAllIsReportedAtOneSecond() {
        let result = run(peaks: { _ in nil })
        #expect(result.verdict == .fault(.noBuffers))
        #expect(abs((result.at ?? 99) - 101) < 0.07)
    }

    @Test func aLiveMicIsNeverFaultedAndGoesLiveOnItsFirstRealBuffer() {
        let result = run(peaks: { n in n < 3 ? 0 : 40 + Int32(n % 7) })
        #expect(result.verdict == .live)
        #expect(result.at == nil)
        #expect(abs((result.liveAt ?? 0) - (100 + 3 * 1_024.0 / 16_000.0)) < 0.001)
    }

    @Test func aMicThatDiesAfterSpeechIsCaught() {
        let result = run(peaks: { n in n < 20 ? 300 : 0 })
        #expect(result.verdict == .fault(.allZero))
    }

    @Test func shortSilencesInsideSpeechAreFine() {
        let result = run(peaks: { n in (n / 10) % 2 == 0 ? 0 : 200 })  // 0.64 s of zeros, then speech, in turns
        #expect(result.verdict == .live)
    }

    @Test func theLabLinesSayNotMeasuredUntilATurnRan() {
        var tally = WatchAudioTally()
        #expect(tally.lines == ["Mic faults: none", "First turn, tap to live mic: not measured", "Session: 0 on, 0 off, 0 turns ended"])
        tally.micStarted(afterMs: 412)
        tally.micStarted(afterMs: 120)
        tally.fault(.allZero)
        tally.session(activations: 2, deactivations: 1, turnsEnded: 2)
        #expect(tally.lines == ["Mic faults: all_zero 1", "First turn, tap to live mic: 412 ms", "Last turn, tap to live mic: 120 ms",
                                "Session: 2 on, 1 off, 2 turns ended"])
    }

    @Test func aStartErrorIsAFaultAndTheFileFallbackStaysOff() {
        var dog = MicWatchdog(startedAt: 0)
        dog.startFailed()
        #expect(dog.check(at: 0) == .fault(.startFailed))
        #expect(MicFileFallback.enabled == false)
        for fault in MicFault.allCases { #expect(!MicFileFallback.mayRetry(after: fault)) }
        #expect(MicFileFallback.mayRetry(after: .allZero, enabled: true))
        #expect(!MicFileFallback.mayRetry(after: .startFailed, enabled: true))
        #expect(MicFault.message == "I can't hear the microphone")
    }
}

@Suite("watch-real: her reply survives a lowered wrist")
struct ReplyPartsTests {
    @Test func partsRoundTripOnTheWireAndAnOlderChunkHasNone() throws {
        var chunk = TalkReplyChunk(id: "t1", sessionId: "s", textChunk: "Hello.", textIsFinal: true, audioChunk: nil,
                                   audioChunkIndex: 0, audioTotalChunks: 0, audioIsFinal: true, avatarState: "happy",
                                   fallback: false, error: "", timestamp: 1)
        let plain = try #require(WCMessage(dictionary: WCMessage.talkReply(chunk).dictionary()))
        #expect(plain == .talkReply(chunk))
        chunk.part = 4
        chunk.lastPart = true
        chunk.wholeText = true
        let wire = WCMessage.talkReply(chunk).dictionary()
        #expect(wire["part"] as? Int == 4 && wire["last_part"] as? Bool == true && wire["whole_text"] as? Bool == true)
        #expect(WCMessage(dictionary: wire) == .talkReply(chunk))
        for link in [ReplyLinkMessage.resume(id: "t1", after: -1, timestamp: 2), .confirm(id: "t1", through: 6, timestamp: 3)] {
            #expect(WCMessage(dictionary: WCMessage.replyLink(link).dictionary()) == .replyLink(link))
        }
        #expect(WCMessage(dictionary: ["type": "reply_confirm", "id": "t1"]) == nil)
    }

    @Test func aResentVoiceChunkKeepsItsNumber() {
        var ledger = ReplyLedger()
        let script = ReplyScript()
        var numbers: [Int] = []
        for chunk in script.parts { numbers.append(ledger.stamp(chunk).chunk.part ?? -1) }
        #expect(numbers == Array(0..<script.parts.count))
        let again = ledger.stamp(script.parts[3])  // audio index 1, asked for again by chunk_missing
        #expect(again.resend && again.chunk.part == 3)
        #expect(ledger.parts.count == script.parts.count)
    }

    @Test func theIPhoneLetsGoOnlyWhenTheLastPartIsConfirmed() {
        var ledger = ReplyLedger()
        for chunk in ReplyScript().parts { _ = ledger.stamp(chunk) }
        ledger.confirm(id: "turn", through: 3)
        #expect(ledger.resend(id: "turn", after: 3)?.count == 3)
        ledger.confirm(id: "other", through: 6)
        #expect(ledger.resend(id: "turn", after: -1)?.count == 7)
        ledger.confirm(id: "turn", through: 6)
        #expect(ledger.confirmed && ledger.resend(id: "turn", after: -1) == nil)
    }

    /// The judge: 30 scripted drops. The Watch goes away (wrist down: suspended, not reachable) before part 1,
    /// between parts and before the last part, and comes back at each point after. Every run ends with her whole
    /// reply on the Watch, never "taking too long", no part shown twice, and the iPhone let go.
    @Test func thirtyOfThirtyScriptedDropsEndWithTheWholeReply() {
        let cases = DropCase.all
        #expect(cases.count == 30)
        var passed = 0
        var byUserInfo = 0
        var resentVoice = 0
        for drop in cases {
            let result = LinkSimulation(script: ReplyScript(), drop: drop).run()
            if result.userInfoSent > 0 { byUserInfo += 1 }
            if result.voicePlayed.count == 4 { resentVoice += 1 }
            let ok = result.text == ReplyScript.wholeText && !result.saidTooLong && result.duplicatesShown == 0
                && result.textShownTimes == 1 && result.phoneLetGo && result.watchIdle
            if !ok { Issue.record("failed: \(drop) -> \(result)") }
            if ok { passed += 1 }
        }
        #expect(passed == 30)
        // Both ways are used: the whole text by transferUserInfo, and every voice part asked for again on return.
        #expect(byUserInfo > 0 && resentVoice > 0 && byUserInfo + resentVoice >= 30)
        print("watch-real drops: \(passed) of \(cases.count) whole; whole text by userInfo in \(byUserInfo), all voice in \(resentVoice)")
    }

    @Test func withNoDropAllVoiceIsPlayedAndNothingGoesByUserInfo() {
        let result = LinkSimulation(script: ReplyScript(), drop: DropCase(awayBefore: nil, back: .never)).run()
        #expect(result.text == ReplyScript.wholeText && result.voicePlayed == [0, 1, 2, 3] && result.userInfoSent == 0)
        #expect(result.phoneLetGo)
    }

    @Test func aLateAnswerAfterTooLongIsStillShown() {
        var talk = TalkMachine()
        talk.handle(.typedSent, now: 0)
        talk.handle(.tick, now: TalkMachine.giveUpAfter + 1)
        #expect(talk.state == .failed(.tooSlow))
        talk.handle(.reply(text: "Here I am.", hasAudio: false, fallback: false), now: 50)
        #expect(talk.state == .speaking(text: "Here I am.", fallback: true))
        var again = TalkMachine()
        again.handle(.typedSent, now: 0)
        again.handle(.tick, now: TalkMachine.giveUpAfter + 1)
        again.handle(.wholeTextShown(text: "Here I am."), now: 50)
        #expect(again.state == .idle)
        var resumed = TalkMachine()
        resumed.handle(.typedSent, now: 0)
        resumed.handle(.linkResumed, now: 100)
        resumed.handle(.tick, now: 100.5)
        #expect(resumed.state == .thinking(since: 100, slow: false))
    }
}

// MARK: - the fake link

/// Her reply as the iPhone streams it: text and voice parts interleaved, the text final at part 4, the voice's end last.
struct ReplyScript {
    static let wholeText = "Hi there, it's a made-up line."
    var parts: [TalkReplyChunk] {
        func text(_ s: String, final: Bool) -> TalkReplyChunk {
            TalkReplyChunk(id: "turn", sessionId: "s", textChunk: s, textIsFinal: final, audioChunk: nil, audioChunkIndex: 0,
                           audioTotalChunks: -1, audioIsFinal: false, avatarState: "happy", fallback: false, error: "", timestamp: 0)
        }
        func voice(_ i: Int, final: Bool) -> TalkReplyChunk {
            TalkReplyChunk(id: "turn", sessionId: "s", textChunk: "", textIsFinal: false, audioChunk: Data([UInt8(i), 1, 2, 3]),
                           audioChunkIndex: i, audioTotalChunks: final ? 4 : -1, audioIsFinal: final, avatarState: "happy",
                           fallback: false, error: "", timestamp: 0)
        }
        return [text("Hi there, ", final: false), voice(0, final: false), text("it's a ", final: false), voice(1, final: false),
                text("made-up line.", final: true), voice(2, final: false), voice(3, final: true)]
    }
}

struct DropCase: CustomStringConvertible {
    enum Back: Equatable {
        /// Back right after the iPhone tried the next part.
        case afterNextPart
        /// Back once her text is complete.
        case afterTextFinal
        /// Back after the iPhone sent its last part.
        case afterLast
        /// Back a minute later: long past the Watch's give-up.
        case muchLater
        /// Back after the next part, away again for one part, back after the last.
        case flaps
        /// The whole text was queued; it is delivered after the resend (the other order).
        case userInfoAfterResend
        case never
    }

    /// The Watch is away from before this part (0: before part 1). nil: never away.
    var awayBefore: Int?
    var back: Back

    var description: String { "away before part \(awayBefore.map(String.init) ?? "-"), back \(back)" }

    static var all: [DropCase] {
        var cases: [DropCase] = []
        for part in 0...6 {
            for back in [Back.afterNextPart, .afterTextFinal, .afterLast, .muchLater] {
                cases.append(DropCase(awayBefore: part, back: back))
            }
        }
        cases.append(DropCase(awayBefore: 1, back: .flaps))
        cases.append(DropCase(awayBefore: 2, back: .userInfoAfterResend))
        return cases
    }
}

/// The iPhone (ReplyLedger behind PhoneServices.send) and the Watch (ReplyReceiver and TalkMachine as
/// WatchViewModel wires them), joined by a link that is down while the Watch is away. While away the Watch app is
/// suspended: no ticks, nothing received; transferUserInfo waits in a queue and is delivered when it runs again.
struct LinkSimulation {
    let script: ReplyScript
    let drop: DropCase

    struct Result: CustomStringConvertible {
        var text = ""
        var saidTooLong = false
        var duplicatesShown = 0
        var textShownTimes = 0
        var voicePlayed: [Int] = []
        var userInfoSent = 0
        var phoneLetGo = false
        var watchIdle = false
        var description: String {
            "text=\(text) tooLong=\(saidTooLong) dup=\(duplicatesShown) shown=\(textShownTimes) voice=\(voicePlayed) "
                + "userInfo=\(userInfoSent) letGo=\(phoneLetGo) idle=\(watchIdle)"
        }
    }

    // iPhone
    private var ledger = ReplyLedger()
    private var userInfo: [TalkReplyChunk] = []
    // link
    private var away = false
    // Watch
    private var talk = TalkMachine()
    private var receiver = ReplyReceiver()
    private var replyText = ""
    private var textFinal = false
    private var lastTick: TimeInterval = 0
    private var result = Result()
    private var now: TimeInterval = 0

    init(script: ReplyScript, drop: DropCase) {
        self.script = script
        self.drop = drop
    }

    func run() -> Result {
        var sim = self
        return sim.play()
    }

    private mutating func play() -> Result {
        receiver.begin("turn")
        talk.handle(.typedSent, now: 0)  // she is thinking
        lastTick = 0
        let parts = script.parts
        var awayAgainBefore: Int?
        for (i, chunk) in parts.enumerated() {
            let at = 3 + Double(i)  // the iPhone sends a part each second from 3 s
            advance(to: at)
            if i == drop.awayBefore { away = true }
            if i == awayAgainBefore { away = true }
            phoneSend(chunk)
            if away, let start = drop.awayBefore {
                switch drop.back {
                case .afterNextPart where i == start, .flaps where i == start:
                    comeBack()
                    if drop.back == .flaps { awayAgainBefore = i + 2 }
                case .flaps where awayAgainBefore != nil && i == parts.count - 1:
                    comeBack()
                case .afterTextFinal where chunk.textIsFinal || (i > start && textWasFinal(through: i)):
                    comeBack()
                case .userInfoAfterResend where chunk.textIsFinal || (i > start && textWasFinal(through: i)):
                    comeBack(userInfoFirst: false)
                default: break
                }
            }
        }
        advance(to: 3 + Double(parts.count))
        if away {
            if drop.back == .muchLater { now += 60 }
            comeBack()
        }
        advance(to: now + 10)  // her voice ends, the Watch settles
        result.text = replyText
        result.phoneLetGo = ledger.confirmed
        result.watchIdle = talk.state == .idle
        return result
    }

    private func textWasFinal(through i: Int) -> Bool { script.parts[...i].contains(where: \.textIsFinal) }

    // MARK: iPhone

    private mutating func phoneSend(_ chunk: TalkReplyChunk) {
        let stamped = ledger.stamp(chunk)
        if away {
            if let whole = ledger.dropped(id: chunk.id) {
                userInfo.append(whole)
                result.userInfoSent += 1
            }
            return
        }
        watchReceive(stamped.chunk)
    }

    private mutating func phoneGot(_ link: ReplyLinkMessage) {
        switch link {
        case .resume(let id, let after, _):
            for part in ledger.resend(id: id, after: after) ?? [] { watchReceive(part) }
        case .confirm(let id, let through, _):
            ledger.confirm(id: id, through: through)
        }
    }

    // MARK: Watch

    private mutating func comeBack(userInfoFirst: Bool = true) {
        away = false
        // The app runs again: its first tick sees the gap (WatchViewModel.tick) and resumes the turn before anything.
        if now - lastTick > WatchTickGap.suspended { talk.handle(.linkResumed, now: now) }
        lastTick = now
        if userInfoFirst { deliverUserInfo() }
        if let ask = receiver.resumeAsk(at: now) { phoneGot(ask) }
        if !userInfoFirst { deliverUserInfo() }
    }

    private mutating func deliverUserInfo() {
        let queued = userInfo
        userInfo = []
        for chunk in queued { watchReceive(chunk) }
    }

    private mutating func advance(to t: TimeInterval) {
        guard !away else { now = max(now, t); return }  // suspended: no ticks
        while lastTick + 0.5 <= t {
            lastTick += 0.5
            now = lastTick
            talk.handle(.tick, now: now)
            if talk.state == .failed(.tooSlow) { result.saidTooLong = true }
            if talk.audioStalled(at: now) { talk.handle(.audioFinished, now: now) }
        }
        now = max(now, t)
    }

    private mutating func watchReceive(_ chunk: TalkReplyChunk) {
        switch receiver.receive(chunk) {
        case .otherTurn: return
        case .duplicate:
            return  // not shown: counted only if something were shown twice below
        case .take: break
        }
        if chunk.wholeText {
            if !textFinal {
                replyText = chunk.textChunk
                textFinal = true
                result.textShownTimes += 1
            }
            talk.handle(.wholeTextShown(text: chunk.textChunk), now: now)
        } else {
            if !textFinal, !chunk.textChunk.isEmpty { replyText += chunk.textChunk }
            if let _ = chunk.audioChunk {
                if result.voicePlayed.contains(chunk.audioChunkIndex) { result.duplicatesShown += 1 }
                result.voicePlayed.append(chunk.audioChunkIndex)
                talk.handle(.audioPlaying(playsUntil: now + 0.5), now: now)
            }
            if !textFinal, chunk.textIsFinal {
                textFinal = true
                result.textShownTimes += 1
                talk.handle(.reply(text: replyText, hasAudio: !result.voicePlayed.isEmpty, fallback: false), now: now)
            }
        }
        if let confirm = receiver.confirmIfComplete(at: now) { phoneGot(confirm) }
    }
}

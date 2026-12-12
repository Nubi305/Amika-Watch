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

    /// Lead's point 1: the wake mic holds for hours and never acquires again, so the interruption's end must bring
    /// the session back to it, and its engine must restart.
    @Test func theInterruptionsEndActivatesForAHolderStillIn() {
        var owner = AudioSessionOwner()
        _ = owner.acquire(.wakeMic)
        owner.systemDeactivated()
        do { let r = owner.interruptionEnded(); #expect(r == [.activate]) }
        #expect(owner.active && owner.recordersToRestart == [.wakeMic])
        var empty = AudioSessionOwner()
        _ = empty.acquire(.clip)
        _ = empty.release(.clip)
        empty.systemDeactivated()
        do { let r = empty.interruptionEnded(); #expect(r.isEmpty) }
        #expect(!empty.active && empty.recordersToRestart.isEmpty)
    }

    /// Reviewer: a release by another holder during an interruption must not activate (it did, through try?).
    @Test func aReleaseDuringAnInterruptionNeverActivates() {
        var owner = AudioSessionOwner()
        _ = owner.acquire(.wakeMic)
        _ = owner.acquire(.clip)
        owner.systemDeactivated()
        do { let r = owner.release(.clip); #expect(r.isEmpty) }
        #expect(!owner.active && owner.interrupted)
        do { let r = owner.interruptionEnded(); #expect(r == [.activate]) }
    }

    @Test func aMediaServicesResetSetsTheCategoryAgain() {
        var owner = AudioSessionOwner()
        _ = owner.acquire(.wakeMic)
        do { let r = owner.mediaServicesReset(); #expect(r == [.setCategory(.listen), .activate]) }
        #expect(owner.recordersToRestart == [.wakeMic])
    }

    /// Reviewer: when the system refuses the activation, the owner must not say active, and the next acquire tries.
    @Test func aRefusedActivationLeavesTheOwnerInactive() {
        var owner = AudioSessionOwner()
        do { let r = owner.acquire(.wakeMic); #expect(r == [.setCategory(.listen), .activate]) }
        owner.activationFailed()
        #expect(!owner.active && owner.activations == 0)
        do { let r = owner.acquire(.clip); #expect(r == [.activate]) }
        #expect(owner.active && owner.activations == 1)
    }

    /// Reviewer: two users of one kind (a Lab tone and a Lab loopback) - the first one's end must not deactivate
    /// under the second.
    @Test func twoHoldsOfOneKindEachCount() {
        var owner = AudioSessionOwner()
        _ = owner.acquire(.lab)
        do { let r = owner.acquire(.lab); #expect(r.isEmpty) }
        do { let r = owner.release(.lab); #expect(r.isEmpty) }
        #expect(owner.active && owner.holds(.lab))
        do { let r = owner.release(.lab); #expect(r == [.deactivate]) }
        do { let r = owner.release(.lab); #expect(r.isEmpty) }
    }

    /// Lead's point 3: one warm cycle per launch, only while nothing holds the session.
    @Test func theWarmCycleRunsOncePerLaunchAndNeverUnderAHolder() {
        var owner = AudioSessionOwner()
        do { let r = owner.warmUp(); #expect(r == [.setCategory(.talk), .activate, .deactivate]) }
        do { let r = owner.warmUp(); #expect(r.isEmpty) }
        #expect(!owner.active && owner.warmCycles == 1 && owner.activations == 0 && owner.deactivations == 0)
        do { let r = owner.acquire(.talk); #expect(r == [.activate]) }
        var held = AudioSessionOwner()
        _ = held.acquire(.wakeMic)
        do { let r = held.warmUp(); #expect(r.isEmpty) }
        #expect(held.active && !held.warmed)
    }

    /// Every sequence of 5 calls out of 15 (acquire and release of each holder, an interruption, its end, a refused
    /// activation): the owner's rules hold after every call.
    @Test func everySequenceOfFiveCallsKeepsTheRules() {
        enum Call { case acquire(AudioHolder), release(AudioHolder), interrupted, ended, refused }
        let calls: [Call] = AudioHolder.allCases.map(Call.acquire) + AudioHolder.allCases.map(Call.release)
            + [.interrupted, .ended, .refused]
        #expect(calls.count == 15)
        var sequences = 0, broken = 0
        func walk(_ owner: AudioSessionOwner, depth: Int) {
            if depth == 5 { sequences += 1; return }
            for call in calls {
                var next = owner
                var actions: [AudioSessionAction] = []
                var ok = true
                switch call {
                case .acquire(let h): actions = next.acquire(h)
                case .release(let h):
                    actions = next.release(h)
                    ok = ok && !actions.contains(.activate)  // a release never activates
                case .interrupted: next.systemDeactivated()
                case .ended: actions = next.interruptionEnded()
                case .refused: if actions.isEmpty, next.active { next.activationFailed() }
                }
                // Active with no holder: never. Deactivate while a holder is in: never.
                ok = ok && !(next.active && next.holders.isEmpty)
                ok = ok && !(actions.contains(.deactivate) && !next.holders.isEmpty)
                // The category is never set under a running mic.
                if owner.active, owner.config?.records == true { ok = ok && !actions.contains { if case .setCategory = $0 { true } else { false } } }
                // A recorder never runs on a playback category.
                if next.active, next.holders.contains(where: \.records) { ok = ok && next.config?.records == true }
                if !ok { broken += 1 }
                walk(next, depth: depth + 1)
            }
        }
        walk(AudioSessionOwner(), depth: 0)
        #expect(sequences == 759_375)
        #expect(broken == 0)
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

    /// Round 34: one zero buffer (or a few), then nothing, before the mic ever proved live, faults within 1.5 s of
    /// the engine's start too, wherever in that second the buffers came (the reviewer found 1.75 s), on a tick of any
    /// phase.
    @Test func oneZeroBufferThenNothingFaultsWithinOneAndAHalfSeconds() {
        var worst = 0.0
        for arrival in stride(from: 0.0, to: 1.0, by: 0.01) {
            for count in 1...3 {
                for phase in [0.0, 0.013, 0.031, 0.049] {
                    var dog = MicWatchdog(startedAt: 0)
                    for k in 0..<count { dog.buffer(peak: 0, at: arrival + Double(k) * 0.064) }
                    var t = phase
                    while t < 5, dog.check(at: t) == .waiting { t += 0.05 }
                    guard case .fault = dog.check(at: t) else { Issue.record("no fault: \(arrival) x\(count)"); continue }
                    worst = max(worst, t)
                }
            }
        }
        #expect(worst <= MicWatchdog.silentLimit + 0.05, "worst \(worst)")
        print("watch-real watchdog: one zero buffer then nothing, worst fault at \(String(format: "%.2f", worst)) s")
    }

    /// Round 37-2: in the app, once buffers stop only the timers after the engine's start and the 0.5 s tick ask
    /// for a verdict. With a check at each of `MicWatchdog.checkAfter`, a few zero buffers then nothing fault within
    /// 1.5 s (plus the timer's 0.05 s), whatever the tick's phase.
    @Test func theAppsTimersCatchZerosThenNothingWithinOneAndAHalfSeconds() {
        #expect(MicWatchdog.checkAfter.contains { abs($0 - MicWatchdog.silentLimit - 0.05) < 1e-9 })
        var worst = 0.0
        for arrival in stride(from: 0.0, to: 1.0, by: 0.02) {
            for count in 1...4 {
                for phase in stride(from: 0.0, to: 0.5, by: 0.07) {
                    var dog = MicWatchdog(startedAt: 0)
                    for k in 0..<count { dog.buffer(peak: 0, at: arrival + Double(k) * 0.064) }
                    var asks = MicWatchdog.checkAfter
                    asks += stride(from: phase, to: 5, by: 0.5).map { $0 }  // the Watch's tick
                    let faultAt = asks.sorted().first { t in
                        if case .fault = dog.check(at: t) { return true } else { return false }
                    }
                    worst = max(worst, faultAt ?? 99)
                }
            }
        }
        #expect(worst <= MicWatchdog.silentLimit + 0.05 + 1e-9, "worst \(worst)")
        print("watch-real watchdog in the app: zeros then nothing, worst fault at \(String(format: "%.2f", worst)) s")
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

    /// Reviewer 30-5: once the mic proved live, zeros are silence (the end of speech), never a fault: a quiet room
    /// that voice chat mode gates to exact zero must not end a normal turn with "I can't hear the microphone".
    @Test func zerosAfterTheMicProvedLiveAreSilenceNotAFault() {
        let result = run(peaks: { n in n < 20 ? 300 : 0 }, until: 10)
        #expect(result.verdict == .live)
        #expect(result.at == nil)
    }

    /// Reviewer 30-6: buffers that stop after live are caught within the stated limit, as a stall (the turn ends with
    /// what was heard), not as a fault.
    @Test func buffersThatStopAfterLiveAreAStall() {
        var dog = MicWatchdog(startedAt: 0)
        let step = 1_024.0 / 16_000.0
        var t = 0.0
        for _ in 0..<20 { dog.buffer(peak: 300, at: t); t += step }
        let last = t - step
        var stalledAt: TimeInterval?
        var now = last
        while now < last + 60 {
            now += 0.5  // the Watch's tick, in any phase
            if dog.check(at: now) == .stalled { stalledAt = now; break }
        }
        #expect(stalledAt != nil)
        #expect((stalledAt ?? 99) - last <= MicWatchdog.stalledLimit + 0.5)
        #expect(dog.fault == nil)
        dog.buffer(peak: 300, at: now + 1)  // a late buffer changes nothing: the stall stays
        #expect(dog.check(at: now + 1) == .stalled)
    }

    /// Lead's point 2 with the reviewer's correction: a first activation of 5 s and an engine start of 1.2 s are
    /// outside the watchdog's clock, which starts when the engine's start returned; the turn goes live, no fault, at
    /// every tick phase.
    @Test func aSlowActivationAndEngineStartNeverTripTheWatchdog() {
        for phase in 0..<11 {
            let tap = 0.0
            let activated = 5.0  // a scripted driver: the first activation takes 5 s
            let engineReturned = activated + 1.2  // and the engine's start 1.2 s
            #expect(!MicWatchdog.startTimedOut(tappedAt: tap, now: engineReturned))
            var dog = MicWatchdog(startedAt: engineReturned)
            let firstBuffer = engineReturned + 0.3
            var tick = Double(phase) * 0.5 / 11
            var live = false
            var fault: MicFault?
            var t = firstBuffer
            while tick < engineReturned + 5 {
                while t <= tick, t < engineReturned + 5 {
                    if dog.buffer(peak: 120, at: t) { live = true }
                    t += 0.064
                }
                if tick >= engineReturned, case .fault(let f) = dog.check(at: tick) { fault = f }
                tick += 0.5
            }
            #expect(live && fault == nil, "phase \(phase)")
            #expect(dog.firstBufferMs == 300)
        }
        #expect(MicWatchdog.startTimedOut(tappedAt: 0, now: MicWatchdog.startTimeout))
    }

    @Test func shortSilencesInsideSpeechAreFine() {
        let result = run(peaks: { n in (n / 10) % 2 == 0 ? 0 : 200 })  // 0.64 s of zeros, then speech, in turns
        #expect(result.verdict == .live)
    }

    @Test func theLabLinesSayNotMeasuredUntilATurnRan() {
        var tally = WatchAudioTally()
        #expect(tally.lines == ["Mic path: tap 0, file 0 (file path off)", "Mic faults: none", "First turn, tap to live mic: not measured", "First activation: not measured",
                                "First buffer after: not measured", "Mic stopped after live: 0", "Session: 0 on, 0 off, 0 turns ended"])
        tally.micStarted(afterMs: 412)
        tally.micStarted(afterMs: 120)
        tally.fault(.allZero)
        tally.activation(ms: 4_800)
        tally.activation(ms: 30)
        tally.firstBuffer(afterMs: 64)
        tally.stalled()
        tally.micPath(file: false)
        tally.micPath(file: false)
        tally.session(activations: 2, deactivations: 1, turnsEnded: 2)
        #expect(tally.lines == ["Mic path: tap 2, file 0 (file path off)", "Mic faults: all_zero 1", "First turn, tap to live mic: 412 ms", "Last turn, tap to live mic: 120 ms",
                                "First activation: 4800 ms", "First buffer after: 64 ms", "Mic stopped after live: 1",
                                "Session: 2 on, 1 off, 2 turns ended"])
    }

    /// The file path, complete behind its switch: a WAV that grows in pieces gives back exactly its sound, an odd
    /// split keeps its byte, the format is checked, and a file of zeros of the right length is caught by the watchdog.
    @Test func theFilePathReadsAGrowingWaveAndFeedsTheWatchdog() throws {
        let sound = PCM16.data((0..<4_000).map { Int16(truncatingIfNeeded: ($0 * 37) % 2_000 - 1_000) })
        let file = WavStreamReader.header(extraChunk: Data("made-up note".utf8)) + sound
        for piece in [1, 3, 7, 11, 44, 100, 4_096] {
            var reader = WavStreamReader()
            var out = Data()
            var at = 0
            while at < file.count {
                let end = min(at + piece, file.count)
                out += try reader.feed(file.subdata(in: at..<end))
                at = end
            }
            #expect(out == sound, "pieces of \(piece)")
        }
        var wrongRate = WavStreamReader(sampleRate: 24_000)
        #expect(throws: WavStreamReader.Failure.wrongFormat) { _ = try wrongRate.feed(WavStreamReader.header()) }
        var notWave = WavStreamReader()
        #expect(throws: WavStreamReader.Failure.notWave) { _ = try notWave.feed(Data("not a wave file".utf8)) }
        // The field report's case: a file of exactly the right length containing nothing.
        var reader = WavStreamReader()
        var dog = MicWatchdog(startedAt: 0)
        let zeros = WavStreamReader.header() + Data(count: 16_000 * 2 * 2)
        var verdict = MicWatchdog.Verdict.waiting
        var t = 0.0
        var at = 0
        while at < zeros.count {
            let end = min(at + 3_200, zeros.count)  // 0.1 s of sound per read
            let pcm = try reader.feed(zeros.subdata(in: at..<end))
            if !pcm.isEmpty { dog.buffer(peak: WavStreamReader.peak(pcm), at: t) }
            verdict = dog.check(at: t)
            if case .fault = verdict { break }
            at = end
            t += 0.1
        }
        #expect(verdict == .fault(.allZero) && t <= MicWatchdog.silentLimit + 0.11)
        #expect(MicFileFallback.mayRetry(after: .allZero, enabled: true) && !MicFileFallback.mayRetry(after: .allZero))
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


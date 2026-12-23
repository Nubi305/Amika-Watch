import Foundation
import Testing
@testable import AmikaCore

@Suite("Always Listening: wake phrase")
struct WakePhraseMatcherTests {
    let matcher = WakePhraseMatcher(phrase: "Hey Amika")

    @Test(arguments: [
        "hey amika", "Hey Amika", "HEY AMIKA!", "Hey, Amika.", "hey a mika", "hey amica", "Hey Amica, what time is it?",
        "amika,", "Amika, what's on my list?", "hay amika", "hi amika", "hey ammika", "okay amika", "so I said hey amika",
        "hey ah mika", "Hey Amíka", "hey a-mika", "hey amika's here",
    ])
    func acceptsRecognizerSpellings(_ text: String) {
        #expect(matcher.matches(text), "should wake: \(text)")
    }

    @Test(arguments: [
        "America", "hey america", "hey a mike", "a Mike", "Monica", "hey monica", "hey mika", "hey amigo",
        "I told Amika about it", "what time is it", "", "   ", "hey", "the weather in Jamaica", "hey Erica",
        "the mica sheet", "America's got talent", "hey Amy", "camera", "hey ami",
    ])
    func rejectsNearWordsAndOrdinarySentences(_ text: String) {
        #expect(!matcher.matches(text), "should not wake: \(text)")
    }

    @Test func anyAlternativeCanMatch() {
        #expect(matcher.matchesAny(["hey America", "hey Amika"]))
        #expect(!matcher.matchesAny(["hey America", "Monica"]))
        #expect(!matcher.matchesAny([]))
    }

    @Test func customPhraseFromSettings() {
        let custom = WakePhraseMatcher(phrase: "  Hello Luna ")
        #expect(custom.phrase == "Hello Luna")
        #expect(custom.matches("hello luna") && custom.matches("hey, Luna!") && custom.matches("Luna, lights"))
        #expect(!custom.matches("Hey Amika") && !custom.matches("I saw the luna moth"))
        let nameOnly = WakePhraseMatcher(phrase: "Amika")
        #expect(nameOnly.matches("amika what's up") && nameOnly.matches("hey amika") && !nameOnly.matches("tell amika"))
    }

    @Test func badPhrasesFallBackToDefault() {
        #expect(WakePhraseMatcher.sanitizedPhrase("") == "Hey Amika")
        #expect(WakePhraseMatcher.sanitizedPhrase("!!") == "Hey Amika")
        #expect(WakePhraseMatcher.sanitizedPhrase(String(repeating: "a", count: 41)) == "Hey Amika")
        #expect(WakePhraseMatcher(phrase: "?").phrase == "Hey Amika")
    }

    @Test func contextualStringsHoldPhraseAndName() {
        #expect(Set(matcher.contextualStrings) == ["Hey Amika", "Amika"])
    }
}

@Suite("Always Listening: audio gate")
struct WakeAudioTests {
    static let frame = 320  // 20 ms at 16 kHz

    static func tone(_ amplitude: Int16, frames: Int) -> [Int16] {
        (0..<(frame * frames)).map { i in i % 2 == 0 ? amplitude : -amplitude }
    }

    @Test func levels() {
        #expect(AudioLevel.dbfs([]) == -120 && AudioLevel.dbfs([0, 0]) == -120)
        #expect(abs(AudioLevel.dbfs([Int16.max, Int16.min])) < 0.01)
        #expect(abs(AudioLevel.dbfs([3_277, -3_277]) - -20) < 0.1)
    }

    @Test func vadNeedsSeveralLoudFramesAndHangsOver() {
        var vad = EnergyVAD()
        #expect(vad.process(level: -20) == nil && vad.process(level: -20) == nil)
        #expect(vad.process(level: -20) == .speechStarted && vad.isSpeech)
        // A quiet tail between the start and stop levels does not end speech (hysteresis).
        for _ in 0..<50 { #expect(vad.process(level: -43) == nil) }
        for _ in 0..<14 { #expect(vad.process(level: -70) == nil) }
        #expect(vad.process(level: -70) == .speechEnded && !vad.isSpeech)
    }

    @Test func vadIgnoresASingleClick() {
        var vad = EnergyVAD()
        for _ in 0..<20 {
            #expect(vad.process(level: -10) == nil)
            #expect(vad.process(level: -80) == nil)
        }
    }

    @Test func vadStartLevelRisesWithSteadyNoise() {
        var vad = EnergyVAD()
        for _ in 0..<2_000 { _ = vad.process(level: -42) }  // a fan: just under the fixed start level
        #expect(vad.noiseFloorDBFS > -45)
        #expect(vad.startLevel > -40)
        for _ in 0..<10 { #expect(vad.process(level: -39) == nil) }  // barely above the floor: still noise
    }

    @Test func preRollKeepsTheNewestSamplesOldestFirst() {
        var ring = PreRollBuffer(capacity: 4)
        #expect(ring.contents().isEmpty)
        ring.append([1, 2])
        #expect(ring.contents() == [1, 2])
        ring.append([3, 4, 5, 6])
        #expect(ring.contents() == [3, 4, 5, 6])
        ring.append([7])
        #expect(ring.contents() == [4, 5, 6, 7] && ring.count == 4)
        ring.clear()
        #expect(ring.contents().isEmpty)
        var none = PreRollBuffer(capacity: 0)
        none.append([1])
        #expect(none.contents().isEmpty)
    }

    @Test func snippetIsPreRollPlusSpeechAndEndsAtSilence() {
        var collector = WakeSnippetCollector()
        #expect(collector.feed(Self.tone(10, frames: 50)).isEmpty)  // 1 s of near silence
        #expect(collector.feed(Self.tone(8_000, frames: 40)).isEmpty)  // 0.8 s of speech
        let out = collector.feed(Self.tone(10, frames: 20))  // the hang-over ends it
        #expect(out.count == 1)
        let snippet = out.first ?? []
        // 0.5 s pre-roll (25 frames, the last 2 of them the speech the VAD needed to decide) + the other 38 speech
        // frames + 15 hang frames: no speech is lost.
        #expect(snippet.count == Self.frame * (25 + 38 + 15))
        #expect(snippet.prefix(Self.frame * 23).allSatisfy { abs(Int($0)) <= 10 })
        #expect(snippet.dropFirst(Self.frame * 23).prefix(Self.frame * 40).allSatisfy { abs(Int($0)) == 8_000 })
        #expect(!collector.isCollecting)
    }

    @Test func snippetIsCutAtTwoSecondsThenWaitsForSilence() {
        var collector = WakeSnippetCollector()
        _ = collector.feed(Self.tone(10, frames: 30))
        let out = collector.feed(Self.tone(8_000, frames: 300))  // 6 s monologue
        #expect(out.count == 1)
        let maxSamples = Self.frame * 25 + 16_000 * 2 + Self.frame
        #expect((out.first?.count ?? 0) <= maxSamples)
        // Still talking: no second snippet until silence, then a new utterance makes one.
        #expect(collector.feed(Self.tone(8_000, frames: 50)).isEmpty)
        #expect(collector.feed(Self.tone(10, frames: 20)).isEmpty)
        _ = collector.feed(Self.tone(8_000, frames: 30))
        #expect(collector.feed(Self.tone(10, frames: 20)).count == 1)
    }

    @Test func blipsAreDropped() {
        var collector = WakeSnippetCollector()
        _ = collector.feed(Self.tone(10, frames: 30))
        _ = collector.feed(Self.tone(8_000, frames: 4))  // 80 ms tap
        #expect(collector.feed(Self.tone(10, frames: 30)).isEmpty)
    }

    @Test func oddSizedInputIsFramedCorrectly() {
        var collector = WakeSnippetCollector()
        var made = 0
        let samples = Self.tone(10, frames: 30) + Self.tone(8_000, frames: 40) + Self.tone(10, frames: 30)
        var i = 0
        while i < samples.count {
            let n = min(77, samples.count - i)
            made += collector.feed(Array(samples[i..<i + n])).count
            i += n
        }
        #expect(made == 1)
        collector.reset()
        #expect(!collector.isCollecting)
    }

    @Test func pcmRoundTrip() {
        let samples: [Int16] = [0, 1, -1, .max, .min, 12_345]
        let data = PCM16.data(samples)
        #expect(data.count == 12 && data[2] == 1 && data[3] == 0)
        #expect(PCM16.samples(data) == samples)
    }

    @Test func rateLimiterSlidesOverAMinute() {
        var limiter = SnippetRateLimiter(maxPerMinute: 3)
        let first = [0.0, 1, 2].map { limiter.allow(at: $0) }
        #expect(first == [true, true, true])
        let full = limiter.allow(at: 30)
        #expect(!full && limiter.recentCount(at: 30) == 3)
        let later = limiter.allow(at: 60.5)
        #expect(later)
        var off = SnippetRateLimiter(maxPerMinute: 0)
        let none = off.allow(at: 0)
        #expect(!none)
        var normal = SnippetRateLimiter()
        var allowed = 0
        for i in 0..<25 where normal.allow(at: Double(i)) { allowed += 1 }
        #expect(allowed == 20)
    }
}

@Suite("Always Listening: policy and states")
struct ListeningMachineTests {
    func listening(_ m: inout ListeningMachine) {
        _ = m.handle(.configure(enabled: true, consented: true), now: 0)
        _ = m.handle(.startTapped, now: 0)
        _ = m.handle(.captureStarted, now: 0)
    }

    @Test func offUntilSwitchedOnAndConsented() {
        var m = ListeningMachine()
        #expect(m.state == .off)
        #expect(m.handle(.startTapped, now: 0).isEmpty && m.state == .off)
        _ = m.handle(.configure(enabled: true, consented: false), now: 0)
        #expect(m.state == .needsConsent)
        #expect(m.handle(.startTapped, now: 0).isEmpty)
        _ = m.handle(.configure(enabled: true, consented: true), now: 0)
        #expect(m.state == .armed)  // waits for the tap: watchOS starts recording only from the foreground
    }

    @Test func startTapOpensTheMic() {
        var m = ListeningMachine()
        _ = m.handle(.configure(enabled: true, consented: true), now: 0)
        #expect(m.handle(.startTapped, now: 0) == [.startCapture])
        #expect(m.state == .armed && !m.state.isCapturing)
        _ = m.handle(.captureStarted, now: 0)
        #expect(m.state == .listening && m.state.isCapturing)
        #expect(m.state.statusText(phrase: "Hey Amika") == "Listening for \"Hey Amika\"")
    }

    @Test func snippetIsCheckedAndAMatchStartsATurn() {
        var m = ListeningMachine()
        listening(&m)
        #expect(m.handle(.snippetReady(verifierReachable: true), now: 10) == [.sendSnippet])
        #expect(m.state == .verifying(since: 10))
        #expect(m.handle(.verified(matched: false), now: 10.5).isEmpty && m.state == .listening)
        _ = m.handle(.snippetReady(verifierReachable: true), now: 11)
        #expect(m.handle(.verified(matched: true), now: 11.5) == [.stopCapture, .startTurn(quiet: false)])
        #expect(m.state == .triggered(at: 11.5) && !m.captureOpen)
        #expect(m.counters.wakes == 1 && m.counters.snippetsSent == 2 && m.counters.snippetsChecked == 2)
    }

    @Test func quietHoursKeepListeningButTheTurnIsQuiet() {
        var m = ListeningMachine()
        m.quietHours = true
        listening(&m)
        _ = m.handle(.snippetReady(verifierReachable: true), now: 1)
        #expect(m.handle(.verified(matched: true), now: 1).last == .startTurn(quiet: true))
    }

    @Test func unreachableIPhoneSkipsSnippetsAndSaysSo() {
        var m = ListeningMachine()
        listening(&m)
        #expect(m.handle(.snippetReady(verifierReachable: false), now: 1).isEmpty)
        #expect(m.state == .listening && m.counters.skippedUnreachable == 1 && m.lastSkip == .unreachable)
        #expect(m.state.statusText(phrase: "Hey Amika", verifierReachable: false) == "Can't check \"Hey Amika\" - iPhone not connected")
    }

    @Test func rateLimitedToTwentyAMinute() {
        var m = ListeningMachine()
        listening(&m)
        var sent = 0
        for i in 0..<30 {
            if m.handle(.snippetReady(verifierReachable: true), now: Double(i)) == [.sendSnippet] { sent += 1 }
            _ = m.handle(.verified(matched: false), now: Double(i))
        }
        #expect(sent == 20 && m.counters.skippedRateLimited == 10 && m.lastSkip == .rateLimited)
    }

    @Test func oneSnippetInFlightAndATimeout() {
        var m = ListeningMachine()
        listening(&m)
        _ = m.handle(.snippetReady(verifierReachable: true), now: 0)
        #expect(m.handle(.snippetReady(verifierReachable: true), now: 1).isEmpty && m.lastSkip == .busy)
        _ = m.handle(.tick, now: 3)
        #expect(m.state == .verifying(since: 0))
        _ = m.handle(.tick, now: 4)
        #expect(m.state == .listening)
        #expect(m.handle(.verified(matched: true), now: 4.1).isEmpty && m.state == .listening)  // too late: ignored
    }

    @Test func afterTheTurnTheMicReopensWithACooldown() {
        var m = ListeningMachine()
        listening(&m)
        _ = m.handle(.snippetReady(verifierReachable: true), now: 0)
        _ = m.handle(.verified(matched: true), now: 0)
        #expect(m.handle(.turnFinished, now: 10) == [.startCapture])
        _ = m.handle(.captureStarted, now: 10)
        #expect(m.state == .listening)
        // Cooldown: her voice tail or a repeat right after the turn does not wake again.
        #expect(m.handle(.snippetReady(verifierReachable: true), now: 11).isEmpty)
        #expect(m.handle(.snippetReady(verifierReachable: true), now: 12.1) == [.sendSnippet])
    }

    @Test func restartFromBackgroundCanFailAndThenAsksForATap() {
        var m = ListeningMachine()
        listening(&m)
        _ = m.handle(.snippetReady(verifierReachable: true), now: 0)
        _ = m.handle(.verified(matched: true), now: 0)
        _ = m.handle(.turnFinished, now: 5)
        #expect(m.handle(.captureFailed(micDenied: false), now: 5) == [.notifyResume(.captureFailed)])
        #expect(m.state == .paused(.captureFailed) && m.state.statusText(phrase: "x") == "Paused - tap to resume")
        #expect(m.handle(.startTapped, now: 6) == [.startCapture])
    }

    @Test func doubleTriggerIsIgnoredWithinCooldown() {
        var m = ListeningMachine()
        listening(&m)
        _ = m.handle(.snippetReady(verifierReachable: true), now: 0)
        _ = m.handle(.verified(matched: true), now: 0)
        #expect(m.handle(.remoteWake, now: 1).isEmpty)  // the iPhone heard the same "Hey Amika"
        #expect(m.counters.wakes == 1)
    }

    @Test func aTalkTurnByHandTakesTheMicThenListeningResumes() {
        var m = ListeningMachine()
        listening(&m)
        #expect(m.handle(.talkStartedElsewhere, now: 1) == [.stopCapture] && m.state == .triggered(at: 1))
        #expect(m.counters.wakes == 0)
        #expect(m.handle(.turnFinished, now: 8) == [.startCapture])
        var idle = ListeningMachine()
        #expect(idle.handle(.talkStartedElsewhere, now: 1).isEmpty && idle.state == .off)
    }

    @Test func remoteWakeFromTheIPhoneStartsATurn() {
        var m = ListeningMachine()
        listening(&m)
        #expect(m.handle(.remoteWake, now: 5) == [.stopCapture, .startTurn(quiet: false)])
        var off = ListeningMachine()
        #expect(off.handle(.remoteWake, now: 5).isEmpty)
    }

    @Test func interruptionPausesAndAsksForATapNeverPretends() {
        var m = ListeningMachine()
        listening(&m)
        #expect(m.handle(.interruptionBegan, now: 1) == [.stopCapture, .notifyResume(.interrupted)])
        #expect(m.state == .paused(.interrupted) && !m.state.isCapturing)
        #expect(m.state.statusText(phrase: "Hey Amika") == "Paused - tap to resume")
        #expect(m.handle(.interruptionBegan, now: 2).isEmpty)  // not listening: nothing to stop
        #expect(m.handle(.startTapped, now: 3) == [.startCapture])
    }

    @Test func batteryFloorAndLowPowerMode() {
        var m = ListeningMachine(policy: AlwaysListeningPolicy(batteryFloor: 20))
        listening(&m)
        #expect(m.handle(.conditions(batteryPercent: 50, lowPowerMode: false), now: 0).isEmpty && m.state == .listening)
        #expect(m.handle(.conditions(batteryPercent: 19, lowPowerMode: false), now: 1) == [.stopCapture, .notifyResume(.lowBattery)])
        #expect(m.state == .paused(.lowBattery))
        #expect(m.handle(.startTapped, now: 2).isEmpty && m.state == .paused(.lowBattery))  // tap can't override the floor
        _ = m.handle(.conditions(batteryPercent: 19, lowPowerMode: true), now: 3)
        #expect(m.state == .paused(.lowPowerMode))
        _ = m.handle(.conditions(batteryPercent: 80, lowPowerMode: false), now: 4)
        #expect(m.state == .armed)  // fine again, but the mic still needs a tap
    }

    @Test func floorZeroNeverPausesAndUnknownBatteryNeverPauses() {
        let never = AlwaysListeningPolicy(batteryFloor: 0)
        #expect(never.blockReason(batteryPercent: 1, lowPowerMode: false) == nil)
        #expect(never.blockReason(batteryPercent: 1, lowPowerMode: true) == .lowPowerMode)
        let normal = AlwaysListeningPolicy()
        #expect(normal.blockReason(batteryPercent: nil, lowPowerMode: false) == nil)
        #expect(normal.blockReason(batteryPercent: -1, lowPowerMode: false) == nil)
        #expect(normal.blockReason(batteryPercent: 20, lowPowerMode: false) == nil)
        #expect(AlwaysListeningPolicy(batteryFloor: 250).batteryFloor == 100)
        var s = AmikaSettings()
        s.listeningBatteryFloor = 35
        #expect(AlwaysListeningPolicy(settings: s).batteryFloor == 35)
    }

    @Test func turningOffStopsTheMic() {
        var m = ListeningMachine()
        listening(&m)
        #expect(m.handle(.configure(enabled: false, consented: true), now: 1) == [.stopCapture])
        #expect(m.state == .off)
        var n = ListeningMachine()
        listening(&n)
        #expect(n.handle(.stopTapped, now: 1) == [.stopCapture] && n.state == .armed)
    }

    @Test func captureStartedAfterStopClosesIt() {
        var m = ListeningMachine()
        _ = m.handle(.configure(enabled: true, consented: true), now: 0)
        _ = m.handle(.startTapped, now: 0)
        _ = m.handle(.stopTapped, now: 0)
        #expect(m.handle(.captureStarted, now: 0) == [.stopCapture])
        #expect(m.handle(.captureFailed(micDenied: true), now: 0).isEmpty && m.state == .paused(.micDenied))
    }

    @Test func everyStateHasAStatusLine() {
        let states: [ListeningState] = [.off, .needsConsent, .armed, .listening, .verifying(since: 0), .triggered(at: 0)]
            + ListeningPauseReason.allCases.map { .paused($0) }
        for state in states {
            #expect(!state.statusText(phrase: "Hey Amika").isEmpty && !state.key.isEmpty)
        }
        #expect(ListeningState.listening.isCapturing && ListeningState.verifying(since: 0).isCapturing)
        #expect(!ListeningState.armed.isCapturing && !ListeningState.paused(.interrupted).isCapturing)
    }

    @Test func falseWakesAndCountersAdd() {
        var m = ListeningMachine()
        m.reportFalseWake()
        #expect(m.counters.falseWakesReported == 1)
        var a = ListeningCounters()
        a.wakes = 2
        var b = ListeningCounters()
        b.wakes = 3
        b.snippetsSent = 1
        #expect((a + b).wakes == 5 && (a + b).snippetsSent == 1)
    }
}

@Suite("Always Listening: messages and settings")
struct ListeningMessageTests {
    @Test func snippetSplitsUnderTheSendMessageLimitAndRoundTrips() {
        let pcm = Data(repeating: 7, count: 80_000)  // 2.5 s at 16 kHz
        let chunks = WakeSnippetChunk.split(id: "s1", pcm: pcm, timestamp: 5)
        #expect(chunks.count == 9 && chunks.last?.isFinal == true && chunks.first?.isFinal == false)
        for chunk in chunks {
            let message = WCMessage.listening(.wakeSnippet(chunk))
            #expect(message.fitsInSendMessage())
            #expect(WCMessage(dictionary: message.dictionary()) == message)
            #expect(message.dictionary()["type"] as? String == "wake_snippet")
        }
        var assembler = WakeSnippetAssembler()
        var whole: Data?
        for chunk in chunks.reversed() { whole = assembler.add(chunk, now: 5) ?? whole }
        #expect(whole == pcm && assembler.pendingCount == 0)
    }

    @Test func assemblerDropsIncompleteAndOldSnippets() {
        var assembler = WakeSnippetAssembler()
        let a = WakeSnippetChunk.split(id: "a", pcm: Data(repeating: 1, count: 20_000), timestamp: 0)
        #expect(assembler.add(a[0], now: 0) == nil && assembler.pendingCount == 1)
        assembler.expire(now: 3.5)
        #expect(assembler.pendingCount == 0)
        for id in ["b", "c", "d", "e"] {
            _ = assembler.add(WakeSnippetChunk(id: id, audioData: Data([1]), chunkIndex: 0, totalChunks: 2, timestamp: 0), now: 4)
        }
        #expect(assembler.pendingCount == 3)
    }

    @Test func resultAndStatusRoundTripWithoutWords() {
        let result = WCMessage.listening(.wakeResult(WakeResult(id: "s1", matched: true, timestamp: 9)))
        #expect(WCMessage(dictionary: result.dictionary()) == result)
        #expect(result.dictionary()["transcript"] == nil)
        var c = ListeningCounters()
        c.snippetsSent = 4
        c.wakes = 1
        c.falseWakesReported = 1
        let status = ListeningStatus(id: "x", device: "watch", state: .paused(.lowBattery), counters: c, timestamp: 1)
        #expect(status.state == "paused" && status.reason == "low_battery")
        #expect(status.line == "Watch: Paused - battery low")
        let message = WCMessage.listening(.listeningStatus(status))
        #expect(WCMessage(dictionary: message.dictionary()) == message)
        #expect(ListeningStatus(id: "", device: "phone", state: "listening", counters: c, timestamp: 0).line
            == "iPhone: listening for the wake phrase")
    }

    @Test func malformedListeningMessagesAreRejected() {
        #expect(WCMessage(dictionary: ["type": "wake_snippet", "id": "a", "chunk_index": 0]) == nil)
        #expect(WCMessage(dictionary: ["type": "wake_snippet", "id": "a", "audio_data": Data(), "chunk_index": 3,
                                       "total_chunks": 2]) == nil)
        #expect(WCMessage(dictionary: ["type": "wake_result", "id": "a"]) == nil)
        #expect(WCMessage(dictionary: ["type": "listening_status"]) != nil)
    }

    @Test func settingsSyncAndDefaults() {
        let defaults = AmikaSettings()
        #expect(!defaults.alwaysListening && defaults.wakePhrase == "Hey Amika")
        #expect(defaults.listeningBatteryFloor == 20 && defaults.listeningDevice == .watch)
        var s = AmikaSettings()
        s.alwaysListening = true
        s.wakePhrase = "Hello Luna"
        s.listeningBatteryFloor = 0
        s.listeningDevice = .both
        let d = s.wcDictionary()
        #expect(d["always_listening"] as? Bool == true && d["listening_device"] as? String == "both")
        #expect(AmikaSettings(wc: d) == s)
        let bad = AmikaSettings(wc: ["wake_phrase": "", "listening_battery_floor": 400, "listening_device": "toaster"])
        #expect(bad.wakePhrase == "Hey Amika" && bad.listeningBatteryFloor == 100 && bad.listeningDevice == .watch)
    }

    @Test func oldSavedSettingsStillDecode() throws {
        var s = AmikaSettings()
        s.haptics = false
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as? [String: Any])
        for key in ["alwaysListening", "wakePhrase", "listeningBatteryFloor", "listeningDevice"] {
            #expect(json[key] != nil)
            json[key] = nil
        }
        let old = try JSONDecoder().decode(AmikaSettings.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(!old.haptics && !old.alwaysListening && old.wakePhrase == "Hey Amika")
        var on = AmikaSettings()
        on.alwaysListening = true
        on.listeningDevice = .phone
        #expect(try JSONDecoder().decode(AmikaSettings.self, from: JSONEncoder().encode(on)) == on)
    }
}

@Suite("Always Listening: the request after a wake")
struct UtteranceRecorderTests {
    func tone(_ amplitude: Int16, seconds: Double, rate: Int = 24_000) -> [Int16] {
        (0..<Int(seconds * Double(rate))).map { $0 % 2 == 0 ? amplitude : -amplitude }
    }

    @Test func endsAfterSpeechThenSilence() {
        var r = UtteranceRecorder()
        #expect(r.feed(tone(10, seconds: 0.5)) == .recording)
        #expect(r.feed(tone(8_000, seconds: 1)) == .recording)
        guard case .done(let samples) = r.feed(tone(10, seconds: 2)) else {
            Issue.record("should end after 1.5 s of silence")
            return
        }
        #expect(abs(Double(samples.count) / 24_000 - 3.0) < 0.05)  // 0.5 + 1 + 1.5 s hang-over
    }

    @Test func nobodySpeaks() {
        var r = UtteranceRecorder()
        #expect(r.feed(tone(10, seconds: 7.9)) == .recording)  // 8 s for someone who says nothing (ship-fix, live hearing: was 5)
        #expect(r.feed(tone(10, seconds: 0.2)) == .nothingHeard)
        #expect(r.feed(tone(8_000, seconds: 1)) == .recording)  // finished: ignores more input
    }

    @Test func capsAtTenSeconds() {
        var r = UtteranceRecorder()
        guard case .done(let samples) = r.feed(tone(8_000, seconds: 12)) else {
            Issue.record("should stop at the cap")
            return
        }
        #expect(samples.count == 24_000 * 10)
    }
}

/// Fixes from docs/reviews/v15-listening.md (B = blocking, N = non-blocking). Each failed before its fix.
@Suite("Always Listening: review fixes")
struct ListeningReviewFixTests {
    static func listening(_ m: inout ListeningMachine) {
        _ = m.handle(.configure(enabled: true, consented: true), now: 0)
        _ = m.handle(.startTapped, now: 0)
        _ = m.handle(.captureStarted, now: 0)
    }

    /// N11: a snippet that is checked and does not match sends no status to the other device; a wake, a pause and a
    /// change of pause reason still do.
    @Test func aCheckedSnippetSendsNoStatus() {
        var m = ListeningMachine()
        Self.listening(&m)
        var keys: [String] = []
        func note() {
            let key = m.state.statusKey + "\(m.counters.wakes)"
            if keys.last != key { keys.append(key) }
        }
        note()
        for t in stride(from: 10.0, through: 50, by: 10) {
            _ = m.handle(.snippetReady(verifierReachable: true), now: t)
            note()  // verifying: one tick or several, the same key
            note()
            _ = m.handle(.verified(matched: false), now: t + 1)
            note()
        }
        #expect(keys == ["listening0"])
        _ = m.handle(.snippetReady(verifierReachable: true), now: 60)
        _ = m.handle(.verified(matched: true), now: 61)
        note()
        #expect(keys.count == 2 && keys[1].hasPrefix("triggered"))
        #expect(ListeningState.paused(.lowBattery).statusKey != ListeningState.paused(.interrupted).statusKey)
        #expect(ListeningState.verifying(since: 3).statusKey == ListeningState.listening.statusKey)
    }

    /// B2: Listen on = iPhone. The Watch's mic stays off, but a wake the iPhone heard starts the turn on the Watch.
    @Test func phoneOnlyListeningStillStartsTheTurnOnTheWatch() {
        var m = ListeningMachine()
        m.answersRemoteWakes = true  // Always Listening is on, whichever device listens
        _ = m.handle(.configure(enabled: false, consented: true), now: 0)
        #expect(m.state == .off)
        #expect(m.handle(.remoteWake, now: 5) == [.startTurn(quiet: false)])
        #expect(m.state == .triggered(at: 5))
        // The app configures every tick: the turn still runs to its end, and the Watch's mic never opens.
        #expect(m.handle(.configure(enabled: false, consented: true), now: 6).isEmpty && m.state == .triggered(at: 5))
        #expect(m.handle(.turnFinished, now: 9).isEmpty && m.state == .off)
        var switchedOff = ListeningMachine()
        _ = switchedOff.handle(.configure(enabled: false, consented: true), now: 0)
        #expect(switchedOff.handle(.remoteWake, now: 5).isEmpty)  // Always Listening off: nothing
    }

    /// N4: a remote wake never opens the Watch's mic without the user's tap.
    @Test func aRemoteWakeNeverOpensTheMicWithoutATap() {
        var armed = ListeningMachine()
        _ = armed.handle(.configure(enabled: true, consented: true), now: 0)
        #expect(armed.handle(.remoteWake, now: 5) == [.startTurn(quiet: false)])
        #expect(armed.handle(.turnFinished, now: 9).isEmpty && armed.state == .armed)
        var paused = ListeningMachine()
        Self.listening(&paused)
        _ = paused.handle(.interruptionBegan, now: 1)
        #expect(paused.handle(.remoteWake, now: 5) == [.startTurn(quiet: false)])
        #expect(paused.handle(.turnFinished, now: 9).isEmpty && paused.state == .paused(.interrupted))
        var open = ListeningMachine()
        Self.listening(&open)
        _ = open.handle(.remoteWake, now: 5)
        #expect(open.handle(.turnFinished, now: 9) == [.startCapture])  // it was listening: it listens again
    }

    /// Switching Always Listening off during a turn: the turn ends, the mic stays closed.
    @Test func switchedOffDuringATurnStaysOff() {
        var m = ListeningMachine()
        Self.listening(&m)
        _ = m.handle(.remoteWake, now: 5)
        _ = m.handle(.configure(enabled: false, consented: true), now: 6)
        #expect(m.handle(.turnFinished, now: 9).isEmpty && m.state == .off)
    }

    /// N7: the iPhone cannot check (speech permission revoked, no on-device model): pause and say so.
    @Test func verifierUnavailablePausesAndSaysSo() {
        var m = ListeningMachine()
        Self.listening(&m)
        _ = m.handle(.snippetReady(verifierReachable: true), now: 1)
        #expect(m.handle(.verifierUnavailable, now: 1.5) == [.stopCapture, .notifyResume(.speechDenied)])
        #expect(m.state == .paused(.speechDenied) && m.counters.pauses == 1)
        #expect(WakeResult.verifierUnavailableErrors.contains("speech_not_authorized"))
        #expect(WakeResult.verifierUnavailableErrors.contains("on_device_unavailable"))
    }

    /// B3: a quiet-hours wake turn is text + haptic only, whatever audio the Bridge sends.
    @Test func quietWakeTurnDropsReplyAudio() {
        let audio = [Data([1, 2]), Data([3, 4])]
        let quiet = ReplyVoice(voiceSetting: true, quietWakeTurn: true)
        #expect(quiet.playable(audio).isEmpty && !quiet.speaks && quiet.endsWithText)
        let normal = ReplyVoice(voiceSetting: true)
        #expect(normal.playable(audio) == audio && normal.speaks && !normal.endsWithText)
        let voiceOff = ReplyVoice(voiceSetting: false)
        #expect(voiceOff.playable(audio).isEmpty && voiceOff.endsWithText)
    }

    /// N1: a sudden steady noise above the start level does not hold the VAD in "speech" forever.
    @Test func vadRelearnsASuddenSteadyNoise() {
        var collector = WakeSnippetCollector()
        _ = collector.feed(WakeAudioTests.tone(10, frames: 50))  // a quiet room
        _ = collector.feed(WakeAudioTests.tone(580, frames: 1_500))  // then 30 s of a -35 dBFS fan
        #expect(!collector.vad.isSpeech)
        var made = 0
        for _ in 0..<5 {  // "Hey Amika" over the fan, with pauses
            made += collector.feed(WakeAudioTests.tone(5_800, frames: 40)).count
            made += collector.feed(WakeAudioTests.tone(580, frames: 40)).count
        }
        #expect(made == 5)
    }

    /// N2: a snippet is at most the pre-roll + 2 s, even for speech with short pauses inside the hang-over.
    @Test func snippetLengthIsCappedEvenWithPauses() {
        var collector = WakeSnippetCollector()
        _ = collector.feed(WakeAudioTests.tone(10, frames: 30))
        var out: [[Int16]] = []
        for _ in 0..<35 {  // 60 ms on, 240 ms off, for 10.5 s
            out += collector.feed(WakeAudioTests.tone(8_000, frames: 3))
            out += collector.feed(WakeAudioTests.tone(10, frames: 12))
        }
        #expect(!out.isEmpty)
        let maxSamples = WakeAudioTests.frame * 25 + 16_000 * 2 + WakeAudioTests.frame
        #expect(out.allSatisfy { $0.count <= maxSamples })
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// End of turn by meaning (docs/briefs/voice-turns.md item 1): asks at a 0.2 s pause, a yes ends the turn, a no waits
/// for the 2 s cap; never while her voice plays; stale answers do nothing. Audio time only: no clock is read.
@Suite("End of turn by meaning (TurnEnd, PhoneSpeechEnd judged)")
struct TurnEndTests {
    /// Feeds 0.05 s slices: `voiced` for each, starting after `from`. Returns every action with its time.
    static func run(_ end: inout TurnEnd, _ voiced: [Bool], from: Double = 0, playing: Bool = false)
        -> [(Double, TurnEnd.Action)] {
        var out: [(Double, TurnEnd.Action)] = []
        for (i, v) in voiced.enumerated() {
            let t = from + Double(i + 1) * 0.05
            for a in end.feed(voiced: v, at: t, herVoicePlaying: playing) { out.append((t, a)) }
        }
        return out
    }

    static let speech = [Bool](repeating: true, count: 10)  // 0.5 s
    static func quiet(_ seconds: Double) -> [Bool] { [Bool](repeating: false, count: Int((seconds / 0.05).rounded())) }

    @Test func asksOnceAtTheFirstTwoTenthsOfAPause() {
        var end = TurnEnd(judged: true)
        let got = Self.run(&end, Self.speech + Self.quiet(1.0))
        #expect(got.count == 1)
        #expect(abs(got[0].0 - 0.7) < 1e-9)
        #expect(got[0].1 == .ask(pause: 1, upTo: got[0].0))
        #expect(end.pending == 1)
    }

    @Test func aYesEndsTheTurnByMeaningAndNothingFollows() {
        var end = TurnEnd(judged: true)
        _ = Self.run(&end, Self.speech + Self.quiet(0.2))
        #expect(end.verdict(pause: 1, probability: 0.99) == [.ended(byMeaning: true)])
        #expect(end.ended)
        #expect(Self.run(&end, Self.quiet(3), from: 0.7).isEmpty)
        #expect(end.verdict(pause: 1, probability: 0.99).isEmpty)
    }

    @Test func aNoWaitsForTheTwoSecondCap() {
        var end = TurnEnd(judged: true)
        _ = Self.run(&end, Self.speech + Self.quiet(0.2))
        #expect(end.verdict(pause: 1, probability: 0.5).isEmpty)
        #expect(!end.ended)
        let rest = Self.run(&end, Self.quiet(1.8), from: 0.7)
        #expect(rest.count == 1)
        #expect(rest[0].1 == .ended(byMeaning: false))
        #expect(abs(rest[0].0 - (0.5 + TurnEnd.silenceCap)) < 1e-9)
    }

    @Test func theThresholdIsStrict() {
        var end = TurnEnd(judged: true, doneAbove: 0.9)
        _ = Self.run(&end, Self.speech + Self.quiet(0.2))
        #expect(end.verdict(pause: 1, probability: 0.9).isEmpty)  // P(done) must be above it
        var other = TurnEnd(judged: true, doneAbove: 0.9)
        _ = Self.run(&other, Self.speech + Self.quiet(0.2))
        #expect(other.verdict(pause: 1, probability: 0.9001) == [.ended(byMeaning: true)])
    }

    @Test func voiceAfterTheAskMakesItsAnswerStaleAndTheNextPauseIsAskedAgain() {
        var end = TurnEnd(judged: true)
        _ = Self.run(&end, Self.speech + Self.quiet(0.3))
        let more = Self.run(&end, Self.speech + Self.quiet(0.2), from: 0.8)  // they went on, then paused again
        #expect(end.verdict(pause: 1, probability: 1).isEmpty)  // about a pause that was not the end
        #expect(!end.ended)
        #expect(more.map(\.1) == [.ask(pause: 2, upTo: more[0].0)])
        #expect(end.verdict(pause: 2, probability: 1) == [.ended(byMeaning: true)])
    }

    @Test func aLateAnswerToAnOlderPauseDoesNothing() {
        var end = TurnEnd(judged: true)
        _ = Self.run(&end, Self.speech + Self.quiet(0.2))
        _ = Self.run(&end, Self.speech + Self.quiet(0.2), from: 0.7)
        #expect(end.verdict(pause: 1, probability: 1).isEmpty)
        #expect(end.pending == 2)
    }

    @Test func noAnswerWaitsForTheCap() {
        var end = TurnEnd(judged: true)
        _ = Self.run(&end, Self.speech + Self.quiet(0.2))
        end.noVerdict(pause: 1)
        #expect(end.pending == nil)
        #expect(end.verdict(pause: 1, probability: 1).isEmpty)
        let rest = Self.run(&end, Self.quiet(1.8), from: 0.7)
        #expect(rest.map(\.1) == [.ended(byMeaning: false)])
    }

    @Test func neverAsksWhileHerVoicePlays() {
        var end = TurnEnd(judged: true)
        let got = Self.run(&end, Self.speech + Self.quiet(2.0), playing: true)
        #expect(got.map(\.1) == [.ended(byMeaning: false)])  // the cap still ends it
        #expect(end.asks == 0)
    }

    @Test func nothingBeforeTheFirstVoice() {
        var end = TurnEnd(judged: true)
        #expect(Self.run(&end, Self.quiet(5)).isEmpty)
        #expect(!end.ended)
    }

    @Test func unjudgedItEndsAfterOneAndAHalfSecondsAsBefore() {
        var end = TurnEnd(judged: false)
        #expect(end.cap == VoiceActivity.silenceToEnd)
        let got = Self.run(&end, Self.speech + Self.quiet(2))
        #expect(got.count == 1)
        #expect(got[0].1 == .ended(byMeaning: false))
        #expect(abs(got[0].0 - 2.0) < 1e-9)
    }

    // MARK: - PhoneSpeechEnd, judged

    static func pcm(seconds: Double, peak: Int16) -> Data {
        var samples = [Int16](repeating: 0, count: Int(16_000 * seconds))
        for i in stride(from: 0, to: samples.count, by: 2) { samples[i] = peak }
        return samples.withUnsafeBytes { Data($0) }
    }

    @Test func theIPhoneAsksWithTheTurnSoFarAndAnnouncesOnAYes() {
        var end = PhoneSpeechEnd(judged: true)
        let speech = Self.pcm(seconds: 0.2, peak: 8_000)
        let quiet = Self.pcm(seconds: 0.2, peak: 50)
        var steps: [PhoneSpeechEnd.Step] = []
        for (i, chunk) in [speech, speech, quiet].enumerated() { steps += end.steps(index: i, data: chunk, sampleRate: 16_000) }
        guard case .ask(let pause, let heard, let rate)? = steps.first else {
            Issue.record("no ask: \(steps)")
            return
        }
        #expect(steps.count == 1 && rate == 16_000)
        #expect(heard == speech + speech + quiet)  // the whole turn so far: 0.6 s
        #expect(end.verdict(pause: pause, probability: 0.1).isEmpty)
        var other = PhoneSpeechEnd(judged: true)
        for (i, chunk) in [speech, speech, quiet].enumerated() { _ = other.steps(index: i, data: chunk, sampleRate: 16_000) }
        #expect(other.verdict(pause: pause, probability: 0.999) == [.announce(byMeaning: true)])
        #expect(other.announced)
        #expect(other.steps(index: 3, data: quiet, sampleRate: 16_000).isEmpty)
    }

    @Test func theIPhoneKeepsOnlyTheLastEightSecondsForTheJudge() {
        var end = PhoneSpeechEnd(judged: true)
        let speech = Self.pcm(seconds: 0.2, peak: 8_000)
        let quiet = Self.pcm(seconds: 0.2, peak: 50)
        var asked: Data?
        let chunks = [Data](repeating: speech, count: 50) + [quiet]  // 10 s of voice, then a pause
        for (i, chunk) in chunks.enumerated() {
            for case .ask(_, let heard, _) in end.steps(index: i, data: chunk, sampleRate: 16_000) { asked = heard }
        }
        #expect(asked?.count == 16_000 * 8 * 2)
        #expect(asked?.suffix(quiet.count) == quiet)
    }

    @Test func theIPhoneAnnouncesAtTheCapWhenTheJudgeSaysNo() {
        var end = PhoneSpeechEnd(judged: true)
        let speech = Self.pcm(seconds: 0.2, peak: 8_000)
        let quiet = Self.pcm(seconds: 0.2, peak: 50)
        var announcedAt: Int?
        for (i, chunk) in ([speech, speech] + [Data](repeating: quiet, count: 12)).enumerated() {
            for step in end.steps(index: i, data: chunk, sampleRate: 16_000) {
                switch step {
                case .ask(let pause, _, _): _ = end.verdict(pause: pause, probability: 0.2)
                case .announce(let byMeaning): #expect(!byMeaning); announcedAt = i
                case .hear: Issue.record("a judged turn never hears words")
                }
            }
        }
        #expect(announcedAt == 11)  // chunks 2-11 are 2.0 s of quiet
    }

    @Test func aYesStartsHerEarsAtOnceUnlessAProvisionalTurnStands() {
        var turn = SpeculativeTurn()
        let speech = Self.pcm(seconds: 0.2, peak: 8_000)
        let quiet = Self.pcm(seconds: 0.2, peak: 50)
        #expect(turn.turnEnded().isEmpty)  // nothing heard yet
        _ = turn.add(index: 0, data: speech, isFinal: false, sampleRate: 16_000)
        _ = turn.add(index: 1, data: quiet, isFinal: false, sampleRate: 16_000)
        #expect(turn.turnEnded() == [.start(attempt: 1, chunks: 2)])
        #expect(turn.turnEnded().isEmpty)  // it stands
        #expect(turn.add(index: 2, data: quiet, isFinal: true, sampleRate: 16_000) == [.confirm(attempt: 1)])
        #expect(turn.turnEnded().isEmpty)  // finished
    }

    /// review-53 MUST 1: the Watch keeps 1.5 s unless the iPhone says, for that turn, that it judges.
    @Test func theWatchsOwnEndWaitsForTheCapOnlyWhenTheiPhoneJudges() {
        var told = VoiceActivity(startedAt: 0)
        told.iPhoneJudges()
        _ = told.feed(peak: 9_000, at: 0.5)
        #expect(!told.feed(peak: 0, at: 2.0).speechEnded)  // 1.5 s: the iPhone decides this turn
        #expect(told.feed(peak: 0, at: 2.5).speechEnded)
        var untold = VoiceActivity(startedAt: 0)
        _ = untold.feed(peak: 9_000, at: 0.5)
        #expect(untold.endAfter == VoiceActivity.silenceToEnd)
        #expect(untold.feed(peak: 0, at: 2.0).speechEnded)  // no word from the iPhone: 1.5 s, as before
        var late = VoiceActivity(startedAt: 0, endAfter: 3)
        late.iPhoneJudges()
        #expect(late.endAfter == 3)  // never shorter
    }

    @Test func turnJudgedGoesBothWays() throws {
        let m = WCMessage.turnJudged(id: "t1", timestamp: 5)
        let back = try #require(WCMessage(dictionary: m.dictionary()))
        #expect(back == m)
        #expect(WCMessage(dictionary: ["type": "turn_judged", "timestamp": 5.0]) == nil)  // no id: dropped
    }

    @Test func theAppsSendAndHonourIt() throws {
        let watch = try WatchRealSourceTests.source("AmikaWatch/Services/AudioManager.swift")
        #expect(watch.contains("activity = VoiceActivity(startedAt: Date().timeIntervalSince1970)\n"))
        #expect(!watch.contains("endAfter: TurnEnd.silenceCap"))
        #expect(watch.contains("activity.iPhoneJudges()"))
        let vm = try WatchRealSourceTests.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(vm.contains("case .turnJudged(let id, _) where id == talkId:"))
        let phone = try WatchRealSourceTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(phone.contains("if judged, speechEnds[chunk.id] == nil {\n                        connectivity.send(.turnJudged(id: chunk.id,"))
    }

    /// review-53 SHOULDs: the judge and its Silero are read off main at launch (none loads lazily on the main actor),
    /// and the app says plainly that pause and resume and the 0.3 s guard are not used on a device.
    @Test func theModelsWarmOffMainAndTheUnusedPartsAreSaid() throws {
        let app = try WatchRealSourceTests.source("AmikaPhone/AmikaPhoneApp.swift")
        #expect(app.contains("PhoneTurnJudge.warmUp()"))
        let judge = try WatchRealSourceTests.source("AmikaPhone/Services/PhoneTurnJudge.swift")
        #expect(judge.contains("Task.detached(priority: .utility)"))
        #expect(judge.contains("speechModel = try? CoreMLSileroVAD()"))
        let phone = try WatchRealSourceTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(!phone.contains("lazy var turnSpeech"))
        #expect(phone.contains("PhoneTurnJudge.shared.speech"))
        let lite = try WatchRealSourceTests.source("AmikaPhone/Services/LiteVoice.swift")
        #expect(lite.contains("BargeIn's pauseHer and resumeHer do nothing here"))
        #expect(lite.contains("BargeIn's 0.3 s guard after her voice is unused in the app"))
    }
}

/// Smart Turn's input on the phone matches amika_brain/smart_turn.py (itself Whisper's extractor to 1e-6) on a made-up
/// signal: two tones, the higher one gated every 0.1 s, 3 s long (so 5 s of zeros in front).
@Suite("Smart Turn features in Swift match the Linux judge's")
struct SmartTurnFeaturesTests {
    @Test func theLogMelMatchesNumPy() {
        var samples = [Int16](repeating: 0, count: 3 * 16_000)
        for n in 0..<samples.count {
            let t = Double(n) / 16_000
            let x = 0.3 * sin(2 * Double.pi * 220 * t) + 0.1 * sin(2 * Double.pi * 3_100 * t) * Double((n / 1_600) % 2)
            samples[n] = Int16(max(-32_768, min(32_767, (x * 32_767).rounded())))
        }
        let pcm = samples.withUnsafeBytes { Data($0) }
        let f = SmartTurnFeatures.logMel(pcm16: pcm)
        #expect(f.count == 80 * 800)
        // smart_turn.features on the same samples (NumPy float64, then float32)
        let want: [(Int, Int, Float)] = [(0, 0, -0.26081133), (5, 500, 1.6123724), (10, 700, 0.58931148),
                                          (40, 650, 0.56106007), (79, 799, -0.17774084), (20, 780, 0.48087534)]
        for (m, t, v) in want { #expect(abs(f[m * 800 + t] - v) < 2e-3, "mel \(m) frame \(t): \(f[m * 800 + t]) vs \(v)") }
        #expect(abs(f.reduce(0, +) - -7_745.005) < 5)
        #expect(abs((f.max() ?? 0) - 1.7391887) < 2e-3)
    }
}

import Foundation
import Testing
@testable import AmikaCore

/// review-53 option (c): the words so far decide 1.5 s or 2.0 s. Made-up lines, in neither pause set.
@Suite("ThoughtEnd: the words heard so far set the quiet that ends a turn")
struct ThoughtEndTests {
    @Test func finishedWordsKeepTodaysEnd() {
        for line in ["Turn the lights off in the hall.", "What's the score?", "I'm off to bed now.",
                     "The bins went out yesterday.", "Could you play some jazz?", "Thanks, that's lovely."] {
            #expect(!ThoughtEnd.isMidThought(line), "\(line)")
            #expect(ThoughtEnd.endAfter(heard: line) == 1.5)
        }
    }

    @Test func wordsMidThoughtWaitForTheCap() {
        for line in ["I was walking and", "So, um", "Could you get me the", "My aunt and", "Hmm.", "Right, so,",
                     "After the match,", "The reason I ask is", "I think that...", "Yesterday afternoon"] {
            #expect(ThoughtEnd.isMidThought(line), "\(line)")
            #expect(ThoughtEnd.endAfter(heard: line) == TurnEnd.silenceCap)
        }
    }

    @Test func nothingHeardIsTodaysEnd() {
        #expect(ThoughtEnd.endAfter(heard: nil) == VoiceActivity.silenceToEnd)
        #expect(ThoughtEnd.endAfter(heard: "  ") == VoiceActivity.silenceToEnd)
    }

    @Test func wordsAreLowerCasedWithApostrophesKept() {
        #expect(ThoughtEnd.words("I’m done, OK?") == ["i'm", "done", "ok"])
        #expect(ThoughtEnd.isVerb("i'm") && ThoughtEnd.isVerb("walking") && !ThoughtEnd.isVerb("morning"))
    }

    /// The Watch's VoiceActivity takes the pause's end at the guess: 2.0 s holds a 1.7 s pause; 1.5 s does not.
    @Test func thePauseEndIsSetAtTheGuess() {
        var held = VoiceActivity(startedAt: 0)
        _ = held.feed(peak: 9_000, at: 0.5)
        #expect(held.feed(peak: 0, at: 1.0).pauseGuessed)
        held.endThisPause(after: ThoughtEnd.endAfter(heard: "So I said that"))
        #expect(!held.feed(peak: 0, at: 2.2).speechEnded)
        #expect(!held.feed(peak: 9_000, at: 2.3).speechEnded)
        var cut = VoiceActivity(startedAt: 0)
        _ = cut.feed(peak: 9_000, at: 0.5)
        _ = cut.feed(peak: 0, at: 1.0)
        cut.endThisPause(after: ThoughtEnd.endAfter(heard: "So I fixed it."))
        #expect(cut.feed(peak: 0, at: 2.0).speechEnded)
    }

    /// TurnEnd (unjudged, hearing words): one hear per pause at 0.5 s; mid-thought words hold it to 2.0 s; voice clears it.
    @Test func turnEndHearsEachPauseOnce() {
        var t = TurnEnd(judged: false, hearsWords: true)
        _ = t.feed(voiced: true, at: 0.5)
        let r1 = t.feed(voiced: false, at: 0.95)
        #expect(r1.isEmpty)
        let r2 = t.feed(voiced: false, at: 1.0)
        #expect(r2 == [.hear(pause: 1, upTo: 1.0)])
        let r3 = t.feed(voiced: false, at: 1.2)
        #expect(r3.isEmpty)
        let r4 = t.words(pause: 1, heard: "I was going to")
        #expect(r4)
        #expect(t.cap == 2.0)
        let r5 = t.feed(voiced: false, at: 2.0)
        #expect(r5.isEmpty)  // 1.5 s: held
        let r6 = t.feed(voiced: true, at: 2.2)
        #expect(r6.isEmpty)  // they went on
        #expect(t.cap == 1.5)
        let r7 = t.feed(voiced: false, at: 2.7)
        #expect(r7 == [.hear(pause: 2, upTo: 2.7)])
        let r8 = t.words(pause: 2, heard: "I was going to call Nell.")
        #expect(!r8)
        let r9 = t.feed(voiced: false, at: 3.7)
        #expect(r9 == [.ended(byMeaning: false)])
        let r10 = t.words(pause: 1, heard: "and")
        #expect(!r10)  // stale
    }

    @Test func aLateOrStaleAnswerHoldsNothing() {
        var t = TurnEnd(judged: false, hearsWords: true)
        _ = t.feed(voiced: true, at: 0.5)
        _ = t.feed(voiced: false, at: 1.0)
        _ = t.feed(voiced: true, at: 1.1)  // voice before the words came
        let r11 = t.words(pause: 1, heard: "so")
        #expect(!r11)
        var late = TurnEnd(judged: false, hearsWords: true)
        _ = late.feed(voiced: true, at: 0.5)
        _ = late.feed(voiced: false, at: 1.0)
        let r12 = late.feed(voiced: false, at: 2.0)
        #expect(r12 == [.ended(byMeaning: false)])
        let r13 = late.words(pause: 1, heard: "so")
        #expect(!r13)  // after the 1.5 s end: today's rule stood
        let judged = TurnEnd(judged: true, hearsWords: true)
        #expect(!judged.hearsWords)  // a judged turn never hears words: Smart Turn decides
    }

    @Test func thePhonesEndAsksForWordsAndHoldsThePause() {
        var end = PhoneSpeechEnd.forTurn(judged: false, hearsSpeech: false, hearsWords: true)
        let voice = Data(repeating: 0x40, count: 3_200 * 2)  // 0.2 s at 16 kHz, peak 0x4040
        let quiet = Data(count: 3_200 * 2)
        var steps = end.steps(index: 0, data: voice)
        for i in 1...3 { steps += end.steps(index: i, data: quiet) }
        // the 0.5 s guess: 0.7 s into the turn, in the fourth chunk; the words are asked about the 0.7 s so far
        guard case .hear(let pause, let pcm, 16_000)? = steps.last else { Issue.record("no hear: \(steps)"); return }
        #expect(steps.count == 1 && pcm.count == 14 * 1_600)
        let held = end.words(pause: pause, heard: "So the plan was")
        #expect(held)
        var later: [PhoneSpeechEnd.Step] = []
        for i in 4...9 { later += end.steps(index: i, data: quiet) }  // to 1.8 s of quiet: held past 1.5 s
        #expect(later.isEmpty)
        let last = end.steps(index: 10, data: quiet)
        #expect(last == [.announce(byMeaning: false)])  // 2.0 s of quiet
        var plain = PhoneSpeechEnd.forTurn(judged: false, hearsSpeech: false)
        var plainSteps: [PhoneSpeechEnd.Step] = []
        for (i, chunk) in [voice, quiet, quiet, quiet].enumerated() { plainSteps += plain.steps(index: i, data: chunk) }
        #expect(plainSteps.isEmpty)  // no hear without hearsWords
    }

    @Test func theWatchHoldsOnlyAPauseUnderWay() {
        var w = VoiceActivity(startedAt: 0)
        _ = w.feed(peak: 9_000, at: 0.5)
        w.holdThisPause(at: 0.7)  // 0.2 s of quiet: no pause yet
        #expect(w.endAfter == 1.5)
        _ = w.feed(peak: 0, at: 1.0)
        w.holdThisPause(at: 1.1)
        #expect(w.endAfter == 2.0)
        let r18 = w.feed(peak: 0, at: 2.1)
        #expect(!r18.speechEnded)
        _ = w.feed(peak: 9_000, at: 2.2)
        #expect(w.endAfter == 1.5)  // voice: the hold is over
        let r19 = w.feed(peak: 0, at: 3.7)
        #expect(r19.speechEnded)
        var judged = VoiceActivity(startedAt: 0)
        judged.iPhoneJudges()
        _ = judged.feed(peak: 9_000, at: 0.5)
        #expect(judged.endAfter == 2.0)
    }

    @Test func pauseHeldGoesBothWaysAndTheAppsUseIt() throws {
        let m = WCMessage.pauseHeld(id: "t2", timestamp: 7)
        #expect(WCMessage(dictionary: m.dictionary()) == m)
        #expect(WCMessage(dictionary: ["type": "pause_held", "timestamp": 7.0]) == nil)
        let vm = try WatchRealSourceTests.source("AmikaWatch/ViewModels/WatchViewModel.swift")
        #expect(vm.contains("case .pauseHeld(let id, _) where id == talkId:"))
        let audio = try WatchRealSourceTests.source("AmikaWatch/Services/AudioManager.swift")
        #expect(audio.contains("activity.holdThisPause(at: Date().timeIntervalSince1970)"))
        let phone = try WatchRealSourceTests.source("AmikaPhone/Models/PhoneModel.swift")
        #expect(phone.contains("hearsWords: !judged)"))
        #expect(phone.contains("if held { self.connectivity.send(.pauseHeld(id: id,"))
    }
}

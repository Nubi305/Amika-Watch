import Foundation
import Testing
@testable import AmikaCore

// docs/briefs/mouth-everywhere.md: one feed for her mouth on every path (VoiceFeed.swift). Made-up audio only (D-009).
@Suite("VoiceFeed")
struct VoiceFeedTests {
    /// Where the made-up clip is loud: syllable k is on from lead + k * (on + off) for `on` seconds.
    static let on = 0.22, off = 0.3, lead = 0.1

    @Test func aMadeUpClipOpensAndClosesTheMouthWithItsLoudParts() {
        var feed = VoiceFeed()
        feed.beginPCM(at: 100)
        let samples = MadeUpSpeech.syllables(5, on: Self.on, off: Self.off, lead: Self.lead)
        // Fed in Bridge-sized chunks, as the players do.
        let bytes = MadeUpSpeech.data(samples)
        var i = 0
        while i < bytes.count {
            feed.append(pcm16: bytes.subdata(in: i..<min(bytes.count, i + 9_600)))
            i += 9_600
        }
        feed.finishPCM()
        #expect(abs(feed.pcmDuration - Double(samples.count) / 24_000) < 0.001)
        #expect(feed.speaking(played: 0))
        var openInLoud = 0, loudLooks = 0, openInQuiet = 0, quietLooks = 0
        for k in 0..<5 {
            let start = Self.lead + Double(k) * (Self.on + Self.off)
            // The middle of the syllable: open (with a vowel shape).
            for p in stride(from: 0.3, through: 0.7, by: 0.1) {
                loudLooks += 1
                let s = feed.shape(at: 0, played: start + p * Self.on - VoiceFeed.mouthLead)!
                if s.open > 0.15, s.mouth != .closed { openInLoud += 1 }
            }
            // The middle of the gap after it (the release has had time): closed.
            quietLooks += 1
            let gap = feed.shape(at: 0, played: start + Self.on + Self.off * 0.75 - VoiceFeed.mouthLead)!
            if gap.open > 0.05 { openInQuiet += 1 }
        }
        #expect(openInLoud == loudLooks, "open in \(openInLoud) of \(loudLooks) loud looks")
        #expect(openInQuiet == 0, "open in \(openInQuiet) of \(quietLooks) quiet looks")
        // Before the first syllable and after the clip: closed.
        #expect(feed.shape(at: 0, played: 0.02 - VoiceFeed.mouthLead)! == .closed)
        #expect(feed.shape(at: 0, played: feed.pcmDuration + 0.5)! == .closed)
        // The output latency delays the mouth: at the syllable's start + latency the mouth is where it was at the start.
        let first = Self.lead + 0.5 * Self.on
        let late = feed.shape(at: 0, played: first + 0.1, latency: 0.1)!, now = feed.shape(at: 0, played: first)!
        #expect(late.mouth == now.mouth && abs(late.open - now.open) < 1e-6)   // the track interpolates: float rounding
    }

    @Test func aPlayerWithoutAPositionUsesTheTimeSinceItStarted() {
        var feed = VoiceFeed()
        feed.beginPCM(at: 0)
        feed.append(samples: MadeUpSpeech.syllables(2))
        feed.finishPCM()
        #expect(!feed.speaking(played: nil))
        #expect(feed.shape(at: 50, played: nil) == nil)
        feed.playing(since: 50)
        #expect(feed.speaking(played: nil))
        let mid = 50 + MadeUpSpeech.syllables(0).count.toSeconds + 0.5 * 0.22
        #expect((feed.shape(at: mid, played: nil)?.open ?? 0) > 0.15)
    }

    @Test func aGapBetweenSentencesIsPaddedToThePlayPosition() {
        var feed = VoiceFeed()
        feed.beginPCM(at: 0)
        feed.append(samples: MadeUpSpeech.syllables(1))
        let before = feed.pcmDuration
        feed.align(toPlayed: before + 1)
        #expect(abs(feed.pcmDuration - (before + 1)) < 0.001)
        feed.align(toPlayed: 0.2)   // behind what is appended: nothing
        #expect(abs(feed.pcmDuration - (before + 1)) < 0.001)
    }

    @Test func wordsBecomeTheirSyllablesVowels() {
        #expect(WordMouth.syllables(of: "Amika") == [.a, .i, .a])
        #expect(WordMouth.syllables(of: "time") == [.i])
        #expect(WordMouth.syllables(of: "the") == [.e])
        #expect(WordMouth.syllables(of: "o'clock") == [.o, .o])
        #expect(WordMouth.syllables(of: "you") == [.o])
        #expect(WordMouth.syllables(of: "rhythm") == [.i])
        #expect(WordMouth.syllables(of: "Mike") == [.i])
        #expect(WordMouth.syllables(of: "3") == [.e])
        #expect(WordMouth.syllables(of: "PM") == [.e])
        #expect(WordMouth.syllables(of: "…") == [])
        // Slower speech, longer words; two syllables take twice one.
        #expect(WordMouth.duration(of: "dinner", rate: 0.4) > WordMouth.duration(of: "dinner", rate: 0.5))
        #expect(abs(WordMouth.duration(of: "dinner") - 2 * WordMouth.duration(of: "dine")) < 1e-9)
    }

    @Test func aWordCallbackSequenceGivesVowelShapes() {
        var feed = VoiceFeed()
        feed.beginWords(at: 10)
        #expect(feed.speaking(played: nil))
        // "It's four o'clock." as the synthesizer starts each word.
        let words: [(String, Double, Bool)] = [("It's", 10.0, false), ("four", 10.25, false), ("o'clock", 10.5, true)]
        // Each opening (closed, then open) is one syllable; its shape is the syllable's vowel.
        var seen: [AliveMouth] = []
        var closedLooks = 0
        var wasOpen = false
        for (k, (word, start, end)) in words.enumerated() {
            feed.word(word, at: start, endsSentence: end)
            let next = k + 1 < words.count ? words[k + 1].1 : start + 0.6
            for t in stride(from: start, to: next, by: 1.0 / 60) {
                let s = feed.shape(at: t, played: nil)!
                if s.mouth == .closed {
                    closedLooks += 1
                    wasOpen = false
                } else {
                    if !wasOpen { seen.append(s.mouth) }
                    wasOpen = true
                }
            }
        }
        #expect(seen == [.i, .o, .o, .o], "the vowels in order: \(seen)")
        #expect(closedLooks > 3, "the mouth closes between syllables: \(closedLooks)")
        // Each open shape is the vowel's own width at most.
        feed.word("Amika", at: 20)
        let peak = (0..<60).compactMap { feed.shape(at: 20 + Double($0) / 100, played: nil) }.map(\.open).max()!
        #expect(peak > 0.6 && peak <= 0.85)
        // Long after the word: closed, still talking (the synthesizer has not finished).
        #expect(feed.shape(at: 30, played: nil) == .closed && feed.speaking(played: nil))
        // A pause closes the mouth at once.
        feed.word("dinner", at: 40)
        feed.pauseWords()
        #expect(feed.shape(at: 40.1, played: nil) == .closed)
    }

    @Test func herTalkingStateClearsWhenHerAudioEnds() {
        var feed = VoiceFeed()
        feed.beginPCM(at: 0)
        feed.append(samples: MadeUpSpeech.syllables(2))
        feed.finishPCM()
        #expect(feed.speaking(played: 0.3))
        feed.end(at: 1)
        #expect(feed.source == .none && !feed.speaking(played: 0.3) && feed.shape(at: 1, played: 0.3) == nil)

        feed.beginWords(at: 2)
        feed.word("hello", at: 2)
        feed.end(at: 3)
        #expect(!feed.speaking(played: nil) && feed.shape(at: 2.1, played: nil) == nil)

        feed.beginWords(at: 4)
        feed.stop()
        #expect(!feed.speaking(played: nil))
        // Ending twice (a late callback) is harmless.
        feed.end(at: 5)
        #expect(feed.source == .none)
    }

    @Test func sheNodsWhenANoteStartsAndAtSentenceEnds() {
        var feed = VoiceFeed()
        feed.beginPCM(at: 1)
        #expect(feed.takeNods() == [1])
        #expect(feed.takeNods() == [])
        feed.beginPCM(at: 2, nod: false)   // the Lab: no nod
        #expect(feed.takeNods() == [])
        feed.stop()
        #expect(feed.takeNods() == [])     // stopped: no nod

        // The system voice: a nod as it starts, as each new sentence starts, and at the end.
        feed.beginWords(at: 10)
        feed.word("Hi", at: 10, endsSentence: true)
        feed.word("It's", at: 10.5)
        feed.word("four", at: 10.7, endsSentence: true)
        feed.end(at: 11.2)
        #expect(feed.takeNods() == [10, 10.5, 11.2])
        // A word without a begin (the didStart callback came late): it begins, with its nod.
        feed.word("late", at: 20)
        #expect(feed.takeNods() == [20])
    }

    /// Reduce Motion keeps the mouth with her voice and drops the nod (the face draws the feed through AliveDirector).
    @Test func reduceMotionKeepsTheMouthAndDropsTheNod() {
        var feed = VoiceFeed()
        feed.beginPCM(at: 0)
        feed.append(samples: MadeUpSpeech.syllables(4))
        feed.finishPCM()
        let nods = feed.takeNods()
        #expect(nods == [0])
        let reduce = AliveConditions(reduceMotion: true)
        var calm = AliveDirector(seed: 5, start: 0)
        var moving = AliveDirector(seed: 5, start: 0)
        calm.nod(at: nods[0])
        moving.nod(at: nods[0])
        var calmOpen = 0, calmDip = 0.0, movingDip = 0.0
        for k in 0..<45 {
            let t = Double(k) / 30
            let speech = feed.shape(at: t, played: t)
            let c = calm.frame(at: t, state: .talking, speech: speech, conditions: reduce)
            let m = moving.frame(at: t, state: .talking, speech: speech)
            if c.mouth != .closed, c.mouthOpen > 0.15 { calmOpen += 1 }
            #expect(c.mouth == (speech ?? .closed).mouth && abs(c.mouthOpen - (speech ?? .closed).open) < 1e-9)
            calmDip = max(calmDip, abs(c.headY))
            movingDip = max(movingDip, abs(m.headY))
        }
        #expect(calmOpen >= 10, "the mouth follows her voice under Reduce Motion: \(calmOpen) open frames")
        #expect(calmDip == 0, "no nod under Reduce Motion")
        #expect(movingDip > 0.8, "the same feed nods with motion allowed: \(movingDip)")
    }

    @Test func clipsAtAnotherRateAreResampled() {
        let rate = 48_000.0
        let floats = (0..<4_800).map { Float(sin(2 * .pi * 200 * Double($0) / rate) * 0.5) }
        let out = VoiceFeed.resample(floats, from: rate)
        #expect(out.count == 2_400)
        #expect(abs(Double(out[30]) / 32_768 - 0.5 * sin(2 * .pi * 200 * 60 / rate)) < 0.01)
        #expect(VoiceFeed.resample([0.25, -0.25], from: 24_000) == [8_192, -8_192])
        #expect(VoiceFeed.resample([], from: 16_000).isEmpty)
    }

    @Test func aWholeClipPlayerIsReadByItsOwnClockWhileItKeepsTime() {
        // A device: the player's clock moves with real time and is followed exactly.
        var device = ClipClock(duration: 3)
        #expect(device.position(isPlaying: true, currentTime: 0, now: 100) == 0)
        #expect(device.position(isPlaying: true, currentTime: 0.52, now: 100.5) == 0.52)
        #expect(device.position(isPlaying: true, currentTime: 1.49, now: 101.5) == 1.49)
        // Paused: nil; resumed: from the player's own position again.
        #expect(device.position(isPlaying: false, currentTime: 1.6, now: 103) == nil)
        #expect(device.position(isPlaying: true, currentTime: 1.6, now: 110) == 1.6)
        #expect(device.position(isPlaying: true, currentTime: 1.9, now: 110.3) == 1.9)

        // A clock that stalls (run 47296636810's closed mouth): the wall clock carries on, to the clip's end.
        var stalled = ClipClock(duration: 3)
        _ = stalled.position(isPlaying: true, currentTime: 0.1, now: 0)
        #expect(stalled.position(isPlaying: true, currentTime: 0.1, now: 0.2) == 0.1)
        // Read every frame while it stands still: it must not drag the anchor along with it.
        for k in 1...40 { _ = stalled.position(isPlaying: true, currentTime: 0.1, now: 0.2 + Double(k) / 30) }
        let later = stalled.position(isPlaying: true, currentTime: 0.1, now: 1.5)!
        #expect(abs(later - 1.6) < 1e-9)
        #expect(stalled.position(isPlaying: true, currentTime: 0.1, now: 3.5) == nil)   // past the clip

        // A clock that races ahead: the wall clock again.
        var racing = ClipClock(duration: 3)
        _ = racing.position(isPlaying: true, currentTime: 0, now: 0)
        let r = racing.position(isPlaying: true, currentTime: 2.5, now: 0.5)!
        #expect(abs(r - 0.5) < 1e-9)
    }

    @Test func aPlannedUtteranceMovesTheMouthBetweenAndAfterItsCallbacks() {
        let line = "It's four o'clock. Mama made pie, at nine."
        let plan = WordPlan(line)
        #expect(plan.entries.map(\.text) == ["It's", "four", "o'clock", "Mama", "made", "pie", "at", "nine"])
        #expect(plan.entries.map(\.location) == [0, 5, 10, 19, 24, 29, 34, 37])
        #expect(plan.entries[2].endsSentence && !plan.entries[1].endsSentence && plan.entries[7].endsSentence)
        // A sentence end leaves a longer gap than a comma, a comma longer than a space.
        let gap = { (k: Int) in plan.entries[k + 1].start - plan.entries[k].start - plan.entries[k].duration }
        #expect(gap(2) > gap(5) && gap(5) > gap(0))
        #expect(plan.duration > 2 && plan.duration < 4)

        // Only the start is heard (no word callback ever comes): the mouth still opens on most planned syllables.
        var feed = VoiceFeed()
        feed.beginWords(at: 50, text: line)
        let looks = stride(from: 50.0, to: 50 + plan.duration, by: 0.05).map { feed.shape(at: $0, played: nil)! }
        let open = looks.filter { $0 != .closed }.count
        #expect(Double(open) / Double(looks.count) > 0.4, "open in \(open) of \(looks.count)")
        #expect(feed.shape(at: 50 + plan.duration + 0.5, played: nil) == .closed)
        #expect(feed.speaking(played: nil))

        // A callback for "Mama" heard 1 s late re-anchors the plan: "made" follows it, not the original schedule.
        let mama = plan.entries[3]
        feed.word("Mama", at: 50 + mama.start + 1, location: mama.location)
        let made = plan.entries[4]
        let inMade = 50 + made.start + 1 + made.duration / 2
        #expect(feed.shape(at: inMade, played: nil).map(\.mouth) == .a)
        // A pause shuts it until the next word.
        feed.pauseWords()
        #expect(feed.shape(at: inMade, played: nil) == .closed)
        // Continued 2 s later: the plan goes on from where it paused.
        feed.continueWords(at: inMade + 2, pausedAt: inMade)
        #expect(feed.shape(at: inMade + 2, played: nil).map(\.mouth) == .a)
    }

    @Test func theSynthesizersStartReanchorsThePlanBegunAtSpeakWithoutASecondNod() {
        let line = "Mama made a banana pie."
        var feed = VoiceFeed()
        feed.beginWords(at: 10, text: line)      // speak()
        _ = feed.takeNods()
        feed.startWords(at: 13, text: line)      // didStart, 3 s later (a slow voice lookup)
        #expect(feed.takeNods().isEmpty)
        let plan = WordPlan(line)
        let mama = plan.entries[0]
        #expect(feed.shape(at: 13 + mama.duration / 4, played: nil) != .closed)
        #expect(feed.shape(at: 13 + plan.duration + 0.3, played: nil) == .closed)
        // The same line said again is a new utterance: she nods.
        feed.startWords(at: 20, text: line)
        #expect(feed.takeNods() == [20])
        // A line that was never planned (didStart only) still gets its plan.
        var bare = VoiceFeed()
        bare.startWords(at: 0, text: line)
        #expect(bare.takeNods() == [0] && bare.shape(at: mama.duration / 4, played: nil) != .closed)
    }
}

private extension Int {
    var toSeconds: Double { Double(self) / 24_000 }
}

@Suite("VoiceFeed UI-test clip")
struct VoiceFeedUITestClipTests {
    /// The clip the UI tests sample (DEBUG -AmikaUITestMouth*): most instants open, every gap closed, about 21 s.
    @Test func theUITestClipIsMostlyOpenAndClosesInEachGap() {
        let pcm = MadeUpSpeech.uiTestClip(syllables: MadeUpSpeech.uiTestSyllables)
        var feed = VoiceFeed()
        feed.beginPCM(at: 0)
        feed.append(pcm16: pcm)
        feed.finishPCM()
        let seconds = feed.pcmDuration
        #expect(seconds > 20 && seconds < 22, "\(seconds) s")
        let looks = stride(from: 0.0, to: seconds, by: 0.097).map { feed.shape(at: 0, played: $0)! }
        let open = looks.filter { $0.mouth != .closed && $0.open > 0.15 }.count
        #expect(Double(open) / Double(looks.count) > 0.5, "open in \(open) of \(looks.count)")
        for k in 0..<MadeUpSpeech.uiTestSyllables {
            let gap = 0.1 + Double(k) * 0.55 + 0.35 + 0.17
            #expect(feed.shape(at: 0, played: gap - VoiceFeed.mouthLead)!.open < 0.1, "gap \(k)")
        }
        #expect(feed.shape(at: 0, played: seconds + 0.2) == .closed)
    }

    /// MOTION_SPEC: the mouth moves 100-300 ms before the voice (Chandrasekaran 2009). A syllable that starts at audio
    /// time T opens her mouth while the speaker is still at T - mouthLead.
    @Test func theMouthLeadsHerVoiceByOneHundredToThreeHundredMilliseconds() {
        #expect(VoiceFeed.mouthLead >= 0.1 && VoiceFeed.mouthLead <= 0.3)
        let pcm = MadeUpSpeech.uiTestClip(syllables: 3)
        var feed = VoiceFeed()
        feed.beginPCM(at: 0)
        feed.append(pcm16: pcm)
        feed.finishPCM()
        var track = MouthTrack()
        track.append(pcm16: pcm)
        track.finish()
        // Where the sound first opens the mouth, by the track alone (audio time), and where the face opens it.
        let step = 0.005
        let audioOpen = stride(from: 0.0, to: 1, by: step).first { track.shape(at: $0).open > 0.15 }!
        let faceOpen = stride(from: -0.5, to: 1, by: step).first { feed.shape(at: 0, played: $0)!.open > 0.15 }!
        let lead = audioOpen - faceOpen
        #expect(lead >= 0.1 - 1e-9 && lead <= 0.3 + 1e-9, "the mouth opens \(lead) s before the sound")
    }
}

@Suite("The iPhone's made-up mouth-proof audio")
struct PhoneMouthProofAudioTests {
    @Test func outlastsTenSlowIPhoneLooks() {
        // Run 47307288930: the iPhone's 10 looks outlasted 4 sentences (about 22 s). Each now lasts about 5.6 s.
        let sentence = Double(MadeUpSpeech.uiTestClip(syllables: 10).count / 2) / LipSyncAnalyzer.sampleRate
        let reply = sentence * Double(MadeUpSpeech.uiTestPhoneSentences)
        #expect(reply > 50 && reply < 58, "AmikaPhoneUITests testD1 waits at most 58 s: \(reply)")
        let line = WordPlan(MadeUpSpeech.uiTestPhoneLine).duration
        #expect(line > 45 && line < 120, "AmikaPhoneUITests testD2 waits at most 120 s: \(line)")
        #expect(!MadeUpSpeech.uiTestPhoneLine.contains("Amika"))   // made-up words only (D-009)
    }
}

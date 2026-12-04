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
                let s = feed.shape(at: 0, played: start + p * Self.on)!
                if s.open > 0.15, s.mouth != .closed { openInLoud += 1 }
            }
            // The middle of the gap after it (the release has had time): closed.
            quietLooks += 1
            let gap = feed.shape(at: 0, played: start + Self.on + Self.off * 0.75)!
            if gap.open > 0.05 { openInQuiet += 1 }
        }
        #expect(openInLoud == loudLooks, "open in \(openInLoud) of \(loudLooks) loud looks")
        #expect(openInQuiet == 0, "open in \(openInQuiet) of \(quietLooks) quiet looks")
        // Before the first syllable and after the clip: closed.
        #expect(feed.shape(at: 0, played: 0.02)! == .closed)
        #expect(feed.shape(at: 0, played: feed.pcmDuration + 0.5)! == .closed)
        // The output latency delays the mouth: at the syllable's start + latency the mouth is where it was at the start.
        let first = Self.lead + 0.5 * Self.on
        #expect(feed.shape(at: 0, played: first + 0.1, latency: 0.1) == feed.shape(at: 0, played: first))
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

    @Test func aWholeClipPlayerIsReadByItsOwnClockElseTheWallClock() {
        #expect(VoiceFeed.clipPosition(isPlaying: true, currentTime: 1.2, started: 0, now: 5, duration: 3) == nil)
        #expect(VoiceFeed.clipPosition(isPlaying: true, currentTime: 1.2, started: 0, now: 1.3, duration: 3) == 1.2)
        #expect(VoiceFeed.clipPosition(isPlaying: true, currentTime: 0, started: 10, now: 10.4, duration: 3) .map { abs($0 - 0.4) < 1e-9 } == true)
        #expect(VoiceFeed.clipPosition(isPlaying: false, currentTime: 1, started: 0, now: 1, duration: 3) == nil)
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
            #expect(feed.shape(at: 0, played: gap)!.open < 0.1, "gap \(k)")
        }
        #expect(feed.shape(at: 0, played: seconds + 0.2) == .closed)
    }
}

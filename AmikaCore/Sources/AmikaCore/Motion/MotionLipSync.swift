import Foundation

// Her 3D mouth from her voice (docs/briefs/live-3d.md step 4): a reply's SpeechPlan (mouth shapes, stressed syllables,
// its gesture), built before the audio plays. Kokoro gives each input token's phoneme symbol and its predicted
// duration in 25 ms frames (AmikaVoiceKit KokoroSpeech); without Kokoro, the system voice speaks and the plan is
// estimated from the spelling at its speaking rate. MotionDirector plays each sound on its own envelope (SpeechLayer:
// rising 2d/3 before it, peaking d/2 into it), the plan's first opening SpeechLayer.mouthLead (180 ms, inside
// MOTION_SPEC's 100-300 ms) ahead of the voice; m, b and p shut the lips over their neighbours.
//
// Phoneme to VRM mouth shape, through the Preston Blair set her art pack uses (LipSyncTimings.swift, Viseme):
//
//   Blair   VRM shape   weight      Blair   VRM shape   weight
//   AI      aa          1.0         U       ou          0.8
//   E       ee          0.8         WQ      ou          0.5
//   i       ih          0.7         L       aa          0.45
//   O       oh          0.9         etc     ih          0.3
//   FV      ih          0.15        MBP, rest: closed (no shape)
//
// On top, HeadTTS's timing rules (MIT; ideas and numbers only, docs/research/REPO_SWEEP_2026-12.md section 3): lip
// shapes (ou, oh) peak at 0.9 and the rest at 0.6, so aa, ih and ee are scaled by 0.6/0.9 against the table; from
// Kokoro, stress marks take no time of their own, ː stretches the shape before it, h, the glottal stop and
// punctuation hold the shape before them (a hold stretches a shape to at most 200 ms; a sound keeps its own length),
// and every shape starts 10 ms early and ends 10 ms late so neighbours overlap. MotionMouth then mixes and caps the weights (never above 0.72).

public enum SpeechPlanner {
    /// Kokoro's frame: 600 samples at 24 kHz.
    public static let kokoroFrame: TimeInterval = 0.025
    /// The system voice's pace at its default rate, in letters a second (about 180 words a minute). An estimate.
    public static let systemLettersPerSecond: Double = 14
    /// The pause the system voice leaves after a comma, and after the end of a sentence. Estimates.
    static let commaPause: TimeInterval = 0.22
    static let sentencePause: TimeInterval = 0.4

    /// The mouth shape and how far it opens for one phoneme symbol (Kokoro/misaki IPA), or nil for closed.
    public static func shape(of phoneme: String) -> (shape: MotionExpression, weight: Double)? {
        guard let (shape, weight) = blairShape(of: phoneme) else { return nil }
        return (shape, weight * peak(shape) / lipPeak)
    }

    /// The highest a lip shape (ou, oh) opens, and the highest the rest do (HeadTTS: 0.9 and 0.6).
    public static let lipPeak = 0.9
    public static let otherPeak = 0.6
    static func peak(_ shape: MotionExpression) -> Double { shape == .ou || shape == .oh ? lipPeak : otherPeak }
    /// Kokoro's shapes overlap their neighbours by this much on each side.
    public static let overlap: TimeInterval = 0.01
    /// No one shape lasts longer than this (before the overlap).
    public static let longestShape: TimeInterval = 0.2
    /// Silence this long inside a phrase ends it.
    static let longestGap: TimeInterval = 0.25
    /// Symbols that hold the shape before them: h, the glottal stop, punctuation.
    static func holds(_ symbol: String) -> Bool {
        guard let c = symbol.first else { return false }
        return symbol == "h" || symbol == "ʔ" || ".,!?;:—…-\"'".contains(c)
    }

    static func blairShape(of phoneme: String) -> (shape: MotionExpression, weight: Double)? {
        switch Viseme.of(phoneme) {
        case .ai: (.aa, 1)
        case .e: (.ee, 0.8)
        case .i: (.ih, 0.7)
        case .o: (.oh, 0.9)
        case .u: (.ou, 0.8)
        case .wq: (.ou, 0.5)
        case .l: (.aa, 0.45)
        case .etc: (.ih, 0.3)
        case .fv: (.ih, 0.15)
        case .mbp, .rest: nil
        }
    }

    /// A reply's plan from Kokoro. `start`: when its audio starts, on the director's clock. `audioSeconds`: the audio's
    /// real length; the durations are predictions, so the timeline is stretched to it.
    public static func kokoro(text: String, tokens: [String], durations: [Int], audioSeconds: Double?,
                              start: TimeInterval) -> SpeechPlan {
        let total = durations.reduce(0) { $0 + max(0, $1) }
        var scale = kokoroFrame
        if let audioSeconds, audioSeconds > 0, total > 0 { scale = audioSeconds / Double(total) }
        var units: [Unit] = []
        var t = start
        var carried = 0.0
        for (i, count) in durations.enumerated() {
            let length = Double(max(0, count)) * scale
            let symbol = i < tokens.count ? tokens[i] : ""
            if symbol == "ˈ" || symbol == "ˌ" {
                // A stress mark's own time goes to the sound after it, which starts where the mark did.
                units.append(Unit(symbol: symbol, start: t, end: t))
                carried += length
            } else if symbol == "ː", let k = units.lastIndex(where: { $0.end > $0.start }) {
                // Length: the sound before it lasts longer.
                units[k].end = t + length
            } else {
                units.append(Unit(symbol: symbol, start: t - carried, end: t + length))
                carried = 0
            }
            t += length
        }
        let end = audioSeconds.map { start + $0 } ?? t
        return plan(text: text, units: units, start: start, end: end, kokoro: true)
    }

    /// A reply's plan for the system voice (Kokoro absent): letters at `lettersPerSecond`, pauses at punctuation, the
    /// mouth from the spelling. `start`: when the voice starts. An estimate: the system voice reports no timings ahead.
    public static func systemVoice(text: String, start: TimeInterval,
                                   lettersPerSecond: Double = systemLettersPerSecond) -> SpeechPlan {
        let letter = 1 / max(1, lettersPerSecond)
        var units: [Unit] = []
        var t = start
        for word in text.split(whereSeparator: \.isWhitespace) {
            if !units.isEmpty { units.append(Unit(symbol: " ", start: t, end: t)) }
            let letters = word.filter(\.isLetter).lowercased()
            // Each letter as the sound its spelling most often makes: a vowel letter opens, m b p close. The word
            // keeps its length at the pace; inside it, each sound takes its relative share (take 2: TalkingHead's
            // relative durations, MIT, numbers only: s and k long, n and r short).
            let shares = letters.map(relativeLength)
            let total = shares.reduce(0, +)
            for (c, share) in zip(letters, shares) {
                let length = letter * Double(letters.count) * share / total
                units.append(Unit(symbol: String(c), start: t, end: t + length))
                t += length
            }
            if let last = word.last, ",;:".contains(last) {
                units.append(Unit(symbol: String(last), start: t, end: t + commaPause))
                t += commaPause
            } else if let last = word.last, ".!?".contains(last) {
                units.append(Unit(symbol: String(last), start: t, end: t + sentencePause))
                t += sentencePause
            }
        }
        // Trailing punctuation is silence after the voice.
        while let last = units.last, !(last.symbol.first?.isLetter ?? false) { t = last.start; units.removeLast() }
        // Stress: the first vowel letter of each word.
        var marked: [Unit] = []
        var stressed = false
        for u in units {
            var v = u
            if !(u.symbol.first?.isLetter ?? false) {
                stressed = false
            } else if !stressed, Viseme.of(u.symbol).isVowel {
                v.stress = true
                stressed = true
            }
            marked.append(v)
        }
        return plan(text: text, units: marked, start: start, end: t)
    }

    /// How long a letter's sound lasts against the others (TalkingHead's spelling estimate: aa .95, E .90, I .92,
    /// O .96, U .95, PP 1.08, SS 1.23, TH 1, DD 1.05, FF 1, kk 1.21, nn .88, RR .88).
    static func relativeLength(_ c: Character) -> Double {
        switch c {
        case "a": 0.95
        case "e": 0.90
        case "i", "y": 0.92
        case "o": 0.96
        case "u": 0.95
        case "m", "b", "p": 1.08
        case "s", "z", "c", "x": 1.23
        case "t", "d": 1.05
        case "k", "g", "q": 1.21
        case "n": 0.88
        case "r", "l": 0.88
        default: 1
        }
    }

    struct Unit {
        var symbol: String
        var start: TimeInterval
        var end: TimeInterval
        var stress = false
    }

    /// Spans of one shape merged; stresses on the vowel after each stress mark (ˈ), or marked units; the gesture on
    /// its word (words are runs of letters between spaces or punctuation).
    static func plan(text: String, units: [Unit], start: TimeInterval, end: TimeInterval, kokoro: Bool = false) -> SpeechPlan {
        var visemes: [VisemeSpan] = []
        /// Where each span's own sounds end, before any hold stretched it.
        var sounded: [TimeInterval] = []
        var stresses: [TimeInterval] = []
        var wordTimes: [TimeInterval] = []
        /// Where phrases end (a comma or a sentence's end): a gesture holds to the end of its phrase.
        var phraseEnds: [TimeInterval] = []
        var lips: [ClosedRange<TimeInterval>] = []
        /// Her phrases: from a first sound to the last before a mark or a pause.
        var phrases: [SpeechPhrase] = []
        var open: SpeechPhrase?
        func close(asks: Bool = false) {
            if var p = open { p.asks = asks; phrases.append(p); open = nil }
        }
        var pendingStress = false
        var inWord = false
        for u in units {
            let c = u.symbol.first
            if let c, ".,!?;:—…".contains(c) { phraseEnds.append(u.start); close(asks: c == "?") }
            if let c, c.isLetter, u.end > u.start {
                if let p = open, u.start - p.end >= longestGap { close() }
                open = SpeechPhrase(start: open?.start ?? u.start, end: u.end)
            }
            if c == "ˈ" { pendingStress = true; continue }
            if c == "ˌ" { continue }
            // From Kokoro, h, the glottal stop and punctuation hold the shape before them.
            if kokoro, holds(u.symbol) {
                if u.end > u.start, let last = visemes.last, abs(last.end - u.start) < 1e-9 { visemes[visemes.count - 1].end = u.end }
                if c?.isLetter == true {
                    if !inWord { wordTimes.append(u.start); inWord = true }
                } else {
                    inWord = false
                }
                continue
            }
            guard let c, c.isLetter else { inWord = false; continue }
            if !inWord { wordTimes.append(u.start); inWord = true }
            if u.end <= u.start { continue }
            if Viseme.of(u.symbol).isVowel && (pendingStress || u.stress) {
                stresses.append(u.start)
                pendingStress = false
            }
            guard let (shape, weight) = shape(of: u.symbol) else {
                if Viseme.of(u.symbol) == .mbp { lips.append(u.start...u.end) }
                continue
            }
            if let last = visemes.last, last.shape == shape, last.weight == weight, abs(last.end - u.start) < 1e-9 {
                visemes[visemes.count - 1].end = u.end
                sounded[sounded.count - 1] = u.end
            } else {
                visemes.append(VisemeSpan(start: u.start, end: u.end, shape: shape, weight: weight))
                sounded.append(u.end)
            }
        }
        if kokoro {
            // A hold stretches a shape to at most 200 ms (a sound keeps its own length: a long vowel stays open while
            // it sounds), then 10 ms early and late so neighbours overlap, inside the audio.
            let last = max(end, start)
            visemes = zip(visemes, sounded).map { v, own in
                VisemeSpan(start: max(start, v.start - overlap),
                           end: min(last, min(v.end, max(own, v.start + longestShape)) + overlap),
                           shape: v.shape, weight: v.weight)
            }
        }
        // The system voice's plan drops its last mark (silence): the words still have it.
        close(asks: text.last { !$0.isWhitespace } == "?")
        var gestures: [GestureCue] = []
        // Her mind's tags pick the gesture when it gave one (the first that plays); else the intent rules do.
        let tags = GestureTags.parse(text)
        let words = GestureRules.words(tags.spoken)
        let (intent, word) = tags.gestures.first.map { (ReplyIntent.plain, Optional($0.word)) } ?? GestureRules.intent(of: words)
        if let gesture = tags.gestures.first?.gesture ?? intent.gesture, !wordTimes.isEmpty {
            // The token stream and the text can split words differently (numbers, contractions): map by position.
            let k = word.map { words.count > 1 ? Int((Double($0) / Double(words.count - 1) * Double(wordTimes.count - 1)).rounded()) : 0 } ?? 0
            let word = wordTimes[min(max(0, k), wordTimes.count - 1)]
            gestures.append(GestureCue(gesture: gesture, wordTime: word,
                                       holdUntil: phraseEnds.first { $0 > word } ?? max(end, start)))
        }
        return SpeechPlan(start: start, end: max(end, start), stresses: stresses, visemes: visemes, gestures: gestures,
                          face: tags.face ?? nil, lips: lips, phrases: phrases,
                          sentences: sentences(tags.spoken, wordTimes: wordTimes, phrases: phrases, end: max(end, start)),
                          cues: cues(tags.spoken, wordTimes: wordTimes),
                          headWords: HeadWords.of(tags.spoken, wordTimes: wordTimes))
    }
}

extension SpeechPlanner {
    /// The words her hands may take up, at their times, matched by position as the sentences are.
    static func cues(_ text: String, wordTimes: [TimeInterval]) -> [WordCue] {
        let words = text.split(whereSeparator: \.isWhitespace).filter { $0.contains { $0.isLetter || $0.isNumber } }
        guard !words.isEmpty, !wordTimes.isEmpty else { return [] }
        return words.enumerated().compactMap { i, written in
            WordCue.of(written).map {
                WordCue(time: wordTimes[min(wordTimes.count - 1, Int((Double(i) / Double(words.count) * Double(wordTimes.count)).rounded()))], word: $0)
            }
        }
    }

    /// The text's sentences at their times: each starts at its first word, matched by position (the voice can split
    /// words differently from the text), then at the phrase that starts nearest.
    static func sentences(_ text: String, wordTimes: [TimeInterval], phrases: [SpeechPhrase], end: TimeInterval) -> [SpokenSentence] {
        let all = LineMeaning.sentences(text)
        let total = all.reduce(0) { $0 + $1.words }
        guard total > 0, !wordTimes.isEmpty else { return [] }
        var starts: [TimeInterval] = []
        var before = 0
        for s in all {
            let word = wordTimes[min(wordTimes.count - 1, Int((Double(before) / Double(total) * Double(wordTimes.count)).rounded()))]
            let near = phrases.map(\.start).min { abs($0 - word) < abs($1 - word) }
            starts.append(max(starts.last ?? word, near.map { abs($0 - word) < 0.6 ? $0 : word } ?? word))
            before += s.words
        }
        return all.indices.map { SpokenSentence(start: starts[$0], end: $0 + 1 < all.count ? starts[$0 + 1] : end, meaning: all[$0].meaning) }
    }
}

extension SpeechPlan {
    /// The same plan played over `seconds` from its start: for audio whose length is known but not its timings (a
    /// reply's audio without Kokoro's tokens), the spelling's estimate stretched to the audio. A voice measured from
    /// that audio is added after this (`voiced(by:)`).
    public func stretched(to seconds: TimeInterval) -> SpeechPlan {
        let length = end - start
        guard length > 0, seconds > 0 else { return self }
        let k = seconds / length
        func at(_ t: TimeInterval) -> TimeInterval { start + (t - start) * k }
        return SpeechPlan(start: start, end: start + seconds, stresses: stresses.map(at),
                          visemes: visemes.map { VisemeSpan(start: at($0.start), end: at($0.end), shape: $0.shape, weight: $0.weight) },
                          gestures: gestures.map { GestureCue(gesture: $0.gesture, wordTime: at($0.wordTime),
                                                              holdUntil: $0.holdUntil.map(at)) }, face: face,
                          lips: lips.map { at($0.lowerBound)...at($0.upperBound) },
                          phrases: phrases.map { SpeechPhrase(start: at($0.start), end: at($0.end), asks: $0.asks) },
                          sentences: sentences.map { SpokenSentence(start: at($0.start), end: at($0.end), meaning: $0.meaning) },
                          cues: cues.map { WordCue(time: at($0.time), word: $0.word) },
                          headWords: headWords.map { HeadWord(at: at($0.at), reason: $0.reason) })
    }
}

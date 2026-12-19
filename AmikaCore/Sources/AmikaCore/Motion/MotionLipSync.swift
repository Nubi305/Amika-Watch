import Foundation

// Her 3D mouth from her voice (docs/briefs/live-3d.md step 4): a reply's SpeechPlan (mouth shapes, stressed syllables,
// its gesture), built before the audio plays. Kokoro gives each input token's phoneme symbol and its predicted
// duration in 25 ms frames (AmikaVoiceKit KokoroSpeech); without Kokoro, the system voice speaks and the plan is
// estimated from the spelling at its speaking rate. MotionDirector plays the plan with the mouth leading the audio by
// SpeechLayer.mouthLead (180 ms, inside MOTION_SPEC's 100-300 ms).
//
// Phoneme to VRM mouth shape, through the Preston Blair set the drawn look uses (LipSyncTimings.swift, Viseme):
//
//   Blair   VRM shape   weight      Blair   VRM shape   weight
//   AI      aa          1.0         U       ou          0.8
//   E       ee          0.8         WQ      ou          0.5
//   i       ih          0.7         L       aa          0.45
//   O       oh          0.9         etc     ih          0.3
//   FV      ih          0.15        MBP, rest: closed (no shape)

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
        for (i, count) in durations.enumerated() {
            let length = Double(max(0, count)) * scale
            units.append(Unit(symbol: i < tokens.count ? tokens[i] : "", start: t, end: t + length))
            t += length
        }
        let end = audioSeconds.map { start + $0 } ?? t
        return plan(text: text, units: units, start: start, end: end)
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
            // Each letter as the sound its spelling most often makes: a vowel letter opens, m b p close.
            for c in letters {
                units.append(Unit(symbol: String(c), start: t, end: t + letter))
                t += letter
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

    struct Unit {
        var symbol: String
        var start: TimeInterval
        var end: TimeInterval
        var stress = false
    }

    /// Spans of one shape merged; stresses on the vowel after each stress mark (ˈ), or marked units; the gesture on
    /// its word (words are runs of letters between spaces or punctuation).
    static func plan(text: String, units: [Unit], start: TimeInterval, end: TimeInterval) -> SpeechPlan {
        var visemes: [VisemeSpan] = []
        var stresses: [TimeInterval] = []
        var wordTimes: [TimeInterval] = []
        var pendingStress = false
        var inWord = false
        for u in units {
            let c = u.symbol.first
            if c == "ˈ" { pendingStress = true; continue }
            guard let c, c.isLetter else { inWord = false; continue }
            if !inWord { wordTimes.append(u.start); inWord = true }
            if u.end <= u.start { continue }
            if Viseme.of(u.symbol).isVowel && (pendingStress || u.stress) {
                stresses.append(u.start)
                pendingStress = false
            }
            guard let (shape, weight) = shape(of: u.symbol) else { continue }
            if let last = visemes.last, last.shape == shape, last.weight == weight, abs(last.end - u.start) < 1e-9 {
                visemes[visemes.count - 1].end = u.end
            } else {
                visemes.append(VisemeSpan(start: u.start, end: u.end, shape: shape, weight: weight))
            }
        }
        var gestures: [GestureCue] = []
        let words = GestureRules.words(text)
        let (intent, word) = GestureRules.intent(of: words)
        if let gesture = intent.gesture, !wordTimes.isEmpty {
            // The token stream and the text can split words differently (numbers, contractions): map by position.
            let k = word.map { words.count > 1 ? Int((Double($0) / Double(words.count - 1) * Double(wordTimes.count - 1)).rounded()) : 0 } ?? 0
            gestures.append(GestureCue(gesture: gesture, wordTime: wordTimes[min(max(0, k), wordTimes.count - 1)]))
        }
        return SpeechPlan(start: start, end: max(end, start), stresses: stresses, visemes: visemes, gestures: gestures)
    }
}

extension SpeechPlan {
    /// The same plan played over `seconds` from its start: for audio whose length is known but not its timings (a
    /// reply's audio without Kokoro's tokens), the spelling's estimate stretched to the audio.
    public func stretched(to seconds: TimeInterval) -> SpeechPlan {
        let length = end - start
        guard length > 0, seconds > 0 else { return self }
        let k = seconds / length
        func at(_ t: TimeInterval) -> TimeInterval { start + (t - start) * k }
        return SpeechPlan(start: start, end: start + seconds, stresses: stresses.map(at),
                          visemes: visemes.map { VisemeSpan(start: at($0.start), end: at($0.end), shape: $0.shape, weight: $0.weight) },
                          gestures: gestures.map { GestureCue(gesture: $0.gesture, wordTime: at($0.wordTime)) })
    }
}

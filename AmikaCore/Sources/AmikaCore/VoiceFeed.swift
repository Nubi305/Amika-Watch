import Foundation

// One feed for her mouth (docs/briefs/mouth-everywhere.md): every path that makes her speak feeds it, the faces read it.
// - Her voice as PCM (Talk replies, streamed sentences, the hourly clip, the job result read on the iPhone): the audio
//   is analysed ahead of play (MouthTrack: loudness envelope and uLipSync vowels) and looked up by the player's play
//   position.
// - The system voice (AVSpeechSynthesizer, the fallback everywhere): no audio reaches the app, but the synthesizer
//   says which word it is starting (willSpeakRangeOfSpeechString). Each word becomes its syllables' vowels, each
//   syllable a quick open-and-close (WordMouth).
// While either plays she is talking (`speaking`); when it ends or is stopped she is not. She nods when a spoken note
// starts and at each sentence end (`takeNods`). A calm face (Reduce Motion, Always On, Low Power) drops the nod in
// AliveDirector; Reduce Motion and Low Power keep the mouth.
// Plain values and injected times: tested on Linux (VoiceFeedTests). The Apple glue is Shared/AliveAvatar.swift
// (VoiceMouth) and Shared/MouthSpeech.swift.

/// A word of the system voice as mouth shapes.
public enum WordMouth {
    /// One syllable at the default rate (AVSpeechUtteranceDefaultSpeechRate 0.5): about 5 syllables a second.
    public static let syllable: TimeInterval = 0.19
    /// The default AVSpeechUtterance rate, and the slowest and fastest Settings use (VoiceSpeed.speechRate).
    public static let defaultRate = 0.5

    /// The vowel of each syllable, in order. A run of vowel letters is one syllable, named by its first letter; a
    /// silent final "e" after another syllable is dropped; "y" is a vowel only where no other vowel is next to it.
    /// A word without vowel letters (a number, "PM") is spelled: about one syllable per character, an "e" mouth.
    public static func syllables(of word: String) -> [AliveMouth] {
        let letters = Array(word.lowercased())
        func vowel(_ c: Character) -> AliveMouth? {
            switch c {
            case "a", "à", "á", "â", "ä": .a
            case "e", "è", "é", "ê", "ë": .e
            case "i", "ì", "í", "î", "ï": .i
            case "o", "ò", "ó", "ô", "ö": .o
            case "u", "ù", "ú", "û", "ü": .u
            default: nil
            }
        }
        var out: [AliveMouth] = []
        var inRun = false
        for (k, c) in letters.enumerated() {
            var v = vowel(c)
            if v == nil, c == "y", k > 0, !inRun { v = .i }
            if let v {
                if !inRun { out.append(v) }
                inRun = true
            } else {
                inRun = false
            }
        }
        // "time", "make": the final e is silent once there is another syllable ("the", "be" keep theirs).
        if out.count > 1, letters.last == "e", letters.count >= 3, vowel(letters[letters.count - 2]) == nil {
            out.removeLast()
        }
        if out.isEmpty {
            let spelled = letters.filter { $0.isLetter || $0.isNumber }.count
            out = [AliveMouth](repeating: .e, count: spelled == 0 ? 0 : max(1, (spelled + 1) / 2))
        }
        return out
    }

    /// How long the word takes at `rate` (an AVSpeechUtterance rate, 0...1).
    public static func duration(of word: String, rate: Double = defaultRate) -> TimeInterval {
        let n = syllables(of: word).count
        let speed = min(2.5, max(0.4, rate / defaultRate))
        return Double(n) * syllable / speed
    }

    /// The mouth `elapsed` seconds into a word of these syllables lasting `duration`: each syllable opens and closes
    /// once (a sine), the vowel's own width at the peak. Closed before and after the word.
    public static func shape(_ syllables: [AliveMouth], duration: TimeInterval, elapsed: TimeInterval) -> MouthShape {
        guard !syllables.isEmpty, duration > 0, elapsed >= 0, elapsed < duration else { return .closed }
        let each = duration / Double(syllables.count)
        let k = min(syllables.count - 1, Int(elapsed / each))
        let phase = (elapsed - Double(k) * each) / each
        let open = 0.85 * VowelOpening.maxOpen(syllables[k]) * sin(.pi * phase)
        return open < 0.08 ? .closed : MouthShape(mouth: syllables[k], open: open)
    }
}

/// What feeds her mouth right now.
public enum VoiceSource: String, Sendable, Equatable {
    case none, pcm, words
}

/// The feed. Times (`at:`) are seconds on one monotonic clock (the players use Date.timeIntervalSinceReferenceDate);
/// `played` is the player's play position in seconds, nil when it cannot say (then the time since `playing` is used).
public struct VoiceFeed: Sendable, Equatable {
    public private(set) var source = VoiceSource.none
    public private(set) var track: MouthTrack
    /// Seconds of PCM appended so far (the track's own clock).
    public private(set) var appended: TimeInterval = 0
    /// When playback started, for a player that cannot report its position.
    public private(set) var startedAt: TimeInterval?
    private let profile: LipSyncProfile

    // The system voice's current word.
    private var word: [AliveMouth] = []
    private var wordStart: TimeInterval = 0
    private var wordDuration: TimeInterval = 0
    private var sentenceEnded = false
    private var nods: [TimeInterval] = []

    public init(profile: LipSyncProfile = .default) {
        self.profile = profile
        track = MouthTrack(profile: profile)
    }

    // MARK: PCM

    /// A new reply or clip of her voice starts (`nod`: it is a spoken note starting, she nods as it does).
    public mutating func beginPCM(at t: TimeInterval, nod: Bool = true) {
        track = MouthTrack(profile: profile)
        appended = 0
        startedAt = nil
        source = .pcm
        word = []
        if nod { nods.append(t) }
    }

    public mutating func append(pcm16 chunk: Data) {
        if source != .pcm { beginPCM(at: 0, nod: false) }
        track.append(pcm16: chunk)
        appended += Double(chunk.count / 2) / LipSyncAnalyzer.sampleRate
    }

    public mutating func append(samples: [Int16]) {
        if source != .pcm { beginPCM(at: 0, nod: false) }
        track.append(samples: samples)
        appended += Double(samples.count) / LipSyncAnalyzer.sampleRate
    }

    /// The player ran dry and kept its clock (a gap between sentences): pad with silence up to `played`, so the
    /// next chunk's mouth lines up with when it is heard.
    public mutating func align(toPlayed played: TimeInterval) {
        guard source == .pcm, played > appended else { return }
        append(samples: [Int16](repeating: 0, count: Int((played - appended) * LipSyncAnalyzer.sampleRate)))
    }

    /// Playback started at `t` (for a player that cannot report its position).
    public mutating func playing(since t: TimeInterval) {
        if startedAt == nil { startedAt = t }
    }

    /// All of the reply's audio is in.
    public mutating func finishPCM() { track.finish() }

    /// Seconds of PCM in the track.
    public var pcmDuration: TimeInterval { appended }

    // MARK: system voice

    /// The system voice starts an utterance (a spoken note: she nods).
    public mutating func beginWords(at t: TimeInterval) {
        if source == .pcm { track = MouthTrack(profile: profile); appended = 0; startedAt = nil }
        source = .words
        word = []
        sentenceEnded = false
        nods.append(t)
    }

    /// The synthesizer starts `text` at `t`. `endsSentence`: the word is followed by . ? or ! in the utterance.
    /// A word that starts after a sentence ended: she nods as the new sentence starts.
    public mutating func word(_ text: String, at t: TimeInterval, rate: Double = WordMouth.defaultRate, endsSentence: Bool = false) {
        if source != .words { beginWords(at: t) }
        if sentenceEnded { nods.append(t) }
        word = WordMouth.syllables(of: text)
        wordStart = t
        wordDuration = WordMouth.duration(of: text, rate: rate)
        sentenceEnded = endsSentence
    }

    /// The synthesizer paused: the mouth closes, she is still talking.
    public mutating func pauseWords() { word = [] }

    // MARK: end

    /// Her audio ended by itself at `t` (the player finished, the synthesizer finished): she stops talking. Her last
    /// sentence has ended, so she nods.
    public mutating func end(at t: TimeInterval) {
        guard source != .none else { return }
        if source == .words { nods.append(t) }   // the PCM path's end nod comes from AliveHead (speech went quiet)
        clear()
    }

    /// Stopped (Stop, a new turn, Delete All): she stops talking, no nod.
    public mutating func stop() { clear() }

    private mutating func clear() {
        source = .none
        track = MouthTrack(profile: profile)
        appended = 0
        startedAt = nil
        word = []
        sentenceEnded = false
    }

    // MARK: reading

    /// Nods due since the last call (times as given). The face nods once for the newest.
    public mutating func takeNods() -> [TimeInterval] {
        defer { nods = [] }
        return nods
    }

    /// She is talking: any of her audio is playing (PCM with a play position or a start, or the system voice).
    public func speaking(played: TimeInterval?) -> Bool {
        switch source {
        case .none: false
        case .words: true
        case .pcm: played != nil || startedAt != nil
        }
    }

    /// Her mouth at `t`; nil when nothing she plays can say (no source, or PCM with no position and no start).
    /// `latency`: the sound leaves the speaker this much later than the player's position says.
    public func shape(at t: TimeInterval, played: TimeInterval?, latency: TimeInterval = 0) -> MouthShape? {
        switch source {
        case .none:
            return nil
        case .words:
            return WordMouth.shape(word, duration: wordDuration, elapsed: t - wordStart)
        case .pcm:
            guard let position = played ?? startedAt.map({ t - $0 }), !track.keyframes.isEmpty else { return nil }
            return track.shape(at: position - latency)
        }
    }

    // MARK: audio files

    /// Any clip's samples as the analyser's 24 kHz PCM16: linear interpolation from `rate` (an hourly clip file may
    /// be at another rate). Samples are -1...1.
    public static func resample(_ samples: [Float], from rate: Double) -> [Int16] {
        guard rate > 0, !samples.isEmpty else { return [] }
        func pcm(_ v: Float) -> Int16 { Int16(max(-32_768, min(32_767, (Double(v) * 32_768).rounded()))) }
        if abs(rate - LipSyncAnalyzer.sampleRate) < 0.5 { return samples.map(pcm) }
        let step = rate / LipSyncAnalyzer.sampleRate
        let count = Int(Double(samples.count) / step)
        var out = [Int16]()
        out.reserveCapacity(count)
        for k in 0..<count {
            let x = Double(k) * step
            let i = Int(x)
            let f = Float(x - Double(i))
            let a = samples[min(i, samples.count - 1)]
            let b = samples[min(i + 1, samples.count - 1)]
            out.append(pcm(a + (b - a) * f))
        }
        return out
    }

    /// The position to read a whole-clip player at: its own position while it moves; the time since it started when
    /// its clock stands still (a simulator with no audio device: not measured on one); nil once the clip is over
    /// (`duration` plus a second of grace) or it is not playing.
    public static func clipPosition(isPlaying: Bool, currentTime: TimeInterval, started: TimeInterval, now: TimeInterval,
                                    duration: TimeInterval) -> TimeInterval? {
        guard isPlaying else { return nil }
        let wall = now - started
        if wall > duration + 1 { return nil }
        return currentTime > 0 ? currentTime : wall
    }
}

/// Made-up speech for tests and the DEBUG launch switches (never her voice, D-009): a 150 Hz buzz with a few
/// harmonics, in syllables `on` seconds long separated by `off` seconds of silence. 24 kHz PCM16.
public enum MadeUpSpeech {
    /// The UI tests' clip (ArtProof mouth tests, DEBUG `-AmikaUITestMouth*`): 38 syllables, about 21 s, so a test that
    /// takes a screenshot a second still samples it while it plays. The UI tests wait this long plus a margin for it
    /// to end (they cannot import AmikaCore: keep `MouthProof.clipSeconds` in AmikaWatchUITests/AmikaPhoneUITests).
    public static let uiTestSyllables = 38
    /// Four streamed sentences of 10 syllables (about 22 s).
    public static let uiTestSentences = 4
    /// The UI tests' audio: long syllables, short gaps, so most screenshots land on an open mouth (the analysed mouth
    /// closes in each 0.2 s gap: VoiceFeedTests).
    public static func uiTestClip(syllables count: Int) -> Data {
        data(syllables(count, on: 0.35, off: 0.2))
    }
    /// The system-voice line for the same tests: made-up words, no names (D-009), about 20 s at the default rate.
    public static let uiTestLine = Array(repeating: "Mama made a banana pie at nine, and Papa ate a potato at noon.", count: 4)
        .joined(separator: " ")

    public static func syllables(_ count: Int, on: TimeInterval = 0.22, off: TimeInterval = 0.3,
                                 lead: TimeInterval = 0.1, level: Double = 0.35) -> [Int16] {
        let rate = LipSyncAnalyzer.sampleRate
        var out = [Int16](repeating: 0, count: Int(lead * rate))
        let n = Int(on * rate)
        for _ in 0..<count {
            for k in 0..<n {
                let t = Double(k) / rate
                let env = sin(.pi * Double(k) / Double(n))
                let buzz = 0.6 * sin(2 * .pi * 150 * t) + 0.25 * sin(2 * .pi * 750 * t) + 0.15 * sin(2 * .pi * 1_200 * t)
                out.append(Int16(max(-32_767, min(32_767, buzz * env * level * 32_767))))
            }
            out += [Int16](repeating: 0, count: Int(off * rate))
        }
        return out
    }

    /// Little-endian bytes of `samples` (what the Bridge sends, what WAV.wrap takes).
    public static func data(_ samples: [Int16]) -> Data {
        var d = Data(capacity: samples.count * 2)
        for s in samples {
            let u = UInt16(bitPattern: s)
            d.append(UInt8(u & 0xFF))
            d.append(UInt8(u >> 8))
        }
        return d
    }
}

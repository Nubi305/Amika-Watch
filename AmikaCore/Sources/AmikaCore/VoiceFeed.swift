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

/// The system voice's whole utterance, planned word by word from its text and rate before it is heard: each word's
/// syllables, start and length (WordMouth), with a short gap between words and a longer one after , ; : and . ? !
/// The synthesizer's word callbacks re-anchor the plan to when each word is really heard; between callbacks (or if
/// they stop coming, as on the CI simulators: art-proof run 47296636810, the Watch's mouth opened once and stayed
/// shut while the synthesizer still said it was speaking) the mouth goes on along the plan, and closes at its end.
public struct WordPlan: Sendable, Equatable {
    public struct Entry: Sendable, Equatable {
        /// UTF-16 offset of the word in the utterance (what AVSpeechSynthesizer's character range gives).
        public var location: Int
        public var text: String
        public var syllables: [AliveMouth]
        /// Seconds from the utterance's start.
        public var start: TimeInterval
        public var duration: TimeInterval
        public var endsSentence: Bool
    }

    public static let wordGap: TimeInterval = 0.05
    public static let clauseGap: TimeInterval = 0.2
    public static let sentenceGap: TimeInterval = 0.4

    public private(set) var entries: [Entry] = []

    public init(_ text: String, rate: Double = WordMouth.defaultRate) {
        let speed = min(2.5, max(0.4, rate / WordMouth.defaultRate))
        let units = Array(text.utf16)
        func isSpace(_ c: UInt16) -> Bool { c == 0x20 || c == 0x0A || c == 0x09 || c == 0x0D || c == 0xA0 }
        var k = 0
        var t: TimeInterval = 0
        while k < units.count {
            while k < units.count, isSpace(units[k]) { k += 1 }
            guard k < units.count else { break }
            let from = k
            while k < units.count, !isSpace(units[k]) { k += 1 }
            let raw = String(decoding: units[from..<k], as: UTF16.self)
            let last = raw.last
            let sentence = last == "." || last == "?" || last == "!" || last == "…"
            let clause = last == "," || last == ";" || last == ":"
            let word = raw.trimmingCharacters(in: .punctuationCharacters)
            let syllables = WordMouth.syllables(of: word)
            let duration = WordMouth.duration(of: word, rate: rate)
            entries.append(Entry(location: from, text: word, syllables: syllables, start: t, duration: duration,
                                 endsSentence: sentence))
            t += duration + (sentence ? Self.sentenceGap : clause ? Self.clauseGap : Self.wordGap) / speed
        }
    }

    /// Seconds the whole utterance takes by the plan.
    public var duration: TimeInterval { entries.last.map { $0.start + $0.duration } ?? 0 }

    public func index(ofLocation location: Int) -> Int? { entries.firstIndex { $0.location == location } }

    /// The mouth `elapsed` seconds into the plan.
    public func shape(at elapsed: TimeInterval) -> MouthShape {
        guard let e = entries.last(where: { $0.start <= elapsed }) else { return .closed }
        return WordMouth.shape(e.syllables, duration: e.duration, elapsed: elapsed - e.start)
    }
}

/// Where a whole-clip player (AVAudioPlayer) is, for her mouth. Its own clock while that moves in step with real time
/// (within `trust`, as on a device); else the time since its last good reading (a clock that stalls or races: on the
/// CI simulators, art-proof run 47296636810, the hourly clip's mouth sat closed for most of the clip). nil while it
/// is not playing, and once the clip is over by the wall clock.
public struct ClipClock: Sendable, Equatable {
    public static let trust: TimeInterval = 0.3
    public let duration: TimeInterval
    private var anchorWall: TimeInterval?
    private var anchorPosition: TimeInterval = 0

    public init(duration: TimeInterval) { self.duration = duration }

    public mutating func position(isPlaying: Bool, currentTime: TimeInterval, now: TimeInterval) -> TimeInterval? {
        guard isPlaying else {
            anchorWall = nil   // paused or over: a resume starts again from the player's own position
            return nil
        }
        guard let wall = anchorWall else {
            anchorWall = now
            anchorPosition = currentTime
            return currentTime
        }
        // The anchor stays where the play began: re-anchoring on each agreeing read would let a stalled clock, read
        // every frame, always agree with itself.
        let predicted = anchorPosition + (now - wall)
        if abs(currentTime - predicted) < Self.trust { return currentTime }
        return predicted > duration + Self.trust ? nil : predicted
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
    // The system voice's whole utterance (WordPlan) and when its start is heard; nil plan: callbacks only.
    private var plan: WordPlan?
    private var planText: String?
    /// The synthesizer said the planned utterance started (didStart): a second start is a new utterance.
    private var planHeard = false
    private var planStart: TimeInterval = 0
    private var wordsPaused = false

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

    /// The system voice starts an utterance (a spoken note: she nods). With its `text` the whole utterance is planned
    /// (WordPlan) and the mouth follows the plan from `t`; each word callback re-anchors it.
    public mutating func beginWords(at t: TimeInterval, text: String? = nil, rate: Double = WordMouth.defaultRate) {
        if source == .pcm { track = MouthTrack(profile: profile); appended = 0; startedAt = nil }
        source = .words
        word = []
        sentenceEnded = false
        wordsPaused = false
        plan = text.map { WordPlan($0, rate: rate) }
        planText = text
        planHeard = false
        planStart = t
        nods.append(t)
    }

    /// The synthesizer says it started `text` at `t` (didStart). The utterance planned at `speak` and not yet heard:
    /// its plan starts now, no second nod. Anything else: a new utterance (beginWords).
    public mutating func startWords(at t: TimeInterval, text: String, rate: Double = WordMouth.defaultRate) {
        if source == .words, !planHeard, planText == text, plan != nil {
            planHeard = true
            planStart = t
            return
        }
        beginWords(at: t, text: text, rate: rate)
        planHeard = true
    }

    /// The synthesizer starts `text` at `t`. `endsSentence`: the word is followed by . ? or ! in the utterance.
    /// `location`: its UTF-16 offset in the utterance; a planned word there re-anchors the plan to `t`.
    /// A word that starts after a sentence ended: she nods as the new sentence starts.
    public mutating func word(_ text: String, at t: TimeInterval, rate: Double = WordMouth.defaultRate, endsSentence: Bool = false,
                              location: Int? = nil) {
        if source != .words { beginWords(at: t) }
        if sentenceEnded { nods.append(t) }
        wordsPaused = false
        word = WordMouth.syllables(of: text)
        wordStart = t
        wordDuration = WordMouth.duration(of: text, rate: rate)
        sentenceEnded = endsSentence
        if let plan, let location, let k = plan.index(ofLocation: location) {
            planStart = t - plan.entries[k].start
        }
    }

    /// The synthesizer paused: the mouth closes, she is still talking, until the next word or `continueWords`.
    public mutating func pauseWords() {
        word = []
        wordsPaused = true
    }

    /// The synthesizer continues after a pause at `t`: the plan goes on from where it was paused.
    public mutating func continueWords(at t: TimeInterval, pausedAt: TimeInterval) {
        guard wordsPaused else { return }
        wordsPaused = false
        planStart += max(0, t - pausedAt)
    }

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
        plan = nil
        planText = nil
        planHeard = false
        wordsPaused = false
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

    /// How far her mouth runs ahead of the sound you hear (MOTION_SPEC: the mouth moves 100-300 ms before the voice,
    /// Chandrasekaran 2009). Her PCM is analysed before it plays, so the mouth reads the track this far ahead of what
    /// leaves the speaker. The system voice's words come from its callbacks as they are spoken and get no lead.
    public static let mouthLead: TimeInterval = 0.15

    /// Her mouth at `t`; nil when nothing she plays can say (no source, or PCM with no position and no start).
    /// `latency`: the sound leaves the speaker this much later than the player's position says.
    public func shape(at t: TimeInterval, played: TimeInterval?, latency: TimeInterval = 0) -> MouthShape? {
        switch source {
        case .none:
            return nil
        case .words:
            if wordsPaused { return .closed }
            // The word being said, by its callback; between words and after the callbacks stop, the plan.
            let current = WordMouth.shape(word, duration: wordDuration, elapsed: t - wordStart)
            if current != .closed { return current }
            return plan?.shape(at: t - planStart) ?? .closed
        case .pcm:
            guard let position = played ?? startedAt.map({ t - $0 }), !track.keyframes.isEmpty else { return nil }
            return track.shape(at: position - latency + Self.mouthLead)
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

}

/// Made-up speech for tests and the DEBUG launch switches (never her voice, D-009): a 150 Hz buzz with a few
/// harmonics, in syllables `on` seconds long separated by `off` seconds of silence. 24 kHz PCM16.
public enum MadeUpSpeech {
    /// The UI tests' clip (ArtProof mouth tests, DEBUG `-AmikaUITestMouth*`): 38 syllables, about 21 s, so a test that
    /// takes a screenshot a second still samples it while it plays. The UI tests wait this long plus a margin for it
    /// to end (they cannot import AmikaCore: keep `MouthProof.clipSeconds` in AmikaWatchUITests/AmikaPhoneUITests).
    public static let uiTestSyllables = 38
    /// The UI tests' audio: long syllables, short gaps, so most screenshots land on an open mouth (the analysed mouth
    /// closes in each 0.2 s gap: VoiceFeedTests).
    public static func uiTestClip(syllables count: Int) -> Data {
        data(syllables(count, on: 0.35, off: 0.2))
    }
    /// The system-voice line for the same tests: made-up words, no names (D-009), about 20 s at the default rate.
    public static let uiTestLine = line(times: 4)

    /// The iPhone's: its looks are full-screen captures (1,960,956 px), slower than the Watch's, and in art-proof
    /// run 47307288930 its 10 looks outlasted 4 sentences and the 4-times line (she was idle from look 5 and from
    /// look 3). Ten sentences (about 56 s) and the line 12 times (about 60 s by WordPlan) cover them with margin.
    public static let uiTestPhoneSentences = 10
    public static let uiTestPhoneLine = line(times: 12)

    /// What each of those sentences says, for her body (VoiceBodyUITests): as many syllables as its clip has.
    public static let uiTestSentence = "Mama made a banana pie at nine."

    static func line(times: Int) -> String {
        Array(repeating: "Mama made a banana pie at nine, and Papa ate a potato at noon.", count: times).joined(separator: " ")
    }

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

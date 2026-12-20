import Foundation

// The Watch mic loop's small decisions (docs/REUSE.md section 1 item 6). The ideas come from a shipped open-source
// Watch voice loop (Apache-2.0); no code was copied, so no header is needed. Written for Swift 6 from scratch:
// - a 0.3 s stop tail, so the last word isn't cut;
// - a clean stop on an audio interruption or a lost route;
// - a level meter held still for the first second (mic warm-up noise);
// - the iPhone telling the Watch that speech has ended (WC `speech_ended`).

public enum MicStop {
    /// Recording continues this long after "send" (finger up, tap, silence), so the last word reaches the iPhone.
    public static let tail: TimeInterval = 0.3
}

/// Voice activity on 16-bit PCM: a level for the meter, and "speech ended" after 1.5 s of silence following speech
/// (spec 4.6 VAD). Time is the caller's: wall clock on the Watch, audio time on the iPhone.
public struct VoiceActivity: Sendable, Equatable {
    /// Peak above this (16-bit) is voice.
    public static let voicePeak: Int32 = 1_500
    public static let silenceToEnd: TimeInterval = 1.5
    /// The meter shows nothing for this long after the mic starts: its first samples are warm-up noise.
    public static let meterWarmUp: TimeInterval = 1.0
    /// A peak at this level fills the meter.
    public static let fullScalePeak: Int32 = 12_000

    /// A provisional end (docs/briefs/listen-ahead.md): after this much silence following speech her ears and mind may
    /// start on the clip so far, while she speaks only at the confirmed end (`silenceToEnd`, then `MicStop.tail`).
    public static let pauseToGuess: TimeInterval = 0.5

    public let startedAt: TimeInterval
    /// The provisional end's silence; `pauseToGuess` unless a measurement sets another.
    public let guessAfter: TimeInterval
    /// The quiet that ends speech here; `silenceToEnd` unless another decides first. The Watch's recorder starts
    /// every turn at `silenceToEnd` and waits TurnEnd.silenceCap only once the iPhone says, for that turn, that it
    /// judges the end by meaning (`turn_judged`, `iPhoneJudges()`; review-53 MUST 1): a phone without Smart Turn never
    /// makes the Watch slower.
    public private(set) var endAfter: TimeInterval
    public private(set) var heardVoice = false
    /// The end each pause starts from (endAfter returns to it with voice).
    private var baseEnd: TimeInterval
    private var lastVoiceAt: TimeInterval
    private var guessedThisPause = false

    public init(startedAt: TimeInterval, guessAfter: TimeInterval = VoiceActivity.pauseToGuess,
                endAfter: TimeInterval = VoiceActivity.silenceToEnd) {
        self.startedAt = startedAt
        self.guessAfter = guessAfter
        self.endAfter = endAfter
        baseEnd = endAfter
        lastVoiceAt = startedAt
    }

    /// The iPhone judges this turn's end by meaning (`turn_judged`): the Watch's own end becomes only the cap, so it
    /// never cuts a pause the iPhone kept open. Never shorter than the end already set.
    public mutating func iPhoneJudges() {
        baseEnd = max(baseEnd, TurnEnd.silenceCap)
        endAfter = max(endAfter, baseEnd)
    }

    /// review-53 option (c): the iPhone heard this pause's words stop mid-thought (`pause_held`). Holds the pause now
    /// under way to ThoughtEnd.midThoughtAfter; nothing when no pause is under way (voice since: it is over).
    public mutating func holdThisPause(at time: TimeInterval) {
        guard heardVoice, time - lastVoiceAt >= Self.pauseToGuess - 1e-9 else { return }
        endAfter = max(endAfter, ThoughtEnd.midThoughtAfter)
    }

    /// review-53 option (c) (ThoughtEnd): the quiet that ends the pause now under way, from the words heard up to it.
    public mutating func endThisPause(after seconds: TimeInterval) {
        endAfter = seconds
    }

    public struct Reading: Sendable, Equatable {
        /// 0...1 for the meter; 0 during the warm-up.
        public var level: Double
        /// True once per stretch of speech, when 1.5 s of silence follows it.
        public var speechEnded: Bool
        /// True once per pause after speech, when `guessAfter` of silence follows it: the provisional end.
        public var pauseGuessed: Bool
        /// This reading is voice.
        public var voiced: Bool

        /// Public: the Watch app builds one (the memberwise init would be internal to AmikaCore).
        public init(level: Double, speechEnded: Bool, pauseGuessed: Bool = false, voiced: Bool = false) {
            self.level = level
            self.speechEnded = speechEnded
            self.pauseGuessed = pauseGuessed
            self.voiced = voiced
        }
    }

    public mutating func feed(peak: Int32, at time: TimeInterval) -> Reading {
        let level = time - startedAt < Self.meterWarmUp ? 0 : min(1, Double(max(0, peak)) / Double(Self.fullScalePeak))
        if peak > Self.voicePeak {
            heardVoice = true
            lastVoiceAt = time
            endAfter = baseEnd  // a held pause is over
            guessedThisPause = false
            return Reading(level: level, speechEnded: false, voiced: true)
        }
        var guessed = false
        if heardVoice, !guessedThisPause, time - lastVoiceAt >= guessAfter - 1e-9 {  // audio time adds up in float steps
            guessedThisPause = true
            guessed = true
        }
        if heardVoice, time - lastVoiceAt >= endAfter {
            heardVoice = false
            guessedThisPause = false
            return Reading(level: level, speechEnded: true, pauseGuessed: guessed)
        }
        return Reading(level: level, speechEnded: false, pauseGuessed: guessed)
    }

    /// The loudest sample of little-endian 16-bit PCM. Each sample is read unaligned: a Data slice keeps its parent's
    /// storage, so one that starts at an odd byte has its samples at odd addresses, where binding the bytes as Int16
    /// was undefined behaviour. An odd last byte (half a sample) is left out, never read past.
    public static func peak(ofPCM16 data: Data) -> Int32 {
        var peak: Int32 = 0
        data.withUnsafeBytes { raw in
            for i in 0..<raw.count / 2 {
                let sample = Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self))
                peak = max(peak, abs(Int32(sample)))
            }
        }
        return peak
    }
}

/// The iPhone's view of one Watch turn's audio: tells the Watch, once, that the speaker has stopped. Chunks are fed in
/// index order (a gap waits for the missing chunk); time is audio time, so the answer doesn't depend on delivery speed.
/// Unjudged (no end-of-turn model on this phone): after 1.5 s of quiet, as before. Judged (voice-turns): TurnEnd asks
/// at each 0.2 s pause (`Step.ask` with the turn's last 8 s), and the answer (`verdict`) or the 2 s cap ends it.
/// With a speech model (`listens` set and a model given to `steps`), voice is Silero's probability per 32 ms window
/// through SpeechHysteresis instead of one peak threshold per 0.05 s slice (take 3 of the take sheets).
public struct PhoneSpeechEnd: Sendable, Equatable {
    /// Audio time is cut into slices this long, so a 0.2 s WC chunk gives several readings.
    public static let slice: TimeInterval = 0.05
    /// The judge hears at most this much of the turn, its end (Smart Turn's 8 s window).
    public static let judgeWindow: TimeInterval = 8

    public enum Step: Sendable, Equatable {
        /// Ask the end-of-turn model about this audio (16-bit PCM at `sampleRate`, the turn's last 8 s), then call
        /// `verdict(pause:probability:)`.
        case ask(pause: Int, pcm: Data, sampleRate: Int)
        /// Tell the Watch now (`speech_ended`); once per turn.
        case announce(byMeaning: Bool)
        /// review-53 option (c): transcribe this audio (the turn so far, its last `wordsWindow`), then call
        /// `words(pause:heard:)`; a true answer means tell the Watch to hold this pause (`pause_held`).
        case hear(pause: Int, pcm: Data, sampleRate: Int)
    }

    /// The words are heard from at most this much of the turn, its end.
    public static let wordsWindow: TimeInterval = 30

    private var turnEnd: TurnEnd
    private var nextIndex = 0
    private var waiting: [Int: Data] = [:]
    private var audioTime: TimeInterval = 0
    /// The turn's audio so far, its last `judgeWindow` only (judged turns).
    private var heard = Data()
    public private(set) var announced = false
    /// Voice by speech probability (nil: the peak rule).
    private var hysteresis: SpeechHysteresis?
    private var sileroState = SileroState()
    private var sileroContext = [Float](repeating: 0, count: SpeechGate.context)
    /// Samples not yet in a whole 32 ms window.
    private var unframed: [Int16] = []
    /// Windows the model could not read (each fell back to the peak rule).
    public private(set) var modelErrors = 0

    /// The hysteresis for the iPhone's end of turn: Silero's preset, and a pause never ends speech by itself (the
    /// turn's end is TurnEnd's: the judge or the cap).
    public static let listening = SpeechHysteresis.Config(minSilence: nil)
    /// With voice by Silero, the judge is asked after this much quiet: Silero hears speech end about 60 ms after the
    /// peak rule does (pause set median), so the ask comes sooner. Chosen with `listeningDoneAbove` on am_michael and
    /// am_adam only (the shortest ask, then the lowest threshold, with at most 2 cuts and no early start there), and
    /// judged on bm_george and bf_emma (docs/research/VOICE_TURNS_2026-12.md).
    public static let listeningAsksAfter: TimeInterval = 0.15
    /// P(done) above this ends a turn heard through Silero.
    public static let listeningDoneAbove: Double = 0.98

    /// The iPhone's end of one Watch turn: by meaning when it has the end-of-turn model; with Silero too, voice by
    /// its probability and the thresholds chosen for it. Silero without the judge would end turns about 60 ms later
    /// than the peak rule, so it is used only with the judge.
    /// `hearsWords` (unjudged only): option (c), the words at each pause set its end (ThoughtEnd).
    public static func forTurn(judged: Bool, hearsSpeech: Bool, hearsWords: Bool = false) -> PhoneSpeechEnd {
        guard judged, hearsSpeech else { return PhoneSpeechEnd(judged: judged, hearsWords: hearsWords) }
        return PhoneSpeechEnd(judged: true, doneAbove: listeningDoneAbove, listens: listening, asksAfter: listeningAsksAfter)
    }

    public init(judged: Bool = false, doneAbove: Double = TurnEnd.doneAbove, listens: SpeechHysteresis.Config? = nil,
                asksAfter: TimeInterval = TurnEnd.askAfter, hearsWords: Bool = false) {
        turnEnd = TurnEnd(judged: judged, doneAbove: doneAbove, asksAfter: asksAfter, hearsWords: hearsWords)
        hysteresis = listens.map { SpeechHysteresis(config: $0) }
    }

    public var judged: Bool { turnEnd.judged }

    /// Returns true exactly once: when speech has ended in the audio received so far (the unjudged rule; a judged
    /// turn's asks are dropped here, so use `steps`).
    public mutating func add(index: Int, data: Data, sampleRate: Int = AudioFormat.uploadSampleRate) -> Bool {
        steps(index: index, data: data, sampleRate: sampleRate).contains { if case .announce = $0 { true } else { false } }
    }

    /// One Watch chunk (any order). `herVoicePlaying`: her voice is playing now, so nothing is asked. `speech`: Silero
    /// (32 ms windows at 16 kHz), used when this turn `listens`; without it, or at another rate, the peak rule.
    public mutating func steps(index: Int, data: Data, sampleRate: Int = AudioFormat.uploadSampleRate,
                               herVoicePlaying: Bool = false, speech: (any SpeechProbabilityModel)? = nil) -> [Step] {
        guard !announced, index >= nextIndex else { return [] }
        waiting[index] = data
        var out: [Step] = []
        let bytesPerSlice = Int(Double(sampleRate) * Self.slice) * 2
        let useModel = hysteresis != nil && speech != nil && sampleRate == SpeechGate.sampleRate
        while let chunk = waiting.removeValue(forKey: nextIndex) {
            nextIndex += 1
            if useModel, let speech {
                if hear(chunk, model: speech, sampleRate: sampleRate, herVoicePlaying: herVoicePlaying, into: &out) {
                    return out
                }
                continue
            }
            var offset = 0
            while offset < chunk.count {
                let piece = chunk.subdata(in: offset..<min(chunk.count, offset + bytesPerSlice))
                offset += bytesPerSlice
                let voiced = VoiceActivity.peak(ofPCM16: piece) > VoiceActivity.voicePeak
                if feed(piece, voiced: voiced, sampleRate: sampleRate, herVoicePlaying: herVoicePlaying, into: &out) {
                    return out
                }
            }
        }
        return out
    }

    /// A chunk through Silero and the hysteresis, one 32 ms window at a time (a part window waits for the next
    /// chunk). A window the model cannot read counts by the peak rule. True once the turn is announced.
    private mutating func hear(_ chunk: Data, model: any SpeechProbabilityModel, sampleRate: Int, herVoicePlaying: Bool,
                               into out: inout [Step]) -> Bool {
        chunk.withUnsafeBytes { raw in
            for i in 0..<raw.count / 2 {
                unframed.append(Int16(littleEndian: raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self)))
            }
        }
        let size = SpeechGate.chunk
        var used = 0
        defer { unframed.removeFirst(used) }
        while unframed.count - used >= size {
            let samples = Array(unframed[used..<used + size])
            used += size
            let floats = samples.map { Float($0) / 32_768 }
            let start = audioTime
            let end = start + Double(size) / Double(sampleRate)
            let p: Float
            do {
                p = try model.speechProbability(window: sileroContext + floats, state: &sileroState)
            } catch {
                modelErrors += 1
                p = samples.reduce(Int32(0)) { max($0, abs(Int32($1))) } > VoiceActivity.voicePeak ? 1 : 0
            }
            sileroContext = Array(floats.suffix(SpeechGate.context))
            _ = hysteresis?.feed(probability: p, start: start, end: end)
            let piece = samples.withUnsafeBytes { Data($0) }
            if feed(piece, voiced: hysteresis?.voiced ?? false, sampleRate: sampleRate, herVoicePlaying: herVoicePlaying,
                    into: &out) {
                return true
            }
        }
        return false
    }

    /// One piece of audio (a slice or a window), voice or not, through TurnEnd. True once the turn is announced.
    private mutating func feed(_ piece: Data, voiced: Bool, sampleRate: Int, herVoicePlaying: Bool,
                               into out: inout [Step]) -> Bool {
        audioTime += Double(piece.count / 2) / Double(sampleRate)
        if turnEnd.judged || turnEnd.hearsWords {
            let keep = Int(Double(sampleRate) * (turnEnd.judged ? Self.judgeWindow : Self.wordsWindow)) * 2
            heard.append(piece)
            if heard.count > keep { heard = Data(heard.suffix(keep)) }
        }
        for action in turnEnd.feed(voiced: voiced, at: audioTime, herVoicePlaying: herVoicePlaying) {
            switch action {
            case .ask(let pause, _):
                out.append(.ask(pause: pause, pcm: heard, sampleRate: sampleRate))
            case .hear(let pause, _):
                out.append(.hear(pause: pause, pcm: heard, sampleRate: sampleRate))
            case .ended(let byMeaning):
                announced = true
                out.append(.announce(byMeaning: byMeaning))
                return true
            }
        }
        return false
    }

    /// The model's answer about `pause`. Returns `.announce` when it ends the turn (stale answers do nothing).
    public mutating func verdict(pause: Int, probability: Double) -> [Step] {
        guard !announced else { return [] }
        guard turnEnd.verdict(pause: pause, probability: probability) == [.ended(byMeaning: true)] else { return [] }
        announced = true
        return [.announce(byMeaning: true)]
    }

    /// The model could not answer: the pause waits for the cap.
    public mutating func noVerdict(pause: Int) { turnEnd.noVerdict(pause: pause) }

    /// review-53 option (c): the words heard up to `pause` (nil: none could be heard). True: they stopped mid-thought,
    /// this pause now ends at 2.0 s here, and the Watch is to hold it too (`pause_held`).
    public mutating func words(pause: Int, heard: String?) -> Bool {
        guard !announced else { return false }
        return turnEnd.words(pause: pause, heard: heard)
    }
}

/// The iPhone's speculative end of one Watch turn (docs/briefs/listen-ahead.md): from the Watch's chunks, in index order
/// and audio time as `PhoneSpeechEnd`, it says when to start her ears and mind on the clip so far (a provisional end,
/// `VoiceActivity.guessAfter` of silence), when to drop that turn because he went on, and, once the Watch's final chunk
/// is in (its confirmed end: 1.5 s of silence and the stop tail), whether to let the standing turn speak or to send the
/// whole clip as before. A dropped turn is followed by the next guess with the whole clip from his first word.
public struct SpeculativeTurn: Sendable, Equatable {
    public enum Action: Sendable, Equatable {
        /// Send chunks 0..<chunks as provisional turn `attempt`: her ears and mind start, her voice is held.
        case start(attempt: Int, chunks: Int)
        /// He went on: close provisional turn `attempt` (the Stop path), leaving nothing of it.
        case drop(attempt: Int)
        /// The end is confirmed with no voice since the guess: turn `attempt` may speak.
        case confirm(attempt: Int)
        /// No provisional turn stands at the confirmed end: send the whole clip, as before.
        case sendWhole
    }

    private var activity: VoiceActivity
    private var nextIndex = 0
    private var waiting: [Int: Data] = [:]
    private var audioTime: TimeInterval = 0
    private var finalIndex: Int?
    public private(set) var attempts = 0
    /// The provisional turn now standing, if any.
    public private(set) var standing: Int?
    public private(set) var finished = false

    public init(guessAfter: TimeInterval = VoiceActivity.pauseToGuess) {
        activity = VoiceActivity(startedAt: 0, guessAfter: guessAfter)
    }

    /// One Watch chunk (any order; a gap waits for the missing chunk). Returns what to do now, in order.
    public mutating func add(index: Int, data: Data, isFinal: Bool,
                             sampleRate: Int = AudioFormat.uploadSampleRate) -> [Action] {
        guard !finished, index >= nextIndex else { return [] }
        if isFinal { finalIndex = index }
        waiting[index] = data
        var actions: [Action] = []
        let bytesPerSlice = Int(Double(sampleRate) * PhoneSpeechEnd.slice) * 2
        while let chunk = waiting.removeValue(forKey: nextIndex) {
            nextIndex += 1
            var offset = 0
            while offset < chunk.count {
                let piece = chunk.subdata(in: offset..<min(chunk.count, offset + bytesPerSlice))
                audioTime += Double(piece.count / 2) / Double(sampleRate)
                offset += bytesPerSlice
                let reading = activity.feed(peak: VoiceActivity.peak(ofPCM16: piece), at: audioTime)
                if reading.voiced, let attempt = standing {
                    actions.append(.drop(attempt: attempt))
                    standing = nil
                }
                if reading.pauseGuessed, standing == nil {
                    attempts += 1
                    standing = attempts
                    actions.append(.start(attempt: attempts, chunks: nextIndex))
                }
            }
            if let last = finalIndex, nextIndex > last {
                finished = true
                actions.append(standing.map { .confirm(attempt: $0) } ?? .sendWhole)
                return actions
            }
        }
        return actions
    }

    /// The iPhone ended the turn by meaning (TurnEnd, voice-turns) before any provisional start: her ears start now on
    /// the clip so far, rather than waiting for the 0.5 s guess or the Watch's last chunk. A standing turn stays.
    public mutating func turnEnded() -> [Action] {
        guard !finished, standing == nil, nextIndex > 0 else { return [] }
        attempts += 1
        standing = attempts
        return [.start(attempt: attempts, chunks: nextIndex)]
    }

    /// Provisional turn `attempt` failed (the Bridge or the network): it no longer stands. At the confirmed end the
    /// whole clip goes as before.
    public mutating func failed(attempt: Int) -> [Action] {
        guard standing == attempt else { return [] }
        standing = nil
        if finished { return [.sendWhole] }
        return []
    }
}

/// What the audio session told us.
public enum AudioDisruption: Sendable, Equatable {
    /// A call, an alarm, Siri: the system took the audio.
    case interruptionBegan
    case interruptionEnded
    /// The device in use went away (AirPods out of the ears or out of range).
    case routeLost
    /// Any other route change (a new device appeared): playback simply moves.
    case routeChanged
}

/// What the Watch does about an audio disruption.
public enum AudioDisruptionAction: Sendable, Equatable {
    case none
    /// The mic was taken mid-turn: end the turn (recorder off, the iPhone told). Nothing restarts by itself.
    case stopListening
    /// Spec 16.4: a call, Siri or a timer interrupting her speech pauses her (TalkMachine .interrupted -> .paused).
    case pauseSpeech
    /// The call is over and she is paused: offer to resume (a tap resumes where she stopped).
    case offerResume
}

/// Spec 16.4 for interruptions. Route loss (AirPods gone mid-speech: "continue on Watch speaker?") belongs to the
/// voice piece's SpeechRouteGuard, so `.routeLost` and `.routeChanged` do nothing here.
public enum AudioDisruptionPolicy {
    /// TalkState.paused's reason while she is interrupted (spec 16.4: show "Paused").
    public static let pausedReason = "Paused"
    public static let resumeHint = "Tap to resume Amika"

    public static func stoppedMessage(_ mode: TalkMode) -> String {
        mode == .holdToTalk ? "Audio interrupted - hold to talk again" : "Audio interrupted - tap to talk again"
    }

    public static func action(for disruption: AudioDisruption, talk: TalkState) -> AudioDisruptionAction {
        switch disruption {
        case .interruptionBegan:
            switch talk {
            case .listening: .stopListening
            case .speaking: .pauseSpeech
            case .idle, .thinking, .replayOffered, .failed, .paused: .none
            }
        case .interruptionEnded:
            if case .paused(let reason) = talk, reason == pausedReason { .offerResume } else { .none }
        case .routeLost, .routeChanged:
            .none  // SpeechRouteGuard (voice piece) owns route loss
        }
    }
}

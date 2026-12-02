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

    public let startedAt: TimeInterval
    public private(set) var heardVoice = false
    private var lastVoiceAt: TimeInterval

    public init(startedAt: TimeInterval) {
        self.startedAt = startedAt
        lastVoiceAt = startedAt
    }

    public struct Reading: Sendable, Equatable {
        /// 0...1 for the meter; 0 during the warm-up.
        public var level: Double
        /// True once per stretch of speech, when 1.5 s of silence follows it.
        public var speechEnded: Bool

        /// Public: the Watch app builds one (the memberwise init would be internal to AmikaCore).
        public init(level: Double, speechEnded: Bool) {
            self.level = level
            self.speechEnded = speechEnded
        }
    }

    public mutating func feed(peak: Int32, at time: TimeInterval) -> Reading {
        let level = time - startedAt < Self.meterWarmUp ? 0 : min(1, Double(max(0, peak)) / Double(Self.fullScalePeak))
        if peak > Self.voicePeak {
            heardVoice = true
            lastVoiceAt = time
            return Reading(level: level, speechEnded: false)
        }
        if heardVoice, time - lastVoiceAt >= Self.silenceToEnd {
            heardVoice = false
            return Reading(level: level, speechEnded: true)
        }
        return Reading(level: level, speechEnded: false)
    }

    /// The loudest sample of little-endian 16-bit PCM.
    public static func peak(ofPCM16 data: Data) -> Int32 {
        var peak: Int32 = 0
        data.withUnsafeBytes { raw in
            for sample in raw.bindMemory(to: Int16.self) { peak = max(peak, abs(Int32(Int16(littleEndian: sample)))) }
        }
        return peak
    }
}

/// The iPhone's view of one Watch turn's audio: tells the Watch, once, that the speaker has stopped. Chunks are fed in
/// index order (a gap waits for the missing chunk); time is audio time, so the answer doesn't depend on delivery speed.
public struct PhoneSpeechEnd: Sendable, Equatable {
    /// Audio time is cut into slices this long, so a 0.2 s WC chunk gives several readings.
    public static let slice: TimeInterval = 0.05

    private var activity = VoiceActivity(startedAt: 0)
    private var nextIndex = 0
    private var waiting: [Int: Data] = [:]
    private var audioTime: TimeInterval = 0
    public private(set) var announced = false

    public init() {}

    /// Returns true exactly once: when speech has ended in the audio received so far.
    public mutating func add(index: Int, data: Data, sampleRate: Int = AudioFormat.uploadSampleRate) -> Bool {
        guard !announced, index >= nextIndex else { return false }
        waiting[index] = data
        while let chunk = waiting.removeValue(forKey: nextIndex) {
            nextIndex += 1
            let bytesPerSlice = Int(Double(sampleRate) * Self.slice) * 2
            var offset = 0
            while offset < chunk.count {
                let piece = chunk.subdata(in: offset..<min(chunk.count, offset + bytesPerSlice))
                audioTime += Double(piece.count / 2) / Double(sampleRate)
                offset += bytesPerSlice
                if activity.feed(peak: VoiceActivity.peak(ofPCM16: piece), at: audioTime).speechEnded {
                    announced = true
                    return true
                }
            }
        }
        return false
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

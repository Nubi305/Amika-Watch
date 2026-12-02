// Voice at :00 follow-up (docs/VOICE.md; spec 13.8, 22.4-d): her Talk replies said on the iPhone while the iPhone is
// the speaker (the Watch on its charger, not paired, no Watch app, or silent for 2 h). The rule is AmikaCore's
// `TalkVoice.phoneSpeaks`; the Watch is told with `TalkReplyChunk.spokenOnPhone` and only shows the text.
// Written on Linux; compiled by the macOS CI. NOT measured: whether iOS lets a backgrounded app (woken by
// WatchConnectivity) start this audio; the `audio` background mode and a mixable session are what Apple requires
// (spike d2).
import AVFoundation
import Foundation
import WatchConnectivity
import AmikaCore

@MainActor
final class PhoneTalkVoice {
    static let shared = PhoneTalkVoice()

    private let voice = PhoneVoice()
    private var queue: [TalkResponse] = []
    private var speaking = false

    /// Who speaks now, from the same inputs as the iPhone's hourly (HourlyClipRenderer).
    static func speaker(now: Date = Date()) -> HourlySpeaker {
        let session = WCSession.default
        let active = WCSession.isSupported() && session.activationState == .activated
        return HourlyRuntime.speaker(watchPaired: active && session.isPaired, watchAppInstalled: active && session.isWatchAppInstalled,
                                     lastReport: HourlyClipRenderer.shared.lastReport, now: now)
    }

    static func phoneSpeaks(settings: AmikaSettings, now: Date = Date()) -> Bool {
        TalkVoice.phoneSpeaks(speaker: speaker(now: now), settings: settings, now: now, calendar: .current)
    }

    /// Says the reply (her audio, else the system voice), one at a time, in arrival order.
    func say(_ reply: TalkResponse, speed: VoiceSpeed) {
        queue.append(reply)
        guard !speaking else { return }
        speaking = true
        Task { @MainActor in
            while !queue.isEmpty {
                let next = queue.removeFirst()
                let activated = activate()
                // Her reply from this speaker must not wake her through this iPhone's own wake mic (review B1).
                PhoneListening.shared.ownVoice(until: Date().timeIntervalSince1970 + AlwaysListeningPolicy().ownVoiceMax)
                await voice.say(text: next.text, audio: next.audio, speed: speed)
                PhoneListening.shared.ownVoice(until: nil)
                if activated { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
            }
            speaking = false
        }
    }

    /// Always Listening's playAndRecord session is left as it is (its mic keeps running); otherwise a spoken-audio
    /// playback session that ducks other audio (mixable, so it may start in the background). True if this activated it.
    private func activate() -> Bool {
        if PhoneListening.shared.isListening { return false }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
            return true
        } catch {
            return false
        }
    }
}

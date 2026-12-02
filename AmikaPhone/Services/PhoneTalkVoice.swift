// Voice at :00 follow-up (docs/VOICE.md; spec 13.8, 22.4-d; D-57): her reply to a Talk turn made on the Watch is said
// on the iPhone only while the Watch is on its charger (the turn says so, else the Watch's last report). The rule is
// AmikaCore's `TalkVoice.phoneSpeaks`; the Watch is told with `TalkReplyChunk.spokenOnPhone` and only shows the text.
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

    /// What each recent Watch turn said about the charger (`WatchContext.charging`), by turn id.
    private var turnCharging: [String: Bool] = [:]
    private var turnOrder: [String] = []

    /// A turn arrived from the Watch: remember whether the Watch said it is on its charger (nil: it did not say).
    func noteTurn(id: String, charging: Bool?) {
        guard let charging else { return }
        if turnCharging[id] == nil { turnOrder.append(id) }
        turnCharging[id] = charging
        while turnOrder.count > 20 { turnCharging[turnOrder.removeFirst()] = nil }
    }

    /// Who plays the hourly now (the iPhone's own hourly rule, HourlyClipRenderer's inputs). Not the Talk rule.
    static func hourlySpeaker(now: Date = Date()) -> HourlySpeaker {
        let session = WCSession.default
        let active = WCSession.isSupported() && session.activationState == .activated
        return HourlyRuntime.speaker(watchPaired: active && session.isPaired, watchAppInstalled: active && session.isWatchAppInstalled,
                                     lastReport: HourlyClipRenderer.shared.lastReport, now: now)
    }

    /// D-57: the reply to a Watch turn is said here only when the Watch is charging; an old report alone never.
    func phoneSpeaks(turnId: String, settings: AmikaSettings, now: Date = Date()) -> Bool {
        TalkVoice.phoneSpeaks(turnCharging: turnCharging[turnId], lastReport: HourlyClipRenderer.shared.lastReport,
                              settings: settings, now: now, calendar: .current)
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
                // A reply can run longer than the cap (60 s): the window is renewed every half cap while she speaks.
                let cap = AlwaysListeningPolicy().ownVoiceMax
                PhoneListening.shared.ownVoice(until: Date().timeIntervalSince1970 + cap, source: .reply)
                let renew = Task { @MainActor in
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(cap / 2))
                        guard !Task.isCancelled else { return }
                        PhoneListening.shared.ownVoice(until: Date().timeIntervalSince1970 + cap, source: .reply)
                    }
                }
                await voice.say(text: next.text, audio: next.audio, speed: speed)
                renew.cancel()
                // Another reply waiting: the next pass renews the window; the last one ends it.
                if queue.isEmpty { PhoneListening.shared.ownVoice(until: nil, source: .reply) }
                if activated { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
            }
            speaking = false
        }
    }

    /// Stop on the Watch (talk_interrupted): she stops here too, and replies still waiting are dropped.
    func stop() {
        queue.removeAll()
        voice.stop()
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

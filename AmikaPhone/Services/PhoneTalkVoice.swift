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
    private var queue = PhoneReplyQueue<TalkResponse>()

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
    /// A turn made on this iPhone (`origin`): the iPhone says it, whatever the Watch is doing.
    func phoneSpeaks(turnId: String, origin: TurnOrigin = .watch, isError: Bool = false, settings: AmikaSettings, now: Date = Date()) -> Bool {
        TalkVoice.phoneSpeaks(origin: origin, isError: isError, turnCharging: turnCharging[turnId], lastReport: HourlyClipRenderer.shared.lastReport,
                              settings: settings, now: now, calendar: .current)
    }

    /// Says the reply to turn `turnId` (her audio, else the system voice), one at a time, in arrival order
    /// (AmikaCore `PhoneReplyQueue`).
    func say(_ reply: TalkResponse, turnId: String, speed: VoiceSpeed) {
        guard queue.add(reply, turnId: turnId) else { return }
        Task { @MainActor in
            let cap = AlwaysListeningPolicy().ownVoiceMax
            while let next = queue.next() {
                let activated = activate()
                // Her reply from this speaker must not wake her through this iPhone's own wake mic (D-56). A reply
                // can run longer than the cap (60 s): the window is reported again while she speaks.
                PhoneListening.shared.ownVoice(until: Date().timeIntervalSince1970 + cap, source: .reply)
                let renew = Task { @MainActor in
                    while !Task.isCancelled {
                        try? await Task.sleep(for: .seconds(PhoneReplyQueue<TalkResponse>.renewEvery(cap: cap)))
                        guard !Task.isCancelled else { return }
                        PhoneListening.shared.ownVoice(until: Date().timeIntervalSince1970 + cap, source: .reply)
                    }
                }
                await voice.say(text: next.text, audio: next.audio, speed: speed)
                renew.cancel()
                // Another reply waiting: the next pass renews the window; the last one ends it.
                if queue.waiting.isEmpty { PhoneListening.shared.ownVoice(until: nil, source: .reply) }
                if activated { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
            }
        }
    }

    /// Stop on the Watch (talk_interrupted) for turn `turnId`: that turn's waiting replies are dropped, and she stops
    /// here only if it is that turn she is saying. A late Stop for an older turn changes nothing.
    func stop(turnId: String) {
        if queue.stop(turnId: turnId) { voice.stop() }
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

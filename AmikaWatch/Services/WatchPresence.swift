// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// Presence on the Watch (docs/PRESENCE.md): her acknowledgment clips the iPhone hands over (PresenceWire.clip, hash
// checked), the pace the iPhone measures (PresenceWire.pace: BrainSpeed lives on the iPhone, no second store), and
// one clip within half a second of his message on a Watch turn whose reply the Watch speaks (D-57). Spoken turns
// get only "Mm." or the breath (Presence.choose). The clip fades when her first audio arrives. Nothing about his
// words is kept: a typed message is read once by the rule and dropped.
import Foundation
import WatchKit
import AmikaCore

@MainActor
final class WatchPresence {
    static let shared = WatchPresence()

    private let player = PresencePlayer()
    private(set) var clips: [PresenceClip] = PresenceFiles.kept()
    /// The last choice, for the Debug row and the Lab.
    private(set) var lastChoice: PresenceChoice?
    private var last: PresenceClipID?
    private var stoppedLast = false
    private var listeningSince: Date?
    private var heardAudio = false

    private static let paceKey = "amika.presence.pace"

    /// The iPhone's last word on her pace. None yet: a first turn (no clip) and not fast.
    private var pace: (fast: Bool, settled: Bool) {
        let d = UserDefaults.standard.dictionary(forKey: Self.paceKey) ?? [:]
        return (d["fast"] as? Bool ?? false, d["settled"] as? Bool ?? false)
    }

    // MARK: - from the iPhone

    /// WatchConnectivity file (off the main actor; the file is gone when the delegate returns): keep it now.
    nonisolated static func receivedFile(_ url: URL, metadata: [String: Any]) -> Bool {
        guard case .clip(let clip)? = PresenceWire(dictionary: metadata) else { return false }
        if PresenceFiles.keepIncoming(url, as: clip) {
            Task { @MainActor in WatchPresence.shared.kept(clip) }
        }
        return true
    }

    private func kept(_ clip: PresenceClip) {
        var list = PresenceFiles.kept().filter { $0.id != clip.id }
        list.append(clip)
        PresenceFiles.save(list)
        clips = PresenceFiles.kept()
    }

    /// PresenceWire pace or delete from the iPhone.
    func received(_ wire: PresenceWire) {
        switch wire {
        case .pace(let fast, let settled):
            UserDefaults.standard.set(["fast": fast, "settled": settled], forKey: Self.paceKey)
        case .delete:
            player.stop()
            PresenceFiles.wipe()
            clips = []
        case .clip:
            break  // clips come as files
        }
    }

    // MARK: - a turn on this Watch

    /// The mic opened for a Talk turn.
    func listeningStarted() {
        listeningSince = Date()
        player.newTurn()
    }

    /// His spoken message is whole (the recording ended). `speaksHere`: the Watch will speak her reply (not on its
    /// charger, voice not dropped for a quiet wake turn).
    func spokenEnded(settings: AmikaSettings, speaksHere: Bool) {
        let seconds = listeningSince.map { Date().timeIntervalSince($0) } ?? 0
        listeningSince = nil
        acknowledge(.spoken(seconds: seconds), settings: settings, speaksHere: speaksHere)
    }

    /// He sent a typed message from the Watch.
    func typedSent(_ text: String, settings: AmikaSettings) {
        player.newTurn()
        acknowledge(.typed(text), settings: settings, speaksHere: true)
    }

    private func acknowledge(_ heard: PresenceHeard, settings: AmikaSettings, speaksHere: Bool) {
        // D-56: this Watch is deaf to its own clip; an iPhone that listens is not, so then no clip.
        let phoneListens = settings.alwaysListening && settings.listeningDevice != .watch
        let p = pace
        let moment = PresenceMoment(settings: settings, now: Date(), speaksReplyHere: speaksHere,
                                    heStoppedHer: stoppedLast, listeningWouldHearIt: phoneListens, firstTurn: !p.settled,
                                    fast: p.fast, last: last, available: Set(clips.map(\.id)))
        stoppedLast = false
        heardAudio = false
        let choice = Presence.choose(heard, moment, pick: { Int.random(in: 0..<$0) })
        lastChoice = choice
        guard let clip = choice.clip else { return }
        let played = player.play(PresenceFiles.url(clip)) { until in
            AlwaysListeningEngine.shared.ownVoice(until: until, source: .reply)
        }
        if played { last = clip }
    }

    /// Her reply's first audio (her voice, or the system voice reading her text) is about to play: fade the clip.
    func herVoiceArrived() {
        guard !heardAudio else { return }
        heardAudio = true
        player.fadeOut()
    }

    /// He stopped her: silence now, and no clip on the next turn.
    func stopped() {
        player.stop()
        stoppedLast = true
    }

    /// A Look started: no clip over the camera.
    func becameLook() { player.stop() }

    /// The iPhone has the Look's photo and she is looking (docs/LOOK.md): her first sound, if the rules allow one.
    func lookIsLooking(settings: AmikaSettings, speaksHere: Bool) {
        player.newTurn()
        heardAudio = false
        guard let clip = LookPresence.choose(settings: settings, now: Date(), calendar: .current, speaksHere: speaksHere,
                                             available: Set(clips.map(\.id)), last: last,
                                             pick: { Int.random(in: 0..<$0) }) else { return }
        let played = player.play(PresenceFiles.url(clip)) { until in
            AlwaysListeningEngine.shared.ownVoice(until: until, source: .reply)
        }
        if played { last = clip }
    }

    /// When the clip started this turn (the Lab's first sound), if one played.
    var clipStartedAt: Date? { player.startedAt }

    /// Delete All on this Watch (DeleteAll.Store.presenceClips).
    func wipe() {
        player.stop()
        PresenceFiles.wipe()
        clips = []
        last = nil
        lastChoice = nil
        UserDefaults.standard.removeObject(forKey: Self.paceKey)
    }
}

extension WatchViewModel {
    /// Presence: his spoken message is whole. One clip here only if this Watch will speak her reply: voice on, not a
    /// quiet-hours wake turn, not on its charger (then the iPhone speaks it, D-57).
    func acknowledgeSpoken() {
        let state = WKInterfaceDevice.current().batteryState
        let charging = state == .charging || state == .full
        let speaks = ReplyVoice(voiceSetting: settings.voice, quietWakeTurn: alwaysListening.mutedVoiceForQuietTurn).speaks
        WatchPresence.shared.spokenEnded(settings: settings, speaksHere: speaks && !charging)
    }
}

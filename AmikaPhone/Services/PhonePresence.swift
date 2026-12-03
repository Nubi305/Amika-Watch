// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// Presence on the iPhone (docs/PRESENCE.md). Three jobs:
// 1. Keeps her acknowledgment clips: when the Bridge answers its health check, GET /presence/clips, download what is
//    new or changed, check each SHA-256 (PresenceFiles.keep), delete what the Bridge no longer lists. Then hands the
//    Watch its copies with transferFile (PresenceWire.clip), each hash once.
// 2. Tells the Watch the pace it cannot measure: AmikaCore BrainSpeed lives here (PhoneBrain), so the Watch gets
//    `Presence.isFast` and whether a turn has finished since pairing or Delete All (PresenceWire.pace), on change.
// 3. On a turn made on this iPhone and answered by the Mac, plays one clip within half a second (Presence.choose),
//    and fades it when her first audio arrives. A Watch turn gets its clip on the Watch (D-57: the device that
//    speaks the reply); a Watch turn the iPhone speaks because the Watch is charging gets none here (not built).
// Nothing about his words is kept or logged: only the clip id and why there was none (Debug).
import Foundation
import Observation
import WatchConnectivity
import AmikaCore

@MainActor
@Observable
final class PhonePresence {
    static let shared = PhonePresence()

    /// What this iPhone keeps (for Settings and the choice).
    private(set) var clips: [PresenceClip] = []
    /// The last choice, for the Debug row: a clip id or why there was none.
    private(set) var lastChoice: PresenceChoice?

    @ObservationIgnored private let player = PresencePlayer()
    @ObservationIgnored private var syncing = false
    @ObservationIgnored private var last: PresenceClipID?
    /// He pressed Stop on her last turn: the next one gets no clip.
    @ObservationIgnored private var stoppedLast = false
    /// The turn whose clip may still be playing (a later turn's audio does not fade it, a new clip replaces it).
    @ObservationIgnored private var turnId: String?
    @ObservationIgnored private var heardAudio = false

    private static let settledKey = "amika.presence.settled"
    private static let watchSentKey = "amika.presence.watchSent"
    private static let paceSentKey = "amika.presence.paceSent"

    private init() {
        clips = PresenceFiles.kept()
    }

    /// A turn has finished since pairing or Delete All (Delete All removes the key with every other).
    private var settled: Bool {
        get { UserDefaults.standard.bool(forKey: Self.settledKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.settledKey) }
    }

    // MARK: - clips from the Bridge

    /// The Bridge answered its health check: fetch the list and download what changed. Safe to call often.
    func connected(client: BridgeClient) async {
        guard !syncing else { return }
        syncing = true
        defer { syncing = false }
        guard let manifest = try? await client.presenceClips() else { return }  // an older Bridge, or no answer
        let kept = PresenceFiles.kept()
        PresenceFiles.remove(PresencePlan.toDelete(manifest, kept: kept))
        for clip in PresencePlan.toFetch(manifest, kept: kept) {
            guard let data = try? await client.presenceClip(clip.id), data.count == clip.bytes else { continue }
            _ = PresenceFiles.keep(data, as: clip)  // false: the hash did not match; the old clip (if any) stays
        }
        clips = PresenceFiles.kept()
        sendWatchIfNeeded()
    }

    /// Sends the Watch each clip it has not been sent at this hash, and the pace if it changed.
    func sendWatchIfNeeded() {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated, session.isPaired, session.isWatchAppInstalled
        else { return }
        var sent = UserDefaults.standard.dictionary(forKey: Self.watchSentKey) as? [String: String] ?? [:]
        let listed = Set(clips.map(\.id.rawValue))
        if sent.keys.contains(where: { !listed.contains($0) }) {
            // A clip left the PC: the Watch drops everything and gets the current set again (rare; a few KB each).
            session.transferUserInfo(PresenceWire.delete.dictionary())
            sent = [:]
        }
        for clip in clips where sent[clip.id.rawValue] != clip.sha256 {
            session.transferFile(PresenceFiles.url(clip.id), metadata: PresenceWire.clip(clip).dictionary())
            sent[clip.id.rawValue] = clip.sha256
        }
        UserDefaults.standard.set(sent, forKey: Self.watchSentKey)
        sendPace()
    }

    /// WatchConnectivity activated (the app's session delegate): anything owed goes now.
    func sessionActivated() { sendWatchIfNeeded() }

    private func sendPace() {
        let session = WCSession.default
        guard WCSession.isSupported(), session.activationState == .activated, session.isPaired, session.isWatchAppInstalled
        else { return }
        let wire = PresenceWire.pace(fast: Presence.isFast(PhoneBrain.shared.speed), settled: settled)
        let text = "\(wire.dictionary()["fast"] ?? "")/\(wire.dictionary()["settled"] ?? "")"
        guard UserDefaults.standard.string(forKey: Self.paceSentKey) != text else { return }
        session.transferUserInfo(wire.dictionary())
        UserDefaults.standard.set(text, forKey: Self.paceSentKey)
    }

    // MARK: - a turn on this iPhone

    /// His message is whole and the Mac will answer: one clip, or none (Presence.choose). `speaksHere`: her reply
    /// is spoken on this iPhone (voice on, not quiet hours).
    func acknowledge(_ heard: PresenceHeard, turnId id: String, settings: AmikaSettings, speaksHere: Bool) {
        player.newTurn()
        let watchListens = settings.alwaysListening && settings.listeningDevice != .phone
        let moment = PresenceMoment(settings: settings, now: Date(), speaksReplyHere: speaksHere,
                                    heStoppedHer: stoppedLast, listeningWouldHearIt: watchListens, firstTurn: !settled,
                                    fast: Presence.isFast(PhoneBrain.shared.speed), last: last,
                                    available: Set(clips.map(\.id)))
        stoppedLast = false
        let choice = Presence.choose(heard, moment, pick: { Int.random(in: 0..<$0) })
        lastChoice = choice
        guard let clip = choice.clip else { return }
        turnId = id
        heardAudio = false
        let played = player.play(PresenceFiles.url(clip)) { until in
            PhoneListening.shared.ownVoice(until: until, source: .reply)  // D-56: her clip wakes nothing here
        }
        if played { last = clip }
    }

    /// Each talk_reply message of the turn: her first audio fades the clip (under 150 ms), so they never overlap.
    func heard(_ id: String, _ chunk: TalkReplyChunk) {
        guard id == turnId, !heardAudio, chunk.audioChunk != nil else { return }
        heardAudio = true
        player.fadeOut()
    }

    /// The turn ended (whatever came): the first turn since pairing or Delete All is behind her.
    func turnEnded() {
        turnId = nil
        if !settled { settled = true }
        sendPace()
    }

    /// He pressed Stop: the clip stops now, and the next turn gets none.
    func stopped() {
        player.stop()
        stoppedLast = true
    }

    /// The turn became a Look: no clip over the camera.
    func becameLook() { player.stop() }

    /// Paired with a Bridge: the next turn is a first turn again.
    func paired() {
        settled = false
        sendPace()
    }

    /// Delete All: the clips go from this iPhone and from the Watch (DeleteAll.Store.presenceClips).
    func wipe() {
        player.stop()
        PresenceFiles.wipe()
        clips = []
        last = nil
        lastChoice = nil
        UserDefaults.standard.removeObject(forKey: Self.watchSentKey)
        UserDefaults.standard.removeObject(forKey: Self.paceSentKey)
        UserDefaults.standard.removeObject(forKey: Self.settledKey)
        let session = WCSession.default
        if WCSession.isSupported(), session.activationState == .activated {
            session.transferUserInfo(PresenceWire.delete.dictionary())
        }
    }
}

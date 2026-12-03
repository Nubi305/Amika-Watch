// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). CI's xcodebuild is the check.
//
// Presence (docs/PRESENCE.md): plays one acknowledgment clip ("Mm.", a breath) while her reply is on its way, and
// fades it out in under 150 ms when her reply's first audio arrives, so the two never overlap for longer than the
// fade and the clip is never cut mid-sound. Her face nods as it starts (the motion session's AliveCue.nod; this file
// does not animate anything). The clip is her own voice: the device's Always Listening is deaf to it (D-56), through
// the `ownVoice` closure the app passes (it reports only the start with its end time, never an early "ended" that
// could cut the reply's own window).
import AVFoundation
import Foundation
import AmikaCore

@MainActor
final class PresencePlayer: NSObject {
    private var player: AVAudioPlayer?
    private var fading = false
    /// When the clip started (the Lab's "first sound"), nil when none played this turn.
    private(set) var startedAt: Date?

    var isPlaying: Bool { player?.isPlaying ?? false }

    /// Plays `url` now. `ownVoice(until)`: tell this device's wake detection her voice plays until then.
    @discardableResult
    func play(_ url: URL, ownVoice: (TimeInterval) -> Void) -> Bool {
        stop()
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.volume = 1
            ownVoice(Date().timeIntervalSince1970 + player.duration)
            guard player.play() else { return false }
            self.player = player
            startedAt = Date()
            fading = false
            AliveCue.nod()  // "I heard you": every face on screen nods once (Shared/AliveAvatar.swift)
            return true
        } catch {
            return false
        }
    }

    /// Her reply's first audio is here: the clip fades out (Presence.fadeOut, under 150 ms) and stops.
    func fadeOut() {
        guard let player, player.isPlaying, !fading else { return }
        fading = true
        player.setVolume(0, fadeDuration: Presence.fadeOut)
        Task { @MainActor [weak self, weak player] in
            try? await Task.sleep(for: .milliseconds(Int(Presence.fadeOut * 1000) + 10))
            guard let self, let player, self.player === player else { return }
            player.stop()
            self.player = nil
            self.fading = false
        }
    }

    /// Stop, a Look, Delete All: silence now.
    func stop() {
        player?.stop()
        player = nil
        fading = false
    }

    func newTurn() { startedAt = nil }
}

extension PresencePlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finished = ObjectIdentifier(player)  // the player itself is not Sendable
        Task { @MainActor in
            if let current = self.player, ObjectIdentifier(current) == finished { self.player = nil }
        }
    }
}

/// The clips this device keeps: `<Application Support>/Presence/<id>.wav` and their list in UserDefaults. Wiped by
/// Delete All on each device (DeleteAll.Store.presenceClips).
enum PresenceFiles {
    static let indexKey = "amika.presence.clips"

    static var directory: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("Presence", isDirectory: true)
    }

    static func url(_ id: PresenceClipID) -> URL { directory.appendingPathComponent(id.fileName) }

    static func kept() -> [PresenceClip] {
        guard let data = UserDefaults.standard.data(forKey: indexKey),
              let list = try? JSONDecoder().decode([PresenceClip].self, from: data) else { return [] }
        return list.filter { FileManager.default.fileExists(atPath: url($0.id).path) }
    }

    static func save(_ list: [PresenceClip]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(list), forKey: indexKey)
    }

    /// Keeps `data` as clip `clip` when its SHA-256 matches the list; false otherwise (nothing written).
    static func keep(_ data: Data, as clip: PresenceClip) -> Bool {
        guard AmikaSHA256.hex(data) == clip.sha256 else { return false }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: url(clip.id), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            return false
        }
        var list = kept().filter { $0.id != clip.id }
        list.append(clip)
        save(list)
        return true
    }

    /// A file WatchConnectivity handed over (it deletes it when the delegate returns): moved in place, hash checked.
    static func keepIncoming(_ file: URL, as clip: PresenceClip) -> Bool {
        guard let data = try? Data(contentsOf: file), AmikaSHA256.hex(data) == clip.sha256 else { return false }
        let fm = FileManager.default
        let target = url(clip.id)
        do {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
            try fm.moveItem(at: file, to: target)
        } catch {
            return false
        }
        return true
    }

    static func remove(_ ids: [PresenceClipID]) {
        for id in ids { try? FileManager.default.removeItem(at: url(id)) }
        save(kept().filter { !ids.contains($0.id) })
    }

    static func wipe() {
        try? FileManager.default.removeItem(at: directory)
        UserDefaults.standard.removeObject(forKey: indexKey)
    }
}

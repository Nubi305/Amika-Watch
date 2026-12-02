// NOT COMPILED YET (written on Linux; docs/DECISIONS.md D-07). Verify with xcodebuild on a Mac.
import AVFoundation
import Foundation
import AmikaCore

/// Her hourly lines as pre-rendered clips from the iPhone (docs/HOURLY.md section 2). watchOS cannot use them as
/// notification sounds (1a), so they wait in Caches until the user taps the hourly notification or opens the app
/// within the hour, then play at once with no round trip. Deleted after their hour (`HourlyRuntime.clipsToDelete`).
/// Never logged: the line holds names.
@MainActor
final class HourlyVoiceClips: NSObject {
    static let shared = HourlyVoiceClips()

    private static let indexKey = "amika.hourlyClips"
    private(set) var clips: [HourlyClipMeta] = []
    private var player: AVAudioPlayer?

    override init() {
        super.init()
        let saved = UserDefaults.standard.array(forKey: Self.indexKey) as? [[String: Any]] ?? []
        clips = saved.compactMap(HourlyClipMeta.init(dictionary:))
    }

    nonisolated static var directory: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return caches.appendingPathComponent("HourlyClips", isDirectory: true)
    }

    /// WatchConnectivity deletes a received file when its delegate method returns, so the move happens right there,
    /// off the main actor. The metadata's file name was checked by `HourlyClipMeta(dictionary:)` (ours, no "/").
    nonisolated static func keepIncoming(_ url: URL, meta: HourlyClipMeta) -> Bool {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            let target = directory.appendingPathComponent(meta.fileName)
            if fm.fileExists(atPath: target.path) { try fm.removeItem(at: target) }
            try fm.moveItem(at: url, to: target)
            return true
        } catch {
            return false
        }
    }

    func added(_ meta: HourlyClipMeta) {
        clips.removeAll { $0.fileName == meta.fileName }
        clips.append(meta)
        save()
    }

    func fileNames() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: Self.directory.path)) ?? []
    }

    /// Deletes played, replaced and orphaned clips (zone change, snooze) and forgets their metadata.
    func cleanUp(now: Date, plannedHours: [Date]) {
        let doomed = HourlyRuntime.clipsToDelete(files: fileNames(), clips: clips, now: now, plannedHours: plannedHours)
        for name in doomed {
            try? FileManager.default.removeItem(at: Self.directory.appendingPathComponent(name))
        }
        let gone = Set(doomed)
        let onDisk = Set(fileNames())
        clips.removeAll { gone.contains($0.fileName) || !onDisk.contains($0.fileName) }
        save()
    }

    /// Plays the clip of `hour` if there is one. Returns false when the caller must speak the line another way.
    @discardableResult
    func play(hour: Date) -> Bool {
        guard let clip = HourlyRuntime.clip(for: hour, in: clips) else { return false }
        let url = Self.directory.appendingPathComponent(clip.fileName)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            self.player = player
            // Her line must not wake her through an open Always Listening mic (review of voice, B1).
            AlwaysListeningEngine.shared.ownVoice(until: Date().timeIntervalSince1970 + player.duration, source: .hourlyClip)
            return player.play()
        } catch {
            return false
        }
    }

    func stop() {
        player?.stop()
        player = nil
    }

    /// For the app's Delete All (review 12): every clip file and the lines kept with them.
    func wipe() {
        stop()
        try? FileManager.default.removeItem(at: Self.directory)
        clips = []
        UserDefaults.standard.removeObject(forKey: Self.indexKey)
    }

    private func save() {
        UserDefaults.standard.set(clips.map { $0.dictionary() }, forKey: Self.indexKey)
    }
}

extension HourlyVoiceClips: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.player = nil
            AlwaysListeningEngine.shared.ownVoice(until: nil, source: .hourlyClip)
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

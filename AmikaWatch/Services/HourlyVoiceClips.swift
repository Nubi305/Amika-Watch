// Written on Linux (docs/DECISIONS.md D-07); compiled by the macOS CI.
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

    /// Plays the clip of `hour` if there is one. Returns false when the caller must speak the line another way now.
    /// watch-real (reviewer round 30): the session is acquired with a callback, never waited for on the main actor;
    /// the clip plays in it, and if it cannot play then, `orElse` speaks the line another way.
    @discardableResult
    func play(hour: Date, orElse: (@MainActor @Sendable () -> Void)? = nil) -> Bool {
        guard let clip = HourlyRuntime.clip(for: hour, in: clips) else { return false }
        let url = Self.directory.appendingPathComponent(clip.fileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        playGeneration += 1
        let generation = playGeneration
        // The clip holds the session through its one owner. Under the open wake mic it plays through the mic's
        // play-and-record session unchanged: the wake engine's capture is not ended behind its back.
        AudioSessionDriver.shared.acquire(.clip, done: { [weak self] error in
            guard let self, self.playGeneration == generation else {
                if error == nil { AudioSessionDriver.shared.release(.clip) }  // stopped (or replaced) while it was being set
                return
            }
            if error != nil || !self.start(url: url) {
                if error == nil { AudioSessionDriver.shared.release(.clip) }  // a failed acquire was let go already
                orElse?()
            }
        })
        return true
    }

    /// Bumped by each play and stop: a session callback for an older play does nothing.
    private var playGeneration = 0

    /// In the session callback: true once the clip plays (it holds `.clip` until it ends or stops).
    private func start(url: URL) -> Bool {
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return false }
        player.delegate = self
        self.player = player
        // Her line must not wake her through an open Always Listening mic (review of voice, B1).
        AlwaysListeningEngine.shared.ownVoice(until: Date().timeIntervalSince1970 + player.duration, source: .hourlyClip)
        // Her mouth follows the clip and she nods as it starts (Shared/MouthSpeech.swift; mouth-everywhere).
        VoiceMouth.shared.follow(file: url, player: player)
        if player.play() { return true }
        VoiceMouth.shared.stop(owner: ObjectIdentifier(player))
        self.player = nil
        AlwaysListeningEngine.shared.ownVoice(until: nil, source: .hourlyClip)
        return false
    }

    func stop() {
        playGeneration += 1  // a clip still waiting for the session never plays
        if let player {
            VoiceMouth.shared.stop(owner: ObjectIdentifier(player))
            player.stop()
            AudioSessionDriver.shared.release(.clip)  // watch-real: a stopped clip lets go (no finish callback comes)
        }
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

    #if DEBUG
    /// `-AmikaUITestMouthHourlyClip <seconds>` (UI tests, mouth-everywhere): a made-up clip (MadeUpSpeech: a buzz in
    /// syllables, never her voice, D-009) is saved as this hour's clip and played through `play(hour:)`, the path the
    /// hourly takes, after `<seconds>`. No -AmikaPetState: her talking state must come from the audio alone.
    static func uiTestPlayMadeUpClip(after delay: TimeInterval) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay))
            let calendar = Calendar.current
            let hour = calendar.dateInterval(of: .hour, for: Date())?.start ?? Date()
            let name = "uitest-mouth.wav"
            let pcm = MadeUpSpeech.uiTestClip(syllables: MadeUpSpeech.uiTestSyllables)
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try WAV.wrap(pcm: pcm).write(to: directory.appendingPathComponent(name))
            } catch {
                AmikaLog.app.error("MOUTH-PROOF watch clip not written: \(error.localizedDescription, privacy: .public)")
                return
            }
            let now = Date().timeIntervalSince1970
            shared.added(HourlyClipMeta(id: "uitest-mouth", timestamp: now, hourStart: hour.timeIntervalSince1970, fileName: name,
                                        text: "Made-up test clip.", durationMs: pcm.count / 48, voice: HourlyRuntime.stockVoice,
                                        digestId: ""))
            let played = shared.play(hour: hour)
            AmikaLog.app.notice("MOUTH-PROOF watch clip played: \(played, privacy: .public)")
        }
    }
    #endif
}

extension HourlyVoiceClips: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finished = ObjectIdentifier(player)
        Task { @MainActor in
            VoiceMouth.shared.ended(owner: finished)
            guard let current = self.player, ObjectIdentifier(current) == finished else { return }  // stopped already
            self.player = nil
            AlwaysListeningEngine.shared.ownVoice(until: nil, source: .hourlyClip)
            AudioSessionDriver.shared.release(.clip)  // watch-real: deactivated only if nothing else holds it
        }
    }
}

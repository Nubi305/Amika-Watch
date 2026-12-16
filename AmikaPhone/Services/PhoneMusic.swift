import AmikaCore
import Foundation
import MediaPlayer

// docs/briefs/errands.md step 5: the Music app's own player (MPMusicPlayerController.systemMusicPlayer), playing from
// their library. Playing needs iOS's access to the library (NSAppleMusicUsageDescription), asked once; a denied access
// gets one plain line. Pause, resume, next and previous only steer the player. Nothing leaves the phone.
// Her line is AmikaCore's (HandsMusic.line).

@MainActor
enum PhoneMusic {
    static func line(_ order: MusicOrder) async -> String {
        HandsMusic.line(order, await run(order))
    }

    private static func run(_ order: MusicOrder) async -> HandsMusic.Played {
        let player = MPMusicPlayerController.systemMusicPlayer
        switch order {
        case .play(let mood, let artist):
            guard await allowed() else { return .notAllowed }
            let query = MPMediaQuery.songs()
            if let artist {
                query.addFilterPredicate(MPMediaPropertyPredicate(value: artist, forProperty: MPMediaItemPropertyArtist,
                                                                  comparisonType: .contains))
            }
            var songs = query.items ?? []
            if let mood { songs = songs.filter { HandsMusic.matches(mood: mood, genre: $0.genre) } }
            guard !songs.isEmpty else { return .nothingFound }
            player.setQueue(with: MPMediaItemCollection(items: songs.shuffled()))
            player.shuffleMode = .songs
            player.play()
            return .playing(count: songs.count)
        case .pause:
            guard player.playbackState == .playing else { return .nothingPlaying }
            player.pause()
            return .done
        case .resume:
            guard player.nowPlayingItem != nil else { return .nothingPlaying }
            player.play()
            return .done
        case .next:
            guard player.nowPlayingItem != nil else { return .nothingPlaying }
            player.skipToNextItem()
            return .done
        case .previous:
            guard player.nowPlayingItem != nil else { return .nothingPlaying }
            player.skipToPreviousItem()
            return .done
        }
    }

    /// iOS's access to their library: asked the first time, then never again (a denial is said once per ask, plainly).
    private static func allowed() async -> Bool {
        switch MPMediaLibrary.authorizationStatus() {
        case .authorized: return true
        case .notDetermined:
            return await withCheckedContinuation { done in
                MPMediaLibrary.requestAuthorization { @Sendable status in done.resume(returning: status == .authorized) }
            }
        default: return false
        }
    }
}

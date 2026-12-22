import AmikaCore
import Foundation
import MediaPlayer

// docs/briefs/errands.md step 5: the Music app's own player (MPMusicPlayerController.systemMusicPlayer), playing from
// their library. Playing needs iOS's access to the library (NSAppleMusicUsageDescription), asked once; a denied access
// gets one plain line. Pause, resume, next and previous only steer the player. Nothing leaves the phone.
// Her line is AmikaCore's (HandsMusic.line).

@MainActor
enum PhoneMusic {
    static func result(_ order: MusicOrder) async -> HandsErrandResult {
        HandsMusic.result(order, await run(order))
    }

    private static func run(_ order: MusicOrder) async -> HandsMusic.Played {
        let player = MPMusicPlayerController.systemMusicPlayer
        switch order {
        case .play(let mood, let artist):
            guard await allowed() else { return .notAllowed }
            let read = await Deadline.value(within: AwaitBound.library) { () async -> Songs? in
                await Task.detached(priority: .userInitiated) { Songs.find(mood: mood, artist: artist) }.value
            }
            guard let songs = read?.items else { return .slow }  // not "I couldn't find any": it was never read
            guard !songs.isEmpty else { return .nothingFound }
            // Stop while the library was read: nothing plays (the turn's answer is dropped)
            guard !PhoneHands.shared.stoppedHere else { return .nothingFound }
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

/// The lead's review, NIT 7: the library is read off the main actor, and filtered by the library's own predicates (a
/// genre and an artist), never every song read in and sorted here.
private struct Songs: @unchecked Sendable {
    let items: [MPMediaItem]

    nonisolated static func find(mood: String?, artist: String?) -> Songs {
        func query(genre: String?) -> [MPMediaItem] {
            let q = MPMediaQuery.songs()
            if let artist {
                q.addFilterPredicate(MPMediaPropertyPredicate(value: artist, forProperty: MPMediaItemPropertyArtist, comparisonType: .contains))
            }
            if let genre {
                q.addFilterPredicate(MPMediaPropertyPredicate(value: genre, forProperty: MPMediaItemPropertyGenre, comparisonType: .contains))
            }
            return q.items ?? []
        }
        guard let mood, let genres = HandsMusic.moods[mood] else { return Songs(items: query(genre: nil)) }
        var seen = Set<MPMediaEntityPersistentID>()
        var found: [MPMediaItem] = []
        for genre in genres {
            for item in query(genre: genre) where seen.insert(item.persistentID).inserted { found.append(item) }
        }
        return Songs(items: found)
    }
}

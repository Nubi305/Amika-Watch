import Foundation

// docs/briefs/errands.md step 5: "play something calm", "pause the music", "next song", with the system music player
// on the iPhone (MediaPlayer's MPMusicPlayerController.systemMusicPlayer: the Music app's own player, their own
// library; no account of hers, no key, nothing leaves the phone). A closed grammar (D-431/D-434): the whole utterance
// is one of the forms below. A mood is one of a closed few, each a set of genres in their library. Bare "pause",
// "stop", "wait" stay the stop rule's (StopPhrase): she takes "pause the music", never "pause" alone.

/// What a music order asks the system player to do.
public enum MusicOrder: Codable, Sendable, Equatable {
    /// Play from their library: a mood's genres, an artist, or everything shuffled when both are nil.
    case play(mood: String?, artist: String?)
    case pause
    case resume
    case next
    case previous
}

public enum HandsMusic {
    public static let notAllowed = "I can't play music without access to your music library; you can allow it for Amika in Settings."
    public static let nothingPlaying = "Nothing is playing right now."
    public static let slow = "Your music library isn't answering right now. Ask me again in a moment."
    public static let unavailable = "I couldn't reach the music player just now."

    /// Moods, each the genres in their library it plays (genre names as the Music app gives them, matched in part).
    /// ask-right step 5: a mood is kept as they said it ("relaxing", not "calm"), so each word for a mood is a key
    /// too, with that mood's genres: the order carries their word and her line says it back.
    public static let moods: [String: [String]] = {
        var all = named
        for (word, mood) in moodWords where !genres.contains(mood) { all[word] = named[mood] }
        return all
    }()
    static let named: [String: [String]] = [
        "calm": ["classical", "ambient", "new age", "jazz", "acoustic", "easy listening", "singer/songwriter", "piano", "lo-fi", "chill"],
        "upbeat": ["pop", "dance", "electronic", "disco", "funk", "house", "hip-hop", "rock", "latin", "k-pop"],
        "focus": ["classical", "ambient", "instrumental", "soundtrack", "piano", "lo-fi", "electronic", "new age"],
        // Real tasks round 7: a genre asked by name plays that genre ("play some jazz").
        "jazz": ["jazz"], "rock": ["rock"], "hip hop": ["hip-hop", "hip hop", "rap"], "classical": ["classical"],
        "country": ["country"], "pop": ["pop"], "blues": ["blues"], "reggae": ["reggae"], "folk": ["folk"],
        "soul": ["soul", "r&b"], "r&b": ["r&b", "soul"], "metal": ["metal"], "punk": ["punk"], "disco": ["disco"],
        "lo-fi": ["lo-fi"], "gospel": ["gospel"], "latin": ["latin"], "k-pop": ["k-pop"], "funk": ["funk"],
    ]
    /// The moods that are genres: her line says "some jazz", not "something jazz".
    static let genres: Set<String> = ["jazz", "rock", "hip hop", "classical", "country", "pop", "blues", "reggae", "folk",
                                      "soul", "r&b", "metal", "punk", "disco", "lo-fi", "gospel", "latin", "k-pop", "funk"]
    static let moodWords: [String: String] = [
        "calm": "calm", "relaxing": "calm", "chill": "calm", "peaceful": "calm", "quiet": "calm", "soft": "calm",
        "mellow": "calm", "soothing": "calm", "gentle": "calm", "slow": "calm",
        "upbeat": "upbeat", "happy": "upbeat", "energetic": "upbeat", "fun": "upbeat", "party": "upbeat", "dance": "upbeat",
        "cheerful": "upbeat", "lively": "upbeat",
        "focus": "focus", "study": "focus", "studying": "focus", "work": "focus", "working": "focus", "concentration": "focus",
        "instrumental": "focus",
        "jazz": "jazz", "rock": "rock", "hip hop": "hip hop", "hip-hop": "hip hop", "hiphop": "hip hop", "rap": "hip hop",
        "classical": "classical", "country": "country", "pop": "pop", "blues": "blues", "reggae": "reggae", "folk": "folk",
        "soul": "soul", "r&b": "r&b", "rnb": "r&b", "metal": "metal", "punk": "punk", "disco": "disco", "lo-fi": "lo-fi",
        "lofi": "lo-fi", "gospel": "gospel", "latin": "latin", "k-pop": "k-pop", "kpop": "k-pop", "funk": "funk",
    ]

    /// The mood an order carries: their own word for a mood, the genre's one name for a genre ("lofi" is "lo-fi").
    static func moodSaid(_ word: String) -> String? {
        guard let mood = moodWords[word] else { return nil }
        return genres.contains(mood) ? mood : word
    }

    static let lead = #"^(?:(?:hey|hi|ok|okay)\s+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"#
    static let tail = #"(?:\s+please)?(?:\s+for me)?(?:\s+on my phone)?$"#
    static var moodAlternatives: String { moodWords.keys.sorted { $0.count > $1.count }.joined(separator: "|") }

    static var patterns: [String] {
        [
            // 0: "play something calm", "put on some relaxing music", "play calm music", "play me something upbeat".
            lead + #"(?:play|put on|start)(?: me)?\s+(?:some(?:thing|thin'?)?\s+|sum\s+|a little\s+|a bit of\s+)?(?:nice\s+)?("# + moodAlternatives + #")(?:\s+(?:music|songs|tunes|playlist|stuff))?"# + tail,
            // 1: "play some music", "play my music", "put on music", "play something".
            lead + #"(?:play|put on|start)(?: me)?\s+(?:some music|my music|music|some songs|something|some tunes|a song|the music)"# + tail,
            // 2: "play music by Nina Simone", "play songs by The Made-Up Band".
            lead + #"(?:play|put on)(?: me)?\s+(?:some\s+)?(?:music|songs)\s+by\s+([a-z0-9][a-z0-9' .&-]{0,40})"# + tail,
            // 3: pause.
            lead + #"(?:pause|stop|turn off|mute)\s+(?:the|my)\s+(?:music|song|songs|playback)|(?:pause|stop)\s+(?:the\s+)?music|stop playing(?:\s+music)?"# + tail,
            // 4: resume.
            lead + #"(?:resume|unpause|continue|restart)\s+(?:the\s+|my\s+)?(?:music|song|playback|playing)|(?:keep|start) playing(?:\s+(?:the\s+)?music)?|play the music again"# + tail,
            // 5: next.
            lead + #"(?:next|skip)\s+(?:song|track)|skip\s+(?:this|the)\s+(?:song|track|one)|(?:play|go to)\s+the\s+next\s+(?:song|track)"# + tail,
            // 6: previous.
            lead + #"(?:previous|last)\s+(?:song|track)|(?:go back|back up)\s+(?:a|one)\s+(?:song|track)|play\s+the\s+(?:previous|last)\s+(?:song|track)(?:\s+again)?"# + tail,
            // 7 (real tasks round 7): "I need something upbeat for my run": a mood with music words or a run, a drive.
            lead + #"(?:i need|i want|i'd like|give me)\s+(?:some(?:thing)?\s+)?("# + moodAlternatives + #")\s+(?:music|songs|tunes|to listen to|for (?:my|the|a) (?:run|workout|drive|walk|commute|gym|jog))"# + tail,
            // 8 (real tasks round 7): a bare "unpause" or "resume", "play it again" (group 1: resume); "go back to the
            // last song" (group 2: previous). The bare stop words ("pause", "skip", "next") stay the stop rule's.
            lead + #"(?:(unpause|resume|play it again)|(go back to the (?:previous|last) (?:song|track)))"# + tail,
        ]
    }
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    static func said(_ text: String) -> String {
        var s = MemoryRules.straight(text).lowercased()
        while let last = s.last, "?.!,".contains(last) { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    /// The order the whole utterance gives, or nil.
    public static func order(_ text: String) -> MusicOrder? {
        let s = said(text)
        // A question about music is talk: "should I play some music?", "do you play music?".
        if s.hasPrefix("should ") || s.hasPrefix("do you ") || s.hasPrefix("did ") { return nil }
        if let m = compiled[0].search(s), let word = m.group(1), let mood = moodSaid(word) { return .play(mood: mood, artist: nil) }
        if compiled[1].matches(s) { return .play(mood: nil, artist: nil) }
        if let m = compiled[2].search(s), let name = m.group(1)?.trimmingCharacters(in: .whitespaces), !name.isEmpty,
           !BrainSanitize.looksLikeOrders(name, name) { return .play(mood: nil, artist: name) }
        if compiled[3].matches(s) { return .pause }
        if compiled[4].matches(s) { return .resume }
        if compiled[5].matches(s) { return .next }
        if compiled[6].matches(s) { return .previous }
        if let m = compiled[7].search(s), let word = m.group(1), let mood = moodSaid(word) { return .play(mood: mood, artist: nil) }
        if let m = compiled[8].search(s) { return m.group(1) != nil ? .resume : .previous }
        return nil
    }

    public static func asks(_ text: String) -> Bool { order(text) != nil }

    static func reply(_ text: String) -> HandsReply? {
        guard let order = order(text) else { return nil }
        return HandsReply(text: unavailable, actions: [.music(order)])
    }

    /// What the player reports back, for her line.
    public enum Played: Sendable, Equatable {
        case playing(count: Int)
        case nothingFound
        /// Their library did not answer in time: nothing is known of what is in it.
        case slow
        case notAllowed
        case done
        case nothingPlaying
        case failed
    }

    /// Her line for what the player did.
    public static func line(_ order: MusicOrder, _ result: Played) -> String {
        switch result {
        case .notAllowed: return notAllowed
        case .failed: return unavailable
        case .slow: return slow
        case .nothingPlaying: return nothingPlaying
        case .nothingFound:
            switch order {
            case .play(let mood?, _) where genres.contains(mood): return "I couldn't find any \(mood) in your library."
            case .play(let mood?, _): return "I couldn't find \(mood) music in your library."
            case .play(_, let artist?): return "I couldn't find music by \(artist.capitalized) in your library."
            default: return "I couldn't find any music in your library."
            }
        case .playing, .done:
            switch order {
            case .play(let mood?, _) where genres.contains(mood): return "Playing some \(mood) from your library."
            case .play(let mood?, _): return "Playing something \(mood) from your library."
            case .play(_, let artist?): return "Playing \(artist.capitalized) from your library."
            case .play: return "Playing your music, shuffled."
            case .pause: return "Paused."
            case .resume: return "Playing again."
            case .next: return "Next song."
            case .previous: return "Back one song."
            }
        }
    }

    /// The genres a mood plays: a library song's genre matches when it contains one of these.
    /// The lead's review, SHOULD 2: a denied library is a refusal, and so is one that did not answer in time; anything
    /// else is her answer, all her own words.
    public static func result(_ order: MusicOrder, _ played: Played) -> HandsErrandResult {
        played == .notAllowed || played == .slow ? .failed(line(order, played)) : .answered(line(order, played))
    }

    public static func matches(mood: String, genre: String?) -> Bool {
        guard let genre = genre?.lowercased(), let wanted = moods[mood] else { return false }
        return wanted.contains { genre.contains($0) }
    }
}

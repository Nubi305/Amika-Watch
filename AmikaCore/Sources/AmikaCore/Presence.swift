import Foundation

// Presence (docs/PRESENCE.md, docs/briefs/presence.md): on a slow brain her first words take about 8 s. Within half a
// second of his message, the device that will speak her reply plays one short clip in her voice ("Mm.", "Okay.", a
// breath) and she nods, so the wait feels attended. Never an answer: only acknowledgments made ahead of time.
//
// This file is the rule (which clip, or none, from what the device knows at that instant, before any network), the
// Bridge's clip list (GET /presence/clips) and what the iPhone sends the Watch. Plain logic, tested on Linux.

/// The clips, by the id the Bridge uses (amika-watch-bridge/bridge/presence.py CLIPS).
public enum PresenceClipID: String, Codable, Sendable, CaseIterable, Hashable {
    case mm, hmm, okay, think, see, breath

    /// The words, or nil for the breath (it exists only as a recorded file on the PC; no synthetic breath).
    public var text: String? {
        switch self {
        case .mm: "Mm."
        case .hmm: "Hmm."
        case .okay: "Okay."
        case .think: "Let me think."
        case .see: "Let me see."  // a Look's only (LookPresence, docs/LOOK.md): never a Talk turn's
        case .breath: nil
        }
    }

    public var fileName: String { "\(rawValue).wav" }
}

/// Which voice made a clip: "own" (a recorded file, or a line made ahead of time in her own voice) or "stock" (a TTS
/// the Bridge cannot vouch for).
public enum PresenceVoice: String, Codable, Sendable, Equatable {
    case own, stock
}

/// One entry of GET /presence/clips.
public struct PresenceClip: Codable, Sendable, Equatable, Hashable {
    public var id: PresenceClipID
    public var sha256: String
    public var bytes: Int
    public var durationMs: Int
    public var voice: PresenceVoice

    public init(id: PresenceClipID, sha256: String, bytes: Int, durationMs: Int, voice: PresenceVoice) {
        self.id = id
        self.sha256 = sha256
        self.bytes = bytes
        self.durationMs = durationMs
        self.voice = voice
    }

    enum CodingKeys: String, CodingKey {
        case id, sha256, bytes, voice
        case durationMs = "duration_ms"
    }

    /// A clip longer than this is a sentence, not an acknowledgment (= presence.py MAX_SECONDS).
    public static let maxDurationMs = 3_000
    public static let maxBytes = 400_000

    public var isValid: Bool {
        ArtPackIndex.isHex64(sha256) && bytes > 44 && bytes <= Self.maxBytes && durationMs > 0
            && durationMs <= Self.maxDurationMs
    }
}

public struct PresenceManifest: Sendable, Equatable {
    public static let schema = "amika-presence/1"
    public var clips: [PresenceClip]

    public init(clips: [PresenceClip]) { self.clips = clips }

    /// The Bridge's list. Unknown ids, bad hashes, too long clips and duplicates are dropped (a newer Bridge may list
    /// more); a wrong schema is no list at all.
    public static func decode(_ data: Data) -> PresenceManifest? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["schema"] as? String == schema, let list = object["clips"] as? [[String: Any]] else { return nil }
        var seen = Set<PresenceClipID>()
        var clips: [PresenceClip] = []
        for item in list {
            guard let raw = item["id"] as? String, let id = PresenceClipID(rawValue: raw), !seen.contains(id),
                  let sha = item["sha256"] as? String, let bytes = item["bytes"] as? Int,
                  let ms = item["duration_ms"] as? Int, let voice = (item["voice"] as? String).flatMap(PresenceVoice.init)
            else { continue }
            let clip = PresenceClip(id: id, sha256: sha, bytes: bytes, durationMs: ms, voice: voice)
            guard clip.isValid else { continue }
            seen.insert(id)
            clips.append(clip)
        }
        return PresenceManifest(clips: clips)
    }

    public var ids: Set<PresenceClipID> { Set(clips.map(\.id)) }
}

/// What a device keeps and what to fetch: a clip is fetched when it is new or its hash changed, and deleted when the
/// Bridge no longer lists it.
public enum PresencePlan {
    public static func toFetch(_ manifest: PresenceManifest, kept: [PresenceClip]) -> [PresenceClip] {
        let have = Dictionary(kept.map { ($0.id, $0.sha256) }, uniquingKeysWith: { a, _ in a })
        return manifest.clips.filter { have[$0.id] != $0.sha256 }
    }

    public static func toDelete(_ manifest: PresenceManifest, kept: [PresenceClip]) -> [PresenceClipID] {
        let listed = manifest.ids
        return kept.map(\.id).filter { !listed.contains($0) }
    }
}

/// iPhone -> Watch, outside WCMessage (like ArtPackWire): a clip file's metadata, the pace the Watch cannot measure
/// itself (BrainSpeed lives on the iPhone; no second store), and Delete All of the clips.
public enum PresenceWire: Sendable, Equatable {
    case clip(PresenceClip)
    /// `fast`: her first sound has been arriving within Presence.fastFirstSoundMs lately, so no acknowledgment.
    /// `settled`: a turn has finished since pairing or Delete All (the very first turn gets no clip).
    case pace(fast: Bool, settled: Bool)
    case delete

    public init?(dictionary d: [String: Any]) {
        switch d["type"] as? String {
        case "presence_clip":
            guard let raw = d["id"] as? String, let id = PresenceClipID(rawValue: raw), let sha = d["sha256"] as? String,
                  let bytes = d["bytes"] as? Int, let ms = d["duration_ms"] as? Int,
                  let voice = (d["voice"] as? String).flatMap(PresenceVoice.init) else { return nil }
            let clip = PresenceClip(id: id, sha256: sha, bytes: bytes, durationMs: ms, voice: voice)
            guard clip.isValid else { return nil }
            self = .clip(clip)
        case "presence_pace":
            guard let fast = d["fast"] as? Bool, let settled = d["settled"] as? Bool else { return nil }
            self = .pace(fast: fast, settled: settled)
        case "presence_delete":
            self = .delete
        default:
            return nil
        }
    }

    public func dictionary() -> [String: Any] {
        switch self {
        case .clip(let c):
            ["type": "presence_clip", "id": c.id.rawValue, "sha256": c.sha256, "bytes": c.bytes,
             "duration_ms": c.durationMs, "voice": c.voice.rawValue]
        case .pace(let fast, let settled):
            ["type": "presence_pace", "fast": fast, "settled": settled]
        case .delete:
            ["type": "presence_delete"]
        }
    }
}

/// What he gave her: spoken (the words are not known on the device; only how long he spoke) or typed.
public enum PresenceHeard: Sendable, Equatable {
    case spoken(seconds: Double)
    case typed(String)

    /// A turn's input: typed text, else 16-bit mono PCM at `sampleRate` (how long he spoke).
    public static func of(text: String?, pcm: Data?, sampleRate: Int) -> PresenceHeard {
        if let text { return .typed(text) }
        return .spoken(seconds: Double(pcm?.count ?? 0) / 2 / Double(max(sampleRate, 1)))
    }
}

/// What the device knows at the instant his message ends.
public struct PresenceMoment: Sendable, Equatable {
    public var settings: AmikaSettings
    public var now: Date
    public var calendar: Calendar
    /// This device will speak her reply (D-57). The other device's reply gets no clip here.
    public var speaksReplyHere: Bool
    /// He stopped her: the turn before this one ended with his Stop, or he stopped this one.
    public var heStoppedHer: Bool
    /// Always Listening could hear the clip as his speech: a device that cannot be deaf to this speaker listens
    /// (D-56; the device that plays it reports `ownVoice` and is deaf, the other is not).
    public var listeningWouldHearIt: Bool
    /// No turn has finished since pairing or Delete All.
    public var firstTurn: Bool
    /// The turn is a Look (her reply is what she sees).
    public var becomesLook: Bool
    /// Her recent first sound, from AmikaCore BrainSpeed on the iPhone (`Presence.isFast`), handed to the Watch.
    public var fast: Bool
    /// The clip played last (never the same twice running).
    public var last: PresenceClipID?
    /// The clips this device keeps.
    public var available: Set<PresenceClipID>

    public init(settings: AmikaSettings, now: Date, calendar: Calendar = .current, speaksReplyHere: Bool = true,
                heStoppedHer: Bool = false, listeningWouldHearIt: Bool = false, firstTurn: Bool = false,
                becomesLook: Bool = false, fast: Bool = false, last: PresenceClipID? = nil,
                available: Set<PresenceClipID> = Set(PresenceClipID.allCases)) {
        self.settings = settings
        self.now = now
        self.calendar = calendar
        self.speaksReplyHere = speaksReplyHere
        self.heStoppedHer = heStoppedHer
        self.listeningWouldHearIt = listeningWouldHearIt
        self.firstTurn = firstTurn
        self.becomesLook = becomesLook
        self.fast = fast
        self.last = last
        self.available = available
    }
}

/// Why no clip. For the Lab and the Debug row; never shown with his words.
public enum PresenceSilence: String, Sendable, Equatable {
    case off, crisis, quietHours, hapticsOnly, voiceOff, otherDevice, stopped, listening, firstTurn, look, fast
    case tooShort, noClip, repeated
}

public enum PresenceChoice: Sendable, Equatable {
    case play(PresenceClipID)
    case silent(PresenceSilence)

    public var clip: PresenceClipID? {
        if case .play(let id) = self { return id }
        return nil
    }
}

public enum Presence {
    /// No acknowledgment when her first sound has been arriving within this (Apple Silicon, Lite do not need one).
    public static let fastFirstSoundMs = 1_500.0
    /// The clip starts within this of his message ending.
    public static let startWithin: TimeInterval = 0.5
    /// When her reply's first audio arrives while the clip still plays, the clip fades out over this (under 150 ms).
    public static let fadeOut: TimeInterval = 0.12
    /// A spoken turn shorter than this is probably nothing (the Bridge answers "I didn't hear you").
    public static let minSpokenSeconds = 0.5
    /// A typed message with at least this many words gets "Let me think." as a choice.
    public static let longWords = 12
    /// A spoken turn at least this long gets the breath as a choice too (he said a lot; a breath in, not a word).
    public static let longSpokenSeconds = 4.0

    /// Her recent first sound is fast: the median of the last turns' first sound (else first word) of the brain that
    /// answered last is within `fastFirstSoundMs`. No samples: not fast (the first turns on an Intel Mac are slow).
    public static func isFast(_ speed: BrainSpeed) -> Bool {
        let newest = BrainKind.allCases.compactMap { kind in speed.newest(kind).map { (kind, $0.at) } }
            .max { $0.1 < $1.1 }
        guard let brain = newest?.0 else { return false }
        guard let ms = speed.medianFirstSoundMs(brain) ?? speed.medianFirstWordMs(brain) else { return false }
        return ms <= fastFirstSoundMs
    }

    /// The words he typed are a question.
    public static func isQuestion(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if t.hasSuffix("?") { return true }
        let first = t.split(whereSeparator: { !$0.isLetter && $0 != "'" }).first.map(String.init) ?? ""
        let starters: Set<String> = ["what", "why", "how", "when", "where", "who", "which", "whose", "can", "could",
                                     "would", "should", "will", "do", "does", "did", "is", "are", "am", "was", "were",
                                     "have", "has", "shall", "may", "might"]
        return starters.contains(first)
    }

    static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }

    /// The clips that fit what he gave her, best first. Spoken turns: only "Mm." or the breath, never a word that
    /// could sound like an answer to words she has not heard yet.
    public static func candidates(for heard: PresenceHeard) -> [PresenceClipID] {
        switch heard {
        case .spoken(let seconds):
            return seconds >= longSpokenSeconds ? [.breath, .mm] : [.mm, .breath]
        case .typed(let text):
            let long = wordCount(text) >= longWords
            if isQuestion(text) { return long ? [.think, .hmm] : [.hmm, .mm] }
            return long ? [.think, .mm, .okay] : [.mm, .okay]
        }
    }

    /// The rule. `pick(n)` chooses among n allowed clips (tests pass a fixed one); the first of `candidates` that is
    /// not the last clip and is kept on the device wins when it is nil.
    public static func choose(_ heard: PresenceHeard, _ m: PresenceMoment,
                              pick: ((Int) -> Int)? = nil) -> PresenceChoice {
        // Order matters only for the reason given; every one of these means silence.
        if case .typed(let text) = heard, CrisisBackstop.matches(text) { return .silent(.crisis) }
        let s = m.settings
        guard s.presence else { return .silent(.off) }
        guard !m.becomesLook else { return .silent(.look) }
        // Typed "Amika, look" / "What do you see?" is a Look on both devices (SpokenRequest.route): no clip.
        if case .typed(let text) = heard, case .look = SpokenRequest.route(text) { return .silent(.look) }
        guard m.speaksReplyHere else { return .silent(.otherDevice) }
        guard s.voice else { return .silent(.voiceOff) }
        guard !s.hapticsOnly else { return .silent(.hapticsOnly) }
        guard !s.quietHours.contains(m.now, calendar: m.calendar) else { return .silent(.quietHours) }
        guard !m.heStoppedHer else { return .silent(.stopped) }
        guard !m.listeningWouldHearIt else { return .silent(.listening) }
        guard !m.firstTurn else { return .silent(.firstTurn) }
        guard !m.fast else { return .silent(.fast) }
        switch heard {
        case .spoken(let seconds) where seconds < minSpokenSeconds: return .silent(.tooShort)
        case .typed(let text) where text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty: return .silent(.tooShort)
        default: break
        }
        let kept = candidates(for: heard).filter { m.available.contains($0) }
        guard !kept.isEmpty else { return .silent(.noClip) }
        let allowed = kept.filter { $0 != m.last }
        guard !allowed.isEmpty else { return .silent(.repeated) }
        let index = pick.map { min(max($0(allowed.count), 0), allowed.count - 1) } ?? 0
        return .play(allowed[index])
    }
}

/// Presence switch (Settings): on by default; old saved settings decode as on. A device preference (watchOnlyKeys).
extension AmikaSettings {
    public static let presenceKey = "presence_enabled"
    public static let presenceExplanation =
        "While she thinks, Amika says \"Mm\" or takes a breath so you know she heard you. Never on a hard moment, in quiet hours or when she's fast."
}

extension BridgeClient {
    /// GET /presence/clips. nil: an older Bridge without presence (404) or an unreadable list.
    public func presenceClips() async throws -> PresenceManifest? {
        let response = try await raw("GET", "presence/clips")
        if response.status == 404 { return nil }
        guard response.status == 200 else {
            if response.status == 401 { throw BridgeError.unauthorized }
            throw BridgeError.invalidResponse
        }
        return PresenceManifest.decode(response.body)
    }

    /// GET /presence/clip/{id}: the WAV. The caller checks its SHA-256 against the list before keeping it.
    public func presenceClip(_ id: PresenceClipID) async throws -> Data {
        let response = try await raw("GET", "presence/clip/\(id.rawValue)", timeout: 30)
        guard response.status == 200 else {
            if response.status == 401 { throw BridgeError.unauthorized }
            throw BridgeError.invalidResponse
        }
        return response.body
    }
}

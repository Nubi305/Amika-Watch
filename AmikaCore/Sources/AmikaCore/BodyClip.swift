import Foundation

// Her gestures as whole-figure clips (alive-body step 5, re-aimed by the lead 2026-12-17). The person turned down
// every arm-only gesture ("they don't look real") and approved her whole figure redrawn per pose, so a gesture is now
// a run of whole-figure frames (a key pose, a few in-betweens and the frames between them), played anime-style at
// 24 fps. While a clip plays it takes the place of her body layers, crossfading with the idle body at its start and
// end, and her LIVE head (blinks, lip sync, expressions, head turn) is drawn on top at each frame's neck point, its
// lower edge feathered into the clip's hair and neck. The director picks a clip from what is happening: a greeting,
// a touch or thanks, shyness, teasing, thinking, a question back, "I don't know". At most one every 20–40 s; never
// in a care turn; as she talks, talking clips land on her stressed words (DrawnSpeech.swift); never as a calm still (Reduce Motion, Always On, Low Power). The skinned arms keep only small sways.

/// A whole-figure gesture a pack can draw (`clips[].name`).
public enum BodyClipName: String, Sendable, CaseIterable, Codable {
    /// A wave, on a greeting.
    case wave
    /// Her hand to her chest, when touched or thanked.
    case chest
    /// A hair tuck, when shy or teased.
    case hair
    /// Her hand at her chin, thinking, or asking you something back.
    case chin
    /// A shrug, for "I don't know".
    case shrug
    /// Hands on her hips, playful or teasing.
    case hips
    /// Hands clasped in front, shy.
    case clasped
    /// A walk cycle, looped while she walks across Home (HomeWander). No cue plays it.
    case walk
    /// Moves of talking hands, played on her stressed words (DrawnSpeech.swift): both hands lift, her left hand lifts
    /// across her, her right hand presses down. The names are the pose sheets' (docs/reports/pose-sheets).
    case talkBoth = "talk_both_hands"
    case talkLeft = "talk_left_lifts"
    case talkRight = "talk_right_presses"
    /// A laugh behind her fingers, for good news.
    case laugh
    /// Her weight goes to the other foot, drawn (docs/reports/pose-sheets): an idle move.
    case standShift = "stand_shift"
    /// She nods as she listens, drawn: after one of their pauses.
    case listenNod = "listen_nod"

    /// The clips any sentence can carry.
    public static let talking: [BodyClipName] = [.talkBoth, .talkLeft, .talkRight]
    /// What a plain sentence uses while a pack draws none of those.
    static let insteadOfTalking: [BodyClipName] = [.chest, .chin, .hips, .clasped]
    /// What she does by herself when nothing happens. A wave and a shrug say something: never here.
    static let idle: [BodyClipName] = [.hair, .clasped, .hips, .chin, .standShift]

    /// Whether it may start while she says a line. A hair tuck, her hands on her hips or clasped in front are ways to
    /// stand and listen: they say nothing on a word, so they wait until she is quiet.
    public var playsWhileTalking: Bool {
        switch self {
        case .hair, .hips, .clasped, .walk, .standShift, .listenNod: false
        case .wave, .chest, .chin, .shrug, .talkBoth, .talkLeft, .talkRight, .laugh: true
        }
    }
}

/// What just happened that a gesture can answer.
public enum BodyCue: String, Sendable, CaseIterable, Codable {
    case greeting, touched, thanked, shy, teased, playful, thinking, askBack, dontKnow, listening

    /// The clips that suit it (one is picked among those the pack has).
    public var clips: [BodyClipName] {
        switch self {
        case .greeting: [.wave]
        case .touched, .thanked: [.chest]
        case .shy: [.hair, .clasped]
        case .teased: [.hair, .hips]
        case .playful: [.hips]
        case .thinking, .askBack: [.chin]
        case .dontKnow: [.shrug]
        case .listening: [.listenNod]
        }
    }

    /// The cue in a turn: what the person said (`heard`) and what she answered (`reply`). English words only;
    /// the first that fits, most specific first. nil: nothing to gesture at.
    public static func of(heard: String?, reply: String?) -> BodyCue? {
        let you = Self.words(heard), her = Self.words(reply)
        func has(_ text: String, _ phrases: [String]) -> Bool { phrases.contains { text.contains(" \($0) ") } }
        if has(her, ["i don't know", "i dont know", "i'm not sure", "im not sure", "no idea", "not sure"]) { return .dontKnow }
        if has(you, ["thank you", "thanks", "thank u", "thx", "ty"]) { return .thanked }
        if has(you, ["just kidding", "jk", "haha", "hahaha", "lol", "silly", "tease", "teasing", "dork"]) { return .teased }
        if has(you, ["cute", "pretty", "beautiful", "adorable", "love you", "gorgeous", "sweet"]) { return .shy }
        let greetings = ["hi", "hello", "hey", "hiya", "good morning", "good afternoon", "good evening", "morning"]
        if greetings.contains(where: { you.hasPrefix(" \($0) ") }) || greetings.contains(where: { her.hasPrefix(" \($0) ") }) {
            return .greeting
        }
        if has(her, ["hehe", "haha", "teasing you", "gotcha"]) { return .playful }
        if let reply, reply.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?") { return .askBack }
        return nil
    }

    /// Lowercased, curly apostrophes straightened, punctuation to spaces, padded with a space at each end.
    static func words(_ text: String?) -> String {
        guard let text else { return " " }
        let plain = text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        let kept = plain.unicodeScalars.map { s -> Character in
            CharacterSet.letters.contains(s) || CharacterSet.decimalDigits.contains(s) || s == "'" ? Character(s) : " "
        }
        return " " + String(kept).split(separator: " ").joined(separator: " ") + " "
    }
}

/// The clip she is playing this instant.
public struct ClipNow: Sendable, Equatable {
    public var name: BodyClipName
    /// Seconds since it started.
    public var elapsed: TimeInterval

    public init(name: BodyClipName, elapsed: TimeInterval) {
        (self.name, self.elapsed) = (name, elapsed)
    }
}

extension AliveManifest {
    /// A whole-figure gesture (art/MANIFEST.md "Clips"): frames drawn on their own canvas, each held `hold` frames
    /// at 24 fps, with where her neck is in each (`neck_track`), crossfading with the idle body over `fade_in` frames
    /// at the start and `fade_out` at the end.
    public struct BodyClip: Codable, Sendable, Equatable {
        public var name: String
        public var frames: [Frame]
        /// The frames' own size, pixels; they are drawn over the pack's whole canvas.
        public var canvas: Canvas
        /// Per frame, in the clip's pixels: where her neck is (the live head's pivot goes there), and how far her
        /// head turns with the body there (degrees, clockwise on screen).
        public var neckTrack: [Neck]
        public var fadeIn: Int?
        public var fadeOut: Int?
        /// How far up from its bottom edge her live head fades into the clip (canvas pixels; default 12).
        public var feather: Double?
        /// A video clip (step 7b): real motion drawn by a video model from her drawings, HEVC with alpha (.mov), in
        /// place of `frames`. It plays one video frame per 24 fps frame, one `neck_track` point each (its frames are
        /// made from the track as the manifest decodes), starts and ends on her rest pose, and crossfades with the
        /// idle body over 2-4 frames (default 3). ClipVideo checks the file itself.
        public var video: String? = nil
        /// The frames carry her whole figure, head and face included (`"own_head": true`; absent: false). No live head,
        /// face or mouth is drawn over the clip: they fade out with the idle body as it fades in. Her walk in art pack
        /// v9: a three-quarter view facing right, her head in profile, which a front-facing live head would spoil.
        /// `neck_track` is still one point per frame (the decoder's rule); nothing places a head on it.
        public var ownHead: Bool = false
        /// Where the move reaches its far point (`"stroke_frame"`: an index into `frames`, for a video its frame): it falls
        /// on a stressed word when the clip plays as she talks. Absent: the middle frame.
        public var strokeFrame: Int? = nil

        public struct Frame: Codable, Sendable, Equatable {
            public var file: String
            /// Frames at 24 fps.
            public var hold: Int
            /// What lies over her live head in this frame (a hand at her ear, a finger at her chin): a plain PNG of the
            /// clip's canvas size, mostly clear, drawn after her head and face at the frame's place and opacity.
            public var front: String? = nil
            /// A video clip's frame: its index in the video (`file` is the video). Not in the manifest.
            public var videoFrame: Int? = nil

            public init(file: String, hold: Int, front: String? = nil, videoFrame: Int? = nil) {
                (self.file, self.hold, self.front, self.videoFrame) = (file, hold, front, videoFrame)
            }

            enum CodingKeys: String, CodingKey { case file, hold, front }
        }

        public struct Neck: Codable, Sendable, Equatable {
            public var x: Double
            public var y: Double
            public var angle: Double
        }

        enum CodingKeys: String, CodingKey {
            case name, frames, canvas, feather, video
            case neckTrack = "neck_track"
            case ownHead = "own_head"
            case strokeFrame = "stroke_frame"
            case fadeIn = "fade_in"
            case fadeOut = "fade_out"
        }

        public static let fps = 24.0
        public static let defaultFeather = 12.0
        public static let maxFrames = 240
        /// The largest canvas side a clip may ask for, in points: past it a size reads as an Int trap (crash-audit item 16).
        public static let maxCanvas = Double(ClipVideo.maxSide)
        /// A video clip's crossfade with the idle body at its rest pose, frames.
        public static let videoFade: ClosedRange<Int> = 2...4
        public static let defaultVideoFade = 3

        /// The crossfades it plays with.
        /// Never over `longestFade`, whatever the pack asks for: a longer one shows two bodies at once.
        var fades: (in: Int?, out: Int?) {
            let own = video == nil ? (fadeIn, fadeOut) : (fadeIn ?? Self.defaultVideoFade, fadeOut ?? Self.defaultVideoFade)
            return (own.0.map { min($0, Self.longestFade) }, own.1.map { min($0, Self.longestFade) })
        }

        /// She already stands as the clip's first frame draws her (BodyLife.settleTime), so one half-solid frame is enough.
        public static let longestFade = 2

        /// How long it plays, seconds.
        public var length: TimeInterval { Double(frames.reduce(0) { $0 + max(1, $1.hold) }) / Self.fps }

        /// How long it plays, and when its stroke frame shows.
        public var timing: ClipTiming {
            let at = min(frames.count, max(0, strokeFrame ?? frames.count / 2))
            return ClipTiming(length: length, stroke: Double(frames.prefix(at).reduce(0) { $0 + max(1, $1.hold) }) / Self.fps,
                              rewinds: video == nil)
        }

        /// The frame shown `elapsed` seconds in and how solid the clip is over the idle body (0...1); nil once over.
        public func play(elapsed: TimeInterval) -> (frame: Int, opacity: Double)? {
            let total = frames.reduce(0) { $0 + max(1, $1.hold) }
            let f = Int((elapsed * Self.fps).rounded(.down))
            guard !frames.isEmpty, f >= 0, f < total else { return nil }
            var index = frames.count - 1, start = 0
            for (i, frame) in frames.enumerated() {
                if f < start + max(1, frame.hold) { index = i; break }
                start += max(1, frame.hold)
            }
            func ramp(_ n: Int?, _ k: Int) -> Double {
                guard let n, n > 0 else { return 1 }
                return min(1, Double(k + 1) / Double(n))
            }
            return (index, min(ramp(fades.in, f), ramp(fades.out, total - 1 - f)))
        }

        /// A file in the pack itself: a plain PNG name, no folders, not hidden.
        static func plainName(_ file: String) -> Bool {
            !file.isEmpty && !file.hasPrefix(".") && !file.contains("/") && !file.contains("\\")
                && file.lowercased().hasSuffix(".png")
        }

        /// A video in the pack itself: a plain .mov name, no folders, not hidden.
        static func plainVideoName(_ file: String) -> Bool {
            !file.isEmpty && !file.hasPrefix(".") && !file.contains("/") && !file.contains("\\")
                && file.lowercased().hasSuffix(".mov")
        }

        public func problem() -> String? {
            if BodyClipName(rawValue: name) == nil { return "clip \(name): unknown name" }
            if frames.isEmpty || frames.count > Self.maxFrames { return "clip \(name): frames" }
            // Bounded above too (crash-audit item 16): a canvas of 1e19 passed here and trapped as an Int later.
            if !(canvas.width > 0 && canvas.width <= Self.maxCanvas && canvas.height > 0 && canvas.height <= Self.maxCanvas) {
                return "clip \(name): canvas"
            }
            if neckTrack.count != frames.count { return "clip \(name): neck_track needs one point per frame" }
            if let video {
                if !Self.plainVideoName(video) { return "clip \(name): video \(video)" }
                if frames.enumerated().contains(where: { $1.file != video || $1.videoFrame != $0 || $1.front != nil }) {
                    return "clip \(name): frames or video, not both"
                }
                if Double(frames.count) / Self.fps > ClipVideo.maxSeconds + 1e-9 { return "clip \(name): a video plays at most 6 s" }
                if let n = fadeIn, !Self.videoFade.contains(n) { return "clip \(name): fade_in" }
                if let n = fadeOut, !Self.videoFade.contains(n) { return "clip \(name): fade_out" }
            }
            for f in frames where video == nil && (!Self.plainName(f.file) || !(1...6).contains(f.hold)) {
                return "clip \(name): frame \(f.file)"
            }
            for f in frames where !(f.front.map(Self.plainName) ?? true) { return "clip \(name): front of \(f.file)" }
            for n in neckTrack where !n.x.isFinite || !n.y.isFinite || abs(n.angle) > 45 {
                return "clip \(name): neck_track"
            }
            if let n = fadeIn, !(0...24).contains(n) { return "clip \(name): fade_in" }
            if let n = fadeOut, !(0...24).contains(n) { return "clip \(name): fade_out" }
            if let n = strokeFrame, !frames.indices.contains(n) { return "clip \(name): stroke_frame" }
            if let f = feather, !(0...64).contains(f) { return "clip \(name): feather" }
            return nil
        }
    }

    /// The pack without its video clips (the Watch, which keeps PNG clips).
    public var withoutVideoClips: AliveManifest {
        var m = self
        m.clips = clips.map { $0.filter { $0.video == nil } }
        return m
    }

    /// The pack's clip for a gesture, if it has one.
    public func clip(_ name: BodyClipName) -> BodyClip? {
        clips?.first { $0.name == name.rawValue }
    }

    /// The clips whose every frame and front `exists` (a pack's kept files, checked as it loads): a clip with a
    /// missing frame or front is left out whole rather than shown with a hole (or a hand lost under her head).
    public func keepingClips(whereFilesExist exists: (String) -> Bool) -> AliveManifest {
        var m = self
        m.clips = clips.map { $0.filter { $0.frames.allSatisfy { exists($0.file) && ($0.front.map(exists) ?? true) } } }
        return m
    }

    /// The clip frame `frame` shows (bodyDrawList draws it over the canvas, its front over her head): the clip's
    /// name, the frame's index and all its frames, for the app's ClipFrameCache. nil: no clip plays.
    public func playingClipFrame(for frame: AliveFrame) -> (clip: String, index: Int, frames: [BodyClip.Frame])? {
        guard body != nil, let now = frame.body.clip, let c = clip(now.name), let shown = c.play(elapsed: now.elapsed) else {
            return nil
        }
        return (c.name, shown.frame, c.frames)
    }

    /// The clips a player of this picture hands the director: every one the pack draws, unless it shows her head and
    /// shoulders only (`square`), where a gesture would be cut off. Every player asks here: one that forgets to leaves
    /// her standing still whatever she is asked to do (build 51 on a phone, 2026-12-22).
    public func playerClips(square: Bool) -> [BodyClipName: TimeInterval] {
        square ? [:] : clipLengths
    }

    /// How long each of the pack's clips plays (the director picks only among these).
    public var clipLengths: [BodyClipName: TimeInterval] {
        var out: [BodyClipName: TimeInterval] = [:]
        for c in clips ?? [] { if let n = BodyClipName(rawValue: c.name) { out[n] = c.length } }
        return out
    }
}

/// The decoded frames of the clip that plays, kept within a byte cap (the lead's review: a clip is up to 240
/// full-canvas frames and must never sit in memory whole). Each draw asks for one frame: it and the next `ahead` are
/// decoded and kept (the next first to go when over the cap), frames already played are dropped, and another clip
/// starts it afresh. A frame that will not decode leaves the last good one showing (her figure never vanishes
/// for a frame). The app empties it when a clip ends and on a memory warning. Plain Swift, so the cap is
/// tested on Linux; `Value` is the platform's images for a frame (the frame and its front, if it has one: `load`
/// counts both in its bytes).
public struct ClipFrameCache<Value> {
    public let capBytes: Int
    public let ahead: Int
    public private(set) var clip: String?
    private var kept: [Int: (value: Value, bytes: Int)] = [:]
    private var lastGood: (index: Int, value: Value)?

    public static var defaultCap: Int { 64 * 1024 * 1024 }

    public init(capBytes: Int = Self.defaultCap, ahead: Int = 3) {
        (self.capBytes, self.ahead) = (capBytes, max(0, ahead))
    }

    /// What it holds now, bytes.
    public var bytes: Int { kept.values.reduce(0) { $0 + $1.bytes } }
    /// The frames it holds (tests).
    public var indices: [Int] { kept.keys.sorted() }

    /// Frame `index` of clip `name` (whose frames are `frames`), decoding with `load` (the images and their decoded
    /// bytes, or nil when a file will not decode). nil only when no frame of this clip has decoded yet.
    public mutating func frame(clip name: String, index: Int, frames: [AliveManifest.BodyClip.Frame],
                               load: (AliveManifest.BodyClip.Frame) -> (value: Value, bytes: Int)?) -> Value? {
        if name != clip { clear(); clip = name }
        guard index >= 0, index < frames.count else { return lastGood?.value }
        for i in kept.keys where i < index { kept[i] = nil }   // played
        let wanted = Array(index...min(frames.count - 1, index + ahead))
        for i in wanted where kept[i] == nil {
            guard let loaded = load(frames[i]) else { continue }
            // Room for the frame: the furthest ahead go first; the frame being drawn always gets in.
            while bytes + loaded.bytes > capBytes, let far = kept.keys.filter({ $0 > i }).max() ?? (i == index ? kept.keys.max() : nil) {
                kept[far] = nil
            }
            if bytes + loaded.bytes > capBytes && i != index { break }
            kept[i] = loaded
        }
        if let now = kept[index]?.value { lastGood = (index, now); return now }
        return lastGood?.value
    }

    /// Everything goes (a clip ended, a memory warning).
    public mutating func clear() {
        kept.removeAll()
        lastGood = nil
        clip = nil
    }
}

extension AliveConditions {
    /// Whether her face and body keep care now, from the speaks-first ledger the iPhone keeps: the care EPISODE
    /// (SpeaksFirstLedger.careEpisode), not the narrower hold, which one turn read clear lifts. The episode begins with a
    /// turn the crisis screen flagged and runs until its fixed check-in has rung and been answered (review-64 MUST 1,
    /// care-after: after a flag and one clear turn she must not greet, wander, wave or call before that). While it holds:
    /// no clips, no cues, the calm idle only. The iPhone asks its book the same (SpeaksFirstBook.careEpisode(turn: nil,
    /// at:)), which reads this ledger.
    public static func care(ledger: SpeaksFirstLedger, at now: Date) -> Bool { ledger.careEpisode(at: now) }
}

extension AliveManifest.BodyClip {
    /// A clip with `frames`, or with `video` in their place (one frame per neck_track point).
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        canvas = try c.decode(AliveManifest.Canvas.self, forKey: .canvas)
        neckTrack = try c.decode([Neck].self, forKey: .neckTrack)
        fadeIn = try c.decodeIfPresent(Int.self, forKey: .fadeIn)
        fadeOut = try c.decodeIfPresent(Int.self, forKey: .fadeOut)
        feather = try c.decodeIfPresent(Double.self, forKey: .feather)
        video = try c.decodeIfPresent(String.self, forKey: .video)
        ownHead = try c.decodeIfPresent(Bool.self, forKey: .ownHead) ?? false
        strokeFrame = try c.decodeIfPresent(Int.self, forKey: .strokeFrame)
        if let given = try c.decodeIfPresent([Frame].self, forKey: .frames) {
            frames = given
        } else if let video {
            frames = neckTrack.indices.map { Frame(file: video, hold: 1, videoFrame: $0) }
        } else {
            throw DecodingError.keyNotFound(CodingKeys.frames, .init(codingPath: c.codingPath, debugDescription: "frames or video"))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(canvas, forKey: .canvas)
        try c.encode(neckTrack, forKey: .neckTrack)
        try c.encodeIfPresent(fadeIn, forKey: .fadeIn)
        try c.encodeIfPresent(fadeOut, forKey: .fadeOut)
        try c.encodeIfPresent(feather, forKey: .feather)
        if ownHead { try c.encode(true, forKey: .ownHead) }
        try c.encodeIfPresent(strokeFrame, forKey: .strokeFrame)
        if let video { try c.encode(video, forKey: .video) } else { try c.encode(frames, forKey: .frames) }
    }
}

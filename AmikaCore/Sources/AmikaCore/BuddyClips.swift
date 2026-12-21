import Foundation

// A buddy's motion clips: per-mood stills come first, each approved by the person, and real motion clips after them,
// as with Amika (the lead, 2026-12-20). A clip is in the same shape as Amika's pack clips (art/MANIFEST.md "Clips"):
// frames each held some frames at 24 fps, crossfading with the still at its start and end. Unlike hers, a buddy is
// drawn whole: `own_head` is true and there is no neck track and no live head over the frames.
//
// In the app: `Buddies/<buddy>.json` beside the stills, {"clips": [...]}, one clip per mood at most, named by the
// mood; its frames are `Buddies/<file>` (WebP). The player plays a mood's clip once as the mood begins, then rests on
// the mood's still with its idle motion. No clip: the still alone, as now. Never in care or as a still (the same
// conditions that hold a buddy still hold its clips).

/// One buddy's clips (`Buddies/<buddy>.json`).
public struct BuddyClips: Codable, Sendable, Equatable {
    public var clips: [BuddyClip]

    public init(clips: [BuddyClip]) {
        self.clips = clips
    }

    /// The mood's clip, if this buddy has a valid one.
    public func clip(for mood: BuddyMood) -> BuddyClip? {
        clips.first { $0.mood == mood && $0.problem() == nil }
    }

    /// Every file the clips use, for the per-target file cap.
    public var files: Set<String> { Set(clips.flatMap { $0.frames.map(\.file) }) }

    /// The most files a target may ship for all the buddies' clips (desk-life's cap per target).
    public static let maxFilesPerTarget = 512

    /// The manifest's resource name for a buddy (beside its stills), without its extension.
    public static func manifest(_ buddy: Buddy) -> String { buddy.id }

    public static func decode(_ data: Data) -> BuddyClips? {
        try? JSONDecoder().decode(BuddyClips.self, from: data)
    }
}

/// One mood's clip.
public struct BuddyClip: Codable, Sendable, Equatable {
    /// The mood it plays (`BuddyMood` raw value). Not blink or talk: those are frames of the still.
    public var name: String
    public var frames: [Frame]
    public var canvas: AliveManifest.Canvas
    public var fadeIn: Int?
    public var fadeOut: Int?
    /// The buddy is drawn whole in every frame: no live head goes over it. Must be true for a buddy.
    public var ownHead: Bool?

    public struct Frame: Codable, Sendable, Equatable {
        public var file: String
        /// Frames at 24 fps, 1...6.
        public var hold: Int

        public init(file: String, hold: Int) {
            (self.file, self.hold) = (file, hold)
        }
    }

    enum CodingKeys: String, CodingKey {
        case name, frames, canvas
        case fadeIn = "fade_in"
        case fadeOut = "fade_out"
        case ownHead = "own_head"
    }

    public init(name: String, frames: [Frame], canvas: AliveManifest.Canvas, fadeIn: Int? = nil, fadeOut: Int? = nil,
                ownHead: Bool? = true) {
        (self.name, self.frames, self.canvas, self.fadeIn, self.fadeOut, self.ownHead) =
            (name, frames, canvas, fadeIn, fadeOut, ownHead)
    }

    public var mood: BuddyMood? {
        guard let mood = BuddyMood(rawValue: name), mood != .blink, mood != .talk else { return nil }
        return mood
    }

    /// The same timing as Amika's clips: her BodyClip's play, with no neck track.
    var timing: AliveManifest.BodyClip {
        AliveManifest.BodyClip(name: name, frames: frames.map { .init(file: $0.file, hold: $0.hold) }, canvas: canvas,
                               neckTrack: [], fadeIn: fadeIn, fadeOut: fadeOut, feather: nil)
    }

    /// How long it plays, seconds.
    public var length: TimeInterval { timing.length }

    /// The frame shown `elapsed` seconds in and how solid it is over the still (0...1); nil once over.
    public func play(elapsed: TimeInterval) -> (frame: Int, opacity: Double)? {
        timing.play(elapsed: elapsed)
    }

    /// Why the app would not play it; nil when it is fine.
    public func problem() -> String? {
        if mood == nil { return "clip \(name): not a buddy mood" }
        if ownHead != true { return "clip \(name): a buddy's clip draws its own head (own_head: true)" }
        if frames.isEmpty || frames.count > AliveManifest.BodyClip.maxFrames { return "clip \(name): frames" }
        if canvas.width <= 0 || canvas.height <= 0 { return "clip \(name): canvas" }
        for f in frames where !Self.plainName(f.file) || !(1...6).contains(f.hold) { return "clip \(name): frame \(f.file)" }
        if let n = fadeIn, n < 0 || n > frames.count { return "clip \(name): fade_in" }
        if let n = fadeOut, n < 0 || n > frames.count { return "clip \(name): fade_out" }
        return nil
    }

    /// A file beside the stills: a plain WebP or PNG name, no folders, not hidden.
    static func plainName(_ file: String) -> Bool {
        let lower = file.lowercased()
        return !file.isEmpty && !file.hasPrefix(".") && !file.contains("/") && !file.contains("\\")
            && (lower.hasSuffix(".webp") || lower.hasSuffix(".png"))
    }
}

import Foundation

// The motion library's manifest, schema "amika-motion/1", written by Amika Studio (`amika-studio motion`,
// amika-watch-bridge/studio/motion.py; docs/STUDIO.md). One manifest per target (watch-40 ... watch-49, phone), the
// same targets and square canvases as the alive art (amika-alive/1). Each clip starts and ends on the rest pose (the
// alive base image), so a player can cut between the alive stills and a clip without a jump. Watch clips are HEVC
// drawn over black (no alpha); iPhone clips are H.264 with packed alpha (colour in the left half, alpha in the right).
// Lip-sync over a clip: the alive mouth patches, moved each frame by `mouthTrack` (dx, dy in canvas px; scale about the
// mouth patch's centre), when `mouthOverlay`. Watch budget: spec 4.5's 200 KB per target unless the user changes it.
// The private, git-ignored set (D-009) is bundled like the alive art; without it the apps keep the alive stills.

public struct MotionManifest: Codable, Sendable, Equatable {
    public static let schemaV1 = "amika-motion/1"

    public struct Canvas: Codable, Sendable, Equatable {
        public var width: Double
        public var height: Double
    }

    public struct Model: Codable, Sendable, Equatable {
        public var id: String
        public var revision: String?
        public var license: String?
    }

    public struct FaceSimilarity: Codable, Sendable, Equatable {
        public var min: Double
        public var mean: Double
    }

    public enum Kind: String, Codable, Sendable { case loop, gesture }
    public enum Alpha: String, Codable, Sendable {
        case none
        case packedRight = "packed_right"
    }

    /// Where the mouth patches go in one frame: offset from their alive position (canvas px) and scale.
    public struct MouthOffset: Sendable, Equatable {
        public var dx: Double
        public var dy: Double
        public var scale: Double
        public static let zero = MouthOffset(dx: 0, dy: 0, scale: 1)
    }

    public struct Clip: Codable, Sendable, Equatable {
        public var id: String
        public var kind: Kind
        /// PetState raw values the clip may play in (a loop plays while the state lasts).
        public var states: [String]
        /// What triggers a gesture ("greeting", "yes", "no", "laugh", ...); nil for loops.
        public var cue: String?
        public var file: String
        public var codec: String
        public var alpha: Alpha
        public var fps: Double
        public var frameCount: Int
        public var durationMs: Int
        public var bytes: Int
        public var sha256: String
        public var startsOnRest: Bool
        public var endsOnRest: Bool
        public var restSeam: Double
        public var faceSimilarity: FaceSimilarity
        public var mouthOverlay: Bool
        public var mouthTrack: [[Double]]

        enum CodingKeys: String, CodingKey {
            case id, kind, states, cue, file, codec, alpha, fps, bytes, sha256
            case frameCount = "frame_count"
            case durationMs = "duration_ms"
            case startsOnRest = "starts_on_rest"
            case endsOnRest = "ends_on_rest"
            case restSeam = "rest_seam"
            case faceSimilarity = "face_similarity"
            case mouthOverlay = "mouth_overlay"
            case mouthTrack = "mouth_track"
        }

        public var duration: TimeInterval { Double(durationMs) / 1000 }

        /// The frame shown `elapsed` seconds after the clip started: loops wrap, gestures hold their last (rest) frame.
        public func frameIndex(at elapsed: TimeInterval) -> Int {
            guard frameCount > 0, fps > 0 else { return 0 }
            let raw = Int((max(0, elapsed) * fps).rounded(.down))
            switch kind {
            case .loop: return raw % Swift.max(1, frameCount - 1)  // the last frame equals the first: skip it
            case .gesture: return Swift.min(raw, frameCount - 1)
            }
        }

        /// Whether a gesture has played out (a loop never finishes on its own).
        public func finished(at elapsed: TimeInterval) -> Bool {
            kind == .gesture && elapsed >= duration
        }

        /// Where to draw the alive mouth patches in `frame`; nil when the clip's own mouth shows (no overlay).
        public func mouthOffset(frame: Int) -> MouthOffset? {
            guard mouthOverlay else { return nil }
            guard !mouthTrack.isEmpty else { return .zero }
            let row = mouthTrack[Swift.min(Swift.max(0, frame), mouthTrack.count - 1)]
            guard row.count >= 2 else { return .zero }
            return MouthOffset(dx: row[0], dy: row[1], scale: row.count >= 3 ? row[2] : 1)
        }
    }

    public var schema: String
    public var target: String
    public var canvas: Canvas
    public var fps: Double
    public var rest: String
    public var background: String?
    public var model: Model
    public var clips: [Clip]
    public var bytesTotal: Int
    public var budgetBytes: Int?
    public var withinBudget: Bool?
    public var credits: [String]?

    enum CodingKeys: String, CodingKey {
        case schema, target, canvas, fps, rest, background, model, clips, credits
        case bytesTotal = "bytes_total"
        case budgetBytes = "budget_bytes"
        case withinBudget = "within_budget"
    }

    public enum LoadError: Error, Equatable {
        case wrongSchema(String)
        case broken([String])
    }

    /// Decodes and checks a manifest; a manifest that breaks a promise is refused (the player keeps the stills).
    public static func decode(_ data: Data) throws -> MotionManifest {
        let manifest = try JSONDecoder().decode(MotionManifest.self, from: data)
        guard manifest.schema == schemaV1 else { throw LoadError.wrongSchema(manifest.schema) }
        let problems = manifest.problems()
        guard problems.isEmpty else { throw LoadError.broken(problems) }
        return manifest
    }

    /// Every promise a player relies on that this manifest breaks; [] when sound.
    public func problems() -> [String] {
        var out: [String] = []
        var seen = Set<String>()
        for clip in clips {
            if !seen.insert(clip.id).inserted { out.append("\(clip.id): duplicate id") }
            if !(clip.startsOnRest && clip.endsOnRest) { out.append("\(clip.id): does not start and end on rest") }
            if clip.frameCount < 2 { out.append("\(clip.id): frame_count") }
            if clip.mouthTrack.count != clip.frameCount { out.append("\(clip.id): mouth_track length") }
            if clip.file.contains("/") || clip.file.contains("\\") || clip.file.hasPrefix(".") {
                out.append("\(clip.id): file name")
            }
            if target.hasPrefix("watch"), clip.alpha != .none { out.append("\(clip.id): Watch clips have no alpha") }
        }
        if bytesTotal != clips.reduce(0, { $0 + $1.bytes }) { out.append("bytes_total") }
        return out
    }

    /// The loops that may play in `state`; `variant` picks among several (e.g. a counter), stably.
    public func loop(for state: PetState, variant: Int = 0) -> Clip? {
        let fitting = clips.filter { $0.kind == .loop && $0.states.contains(state.rawValue) }
        guard !fitting.isEmpty else { return nil }
        return fitting[((variant % fitting.count) + fitting.count) % fitting.count]
    }

    /// The gesture for a cue ("greeting", "yes", "no", ...), if the library has one.
    public func gesture(cue: String) -> Clip? {
        clips.first { $0.kind == .gesture && $0.cue == cue }
    }

    /// The bundled asset name of a clip or the rest image, as the alive art names its files.
    public func assetName(_ file: String) -> String {
        "amika_motion_\(target)_" + ((file as NSString).deletingPathExtension)
    }

    /// Whether a target's clips are worth bundling: within the Watch budget when it has one.
    public var fitsBudget: Bool {
        guard let budgetBytes else { return true }
        return bytesTotal <= budgetBytes
    }
}

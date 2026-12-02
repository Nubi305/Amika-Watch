import Foundation

// The art manifest, schema "amika-alive/1", as the art tooling piece defined it (art/MANIFEST.md, branch
// claude/v15-alive-art): one manifest per target (watch-40 ... watch-49, phone), a base image plus small RGBA patches
// pasted over it. Both art methods ("layers" and "pose") write the same format. The private, git-ignored set (D-009)
// is bundled as `amika_alive_<target>_<file stem>` images plus the data asset `amika_alive_<target>_manifest`;
// without it the apps draw AmikaFace. Everything about choosing images lives here, tested on Linux; the SwiftUI player
// only draws the patches this returns.

public struct AliveManifest: Codable, Sendable, Equatable {
    public static let schemaV1 = "amika-alive/1"

    public struct Canvas: Codable, Sendable, Equatable {
        public var width: Double
        public var height: Double
    }

    public struct Point: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double
    }

    /// One patch: an RGBA image `width` x `height` drawn with its top-left at (x, y), canvas pixels. `file` nil means
    /// the base already shows this state: nothing is drawn.
    public struct Patch: Codable, Sendable, Equatable {
        public var file: String?
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double

        enum CodingKeys: String, CodingKey { case file, x, y, width, height }

        /// A null-file patch may leave out its rect (`{"file": null}`: the base itself).
        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            file = try c.decodeIfPresent(String.self, forKey: .file)
            let required = file != nil
            func number(_ key: CodingKeys) throws -> Double {
                required ? try c.decode(Double.self, forKey: key) : try c.decodeIfPresent(Double.self, forKey: key) ?? 0
            }
            x = try number(.x)
            y = try number(.y)
            width = try number(.width)
            height = try number(.height)
        }
    }

    public struct Layer: Codable, Sendable, Equatable {
        public var `default`: String?
        public var states: [String: Patch]
    }

    public struct Sequence: Codable, Sendable, Equatable {
        public var fps: Double
        public var loop: Bool?
        public var frames: [Patch]
    }

    /// The layer states one emotion asks for (eyes, mouth, brows, blush); the director may override.
    public typealias Emotion = [String: String]

    public var schema: String
    public var target: String?
    public var method: String?
    public var canvas: Canvas
    public var base: String
    public var pivot: Point?
    public var layers: [String: Layer]
    public var sequences: [String: Sequence]?
    public var emotions: [String: Emotion]?
    public var bytesTotal: Int?
    public var budgetBytes: Int?
    public var credits: [String]?

    enum CodingKeys: String, CodingKey {
        case schema, target, method, canvas, base, pivot, layers, sequences, emotions, credits
        case bytesTotal = "bytes_total"
        case budgetBytes = "budget_bytes"
    }

    public enum Problem: Error, Equatable {
        case notJSON
        case unknownSchema(String)
        case missing(String)
        case badPatch(String)
    }

    /// Decodes and checks the manifest. A manifest the runtime cannot draw is rejected whole (the apps then draw
    /// AmikaFace), never drawn half. Unknown keys are ignored (the schema grows additively).
    public static func decode(_ data: Data) throws -> AliveManifest {
        let manifest: AliveManifest
        do {
            manifest = try JSONDecoder().decode(AliveManifest.self, from: data)
        } catch {
            throw Problem.notJSON
        }
        try manifest.validate()
        return manifest
    }

    public func validate() throws {
        guard schema == Self.schemaV1 else { throw Problem.unknownSchema(schema) }
        guard canvas.width > 0, canvas.height > 0 else { throw Problem.missing("canvas") }
        guard !base.isEmpty else { throw Problem.missing("base") }
        // Blinking and lip-sync need these two layers with a closed state each.
        guard layers["eyes"]?.states["closed"] != nil else { throw Problem.missing("eyes.closed") }
        guard layers["mouth"]?.states["a"] != nil else { throw Problem.missing("mouth.a") }
        func check(_ patch: Patch, _ name: String) throws {
            guard patch.file == nil || (patch.width > 0 && patch.height > 0 && patch.x >= 0 && patch.y >= 0
                                        && patch.x + patch.width <= canvas.width + 0.5
                                        && patch.y + patch.height <= canvas.height + 0.5) else {
                throw Problem.badPatch(name)
            }
        }
        for (layer, value) in layers {
            for (name, patch) in value.states { try check(patch, "\(layer).\(name)") }
        }
        for (name, sequence) in sequences ?? [:] {
            guard sequence.fps > 0, !sequence.frames.isEmpty else { throw Problem.badPatch("sequences.\(name)") }
            for (i, patch) in sequence.frames.enumerated() { try check(patch, "sequences.\(name)[\(i)]") }
        }
    }

    // MARK: targets and asset names

    /// Watch targets and the screen width (px) each was made for (art tooling: sprite side = 0.74 x screen width).
    public static let watchTargets: [(target: String, screenWidth: Double)] = [
        ("watch-40", 324), ("watch-41", 352), ("watch-42", 374), ("watch-44", 368),
        ("watch-45", 396), ("watch-46", 416), ("watch-49", 410),
    ]
    public static let phoneTarget = "phone"

    /// The Watch targets to try for a screen `pixels` wide, nearest first (a Watch whose set is not bundled falls back
    /// to the next nearest).
    public static func watchTargets(forScreenWidthPixels pixels: Double) -> [String] {
        watchTargets.sorted { abs($0.screenWidth - pixels) < abs($1.screenWidth - pixels) }.map(\.target)
    }

    /// The data asset holding a target's manifest.
    public static func manifestAsset(target: String) -> String { "amika_alive_\(target)_manifest" }

    /// The image asset of a manifest file: `amika_alive_<target>_<file stem>`.
    public static func imageAsset(target: String, file: String) -> String {
        let name = (file as NSString).lastPathComponent
        let stem = (name as NSString).deletingPathExtension
        return "amika_alive_\(target)_\(stem)"
    }

    /// The base's image asset for this manifest.
    public var baseAsset: String { Self.imageAsset(target: target ?? "", file: base) }

    public func asset(_ patch: Patch) -> String? {
        patch.file.map { Self.imageAsset(target: target ?? "", file: $0) }
    }

    /// Breathing and sway turn around this point (unit coordinates); default near her chin.
    public var anchor: Point { pivot ?? Point(x: 0.5, y: 0.92) }

    // MARK: choosing patches

    static let eyeNames: [AliveEyes: String] = [
        .open: "open", .half: "half", .closed: "closed", .happyClosed: "happy_closed", .surprised: "surprised",
        .lookUp: "look_up",
    ]
    static let eyeFallbacks: [AliveEyes: [String]] = [.half: ["closed"], .happyClosed: ["closed"]]
    static let mouthFallbacks: [AliveMouth: [String]] = [
        .i: ["e", "a"], .e: ["i", "a"], .u: ["o", "a"], .o: ["u", "a"],
    ]
    static let browNames: [AliveBrows: String] = [.worried: "sad", .focused: "raised"]

    /// The patch for a layer state; a missing state falls back (closest shape, then the layer default). nil = draw
    /// nothing (the base shows it, or the layer has nothing for it).
    func pick(_ layer: String, _ names: [String]) -> Patch? {
        guard let value = layers[layer] else { return nil }
        for name in names { if let patch = value.states[name] { return patch.file == nil ? nil : patch } }
        guard let fallback = value.default, let patch = value.states[fallback] else { return nil }
        return patch.file == nil ? nil : patch
    }

    public func eyes(_ wanted: AliveEyes) -> Patch? {
        pick("eyes", [Self.eyeNames[wanted] ?? "open"] + (Self.eyeFallbacks[wanted] ?? []))
    }

    public func mouth(_ wanted: AliveMouth) -> Patch? {
        pick("mouth", [wanted.rawValue] + (Self.mouthFallbacks[wanted] ?? []))
    }

    /// Brows and blush are optional layers with no default: absent or unknown = nothing drawn.
    public func brows(_ wanted: AliveBrows) -> Patch? {
        guard let name = Self.browNames[wanted], let patch = layers["brows"]?.states[name] else { return nil }
        return patch.file == nil ? nil : patch
    }

    public func blush(_ on: Bool) -> Patch? {
        guard on, let patch = layers["blush"]?.states["on"] else { return nil }
        return patch.file == nil ? nil : patch
    }

    /// Sway sequences (pose art, `phone` only) are decoded and validated but not drawn: the eye and mouth patches are
    /// cut against the neutral head and would sit off a swayed frame (art tooling, 2026-12-02), so sway is always the
    /// player's rotation around `pivot`. A null frame file means "the base itself"; a frame's `head` angles are ignored.
    /// The patches to draw over the base, in order: eyes, brows, mouth, blush.
    public func patches(for frame: AliveFrame) -> [Patch] {
        [eyes(frame.eyes), brows(frame.brows), mouth(frame.mouth), blush(frame.blush)].compactMap { $0 }
    }
}

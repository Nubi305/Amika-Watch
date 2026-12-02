import Foundation

// The art manifest (schema "amika-alive/1", art/MANIFEST.md, agreed with the art tooling piece): how the private,
// git-ignored sprite set (D-009) is laid out. The apps read it from the data asset `amika_alive_manifest` when the
// private catalog is present; without it they draw AmikaFace. Everything about choosing images lives here, so it is
// tested on Linux; the SwiftUI player only draws the layers this returns.

public struct AliveManifest: Codable, Sendable, Equatable {
    public static let schemaV1 = "amika-alive/1"
    public static let assetName = "amika_alive_manifest"

    public enum Kind: String, Codable, Sendable {
        case layered, frames
    }

    public struct Canvas: Codable, Sendable, Equatable {
        public var w: Double
        public var h: Double
    }

    /// One patch: an image the exact size of `rect` (canvas pixels, origin top-left), feathered alpha.
    public struct Patch: Codable, Sendable, Equatable {
        public var image: String
        public var rect: [Double]

        public var x: Double { rect.count == 4 ? rect[0] : 0 }
        public var y: Double { rect.count == 4 ? rect[1] : 0 }
        public var width: Double { rect.count == 4 ? rect[2] : 0 }
        public var height: Double { rect.count == 4 ? rect[3] : 0 }
    }

    public struct Layer: Codable, Sendable, Equatable {
        public var variants: [String: Patch]
    }

    public struct Frame: Codable, Sendable, Equatable {
        public var image: String
        public var eyes: String?
        public var mouth: String?
        public var emotion: String?
        public var sway: Double?
        public var breath: Double?
    }

    public var schema: String
    public var kind: Kind
    public var canvas: Canvas
    public var sizes: [String: Double]?
    public var base: String
    public var emotions: [String: String]?
    public var layers: [String: Layer]?
    public var frames: [Frame]?
    public var credits: String?

    public enum Problem: Error, Equatable {
        case notJSON
        case unknownSchema(String)
        case missing(String)
        case badRect(String)
    }

    /// Decodes and checks the manifest. A manifest the runtime cannot draw is rejected whole (the apps then draw
    /// AmikaFace), never drawn half.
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
        guard canvas.w > 0, canvas.h > 0 else { throw Problem.missing("canvas") }
        switch kind {
        case .layered:
            guard let eyes = layers?["eyes"], eyes.variants["open"] != nil, eyes.variants["closed"] != nil else {
                throw Problem.missing("eyes.open/closed")
            }
            guard let mouth = layers?["mouth"], mouth.variants["closed"] != nil, mouth.variants["a"] != nil else {
                throw Problem.missing("mouth.closed/a")
            }
            for (layer, value) in layers ?? [:] {
                for (name, patch) in value.variants {
                    guard patch.rect.count == 4, patch.width > 0, patch.height > 0, patch.x >= 0, patch.y >= 0,
                          patch.x + patch.width <= canvas.w + 0.5, patch.y + patch.height <= canvas.h + 0.5 else {
                        throw Problem.badRect("\(layer).\(name)")
                    }
                }
            }
        case .frames:
            guard let frames, !frames.isEmpty else { throw Problem.missing("frames") }
        }
    }

    // MARK: choosing images

    /// The size set for a face drawn `pixels` wide: the smallest set at least that wide, else the largest. nil = the
    /// manifest has one unsuffixed set.
    public func sizeSuffix(forPixels pixels: Double) -> String? {
        guard let sizes, !sizes.isEmpty else { return nil }
        let sorted = sizes.sorted { $0.value < $1.value }
        return (sorted.first { $0.value >= pixels } ?? sorted.last)?.key
    }

    /// Asset name of `name` in the chosen size set.
    public static func asset(_ name: String, suffix: String?) -> String {
        guard let suffix else { return name }
        return "\(name)_\(suffix)"
    }

    /// The base image for a state: its own emotion base when the art has one, else the plain base.
    public func baseImage(for state: PetState) -> String {
        emotions?[state.rawValue] ?? base
    }

    /// Eye variant to use, with the fallbacks of art/MANIFEST.md when the art lacks one.
    public func eyes(_ wanted: AliveEyes) -> Patch? {
        pick(layer: "eyes", wanted.rawValue, fallbacks: Self.eyeFallbacks[wanted] ?? [])
    }

    public func mouth(_ wanted: AliveMouth) -> Patch? {
        pick(layer: "mouth", wanted.rawValue, fallbacks: Self.mouthFallbacks[wanted] ?? [])
    }

    public func brows(_ wanted: AliveBrows) -> Patch? {
        wanted == .none ? nil : layers?["brows"]?.variants[wanted.rawValue]
    }

    public func blush(_ on: Bool) -> Patch? {
        on ? layers?["blush"]?.variants["on"] : nil
    }

    static let eyeFallbacks: [AliveEyes: [String]] = [
        .half: ["closed"], .happyClosed: ["closed"], .surprised: ["open"], .lookUp: ["open"], .open: [], .closed: [],
    ]
    static let mouthFallbacks: [AliveMouth: [String]] = [
        .i: ["e", "a"], .e: ["i", "a"], .u: ["o", "a"], .o: ["u", "a"], .smile: ["closed"], .frown: ["closed"],
        .a: [], .closed: [],
    ]

    private func pick(layer: String, _ name: String, fallbacks: [String]) -> Patch? {
        guard let variants = layers?[layer]?.variants else { return nil }
        for key in [name] + fallbacks { if let patch = variants[key] { return patch } }
        return nil
    }

    /// Route B (posing model): the frame nearest to what the director wants. Exact eyes and mouth matches weigh most,
    /// then the emotion, then breath and sway.
    public func nearestFrame(to frame: AliveFrame) -> Frame? {
        guard let frames, !frames.isEmpty else { return nil }
        let breath = (frame.scale - 1) / AliveDirector.breathAmplitude * 2 - 1
        let sway = frame.swayDegrees / AliveDirector.swayAmplitude
        func cost(_ f: Frame) -> Double {
            var c = 0.0
            if f.eyes != frame.eyes.rawValue { c += f.eyes == nil ? 2 : 4 }
            if f.mouth != frame.mouth.rawValue { c += f.mouth == nil ? 2 : 4 }
            if f.emotion != frame.state.rawValue { c += f.emotion == nil ? 1 : 3 }
            c += abs((f.breath ?? 0) - breath) * 0.5
            c += abs((f.sway ?? 0) - sway) * 0.5
            return c
        }
        return frames.min { cost($0) < cost($1) }
    }

    /// The patches to draw over the base for a frame, in drawing order (eyes, brows, mouth, blush). Layered only.
    public func patches(for frame: AliveFrame) -> [Patch] {
        guard kind == .layered else { return [] }
        return [eyes(frame.eyes), brows(frame.brows), mouth(frame.mouth), blush(frame.blush)]
            .compactMap { $0 }
    }
}

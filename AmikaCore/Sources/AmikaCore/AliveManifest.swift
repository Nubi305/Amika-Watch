import Foundation

// The art manifest, schema "amika-alive/1", as the art tooling piece defined it (art/MANIFEST.md, branch
// claude/v15-alive-art): one manifest per target (watch-40 ... watch-49, phone), a base image plus small RGBA patches
// pasted over it. Both art methods ("layers" and "pose") write the same format. The private, git-ignored set (D-009)
// is bundled as `amika_alive_<target>_<file stem>` images plus the data asset `amika_alive_<target>_manifest`;
// without it the apps show the placeholder (HerLook.swift). Everything about choosing images lives here, tested on Linux; the SwiftUI player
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

        public init(file: String?, x: Double, y: Double, width: Double, height: Double) {
            self.file = file
            self.x = x
            self.y = y
            self.width = width
            self.height = height
        }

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

    /// One piece of a grouped picture (art/MANIFEST.md "Groups"): an RGBA image with its top-left at (x, y), canvas
    /// pixels. Head and hair pieces may reach beyond the canvas (negative x or y); the result is clipped to it.
    public struct Group: Codable, Sendable, Equatable {
        public var name: String
        public var file: String
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        /// The share of the head's movement this piece takes: body 0, back hair 0.7, head 1, front hair 1.15.
        public var follow: Double
        /// The skirt only (art/MANIFEST.md "Full body"): its turn at the body's full skirt swing, degrees, about
        /// `swayPivot` (its waistband; default the top centre of its picture).
        public var swayDeg: Double?
        public var swayPivot: Point?

        enum CodingKeys: String, CodingKey {
            case name, file, x, y, width, height, follow
            case swayDeg = "sway_deg"
            case swayPivot = "sway_pivot"
        }
    }

    /// Her whole body on a tall canvas (art/MANIFEST.md "Full body"), canvas pixels: the top of her hair, her waist
    /// (breathing stretches her above it) and her feet.
    public struct FullBody: Codable, Sendable, Equatable {
        public var headTopY: Double
        public var waistY: Double
        public var feetY: Double

        enum CodingKeys: String, CodingKey {
            case headTopY = "head_top_y"
            case waistY = "waist_y"
            case feetY = "feet_y"
        }
    }

    /// Her chin: an ellipse (canvas pixels) whose head pixels are drawn `drop` px lower at a wide-open mouth.
    public struct Jaw: Codable, Sendable, Equatable {
        public var cx: Double
        public var cy: Double
        public var rx: Double
        public var ry: Double
        public var drop: Double
    }

    public struct Head: Codable, Sendable, Equatable {
        /// The neck, canvas pixels: the head turns about it.
        public var pivot: Point
        public var jaw: Jaw?
        /// The most her head turns, degrees, everything together (listening tilt, sway, speech, a nod). Absent: 1.8.
        public var maxTurnDeg: Double?
        /// The most the art tool's seam check allows for a pack with long-hair bands, degrees (art/alive.py
        /// seam_turn_limit). A max_turn_deg over 1.8 needs bands and this at least as large.
        public var seamTurnDeg: Double?

        enum CodingKeys: String, CodingKey {
            case pivot, jaw
            case maxTurnDeg = "max_turn_deg"
            case seamTurnDeg = "seam_turn_deg"
        }
    }

    /// The layer states one emotion asks for (eyes, mouth, brows, blush); the director may override.
    public typealias Emotion = [String: String]

    public var schema: String
    public var target: String?
    public var method: String?
    public var canvas: Canvas
    public var base: String
    public var pivot: Point?
    public var groups: [Group]?
    public var head: Head?
    /// Her full body, cut into parts on joints (BodyRig.swift, art/MANIFEST.md "Body"). Optional and additive.
    public var body: BodyRig?
    /// Her whole body, head to toe, on a tall canvas (art/MANIFEST.md "Full body"). Optional and additive.
    public var fullBody: FullBody?
    /// Her gestures as whole-figure clips, her live head on top (BodyClip.swift, art/MANIFEST.md "Clips"). Optional
    /// and additive; they need `body` (its head is drawn on them).
    public var clips: [BodyClip]?
    public var layers: [String: Layer]
    public var sequences: [String: Sequence]?
    public var emotions: [String: Emotion]?
    public var bytesTotal: Int?
    public var budgetBytes: Int?
    public var credits: [String]?

    enum CodingKeys: String, CodingKey {
        case schema, target, method, canvas, base, pivot, groups, head, body, layers, sequences, emotions, credits
        case clips
        case fullBody = "full_body"
        case bytesTotal = "bytes_total"
        case budgetBytes = "budget_bytes"
    }

    public enum Problem: Error, Equatable {
        case notJSON
        case unknownSchema(String)
        case missing(String)
        case badPatch(String)
    }

    /// Decodes and checks the manifest. A manifest the runtime cannot draw is rejected whole (the apps then
    /// show the placeholder), never drawn half. Unknown keys are ignored (the schema grows additively).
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
        if let fullBody {
            // Room above her hair, so her head is never cut off.
            guard fullBody.headTopY > 0, fullBody.headTopY < fullBody.waistY, fullBody.waistY < fullBody.feetY,
                  fullBody.feetY <= canvas.height + 0.5 else { throw Problem.missing("full_body") }
        }
        if let body {
            do { try body.validate() } catch { throw Problem.missing("body") }
            for part in body.parts {
                try check(Patch(file: part.file, x: part.x, y: part.y, width: part.width, height: part.height),
                          "body.\(part.name)")
            }
        }
        if let clips {
            guard body != nil, Set(clips.map(\.name)).count == clips.count else { throw Problem.missing("clips") }
            for clip in clips where clip.problem() != nil { throw Problem.missing("clips.\(clip.name)") }
        }
    }

    // MARK: targets and asset names

    /// Watch targets and the screen width (px) each was made for (art tooling: sprite side = 0.74 x screen width).
    public static let watchTargets: [(target: String, screenWidth: Double)] = [
        ("watch-40", 324), ("watch-41", 352), ("watch-42", 374), ("watch-44", 368),
        ("watch-45", 396), ("watch-46", 416), ("watch-49", 410),
    ]
    public static let phoneTarget = "phone"
    /// Her whole body on a tall canvas, iPhone and Mac (art/alive.py FULL_TARGETS).
    public static let phoneFullTarget = "phone-full"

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
        .lookUp: "look_up", .lookLeft: "look_left", .lookRight: "look_right", .lookDown: "look_down", .soft: "soft",
        .wide: "wide", .tears: "tears",
    ]
    static let mouthNames: [AliveMouth: String] = [.smallSmile: "small_smile"]
    /// What is drawn for a state the pack lacks, nearest first; after them the layer's default (her open eyes, her
    /// closed mouth). A pack without face-life's states draws what it drew before them (FaceSet, FaceLifeTests).
    static let eyeFallbacks: [AliveEyes: [String]] = [
        .half: ["closed"], .happyClosed: ["closed"],
        .lookLeft: ["open"], .lookRight: ["open"], .lookDown: ["open"], .soft: ["open"],
        .wide: ["surprised", "open"], .tears: ["open"],
    ]
    static let mouthFallbacks: [AliveMouth: [String]] = [
        .i: ["e", "a"], .e: ["i", "a"], .u: ["o", "a"], .o: ["u", "a"],
        .laugh: ["smile"], .smirk: ["smile"], .smallSmile: ["smile"], .pout: ["closed"],
    ]
    /// The first schema's `worried` and `focused` draw `sad` and `raised`, as they always did. A missing brow state
    /// draws nothing.
    static let browNames: [AliveBrows: [String]] = [
        .worried: ["sad"], .focused: ["raised"], .raised: ["raised"], .sad: ["sad"], .cross: ["cross"],
        .oneUp: ["one_up"],
    ]

    static func name(_ eyes: AliveEyes) -> String { eyeNames[eyes] ?? eyes.rawValue }
    static func name(_ mouth: AliveMouth) -> String { mouthNames[mouth] ?? mouth.rawValue }

    /// The patch for a layer state; a missing state falls back (closest shape, then the layer default). nil = draw
    /// nothing (the base shows it, or the layer has nothing for it).
    func pick(_ layer: String, _ names: [String]) -> Patch? {
        guard let value = layers[layer] else { return nil }
        for name in names { if let patch = value.states[name] { return patch.file == nil ? nil : patch } }
        guard let fallback = value.default, let patch = value.states[fallback] else { return nil }
        return patch.file == nil ? nil : patch
    }

    public func eyes(_ wanted: AliveEyes) -> Patch? {
        pick("eyes", [Self.name(wanted)] + (Self.eyeFallbacks[wanted] ?? []))
    }

    public func mouth(_ wanted: AliveMouth) -> Patch? {
        pick("mouth", [Self.name(wanted)] + (Self.mouthFallbacks[wanted] ?? []))
    }

    /// Brows and blush are optional layers with no default: absent or unknown = nothing drawn.
    public func brows(_ wanted: AliveBrows) -> Patch? {
        guard let states = layers["brows"]?.states else { return nil }
        for name in Self.browNames[wanted] ?? [] { if let patch = states[name] { return patch.file == nil ? nil : patch } }
        return nil
    }

    public func blush(_ on: Bool) -> Patch? {
        guard on, let patch = layers["blush"]?.states["on"] else { return nil }
        return patch.file == nil ? nil : patch
    }

    /// The face states this pack draws by their own names (FaceSet): what a feeling may ask of it.
    public var faceSet: FaceSet {
        // A state with no picture (`"file": null`) shows the base: it is not a drawing of its own.
        func has(_ layer: String, _ name: String) -> Bool { layers[layer]?.states[name]?.file != nil }
        var eyes = Set(AliveEyes.allCases.filter { has("eyes", Self.name($0)) })
        eyes.insert(.open)   // the base shows them
        var mouths = Set(AliveMouth.allCases.filter { has("mouth", Self.name($0)) })
        mouths.insert(.closed)
        let brows = Set(AliveBrows.allCases.filter { b in (Self.browNames[b]?.first).map { has("brows", $0) } ?? false })
        return FaceSet(eyes: eyes, mouths: mouths, brows: brows, blush: has("blush", "on"))
    }

    // MARK: groups: her head moves on her shoulders

    /// Bottom to top. Long hair below the head cut comes in bands (hair_band_1 nearest the head), the lowest first.
    public static let groupOrder = ["body", "skirt"] + (1...6).reversed().map { "hair_band_\($0)" } + ["back_hair", "head", "front_hair"]
    /// head.max_turn_deg when a grouped manifest leaves it out, and the most one may ask for (HeadMotion's limit).
    public static let defaultMaxTurn = 1.8
    public static let maxTurnLimit = HeadMotion.rollLimit
    /// Head and hair pieces may reach this share of the canvas side beyond it.
    public static let groupMargin = 0.10
    /// The most a skirt may sway, degrees (art/alive.py SKIRT_SWAY_MAX).
    public static let skirtSwayLimit = 6.0
    /// BodyPose.skirtSwing at which the skirt turns its full sway_deg (BodyLife's skirt spring limit).
    public static let fullSkirtSwing = 10.0
    /// The share of the breath scale (AliveFrame.scale, 1 ... 1.03) a full-body picture stretches above the waist:
    /// a whole body breathing as much as a bust would heave.
    public static let torsoBreathShare = 0.25

    /// Why the groups cannot be drawn, nil when they can (or when there are none). A pack whose groups are wrong is
    /// still drawn, flat from `base` as before: she is never lost over a bad head layer.
    public var groupProblem: String? {
        guard let groups else { return head == nil ? nil : "head without groups" }
        guard let head else { return "groups without head" }
        var last = -1
        for group in groups {
            guard let index = Self.groupOrder.firstIndex(of: group.name), index > last else { return "group order: \(group.name)" }
            last = index
            guard !group.file.isEmpty, group.width > 0, group.height > 0, (0...2).contains(group.follow) else {
                return "group \(group.name)"
            }
            let mx = group.name == "body" ? 0 : Self.groupMargin * canvas.width + 1
            let my = group.name == "body" ? 0 : Self.groupMargin * canvas.height + 1
            guard group.x >= -mx - 0.5, group.y >= -my - 0.5, group.x + group.width <= canvas.width + mx + 0.5,
                  group.y + group.height <= canvas.height + my + 0.5 else { return "group \(group.name) off the canvas" }
        }
        guard let body = groups.first, body.name == "body", body.x == 0, body.y == 0,
              abs(body.width - canvas.width) <= 0.5, abs(body.height - canvas.height) <= 0.5 else { return "body is not the canvas" }
        guard groups.contains(where: { $0.name == "head" }) else { return "no head group" }
        if let skirt = groups.first(where: { $0.name == "skirt" }) {
            guard (0...Self.skirtSwayLimit).contains(skirt.swayDeg ?? 0) else { return "group skirt sway_deg" }
        }
        guard (0...canvas.width).contains(head.pivot.x), (0...canvas.height * 1.2).contains(head.pivot.y) else { return "head.pivot" }
        if let jaw = head.jaw {
            guard jaw.rx > 0, jaw.ry > 0, jaw.drop >= 0, jaw.drop <= canvas.height * 0.1 else { return "head.jaw" }
        }
        if let seam = head.seamTurnDeg {
            guard seam > 0, seam <= Self.maxTurnLimit else { return "head.seam_turn_deg" }
        }
        if let turn = head.maxTurnDeg {
            guard turn > 0, turn <= Self.maxTurnLimit else { return "head.max_turn_deg" }
            if turn > Self.defaultMaxTurn {
                // More than the feathered head cut was found clean at: only long-hair bands whose seam check allows it.
                guard groups.contains(where: { $0.name.hasPrefix("hair_band_") }), let seam = head.seamTurnDeg,
                      turn <= seam else { return "head.max_turn_deg over 1.8 without a seam check" }
            }
        }
        return nil
    }

    /// How far the director may turn her head for this art, degrees: the manifest's head.max_turn_deg for grouped
    /// art (1.8 when absent); flat art does not turn her head, and keeps the director's own limit.
    public var headTurnLimit: Double {
        guard drawnGroups != nil else { return HeadMotion.rollLimit }
        return head?.maxTurnDeg ?? Self.defaultMaxTurn
    }

    /// The pieces to draw, bottom to top; nil = draw flat (`base` plus patches).
    public var drawnGroups: [Group]? {
        guard let groups, groupProblem == nil else { return nil }
        return groups
    }

    /// A movement in canvas pixels: a turn of `roll` degrees (clockwise on screen) about `about`, then a shift.
    public struct Placement: Sendable, Equatable {
        public var roll: Double
        public var about: Point
        public var dx: Double
        public var dy: Double

        /// Where a canvas point is drawn.
        public func apply(_ p: Point) -> Point {
            let r = roll * .pi / 180
            let (vx, vy) = (p.x - about.x, p.y - about.y)
            return Point(x: about.x + vx * cos(r) - vy * sin(r) + dx, y: about.y + vx * sin(r) + vy * cos(r) + dy)
        }
    }

    /// A tall picture of her whole body (it has `full_body`).
    public var isFullBody: Bool { fullBody != nil }

    /// How much her body above the waist is stretched upward by this frame's breath (1 = not at all). Full body only;
    /// a bust scales whole about `pivot` (AliveFrame.scale).
    public func torsoStretch(_ frame: AliveFrame) -> Double {
        guard isFullBody else { return 1 }
        return 1 + (frame.scale - 1) * Self.torsoBreathShare
    }

    /// How far her painted whole figure leans this instant, degrees about her feet (positive: her head to the right):
    /// over the leg her weight is on, and the small sway nobody standing is free of. A body in one picture has no hips
    /// to move, so before this she stood like a post between gestures (2026-12-22). A gesture's frames lean with it,
    /// so nothing jumps as one begins. 0 for a bust, a calm still and in care.
    public func figureLean(_ frame: AliveFrame) -> Double {
        guard isFullBody, !frame.still else { return 0 }
        let lean = Self.leanPerSway * frame.swayDegrees + Self.leanPerHip * frame.body.hipX
        return min(Self.leanLimit, max(-Self.leanLimit, lean))
    }

    /// The point she leans about (unit coordinates): her feet on the ground, wherever the pack put its breathing pivot.
    public var leanAnchor: Point {
        guard let fullBody else { return anchor }
        return Point(x: anchor.x, y: fullBody.feetY / max(canvas.height, 1))
    }

    public static let leanPerSway = 0.3
    public static let leanPerHip = 0.16
    public static let leanLimit = 1.2

    /// How far the neck rises with the body's breath (the body scales about `pivot`; a full body stretches above its
    /// waist), canvas pixels.
    public func neckRise(scale: Double) -> (dx: Double, dy: Double) {
        guard let head else { return (0, 0) }
        if let fullBody {
            let stretch = 1 + (scale - 1) * Self.torsoBreathShare
            return (0, (head.pivot.y - fullBody.waistY) * (stretch - 1))
        }
        return ((head.pivot.x - anchor.x * canvas.width) * (scale - 1), (head.pivot.y - anchor.y * canvas.height) * (scale - 1))
    }

    /// Where a piece that takes `follow` of the head's movement is drawn in this frame. The frame's head shift is in
    /// hundredths of the canvas width, like `bobY`.
    public func placement(follow: Double, frame: AliveFrame) -> Placement {
        let about = head?.pivot ?? Point(x: anchor.x * canvas.width, y: anchor.y * canvas.height)
        guard follow > 0 else { return Placement(roll: 0, about: about, dx: 0, dy: 0) }
        let rise = neckRise(scale: frame.scale)
        return Placement(roll: follow * frame.headRoll, about: about,
                         dx: follow * frame.headX * canvas.width / 100 + rise.dx,
                         dy: follow * frame.headY * canvas.width / 100 + rise.dy)
    }

    /// Where a group is drawn in this frame: the skirt sways about its waistband with the body's skirt spring
    /// (BodyPose.skirtSwing, from her weight shifts); every other group takes its `follow` of the head's movement.
    public func placement(for group: Group, frame: AliveFrame) -> Placement {
        guard group.name == "skirt" else { return placement(follow: group.follow, frame: frame) }
        let swing = max(-1, min(1, frame.body.skirtSwing / Self.fullSkirtSwing))
        let about = group.swayPivot ?? Point(x: group.x + group.width / 2, y: group.y)
        return Placement(roll: (group.swayDeg ?? 0) * swing, about: about, dx: 0, dy: 0)
    }

    /// The head's own movement: its patches are drawn with it.
    public func headPlacement(_ frame: AliveFrame) -> Placement {
        placement(follow: groups?.first { $0.name == "head" }?.follow ?? 1, frame: frame)
    }

    /// How far the chin is drawn lower in this frame, canvas pixels.
    public func jawDrop(_ frame: AliveFrame) -> Double { (head?.jaw?.drop ?? 0) * min(1, max(0, frame.jaw)) }

    /// How far the jaw moves the head's pixel at canvas point `p` down, canvas pixels: `jawDrop` at the ellipse's
    /// centre, fading linearly to nothing at its edge (the players draw it as the head shifted down under an elliptical
    /// gradient mask with these stops).
    public func jawShift(at p: Point, frame: AliveFrame) -> Double {
        guard let jaw = head?.jaw else { return 0 }
        let d = hypot((p.x - jaw.cx) / jaw.rx, (p.y - jaw.cy) / jaw.ry)
        return jawDrop(frame) * max(0, 1 - d)
    }

    /// The patches' movement: the head's own (they are drawn inside the head's piece).
    public func patchPlacement(_ frame: AliveFrame) -> Placement { headPlacement(frame) }

    /// A patch and how solid it is drawn (a mouth shape fading in over the one before).
    public struct DrawnPatch: Sendable, Equatable {
        public var patch: Patch
        public var opacity: Double
    }

    /// The patches to draw, in order, with the mouth's cross-fade: eyes, brows, the mouth being left, the mouth, blush.
    public func drawnPatches(for frame: AliveFrame) -> [DrawnPatch] {
        var out: [DrawnPatch] = []
        for patch in [eyes(frame.eyes), brows(frame.brows)] { if let patch { out.append(DrawnPatch(patch: patch, opacity: 1)) } }
        let mix = min(1, max(0, frame.mouthMix))
        let to = mouth(frame.mouth)
        if let from = frame.mouthFrom, mix < 1, let old = mouth(from), old != to {
            // Under a new shape the old one stays whole until covered; fading to the base's closed mouth it thins.
            out.append(DrawnPatch(patch: old, opacity: to == nil ? 1 - mix : 1))
        }
        if let to { out.append(DrawnPatch(patch: to, opacity: frame.mouthFrom == nil ? 1 : mix)) }
        if let patch = blush(frame.blush) { out.append(DrawnPatch(patch: patch, opacity: 1)) }
        return out.filter { $0.opacity > 0.004 }
    }

    /// Sway sequences (pose art, `phone` only) are decoded and validated but not drawn: the eye and mouth patches are
    /// cut against the neutral head and would sit off a swayed frame (art tooling, 2026-12-02), so sway is always the
    /// player's rotation around `pivot`. A null frame file means "the base itself"; a frame's `head` angles are ignored.
    /// The patches to draw over the base, in order: eyes, brows, mouth, blush.
    public func patches(for frame: AliveFrame) -> [Patch] {
        [eyes(frame.eyes), brows(frame.brows), mouth(frame.mouth), blush(frame.blush)].compactMap { $0 }
    }
}

import Foundation

// Her arm gestures (alive-body step 5; docs/research/POSE_RULES.md "Gestures, as drawn key poses"; decision D-599).
// No GPU is coming, so a gesture in her painted art is a few drawn key poses played anime-style: 4 to 6 drawings,
// each held 2 or 3 frames at 24 fps, riding her torso. While a clip plays it takes the place of that arm's layer,
// crossfading from the painted arm and back. Where the pack has no clip for a gesture, her hands still go there (the
// drawn body, the rigid and the skinned arms reach for the same targets). BodyLife picks the gestures from her state
// and starts a weight shift with each one.

/// A gesture she makes with her arms.
public enum BodyGesture: String, Sendable, CaseIterable, Codable {
    /// One hand on her hip (screen left or right), weight on that side.
    case hipLeft = "hip_left", hipRight = "hip_right"
    /// Both hands on her hips.
    case hips
    /// Her hand to her chest, palm flat at the sternum ("me?").
    case chest
    /// Touching her hair, at shoulder height behind the ear.
    case hair
    /// Her hand at her chin, the other arm across her waist (thinking).
    case chin
    /// A wave: the forearm up from a bent elbow, a small side-to-side.
    case wave

    /// The clip a pack draws it with (`gestures[].name`).
    public var clipName: String { rawValue }

    /// How long she holds it, seconds, easing in and out inside it.
    public var duration: TimeInterval {
        switch self {
        case .hipLeft, .hipRight: 3.4
        case .hips: 3.8
        case .chest: 2.6
        case .hair: 2.6
        case .chin: 3.6
        case .wave: 2.2
        }
    }

    /// Where her hands go, body space (screen-left hand, screen-right hand); a hand not in the gesture stays at rest.
    /// From POSE_RULES.md: wrists at the narrowest part of the waist above the hip bone, elbows out; the palm at the
    /// sternum, elbow in; the hand behind the ear at shoulder height; the forearm up under the chin with the other arm
    /// across the waist; the forearm up from a bent elbow for a wave.
    public var targets: (left: VPoint, right: VPoint) {
        let rest = ArmPose.rest.targets
        switch self {
        case .hipLeft: return (VPoint(100, 228), rest.right)
        case .hipRight: return (rest.left, VPoint(140, 228))
        case .hips: return (VPoint(100, 228), VPoint(140, 228))
        case .chest: return (rest.left, VPoint(124, 178))
        case .hair: return (rest.left, VPoint(167, 112))
        case .chin: return (VPoint(132, 208), VPoint(126, 124))
        case .wave: return (rest.left, VPoint(176, 100))
        }
    }

    public var hands: (left: HandShape, right: HandShape) {
        switch self {
        case .chest: (.relaxed, .open)
        case .wave: (.relaxed, .wave)
        case .chin: (.relaxed, .fist)
        default: (.relaxed, .relaxed)
        }
    }

    /// Which leg takes her weight as it starts (-1 screen left, 1 right; nil: either). One hand on the hip puts the
    /// weight on that side (POSE_RULES.md).
    public var weightSide: Double? {
        switch self {
        case .hipLeft: -1
        case .hipRight: 1
        default: nil
        }
    }

    /// The gestures her state calls for (her mood, and whether she is talking). Empty: none.
    public static func pool(for state: PetState) -> [BodyGesture] {
        switch state {
        case .idle: [.hipRight, .hair, .hipLeft, .chin, .hips]
        case .happy: [.wave, .chest, .hips, .hipRight]
        case .talking: [.chest, .hipRight, .chin, .hipLeft]
        case .thinking, .listening: [.chin]
        case .sad: [.chest]
        case .working, .waitingForYou, .sleeping, .listeningForWakeWord: []
        }
    }

    /// How often one starts in that state, seconds (more often while she talks).
    public static func every(for state: PetState) -> ClosedRange<Double> {
        state == .talking ? 5...10 : 8...18
    }
}

/// The gesture she is making this instant.
public struct GestureNow: Sendable, Equatable {
    public var gesture: BodyGesture
    /// Seconds since it started, and how long it lasts.
    public var elapsed: TimeInterval
    public var duration: TimeInterval

    public init(gesture: BodyGesture, elapsed: TimeInterval, duration: TimeInterval) {
        (self.gesture, self.elapsed, self.duration) = (gesture, elapsed, duration)
    }

    /// 0...1: how far her hands are toward the gesture (there in the first fifth, back in the last).
    public var reach: Double {
        guard duration > 0 else { return 0 }
        let p = min(1, max(0, elapsed / duration))
        return min(1, min(p / 0.2, (1 - p) / 0.2))
    }
}

extension AliveManifest {
    /// A gesture drawn as key poses (art/MANIFEST.md "Gestures"): drawings each held `hold` frames at 24 fps,
    /// crossfading in from the painted arm over `fade_in` frames and back over `fade_out`.
    public struct GestureClip: Codable, Sendable, Equatable {
        public var name: String
        /// "left", "right" or "both": the arm layers it takes the place of.
        public var side: String
        public var frames: [Frame]
        public var fadeIn: Int?
        public var fadeOut: Int?
        /// While she holds the gesture, the drawings from this one on repeat (a wave); else the last is held.
        public var loopFrom: Int?

        public struct Frame: Codable, Sendable, Equatable {
            public var file: String
            /// Canvas pixels: the drawing's top-left and, optionally, its size (else the image's own size).
            public var x: Double
            public var y: Double
            public var width: Double?
            public var height: Double?
            /// Frames at 24 fps.
            public var hold: Int
        }

        enum CodingKeys: String, CodingKey {
            case name, side, frames
            case fadeIn = "fade_in"
            case fadeOut = "fade_out"
            case loopFrom = "loop_from"
        }

        public static let fps = 24.0
        public static let sides = ["left", "right", "both"]

        /// The arm parts it takes the place of.
        public var armBones: [String] {
            let sides = side == "both" ? ["left", "right"] : [side]
            return sides.flatMap { s in ["upper_arm_\(s)", "forearm_\(s)", "hand_\(s)", "arm_\(s)"] }
        }

        /// The drawing shown and how solid the clip is (0...1), `elapsed` seconds into a gesture held `duration`.
        /// The drawings play forward, the last is held (or the loop repeats), and they play backward on the way out;
        /// a gesture shorter than the clip turns around in the middle.
        public func play(elapsed: TimeInterval, duration: TimeInterval) -> (frame: Int, opacity: Double)? {
            guard !frames.isEmpty else { return nil }
            let total = max(1, Int((duration * Self.fps).rounded(.down)))
            let f = Int((elapsed * Self.fps).rounded(.down))
            guard f >= 0, f < total else { return nil }
            let pos = min(f, total - 1 - f)
            let length = frames.reduce(0) { $0 + max(1, $1.hold) }
            var at = pos
            if at >= length {
                if let from = loopFrom, from >= 0, from < frames.count - 1 {
                    let loopLength = frames[from...].reduce(0) { $0 + max(1, $1.hold) }
                    at = length - loopLength + (at - length) % loopLength
                } else {
                    at = length - 1
                }
            }
            var index = 0
            var start = 0
            for (i, frame) in frames.enumerated() {
                if at < start + max(1, frame.hold) { index = i; break }
                start += max(1, frame.hold)
                index = i
            }
            func ramp(_ n: Int?, _ k: Int) -> Double {
                guard let n, n > 0 else { return 1 }
                return min(1, Double(k + 1) / Double(n))
            }
            let opacity = min(ramp(fadeIn, f), ramp(fadeOut, total - 1 - f))
            return (index, opacity)
        }

        public func problem() -> String? {
            if name.isEmpty || BodyGesture(rawValue: name) == nil { return "gesture \(name): unknown name" }
            if !Self.sides.contains(side) { return "gesture \(name): side" }
            if frames.isEmpty || frames.count > 12 { return "gesture \(name): frames" }
            for f in frames {
                if f.file.isEmpty || !(1...6).contains(f.hold) { return "gesture \(name): frame \(f.file)" }
                if let w = f.width, w <= 0 { return "gesture \(name): frame \(f.file)" }
                if let h = f.height, h <= 0 { return "gesture \(name): frame \(f.file)" }
            }
            if let n = fadeIn, !(0...24).contains(n) { return "gesture \(name): fade_in" }
            if let n = fadeOut, !(0...24).contains(n) { return "gesture \(name): fade_out" }
            if let n = loopFrom, !(0..<frames.count).contains(n) { return "gesture \(name): loop_from" }
            return nil
        }
    }

    /// The clip for a gesture, if the pack has one.
    public func clip(for gesture: BodyGesture) -> GestureClip? {
        gestures?.first { $0.name == gesture.clipName }
    }
}

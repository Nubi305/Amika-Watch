import Foundation

// Steal sweep #18 (idea only, R-017): one fixed list of named states that every art pack fills, so a pack is checked
// against the same list and the person is told, in words, what theirs is missing. A missing state is never an error:
// she goes without it (nothing draws it for her: docs/briefs/one-look.md). Only `blink` and `talk`'s "a" are required by
// AliveManifest.validate; the rest make her look the way she was made.
public enum PackState: String, Sendable, CaseIterable, Codable {
    case blink, talk, smile, frown, happyEyes, surprised, body, walk, wave, thinking

    public var title: String {
        switch self {
        case .blink: "blink"
        case .talk: "talking mouths"
        case .smile: "smile"
        case .frown: "frown"
        case .happyEyes: "happy eyes"
        case .surprised: "surprised eyes"
        case .body: "body"
        case .walk: "walk"
        case .wave: "wave"
        case .thinking: "thinking pose"
        }
    }

    /// Whether `manifest` fills this state.
    public func filled(by manifest: AliveManifest) -> Bool {
        func layer(_ name: String, _ states: [String]) -> Bool {
            guard let kept = manifest.layers[name]?.states else { return false }
            return states.allSatisfy { kept[$0] != nil }
        }
        func clip(_ name: BodyClipName) -> Bool { manifest.clips?.contains { $0.name == name.rawValue } ?? false }
        switch self {
        case .blink: return layer("eyes", [AliveEyes.closed.rawValue])
        case .talk: return layer("mouth", ["a", "i", "u", "e", "o"])
        case .smile: return layer("mouth", [AliveMouth.smile.rawValue])
        case .frown: return layer("mouth", [AliveMouth.frown.rawValue])
        case .happyEyes: return layer("eyes", [AliveEyes.happyClosed.rawValue])
        case .surprised: return layer("eyes", [AliveEyes.surprised.rawValue])
        case .body: return manifest.body != nil || manifest.fullBody != nil
        case .walk: return clip(.walk)
        case .wave: return clip(.wave)
        case .thinking: return clip(.chin)
        }
    }

    /// The states none of `manifests` (a pack's kept targets) fills, in the list's order. No manifest: all of them.
    public static func missing(in manifests: [AliveManifest]) -> [PackState] {
        allCases.filter { state in !manifests.contains { state.filled(by: $0) } }
    }

    /// The card's line: what a pack fills.
    public static var cardLine: String {
        "A pack draws her " + list(allCases) + "."
    }

    /// Settings' line under a kept pack, or nil when it fills every state.
    public static func missingLine(_ missing: [PackState]) -> String? {
        guard !missing.isEmpty else { return nil }
        return "This pack has no " + list(missing, joiner: "or") + ". She goes without " + (missing.count == 1 ? "that" : "those")
            + "."
    }

    static func list(_ states: [PackState], joiner: String = "and") -> String {
        let words = states.map(\.title)
        guard words.count > 1, let last = words.last else { return words.first ?? "" }
        return words.dropLast().joined(separator: ", ") + ", \(joiner) " + last
    }
}

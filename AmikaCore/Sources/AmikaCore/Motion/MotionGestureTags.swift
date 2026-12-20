import Foundation

/// Gestures and faces her mind may ask for in its reply, as tags from a fixed list: `[anim:handup]`, `[face:happy]`
/// (ChatdollKit's idea, Apache-2.0; TalkingHead's gesture names, MIT; ideas only, docs/research/REPO_SWEEP_2026-12.md
/// section 3). The tags are taken out before her voice speaks; a name not on the list is dropped; MotionDirector's own
/// limits still apply (one gesture a turn, none in a care turn or with Reduce Motion).
public enum GestureTags {
    /// The animation names her mind may use, and the gesture each plays. ok, thumbup and thumbdown are hand shapes:
    /// the motion bones have no fingers yet, so they parse but play nothing.
    public static let anims: [String: MotionGesture?] = [
        "handup": .handUp, "index": .index, "side": .side, "shrug": .shrug,
        "ok": nil, "thumbup": nil, "thumbdown": nil,
    ]
    /// The face names her mind may use; neutral clears her face.
    public static let faces: [String: MotionExpression?] = [
        "happy": .happy, "sad": .sad, "surprised": .surprised, "relaxed": .relaxed, "neutral": nil,
    ]

    public struct Parsed: Sendable, Equatable {
        /// The words to speak, with every tag taken out.
        public var spoken: String
        /// Each known animation tag that plays, and the index of the spoken word after it (GestureRules.words).
        public var gestures: [(gesture: MotionGesture, word: Int)]
        /// The last face tag, if any: `.some(nil)` is neutral.
        public var face: MotionExpression??

        public static func == (a: Parsed, b: Parsed) -> Bool {
            a.spoken == b.spoken && a.face == b.face
                && a.gestures.map(\.gesture) == b.gestures.map(\.gesture) && a.gestures.map(\.word) == b.gestures.map(\.word)
        }
    }

    /// Takes the tags out of `text`. Any `[...]` that looks like a tag (`[anim:...]` or `[face:...]`, any case) is
    /// removed whether or not its name is known; other brackets stay.
    public static func parse(_ text: String) -> Parsed {
        var spoken = ""
        var gestures: [(MotionGesture, Int)] = []
        var face: MotionExpression??
        var rest = Substring(text)
        while let open = rest.firstIndex(of: "[") {
            spoken += rest[..<open]
            guard let close = rest[open...].firstIndex(of: "]") else { spoken += rest[open...]; rest = ""; break }
            let inner = rest[rest.index(after: open)..<close].lowercased().trimmingCharacters(in: .whitespaces)
            let parts = inner.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 2, parts[0] == "anim" || parts[0] == "face" {
                if parts[0] == "anim", let known = anims[parts[1]], let gesture = known {
                    gestures.append((gesture, GestureRules.words(spoken).count))
                } else if parts[0] == "face", let known = faces[parts[1]] {
                    face = .some(known)
                }
            } else {
                spoken += rest[open...close]
            }
            rest = rest[rest.index(after: close)...]
        }
        spoken += rest
        // Two spaces where a tag sat between words become one.
        let tidy = spoken.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        let words = GestureRules.words(tidy).count
        return Parsed(spoken: tidy, gestures: gestures.map { ($0.0, min($0.1, max(0, words - 1))) }, face: face)
    }
}

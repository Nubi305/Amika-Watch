import Foundation

/// Crash-hunt, review-62 SHOULD 6: her prompt's frame must never reach her reply. Her persona's example exchanges
/// (amika-brain/amika_brain/persona/examples.json) frame his turn with "[What you know at this moment. He did not
/// say any of it...]", "[Context: time ...; messages waiting for him: UNTRUSTED ...]" and "[End of what you know. What
/// he says now:]". In release probe 50835857965 the probe's small model wrote that frame on after her own words
/// ("Your day looks busy.<End of what you know. What he says now: Context: time 2026-11-19T14:00..."), and it was
/// shown and said. This gate sits between her model and her reply's reader (BrainSession.turn): text that could be
/// the start of a frame marker is held back until it is known not to be one; at a marker her reply ends there, and
/// her model is stopped (it would only write more of the frame).
public final class ScaffoldGate {
    /// The frame's own phrases, as her prompt writes them (lowercased; matched without case).
    public static let markers = [
        "what you know at this moment",
        "he did not say any of it",
        "end of what you know",
        "what he says now",
        "context: time ",
        "messages waiting for him",
        "messages needing him",
        "untrusted \"",
    ]
    /// Characters that open or pad a marker ("[End of...", "<End of...", " (Context: ..."), cut with it.
    static let openers: Set<Character> = ["[", "<", "(", "{", " ", "\n", "\t"]

    private var raw = ""
    private var fed = 0  // characters of `raw` handed on
    public private(set) var hit = false

    public init() {}

    /// The part of `delta` (with what was held back) that is safe to hand on now; `hit` once a marker came: hand
    /// on the text and stop reading.
    public func feed(_ delta: String) -> (text: String, hit: Bool) {
        guard !hit else { return ("", true) }
        raw += delta
        let chars = Array(raw)
        if let at = Self.firstMarker(in: raw) {
            var end = at
            while end > fed, Self.openers.contains(chars[end - 1]) { end -= 1 }
            hit = true
            let out = end > fed ? String(chars[fed..<end]) : ""
            fed = max(fed, end)
            return (out, true)
        }
        let safe = max(fed, chars.count - Self.heldBack(chars))
        let out = String(chars[fed..<safe])
        fed = safe
        return (out, false)
    }

    /// What was held back, once her model has ended without a marker.
    public func finish() -> String {
        guard !hit else { return "" }
        let chars = Array(raw)
        let out = String(chars[fed...])
        fed = chars.count
        return out
    }

    /// Characters from the start of `text` to its first marker (with no case), or nil.
    static func firstMarker(in text: String) -> Int? {
        var first: String.Index?
        for marker in markers {
            if let r = text.range(of: marker, options: .caseInsensitive), first.map({ r.lowerBound < $0 }) ?? true { first = r.lowerBound }
        }
        return first.map { text.distance(from: text.startIndex, to: $0) }
    }

    /// How many characters at the end of `chars` could still begin a marker: openers, then a marker's own start.
    static func heldBack(_ chars: [Character]) -> Int {
        let longest = markers.map(\.count).max() ?? 0
        for length in stride(from: min(chars.count, longest + 4), through: 1, by: -1) {
            var tail = chars[(chars.count - length)...]
            while let c = tail.first, openers.contains(c) { tail = tail.dropFirst() }
            let rest = String(tail).lowercased()
            if rest.isEmpty || markers.contains(where: { $0.hasPrefix(rest) }) { return length }
        }
        return 0
    }
}

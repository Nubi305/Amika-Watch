import Foundation

/// Her own name said to the person (field class F2-a), as amika-brain own_name.py: "I'm not a recording device, Amika."
/// Amika is her name, not theirs. When the person never said their name is Amika, the name used to address them is
/// left out and the rest of her sentence stands. Closed forms only: a sentence-final ", Amika" before . ! ? or …
/// (or the end of her words), and a leading "Amika, " at the start of a sentence ("Amika, that's me." stays). Both
/// read the same table (Tests/AmikaCoreTests/Fixtures/own_name.json). Made-up text.
public enum BrainOwnName {
    static let own = "amika"
    static let trail = PyRe(#",[ \t]*Amika(?=[ \t]*(?:[.!?…]|$))"#, [.i])
    static let lead = PyRe(#"(^|[.!?…][ \t]+)Amika,[ \t]+(?!(?:that's|that is|it's|it is|that’s|it’s)[ \t]+me\b)(\w)"#, [.i])

    /// Is the person's own name Amika (their name in her persona, or the name this message states)?
    public static func namedAmika(userName: String, his: String) -> Bool {
        if BrainPersona.plainName(userName).lowercased().pySplit().contains(own) { return true }
        // the name this message states, read only when the message holds her name at all
        return his.lowercased().pyHas(own) && MemoryRules.statedName(his).lowercased().pySplit().contains(own)
    }

    static func trimmed(_ text: String) -> String {
        lead.sub(trail.sub(text, "")) { m in (m.group(1) ?? "") + (m.group(2) ?? "").uppercased() }
    }

    /// Her reply without her own name used to address the person: (segments, did the rule act).
    public static func trim(_ segments: [BrainSegment], userName: String = "", his: String = "") -> ([BrainSegment], Bool) {
        if !segments.contains(where: { $0.text.lowercased().pyHas(own) }) || namedAmika(userName: userName, his: his) {
            return (segments, false)
        }
        var out: [BrainSegment] = [], fired = false
        for segment in segments {
            let text = trimmed(segment.text)
            if text != segment.text {
                fired = true
                let kept = text.pyStrip()
                if !kept.isEmpty {
                    var changed = segment
                    changed.text = kept
                    out.append(changed)
                }
            } else {
                out.append(segment)
            }
        }
        return fired ? (out, true) : (segments, false)
    }
}

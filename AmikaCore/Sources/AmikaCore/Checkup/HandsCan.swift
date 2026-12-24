import Foundation

// "What can you do?" / "what can you help me with", answered from the table the checkup and Settings read (HandsTable)
// and from the last proof of each thing on this iPhone (HandsProof): what works here now, what needs one switch, what
// failed when it was last tried. At most five lines, and never "anything".

public enum HandsCan {
    static let lead = #"^\W*(?:(?:hey|hi|ok|okay|so|well|amika|um|uh|oh|and)\b\W*)*(?:(?:can|could|would) you\s+(?:please\s+)?(?:tell|show) me\s+|(?:please\s+)?(?:tell|show) me\s+|remind me\s+)?"#
    static let tail = #"(?:\s+(?:for me|here|on (?:my|this) (?:phone|iphone)|right now|now|today|exactly|then|again|please|amika))*\W*$"#
    static let patterns: [String] = [
        // "what can you do", "what else can you do for me", "tell me what you can do", "what can you actually do"
        lead + #"what(?:\s+(?:else|all|things|kind of things|sort of things|stuff))?\s+(?:can you|you can|could you|are you able to|you're able to|you are able to)\s+(?:actually\s+|really\s+)?(?:do|help(?:\s+me)?(?:\s+(?:with|do))?)"# + tail,
        // "how can you help me", "what are your abilities", "what are you capable of"
        lead + #"(?:how (?:can|could) you help(?: me)?(?: out)?|what are (?:your|you) (?:abilities|skills|features|capable of)|what do you know how to do)"# + tail,
    ]
    static let compiled = patterns.map(HandsPattern.init)
    static var allPatternsCompile: Bool { patterns.allSatisfy(HandsPattern.compiles) }

    public static func asks(_ text: String) -> Bool {
        let s = MemoryRules.straight(text).lowercased()
        return compiled.contains { $0.matches(s) }
    }

    /// "a, b and c".
    static func list(_ parts: [String]) -> String {
        guard let last = parts.last else { return "" }
        return parts.count == 1 ? last : parts.dropLast().joined(separator: ", ") + " and " + last
    }

    /// Her answer. `proofs`: the last row of each ability on this iPhone; one that was never tried is said so.
    public static func answer(_ table: HandsTable, proofs: [HandsProof]) -> String {
        var last: [HandsAbility: HandsProof.Outcome] = [:]
        for proof in proofs { last[proof.ability] = proof.outcome }
        var tested: [String] = [], untested: [String] = [], failed: [String] = []
        var switches: [(need: String, can: [String])] = []
        for ability in HandsAbility.allCases {
            let blocks = table.blocks(ability)
            if !blocks.isEmpty {
                let need = list(blocks.map(\.needed))
                if let at = switches.firstIndex(where: { $0.need == need }) { switches[at].can.append(ability.said) } else { switches.append((need, [ability.said])) }
                continue
            }
            switch last[ability] {
            case .done?: tested.append(ability.said)
            case .failed?: failed.append(ability.said)
            case .blocked?, nil: untested.append(ability.said)  // what blocked it is on now; not tried since
            }
        }
        var lines: [String] = []
        if !tested.isEmpty { lines.append("On this iPhone I can \(list(tested)). I've tested those here.") }
        if !untested.isEmpty {
            lines.append("\(tested.isEmpty ? "I" : "I also") have what I need to \(list(untested)), but I haven't tested that here yet.")
        }
        if !switches.isEmpty {
            lines.append("These need a switch from you: " + switches.map { "\(list($0.can)) (\($0.need))" }.joined(separator: "; ") + ".")
        }
        if !failed.isEmpty { lines.append("Last time I tested, I couldn't \(list(failed)).") }
        lines.append(switches.isEmpty && untested.isEmpty && failed.isEmpty
            ? "Each has its switch in Settings, under What she can do."
            : "The switches are in Settings, under What she can do, and Test Her Hands there tries each one.")
        return lines.joined(separator: "\n")
    }

    static func reply(_ can: String?) -> HandsReply? {
        can.map { HandsReply(text: $0, undoable: false) }
    }
}

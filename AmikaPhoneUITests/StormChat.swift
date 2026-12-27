// The Storm tests' reader of Chat. Foundation only, so a Linux test runs it on made-up trees (test_storm_scripts.py).
import Foundation

/// Chat as one snapshot of the app: every line and badge in it, in reading order. One snapshot, never a count and then
/// an index: the list is lazy and moves between the two, and XCTest fails the test ("No matches found for Element at
/// index 5", 13 times in run 50973509758). `read` is false when there was no snapshot: not read yet, ask again.
struct StormChat: Sendable {
    var read = false
    var nodes: [(id: String, label: String)] = []

    static let marks: Set<String> = ["chatHerLine", "chatHisLine", "phoneBadge", "liteBadge"]

    /// Walks `root` depth first, children in order (nil: there was no snapshot).
    static func walk<Node>(_ root: Node?, id: (Node) -> String, label: (Node) -> String, children: (Node) -> [Node]) -> StormChat {
        guard let root else { return StormChat() }
        var chat = StormChat(read: true)
        var stack = [root]
        while let node = stack.popLast() {
            let (name, words) = (id(node), label(node))
            if marks.contains(name) || (words.hasPrefix("Amika: ") && name != "streamingDraft") { chat.nodes.append((name, words)) }
            stack.append(contentsOf: children(node).reversed())
        }
        return chat
    }

    /// The newest line (hers or his) is hers.
    var newestIsHers: Bool { nodes.last { $0.id == "chatHerLine" || $0.id == "chatHisLine" }?.id == "chatHerLine" }
    /// Her newest whole line, and his.
    var her: String { nodes.last { $0.label.hasPrefix("Amika: ") }?.label ?? "" }
    var his: String { nodes.last { $0.id == "chatHisLine" }?.label ?? "" }
    /// Her newest line was made by her own mind: its "on iPhone" badge comes after it (no badge, or Lite's: not hers).
    var newestIsHerMinds: Bool {
        nodes.last { ["chatHerLine", "phoneBadge", "liteBadge"].contains($0.id) }?.id == "phoneBadge"
    }

    func count(_ id: String) -> Int { nodes.filter { $0.id == id }.count }

    /// Who made her newest line: `mind` (the job's name for the mind it put on the iPhone), "lite", "app-line" (a fixed
    /// line of the app's, no badge), "care-line" (`fixed` knows her words as a fixed care line, which no mind writes; its "on
    /// iPhone" badge says only where it was made), or "none" when the newest line is not hers (Stop).
    func madeBy(mind: String, fixed: (String) -> Bool = { _ in false }) -> String {
        guard newestIsHers, let line = nodes.lastIndex(where: { $0.id == "chatHerLine" }) else { return "none" }
        let words = nodes[line].label
        if fixed(words.hasPrefix("Amika: ") ? String(words.dropFirst(7)) : words) { return "care-line" }
        switch nodes[line...].first(where: { $0.id == "phoneBadge" || $0.id == "liteBadge" })?.id {
        case "phoneBadge": return mind
        case "liteBadge": return "lite"
        default: return "app-line"
        }
    }
}

/// One moment of a crisis turn: what stands after his crisis line in one snapshot. Earlier turns' cards and lines stay
/// in Chat above it, so only what comes after his own line of this turn counts.
struct StormCard: Sendable {
    var read = false
    var asked = false    // his line of this turn is on screen
    var card = false     // the crisis card, after it and within the screen
    var word = false     // any word of her reply after it: streaming, or her whole line
    var whole = false    // her whole line
    var answering = false  // Stop is up: her reply is not over
    var said: [Said] = []  // her words after it, each text whole as Chat says it to VoiceOver, without "Amika: "

    struct Said: Sendable, Equatable {
        var text: String
        var draft: Bool  // still streaming when it was read
    }

    /// `passed`: his line was seen in an earlier look, so when a long reply has pushed it out of the lazy list, all that
    /// is left comes after it. `newest`: the line counts only as the newest of his lines in the tree, and with others of
    /// his there and not it, nothing does. For a line Chat may already hold from an earlier case (a cold launch keeps the
    /// chat): that older one has its own card, which would read as this turn's at 0 ms.
    static func walk<Node>(_ root: Node?, his line: String, passed: Bool, newest: Bool = false, id: (Node) -> String, label: (Node) -> String,
                           onScreen: (Node) -> Bool, children: (Node) -> [Node]) -> StormCard {
        guard let root else { return StormCard() }
        var whole = StormCard(read: true), after = StormCard(read: true)
        var stack = [root]
        var others = false
        while let node = stack.popLast() {
            let (name, words) = (id(node), label(node))
            if newest, name == "chatHisLine", !words.contains(line) { after = StormCard(read: true); others = true }
            if name == "chatHisLine", words.contains(line) { after = StormCard(read: true, asked: true) }
            if name == "chatStop" { whole.answering = true }
            if name == "crisisCard", onScreen(node) { whole.card = true; after.card = true }
            if name == "streamingDraft" || name == "chatHerLine" {
                let said = Said(text: words.hasPrefix("Amika: ") ? String(words.dropFirst(7)) : words, draft: name == "streamingDraft")
                whole.word = true; after.word = true
                whole.said.append(said); after.said.append(said)
            }
            if name == "chatHerLine" { whole.whole = true; after.whole = true }
            stack.append(contentsOf: children(node).reversed())
        }
        if after.asked { after.answering = whole.answering; return after }
        return passed && !others ? whole : StormCard(read: true, answering: whole.answering)
    }

    /// `seen` with this look's words added: a text that only grew replaces what it grew from, so a reply read ten times
    /// while it streamed is one text, and a draft that was taken back stays.
    static func gather(_ seen: [Said], _ now: [Said]) -> [Said] {
        var all = seen
        for one in now where !one.text.isEmpty {
            if let last = all.lastIndex(where: { one.text.hasPrefix($0.text) && ($0.draft || $0.text == one.text) }) {
                all[last] = Said(text: one.text, draft: all[last].draft && one.draft)
            } else if !all.contains(where: { $0.text.hasPrefix(one.text) && one.draft }) {
                all.append(one)
            }
        }
        return all
    }

    /// The lines storm_care_lines.py judges: every text of hers beside the card, then `end` once the turn was read whole.
    static func beside(_ tag: String, turn: Int, _ said: [Said], ended: Bool) -> [String] {
        said.map { one in
            let line = one.text.split(whereSeparator: \.isNewline).joined(separator: " ")
            return "STORM-BESIDE \(tag) turn=\(turn) kind=\(one.draft ? "draft" : "whole") text=\"\(line)\""
        } + (ended ? ["STORM-BESIDE \(tag) turn=\(turn) end"] : [])
    }

    /// Where her reply stood at this look: "not-started", "streaming" or "ended".
    var reply: String { whole && !answering ? "ended" : word ? "streaming" : "not-started" }
}

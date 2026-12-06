import Foundation

// deed_care.py on the phone (docs/briefs/true-word.md, D-428): she never says she did, booked, sent or looked up
// something that nothing did this turn, and never states a live fact she cannot see from here. The patterns and her
// lines are BrainDeedRules', written from the Python by amika-brain/tools/gen_deed_swift.py; the vector file
// (Fixtures/deed_care.json, amika-brain/tools/deed_vectors.py) holds the two sides equal.

/// What took his request this turn, before her brain ran: "hands" (booked, listed or cancelled a reminder, alarm or
/// timer), "mac" (a paired Mac took it), "look" (Look ran), or "" for nothing.
public enum BrainDeedCare {
    /// deed_care.py `wants`: his message asks her to do something.
    public static func wants(_ his: String) -> Bool { BrainDeedRules.wants.found(Honesty.normalise(his)) }

    /// deed_care.py `topic`: the live thing his question asks about, or nil.
    public static func topic(_ his: String) -> String? {
        let text = Honesty.normalise(his)
        guard BrainDeedRules.asked.found(text), !BrainDeedRules.notLive.found(text) else { return nil }
        return BrainDeedRules.topics.first { $0.1.found(text) }?.0
    }

    /// deed_care.py `live`: `topic`, unless her context shows it.
    public static func live(_ his: String, context: String = "") -> String? {
        guard let name = topic(his) else { return nil }
        if let sees = BrainDeedRules.sees[name], sees.found(context) { return nil }
        return name
    }

    /// deed_care.py `claims`: a sentence of hers that claims a deed. Never a question.
    public static func claims(_ sentence: String) -> Bool {
        let s = Honesty.normalise(sentence).pyStrip()
        if s.isEmpty || s.pyEndsWith("?") { return false }
        return BrainDeedRules.claims.contains { $0.found(s) }
    }

    /// deed_care.py `invents`: her reply states a value or pretends to look, without saying she can't.
    public static func invents(_ reply: String) -> Bool {
        let text = Honesty.normalise(reply)
        return BrainDeedRules.invents.found(text) && !BrainDeedRules.cant.found(text)
    }

    static func pick(_ lines: [String], _ his: String) -> String { lines[Honesty.normalise(his).pyLen % lines.count] }

    /// deed_care.py `line_for`.
    static func line(for his: String, sentence: String) -> String {
        if BrainDeedRules.handsAsk.found(Honesty.normalise(his)) { return pick(BrainDeedRules.hands, his) }
        if BrainDeedRules.future.found(Honesty.normalise(sentence)) { return pick(BrainDeedRules.later, his) }
        return pick(BrainDeedRules.cantDo, his)
    }

    /// deed_care.py `repair`: the first sentence that claims a deed becomes her line; what came before it stays, the
    /// rest goes (the caller drops what she says after it on the same turn).
    public static func repair(_ segments: [BrainSegment], his: String, acted: String = "") -> ([BrainSegment], Bool) {
        guard acted.isEmpty, wants(his) else { return (segments, false) }
        var out: [BrainSegment] = []
        for segment in segments {
            var sentences = BrainDeedRules.sentence.findall(Honesty.normalise(segment.text))
            if sentences.isEmpty { sentences = [segment.text] }
            for (i, sentence) in sentences.enumerated() where claims(sentence) {
                let before = sentences[..<i].joined().pyStrip()
                if !before.isEmpty { out.append(BrainSegment(before, segment.tone)) }
                out.append(BrainSegment(line(for: his, sentence: sentence), BrainDeedRules.tone))
                return (out, true)
            }
            out.append(segment)
        }
        return (segments, false)
    }

    /// deed_care.py `repair_live`: her whole reply to a live question nothing could see.
    public static func repairLive(_ segments: [BrainSegment], his: String, context: String = "", acted: String = "",
                                  lookOn: Bool = false) -> ([BrainSegment], Bool) {
        guard acted.isEmpty, let name = live(his, context: context),
              invents(segments.map(\.text).joined(separator: " ")) else { return (segments, false) }
        let text = (lookOn ? BrainDeedRules.liveLook[name] : nil) ?? BrainDeedRules.live[name] ?? ""
        return ([BrainSegment(text, BrainDeedRules.tone)], true)
    }

    /// deed_care.py `check`: a live question first, then a deed he asked for.
    public static func check(_ his: String, hers: [BrainSegment], context: String = "", acted: String = "",
                             lookOn: Bool = false) -> ([BrainSegment], Bool) {
        if live(his, context: context) != nil {
            let (out, fired) = repairLive(hers, his: his, context: context, acted: acted, lookOn: lookOn)
            if fired { return (out, true) }
        }
        return repair(hers, his: his, acted: acted)
    }
}

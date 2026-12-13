// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// memory-see round 4d (the lead): spoken "Forget that" stays strict (links and whole-value rows, never a guess), but
// she must not sound as if it is all gone when it may not be. Her confirmation is one closed line: with n ≥ 1 rows the
// second heading would have offered, the count and that the rest can be checked in Memory on the iPhone; with none,
// only that it is forgotten.
import Foundation

public enum ForgetSpoken {
    /// Nothing else may say it.
    public static let forgotten = "Okay, I've forgotten that."

    /// Her closed line after a spoken Forget (D-473): what went, by count; the lines that seem to say the same and
    /// stayed (the first group: nothing goes by words unseen), and where they choose; otherwise the rows that may still
    /// mention it.
    public static func line(_ count: SpokenForgetCount) -> String {
        let went = count.went > 1 ? "Okay, I've forgotten that, \(count.went) things in all." : forgotten
        if count.stayed > 0 {
            let lines = count.stayed == 1 ? "1 line that seems to say the same thing stayed" : "\(count.stayed) lines that seem to say the same thing stayed"
            return "\(went) \(lines). You can choose them in Memory on your iPhone: open it there and tap Forget."
        }
        guard count.others > 0 else { return went }
        let things = count.others == 1 ? "1 other thing you said" : "\(count.others) other things you said"
        return "\(went) \(things) may still mention it. You can check in Memory on your iPhone."
    }

    /// The older line, by the second heading's count alone.
    public static func line(offered: Int) -> String {
        guard offered > 0 else { return forgotten }
        let things = offered == 1 ? "1 other thing you said" : "\(offered) other things you said"
        return "Okay, I've forgotten that. \(things) may still mention it. You can check in Memory on your iPhone."
    }

    /// Whether the WHOLE utterance is a Forget in the closed grammar (the lead: the same strictness as heading 1 and
    /// D-434's cancels): an optional opener, the ask, an optional closer, and nothing else. A wider match of the learn
    /// rules ("I told him to forget about it", an anticipation idiom) gets her own reply, as before.
    public static func isStrict(_ text: String) -> Bool {
        let folded = text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: #"[^a-z' ]+"#, with: " ", options: .regularExpression)
            .split(separator: " ").joined(separator: " ")
        return folded.range(of: strictPattern, options: .regularExpression) != nil
    }

    static let opener = #"(?:(?:oh|ok|okay|actually|wait|no|hmm|um|amika|hey amika|please|so|right|sorry)\s)*"#
    static let ask = #"(?:(?:please\s|can you\s|could you\s|would you\s|just\s)*)"#
        + #"(?:forget (?:that|it|this|about (?:that|it|this)|what i (?:just )?(?:said|told you)|i said that|i (?:just )?said that)"#
        + #"|don't remember (?:that|it|this)|scratch that from your memory|delete that from your memory)"#
    static let closer = #"(?:\s(?:please|amika|thanks|thank you|okay|ok|for me|for good|forever|completely))*"#
    static let strictPattern = "^" + opener + ask + closer + "$"
}

/// What a spoken Forget takes and leaves, worked out before it goes (`MemoryStore.spokenForgetCount`).
public struct SpokenForgetCount: Sendable, Equatable {
    /// The thread, and every row the store ties to it (the sheet's heading 1: the fact, other facts, the lines).
    public var went: Int
    /// The second heading's first group: rows that seem to say the same by their words; they stay.
    public var stayed: Int
    /// The rest of the second heading: rows that may mention it; they stay.
    public var others: Int
    public init(went: Int, stayed: Int, others: Int) { self.went = went; self.stayed = stayed; self.others = others }
}

extension MemoryStore {
    /// For a strict spoken Forget: what goes (by tie) and what stays, from the sheet's plan for the thread it takes.
    public func spokenForgetCount(_ text: String, at: Double? = nil) throws -> SpokenForgetCount? {
        guard ForgetSpoken.isStrict(text), MemoryRules.forget.test(text) else { return nil }
        lock.lock(); defer { lock.unlock() }
        let at = at ?? clock()
        let threads = try self.threads().filter { $0.saidAt <= at }
        guard var last = threads.first else { return nil }
        for t in threads.dropFirst() where max(t.saidAt, t.askedAt ?? 0) > max(last.saidAt, last.askedAt ?? 0) { last = t }
        guard let plan = try forgetPlan(key: last.key) else { return nil }
        // the messages that moved it or called it off, tied by their stamp, go too (`threadChanges`): counted as gone
        let changed = try threadChanges(last.key)
        let goneIds = Set(changed.keys.map { "fact:" + $0 }).union(changed.turns.map { "turn:" + $0 })
        let lineIds = Set(plan.lines.map(\.id))
        let extra = changed.keys.count + changed.turns.subtracting(lineIds).count
        let group = plan.saysGroup.filter { !goneIds.contains($0.id) }.count
        let rest = plan.maybe.dropFirst(plan.saysGroup.count).filter { !goneIds.contains($0.id) }.count
        return SpokenForgetCount(went: plan.going(ticked: 0) + extra, stayed: group, others: rest)
    }

    /// For a message that is a strict spoken Forget (`ForgetSpoken.isStrict`, and the learn rule's MemoryRules.forget,
    /// which is what files it): how many rows the second heading would offer for
    /// the thread it forgets (the latest one, as `forgetThread` picks it), worked out before it goes. Nil: the message
    /// is not a Forget, or she holds no thread for it to take.
    public func spokenForgetOffered(_ text: String, at: Double? = nil) throws -> Int? {
        guard ForgetSpoken.isStrict(text), MemoryRules.forget.test(text) else { return nil }
        lock.lock(); defer { lock.unlock() }
        let at = at ?? clock()
        let threads = try self.threads().filter { $0.saidAt <= at }
        guard var last = threads.first else { return nil }
        for t in threads.dropFirst() where max(t.saidAt, t.askedAt ?? 0) > max(last.saidAt, last.askedAt ?? 0) { last = t }
        guard let plan = try forgetPlan(key: last.key) else { return nil }
        return plan.maybe.count
    }
}

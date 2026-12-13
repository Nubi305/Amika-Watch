// Written on Linux; judged by the macOS CI (docs/DECISIONS.md D-07).
// memory-see round 4d (the lead): spoken "Forget that" stays strict (links and whole-value rows, never a guess), but
// she must not sound as if it is all gone when it may not be. Her confirmation is one closed line: with n ≥ 1 rows the
// second heading would have offered, the count and that the rest can be checked in Memory on the iPhone; with none,
// only that it is forgotten.
import Foundation

public enum ForgetSpoken {
    /// Nothing else may say it.
    public static let forgotten = "Okay, I've forgotten that."

    /// Her closed line after a spoken Forget: `offered` is how many rows the second heading would have offered.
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

extension MemoryStore {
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

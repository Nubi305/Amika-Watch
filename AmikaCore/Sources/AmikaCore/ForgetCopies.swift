import Foundation

// memory-see: the copies of the person's words that wait for the Mac (the lead's inventory). A Forget takes the
// turns it reached from them: by turn id, or by the words and time (MemoryForgotten.reaches).
extension MemoryForgotten {
    /// Whether a queued turn (their words, hers, its time as ISO 8601) is one this Forget took.
    /// One line of Chat (or a copy of it) that may carry its turn id: with one, it goes when its turn went or it says
    /// the fact, and words near the time no longer decide; with none, as `reaches(text:at:)`.
    public func reaches(turnId: String?, text: String, at: Double) -> Bool {
        guard let turnId, !turnId.isEmpty else { return reaches(text: text, at: at) }
        if turnId == asking { return false }  // her line for the Forget may name the thing ("your padlock number")
        return turnIds.contains(turnId) || needles.matches(text)
    }

    public func reaches(turnId: String?, user: String, amika: String, at: String) -> Bool {
        if let turnId, turnIds.contains(turnId) { return true }
        if let turnId, turnId == asking { return false }
        let time = ISO8601.parse(at)?.timeIntervalSince1970 ?? Date().timeIntervalSince1970
        return reaches(text: user, at: time) || reaches(text: amika, at: time)
    }
}

extension PhoneTurnOutbox {
    /// The outbox without the turns this Forget took. Returns how many went.
    @discardableResult
    public mutating func forget(_ gone: MemoryForgotten, now: Date = Date()) -> Int {
        let turns = drain()
        let kept = turns.filter { !gone.reaches(turnId: $0.turnId, user: $0.user, amika: $0.amika, at: $0.at) }
        restore(kept, now: now)
        return turns.count - kept.count
    }
}

extension LiteHistory {
    /// The Lite turns waiting for the Bridge without the ones this Forget took. Returns how many went.
    @discardableResult
    public mutating func forget(_ gone: MemoryForgotten) -> Int {
        let turns = drain()
        let kept = turns.filter { !gone.reaches(turnId: nil, user: $0.user, amika: $0.amika, at: $0.at) }
        restore(kept)
        return turns.count - kept.count
    }
}

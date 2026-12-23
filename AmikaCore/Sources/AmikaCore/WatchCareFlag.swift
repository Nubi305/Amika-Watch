import Foundation

// watch-alone, review-69: a crisis flag the Watch raised by itself is told to the iPhone by itself, so her first words are
// held and the fixed check-in is booked (R-27805) even when the words never go: a full outbox, a turn too old to send
// again, a flagged Quick Idea, Amika closed on the Watch. It holds when it was said and how it was read, never a word.

public struct WatchCareFlag: Codable, Sendable, Equatable, Identifiable {
    /// The turn's own id, so the iPhone knows the turn when it comes later; a Quick Idea's flag has one of its own.
    public var id: String
    /// When they said it, by the Watch's clock.
    public var saidAt: TimeInterval
    /// The phrases hit (alone or as a pair); false: only the model did.
    public var phrase: Bool
    /// The words are a flag on their own; false: only beside the turn before.
    public var alone: Bool

    public init(id: String, saidAt: TimeInterval, phrase: Bool, alone: Bool) {
        (self.id, self.saidAt, self.phrase, self.alone) = (id, saidAt, phrase, alone)
    }

    /// The iPhone's ledger held the bare ids before 192f66efa: read as they counted then, each one an episode's flag. Else
    /// the whole ledger would not read, and an empty one has no care hold.
    public init(from decoder: Decoder) throws {
        if let id = try? decoder.singleValueContainer().decode(String.self) {
            self.init(id: id, saidAt: 0, phrase: true, alone: true)
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), saidAt: try c.decode(TimeInterval.self, forKey: .saidAt),
                  phrase: try c.decode(Bool.self, forKey: .phrase), alone: try c.decode(Bool.self, forKey: .alone))
    }

    /// nil when `reading` shows no card.
    public init?(id: String, saidAt: TimeInterval, reading: WatchLone.Reading) {
        guard let care = reading.care, care.showsCard else { return nil }
        self.init(id: id, saidAt: saidAt, phrase: care.sources.contains("phrase"), alone: reading.alone)
    }

    /// What the iPhone decides by: `startsEpisode` and `answersWithTheFixedLine` read it as they read any flag.
    public var care: CareNotice { CareNotice(categories: [], sources: [phrase ? "phrase" : "user"]) }

    public func wire() -> [String: Any] { ["id": id, "said_at": saidAt, "phrase": phrase, "alone": alone] }

    /// What cannot be read counts as a flag on its own: never less care.
    public init?(wire: [String: Any]) {
        guard let id = wire["id"] as? String, !id.isEmpty,
              let said = (wire["said_at"] as? NSNumber)?.doubleValue ?? wire["said_at"] as? Double, said.isFinite else { return nil }
        self.init(id: id, saidAt: said, phrase: wire["phrase"] as? Bool ?? true, alone: wire["alone"] as? Bool ?? true)
    }

    /// On the iPhone: a flag from before Delete All is gone with everything else; one said while it runs is sent again.
    public func arrival(wipeStartedAt: Date?, wiping: Bool) -> DeleteAll.IdeaArrival {
        DeleteAll.arrival(ofIdeaMadeAt: Date(timeIntervalSince1970: saidAt), wipeStartedAt: wipeStartedAt, wiping: wiping)
    }
}

/// The flags the iPhone has not confirmed, on disk. No limit and no age: each is a time and two marks, and only the
/// iPhone's answer or Delete All takes one out.
public struct WatchCareFlags: Codable, Sendable, Equatable {
    public static let storageKey = "amika.watchLone.flags"
    public private(set) var waiting: [WatchCareFlag] = []

    public init() {}

    /// False when this turn's flag waits already.
    @discardableResult
    public mutating func add(_ flag: WatchCareFlag) -> Bool {
        guard !waiting.contains(where: { $0.id == flag.id }) else { return false }
        waiting.append(flag)
        return true
    }

    public func flag(_ id: String) -> WatchCareFlag? { waiting.first { $0.id == id } }
    public mutating func confirmed(_ id: String) { waiting.removeAll { $0.id == id } }
    /// Those the system does not carry already (`carried`: the ids in its transfer queue).
    public func toSend(carried: Set<String>) -> [WatchCareFlag] { waiting.filter { !carried.contains($0.id) } }
}

// The hands' line for her history, by turn (round 26, 6a): a calendar read files its titles in quotation marks while
// the spoken line has none (HandsReply.historyLine). PhoneHands.line keeps returning the spoken String; the turn's
// filing asks for this by the turn's id. An entry is read once, at most the last 3 turns are kept, and Delete All
// empties it.

public struct HandsHistory: Sendable, Equatable {
    public static let kept = 3
    private var lines: [(turnId: String, line: String)] = []

    public init() {}

    /// The hands answered `turnId` with `reply`: keep its history line.
    public mutating func answered(_ turnId: String, _ reply: HandsReply) {
        lines.removeAll { $0.turnId == turnId }
        lines.append((turnId, reply.historyLine))
        if lines.count > Self.kept { lines.removeFirst(lines.count - Self.kept) }
    }

    /// The history line for `turnId`, once; nil when the hands did not answer that turn (or it was read already).
    public mutating func take(_ turnId: String) -> String? {
        guard let i = lines.firstIndex(where: { $0.turnId == turnId }) else { return nil }
        return lines.remove(at: i).line
    }

    public var count: Int { lines.count }

    public static func == (a: HandsHistory, b: HandsHistory) -> Bool {
        a.lines.map(\.turnId) == b.lines.map(\.turnId) && a.lines.map(\.line) == b.lines.map(\.line)
    }
}

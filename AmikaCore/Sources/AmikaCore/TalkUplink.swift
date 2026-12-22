import Foundation

// watch-alive step 3 (docs/briefs/watch-alive.md): talk from the wrist. A raised wrist, or a tap on her line, wakes the
// app before the iPhone's link is up. The person speaks at once; what cannot leave yet is held (in memory, this turn
// only) and goes in order when the link comes back inside watch-link's grace (LinkGrace). Past it the turn ends with
// what is true: not sent, or not sure. The clock is always passed in (R-024). Not measured on a real Watch.

public enum WristTalk {
    /// Whether a Talk may open the mic now. Yes with the iPhone in reach, while its link is still coming up, and for
    /// the grace after the person raised the wrist or asked (`frontFor` seconds ago), as a Watch that slept says "not
    /// reachable" for a moment. No once the link has stayed down past that, or when its activation failed.
    public static func mayStart(_ session: some WatchLinkSession, link: IPhoneLink, frontFor: TimeInterval?) -> Bool {
        if session.activationFailed { return false }
        if session.activated && session.reachable { return true }
        if link == .waiting { return true }
        guard let frontFor else { return false }
        return (0..<LinkGrace.grace).contains(frontFor)
    }
}

/// One turn's words on their way to the iPhone: which chunks failed to leave, when to send them again, and when to say
/// so. WatchConnectivity reports only failures for these messages, so a chunk with no error counts as "may have arrived".
public struct TalkUplink: Sendable, Equatable {
    /// `talk_start` failed: it goes again before any chunk.
    public static let start = -1
    /// Sends again this many times while the link says it is up; more is a link that only looks up.
    public static let maxRounds = 4

    private var attempted: Set<Int> = []
    private var held: Set<Int> = []
    private var heldSince: TimeInterval?
    private var rounds = 0
    private var over = false

    public init() {}

    /// Something of this turn has not left the Watch.
    public var isHolding: Bool { !held.isEmpty }

    /// `index` (or `start`) is handed to the link.
    public mutating func sending(_ index: Int) {
        attempted.insert(index)
        held.remove(index)
        if held.isEmpty { heldSince = nil }
    }

    /// The link refused it: held until the iPhone is back.
    public mutating func failed(_ index: Int, at now: TimeInterval) {
        guard !over, attempted.contains(index) else { return }
        held.insert(index)
        heldSince = heldSince ?? now
    }

    /// The app ran again after a suspension (wrist down): the grace counts from now.
    public mutating func resumed(at now: TimeInterval) {
        if heldSince != nil { heldSince = now }
    }

    /// What to send again now, in order, `start` first; the caller reports each with `sending`. Empty while away.
    public mutating func due(reachable: Bool) -> [Int] {
        guard reachable, !over, !held.isEmpty, rounds < Self.maxRounds else { return [] }
        rounds += 1
        return held.sorted()
    }

    /// The outcome if the turn ended now: `notSent` when none of the person's words can have arrived.
    public var outcome: ActionOutcome {
        attempted.subtracting(held).contains { $0 >= 0 } ? .unknown : .notSent
    }

    /// The honest end, once: the words stayed on the Watch past the grace, or every try failed.
    public mutating func gaveUp(at now: TimeInterval) -> ActionOutcome? {
        guard !over, let heldSince, !held.isEmpty else { return nil }
        guard now - heldSince >= LinkGrace.grace || rounds >= Self.maxRounds else { return nil }
        over = true
        return outcome
    }
}

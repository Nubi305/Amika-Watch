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

/// A Talk asked from outside the app while something else is on screen (review-64): the mic opens once the Talk screen
/// is up, never behind another screen or the approval card.
public struct TalkAsk: Sendable, Equatable {
    /// An ask this old opens nothing: the Talk screen came up later for another reason.
    public static let freshFor: TimeInterval = 5
    private var askedAt: TimeInterval?

    public init() {}

    /// Whether the ask still waits for the Talk screen.
    public func isWaiting(at now: TimeInterval) -> Bool {
        guard let askedAt else { return false }
        return (0..<Self.freshFor).contains(now - askedAt)
    }

    /// Asked now. True: Talk is on screen, so the mic may open at once.
    public mutating func asked(talkOnScreen: Bool, at now: TimeInterval) -> Bool {
        askedAt = talkOnScreen ? nil : now
        return talkOnScreen
    }

    /// The Talk screen came up. True, once: open the mic for the ask that brought it.
    public mutating func talkAppeared(at now: TimeInterval) -> Bool {
        defer { askedAt = nil }
        return isWaiting(at: now)
    }
}

/// One turn's words on their way to the iPhone: which chunks failed to leave, when to send them again, and when to say
/// so. WatchConnectivity reports only failures for these messages, so a chunk with no error counts as "may have arrived".
public struct TalkUplink: Sendable, Equatable {
    /// `talk_start` failed: it goes again before any chunk.
    public static let start = -1

    private var attempted: Set<Int> = []
    private var held: Set<Int> = []
    /// When the link first refused each message. A resend does not reset it: a link that says it is up and refuses
    /// gets the same grace as one that is down (review-64: time, not tries).
    private var refusedAt: [Int: TimeInterval] = [:]
    private var over = false

    public init() {}

    /// Something of this turn has not left the Watch.
    public var isHolding: Bool { !held.isEmpty }

    /// `index` (or `start`) is handed to the link.
    public mutating func sending(_ index: Int) {
        attempted.insert(index)
        held.remove(index)
    }

    /// The link refused it: held until the iPhone is back.
    public mutating func failed(_ index: Int, at now: TimeInterval) {
        guard !over, attempted.contains(index) else { return }
        held.insert(index)
        refusedAt[index] = refusedAt[index] ?? now
    }

    /// The app ran again after a suspension (wrist down): the grace counts from now.
    public mutating func resumed(at now: TimeInterval) {
        for index in refusedAt.keys { refusedAt[index] = now }
    }

    /// A held message was first refused a whole grace ago.
    private func overdue(at now: TimeInterval) -> Bool {
        held.contains { now - (refusedAt[$0] ?? now) >= LinkGrace.grace }
    }

    /// What to send again now, in order, `start` first; the caller reports each with `sending`. Empty while away, and
    /// once the grace is over (`gaveUp` ends the turn then).
    public func due(reachable: Bool, at now: TimeInterval) -> [Int] {
        guard reachable, !over, !overdue(at: now) else { return [] }
        return held.sorted()
    }

    /// The outcome if the turn ended now: `notSent` when none of the person's words can have arrived.
    public var outcome: ActionOutcome {
        attempted.subtracting(held).contains { $0 >= 0 } ? .unknown : .notSent
    }

    /// The honest end, once: words stayed on the Watch for the whole grace.
    public mutating func gaveUp(at now: TimeInterval) -> ActionOutcome? {
        guard !over, overdue(at: now) else { return nil }
        over = true
        return outcome
    }

    // MARK: over a relaunch (review-64: the app killed while words are held says so once)

    /// Holds only the outcome, never words: they are in memory only and are gone. Delete All sweeps it.
    public static let key = "amika.wristWordsHeld"

    /// What a relaunch would have to say now; nil while nothing is held.
    public var unsaid: ActionOutcome? { isHolding ? outcome : nil }

    public static func keep(_ unsaid: ActionOutcome?, in defaults: UserDefaults) {
        if let unsaid { defaults.set(unsaid.rawValue, forKey: key) } else { defaults.removeObject(forKey: key) }
    }

    /// At launch, once: what the last run did not get to say.
    public static func takeUnsaid(from defaults: UserDefaults) -> ActionOutcome? {
        defer { defaults.removeObject(forKey: key) }
        return defaults.string(forKey: key).flatMap(ActionOutcome.init(rawValue:))
    }
}

import Foundation

// ways-in take 6 (docs/research/TAKE_SHEETS_2026-12.md section 6, ideas from chums, VivaDicta and gemini-watch; no code
// copied, R-017): the Watch says where the iPhone is only from the real WCSession state, and says "not reachable" only
// once the link has stayed down past a grace window (a Watch that sleeps and wakes drops reachability for a moment, and a
// banner on every flip is a guess). A burst of results plays one haptic, with a fixed minimum gap between haptics.
// The clock is always passed in (R-024). NOT MEASURED: the grace and the gap on a real Watch (docs/LAB.md).

/// What the Watch's WCSession says now. WatchConnectivityManager gives its own; tests give a fake.
public protocol WatchLinkSession: Sendable {
    /// activationState == .activated.
    var activated: Bool { get }
    /// Activation ended with an error (spec 22.5 "WCSession not activated"): said at once, no grace.
    var activationFailed: Bool { get }
    /// isReachable, read while activated.
    var reachable: Bool { get }
}

/// The Watch's reading of its session, as WatchConnectivityManager keeps it.
public struct WatchLinkReading: WatchLinkSession, Equatable {
    public var activated: Bool
    public var activationFailed: Bool
    public var reachable: Bool

    public init(activated: Bool, activationFailed: Bool, reachable: Bool) {
        self.activated = activated
        self.activationFailed = activationFailed
        self.reachable = reachable
    }
}

/// The three things the Watch says about the iPhone.
public enum IPhoneLink: String, Sendable, Equatable, CaseIterable {
    case reachable
    /// Down for less than the grace window, or the session still activating: nothing is said to be wrong yet.
    case waiting
    case notReachable = "not_reachable"

    public var line: String {
        switch self {
        case .reachable: "iPhone reachable"
        case .waiting: "Waiting for iPhone"
        case .notReachable: "iPhone not reachable"
        }
    }

    public var symbol: String {
        switch self {
        case .reachable: "iphone"
        case .waiting: "hourglass"
        case .notReachable: "iphone.slash"
        }
    }
}

/// The grace rule. `observe` with each reading (each reachability or activation callback, and at `recheckAt`).
public struct LinkGrace: Sendable, Equatable {
    /// Our own value, not measured (chums uses 8 s for HTTP polling, not for WCSession).
    public static let grace: TimeInterval = 5

    /// When the link was last seen go down (or the first reading that found it down); nil while reachable.
    public private(set) var downSince: TimeInterval?
    public let grace: TimeInterval

    public init(grace: TimeInterval = LinkGrace.grace) { self.grace = grace }

    public mutating func observe(_ session: some WatchLinkSession, now: TimeInterval) -> IPhoneLink {
        if session.activationFailed {
            downSince = downSince ?? now
            return .notReachable
        }
        if session.activated && session.reachable {
            downSince = nil
            return .reachable
        }
        let since = downSince ?? now
        downSince = since
        return now - since < grace ? .waiting : .notReachable
    }

    /// When a reading taken now would change from waiting to not reachable: the Watch looks again then.
    public var recheckAt: TimeInterval? { downSince.map { $0 + grace } }
}

/// Collapses a burst of haptics into one, with a fixed minimum gap. A failure and an alert (needs you, the crisis card)
/// always play: they are never the burst's casualty. Everything else within the gap of the last haptic is dropped.
public struct HapticGate: Sendable, Equatable {
    /// Our own value, not measured: a WKHapticType lasts a few tenths of a second.
    public static let minGap: TimeInterval = 0.6

    public private(set) var lastAt: TimeInterval?
    public let minGap: TimeInterval

    public init(minGap: TimeInterval = HapticGate.minGap) { self.minGap = minGap }

    /// True when `kind` plays at `now` (a monotonic clock); then it counts as the last haptic.
    public mutating func allow(_ kind: HapticKind, now: TimeInterval) -> Bool {
        let always = kind == .failure || kind == .alert
        if !always, let lastAt, now >= lastAt, now - lastAt < minGap { return false }
        lastAt = now
        return true
    }
}

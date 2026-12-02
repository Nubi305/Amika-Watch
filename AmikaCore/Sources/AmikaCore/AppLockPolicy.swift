import Foundation

// Face ID lock for the iPhone app (steal list #38, Face ID only). The app target asks LocalAuthentication; this
// decides when to ask, so the rule is tested here.

public struct AppLockPolicy: Equatable, Sendable {
    /// Leaving the app for less than this (answering a notification, the camera permission sheet) does not lock it.
    public static let defaultGrace: TimeInterval = 30

    public var enabled: Bool
    public var grace: TimeInterval
    public private(set) var locked: Bool
    private var leftAt: Date?

    public init(enabled: Bool, grace: TimeInterval = AppLockPolicy.defaultGrace) {
        self.enabled = enabled
        self.grace = grace
        self.locked = enabled  // a cold start with the lock on starts locked
    }

    public mutating func didEnterBackground(at date: Date) {
        leftAt = date
    }

    public mutating func didBecomeActive(at date: Date) {
        defer { leftAt = nil }
        guard enabled, let leftAt else { return }
        if date.timeIntervalSince(leftAt) >= grace || date < leftAt { locked = true }
    }

    public mutating func unlocked() {
        locked = false
    }

    /// Turning the lock on does not lock the user out of the screen they are on; turning it off unlocks.
    public mutating func setEnabled(_ on: Bool) {
        enabled = on
        if !on { locked = false }
    }
}

/// Spec 16.2: "If Bridge not reachable, app still opens in Demo Mode ... with banner". Never a blank screen.
public enum DemoMode {
    public static let banner = "Demo Mode - Connect Bridge in Settings"

    /// Demo Mode when there is no key yet, or the last check could not reach the Bridge.
    public static func isOn(hasAPIKey: Bool, bridgeReachable: Bool?) -> Bool {
        !hasAPIKey || bridgeReachable == false
    }
}

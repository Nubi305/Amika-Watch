import Foundation

// Face ID lock for the iPhone app (steal list #38, Face ID only). The app target asks LocalAuthentication; this
// decides when to ask, so the rule is tested here.

public struct AppLockPolicy: Equatable, Sendable {
    /// Leaving the app for less than this (answering a notification, the camera permission sheet) does not lock it.
    public static let defaultGrace: TimeInterval = 30

    public var enabled: Bool
    public var grace: TimeInterval
    public private(set) var locked: Bool
    /// True when the app should ask for Face ID without a tap: a cold start or a return from the background that
    /// locked. Taken once (takeAutoPrompt), so cancelling the system sheet (inactive -> active, no background) does
    /// not bring the prompt straight back; the Unlock button asks again.
    public private(set) var autoPromptPending: Bool
    private var leftAt: Date?

    public init(enabled: Bool, grace: TimeInterval = AppLockPolicy.defaultGrace) {
        self.enabled = enabled
        self.grace = grace
        self.locked = enabled  // a cold start with the lock on starts locked
        self.autoPromptPending = enabled
    }

    /// Whether to show the Face ID prompt now on its own; true at most once per lock.
    public mutating func takeAutoPrompt() -> Bool {
        defer { autoPromptPending = false }
        return autoPromptPending && locked
    }

    public mutating func didEnterBackground(at date: Date) {
        leftAt = date
    }

    public mutating func didBecomeActive(at date: Date) {
        defer { leftAt = nil }
        guard enabled, let leftAt else { return }
        if date.timeIntervalSince(leftAt) >= grace || date < leftAt {
            locked = true
            autoPromptPending = true
        }
    }

    public mutating func unlocked() {
        locked = false
        autoPromptPending = false
    }

    /// Turning the lock on does not lock the user out of the screen they are on; turning it off unlocks.
    public mutating func setEnabled(_ on: Bool) {
        enabled = on
        if !on { locked = false }
    }
}

import Foundation

/// Round 28 (the lead's code read of PhoneHands): the wait for iOS's answer to a booking. Whichever ends first, the
/// answer or the caller's deadline, decides: a booking iOS confirms after the caller gave up is withdrawn by the late
/// side, so what rings and what is in her list agree.
public final class HandsWait: @unchecked Sendable {
    private let lock = NSLock()
    private var over = false

    public init() {}

    /// The caller stopped waiting.
    public func giveUp() { lock.withLock { over = true } }

    /// True once the caller has stopped waiting: a late answer then withdraws what it booked.
    public var gaveUp: Bool { lock.withLock { over } }
}

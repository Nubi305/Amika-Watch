// docs/briefs/crash-proof.md, crash-audit item 3: a value made once by async work and shared by every caller.
import Foundation

// An actor that checks `if let made` and then awaits the making lets a second caller in during the await, and both
// make it: PhonePlaceMonitor opened two CLMonitors with one name that way, which iOS does not allow. Here the first
// caller starts the making as a Task and keeps it before any await, so every later caller waits on that one Task.

public actor AsyncOnce<Value: Sendable> {
    private let make: @Sendable () async -> Value
    private var making: Task<Value, Never>?
    /// How many times `make` was started (once at most; the tests read it).
    public private(set) var started = 0
    /// How many calls have asked for the value (the tests wait for them all before the making ends).
    public private(set) var asked = 0

    public init(_ make: @escaping @Sendable () async -> Value) { self.make = make }

    public func value() async -> Value {
        asked += 1
        if let making { return await making.value }
        started += 1
        let make = self.make
        let task = Task { await make() }
        making = task
        return await task.value
    }
}

/// Lets exactly one of several callers through: a BGTask completed by its work or by its expiry, whichever comes
/// first (crash-audit item 6: iOS ends an app whose task is not completed when its time runs out).
public final class FirstOnly: @unchecked Sendable {
    private let lock = NSLock()
    private var taken = false

    public init() {}

    /// True for the first caller only.
    public func take() -> Bool {
        lock.withLock {
            if taken { return false }
            taken = true
            return true
        }
    }
}

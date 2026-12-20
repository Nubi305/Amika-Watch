import Foundation

// memory-time (docs/briefs/memory-time.md): her nightly memory pass on the iPhone. iOS runs it as a BGProcessingTask
// while the phone charges (AmikaPhone/Services/MemoryNightTask.swift asks with requiresExternalPower); this states
// when to ask, whether a wake should run it, and runs `MemoryStore.nightly`. No model call, no network.
// Not measured: how long it takes and what battery it uses on a device, and when iOS chooses to run it.

public enum MemoryNight {
    /// The task's identifier (AmikaPhone/Info.plist BGTaskSchedulerPermittedIdentifiers holds the same).
    public static let identifier = "amika-memory-night"
    /// The hour (local) from which iOS may run it: deep in the night, when the phone is most likely on its charger.
    public static let hour = 3
    /// At most once in this long: a second wake the same night does nothing.
    public static let minGap = 20.0 * 3600
    /// iOS asks for no network and for external power (the pass is local, and runs only while charging).
    public static let requiresExternalPower = true
    public static let requiresNetworkConnectivity = false

    /// When to ask iOS for the next pass: the next `hour`:00 local after `now`.
    public static func earliest(after now: Date, calendar: Calendar) -> Date {
        let next = calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: 0, second: 0),
                                     matchingPolicy: .nextTime)
        return next ?? now.addingTimeInterval(24 * 3600)
    }

    /// Whether a wake at `now` should run the pass: not within `minGap` of the last one. A clock set back counts as due.
    public static func due(lastRun: Double?, now: Double) -> Bool {
        guard let lastRun else { return true }
        return now - lastRun >= minGap || now < lastRun
    }

    /// Runs the pass on `store` when it is due; what it did, or nil when it was not due.
    @discardableResult
    public static func run(_ store: MemoryStore, now: Double) throws -> MemoryNightly? {
        guard due(lastRun: try store.nightlyAt(), now: now) else { return nil }
        return try store.nightly(at: now)
    }
}

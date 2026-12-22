import Foundation

// When the Watch sends Health Context to the iPhone (spec 2.6, 4.8, 16.3, 17.8). HealthKit lives in the Watch target;
// this decides when to read and builds the health_update message the iPhone forwards to POST /health-context.
// Rules: every 5 minutes while Health Context is on, at once when a workout starts or ends, and never while it is
// off or Health access was denied. Low Power stops the 5-minute polling (spec 16.3); workout start/end still go.

/// One reading, as HealthKit gives it (doubles).
public struct HealthReading: Sendable, Equatable {
    public var heartRate: Double?
    public var stepsToday: Double?
    public var workoutActive: Bool
    public var workoutType: String?

    public init(heartRate: Double? = nil, stepsToday: Double? = nil, workoutActive: Bool = false, workoutType: String? = nil) {
        self.heartRate = heartRate
        self.stepsToday = stepsToday
        self.workoutActive = workoutActive
        self.workoutType = workoutType
    }
}

public enum HealthTrigger: String, Sendable, Equatable {
    case timer, workoutStarted, workoutEnded
}

public struct HealthSamplingPolicy: Sendable, Equatable, Codable {
    /// Spec 2.6, 4.8: "Sample every 5 min or on workout". No continuous streaming.
    public static let interval: TimeInterval = 5 * 60

    public private(set) var lastSentAt: Date?
    public private(set) var lastWorkoutActive: Bool?

    public init() {}

    /// Sampling runs only with Health Context on (opt-in, spec 2.7) and Health access granted (spec 17.8: denied
    /// means the feature is off, no error, no new prompt).
    public static func isEnabled(settings: AmikaSettings, authorized: Bool) -> Bool {
        settings.healthContext && authorized
    }

    /// When the next timed sample is due; nil when there is no polling (off, denied, or Low Power).
    public func nextSample(after now: Date, settings: AmikaSettings, authorized: Bool, lowPower: Bool) -> Date? {
        guard Self.isEnabled(settings: settings, authorized: authorized), !lowPower else { return nil }
        guard let lastSentAt else { return now }
        return max(now, lastSentAt.addingTimeInterval(Self.interval))
    }

    /// Call on every timer tick and on every workout state change. Returns why to send a health_update now, or nil.
    /// A send is recorded, so the next timed one is 5 minutes after it.
    public mutating func check(now: Date, workoutActive: Bool, settings: AmikaSettings, authorized: Bool,
                               lowPower: Bool) -> HealthTrigger? {
        let previous = lastWorkoutActive
        lastWorkoutActive = workoutActive
        guard Self.isEnabled(settings: settings, authorized: authorized) else { return nil }
        var trigger: HealthTrigger?
        if let previous, previous != workoutActive {
            trigger = workoutActive ? .workoutStarted : .workoutEnded
        } else if !lowPower, lastSentAt.map({ now.timeIntervalSince($0) >= Self.interval || now < $0 }) ?? true {
            trigger = .timer
        }
        if trigger != nil { lastSentAt = now }
        return trigger
    }

    /// The health_update message (docs/DECISIONS.md D-13 style). Values are rounded to whole beats and steps;
    /// a value that is missing, negative or not finite is left out rather than sent as 0.
    public static func message(_ reading: HealthReading, id: String, at date: Date) -> WCMessage {
        func whole(_ value: Double?) -> Int? {
            guard let value, value.isFinite, value >= 0 else { return nil }
            return WholeNumber.of(value)
        }
        let type = reading.workoutActive ? reading.workoutType.flatMap { $0.isEmpty ? nil : $0 } : nil
        return .healthUpdate(HealthUpdate(id: id, timestamp: date.timeIntervalSince1970, heartRate: whole(reading.heartRate),
                                          stepsToday: whole(reading.stepsToday), workoutActive: reading.workoutActive,
                                          workoutType: type))
    }

    /// The iPhone forwards a health_update to the Bridge only with Health Context on (a second check, in case the
    /// Watch's settings are older than the iPhone's: the iPhone is the source of truth, spec 4.2).
    public static func phoneShouldForward(settings: AmikaSettings) -> Bool {
        settings.healthContext
    }
}

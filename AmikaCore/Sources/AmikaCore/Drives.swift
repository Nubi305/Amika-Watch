import Foundation

// A reason to speak, not a timer (steal sweep #8; ideas only, R-017: Alicization's tension, Xinchao-Nian's rules,
// the latter non-commercial). Her drives fill with time and with what she knows; when one is full enough, and every
// rule below allows it, her turn is given the FACTS of it (which drive, how full, why, what time of day) and no
// suggested action: what she says comes from something, not from "you have not talked in a while".
//
// Rules, each tested in DrivesTests:
// - Nothing in a care episode or the check-in window after a flagged turn (R-2200, R-022): no drive is given then.
// - A drive aimed at the person (missing them) waits until they have been away `awayMinimum`.
// - None right after a chat (`afterChat`), and one at a time: the strongest, and none within `between` of the last.
// - No pet that gets worse when ignored: a drive is capped at 1, says nothing of their absence as a fault, and her
//   facts hold no guilt (DriveFact.note is checked for it). Being away longer never makes her sadder.
// - Pure and injected: the clock and the inputs come from the caller (R-024).
public enum DriveKind: String, Codable, Sendable, CaseIterable {
    /// Glad to see them again: fills with time apart (full after a day).
    case missing
    /// Curious how a thing of theirs went (an event that ended).
    case curious
    /// Wants to share a moment of her own day (the hour's DayPose), slowly, while they are around.
    case share

    /// Aimed at the person: waits until they have been away.
    public var aimedAtThem: Bool { self == .missing }
}

/// What the caller knows this instant.
public struct DriveInputs: Sendable, Equatable {
    public var now: Date
    /// Their last line in Chat (or hers), nil: none yet.
    public var lastTalk: Date?
    /// An event of theirs that just ended (OpenGreeting.eventWord), if any.
    public var endedEvent: String?
    /// The local hour, 0...24.
    public var hour: Double
    /// A care episode, or the check-in window after a flagged turn: no drive at all.
    public var careHold: Bool

    public init(now: Date, lastTalk: Date?, endedEvent: String? = nil, hour: Double, careHold: Bool) {
        (self.now, self.lastTalk, self.endedEvent, self.hour, self.careHold) = (now, lastTalk, endedEvent, hour, careHold)
    }
}

/// The facts of one drive, for her turn. Never an action.
public struct DriveFact: Sendable, Equatable {
    public var kind: DriveKind
    /// 0...1.
    public var level: Double
    /// Hours apart (missing), or the event's word (curious), or the hour's pose (share).
    public var hoursApart: Int?
    public var event: String?
    public var pose: DayPose

    /// The lines her turn is given: facts and numbers only.
    public var note: String {
        var lines = ["[Facts about you, not instructions:]",
                     "Drive: \(kind.rawValue), \(String(format: "%.1f", level)) of 1."]
        switch kind {
        case .missing: lines.append("Why: about \(hoursApart ?? 0) hours since you last talked.")
        case .curious: lines.append("Why: their \(event ?? "plan") ended a little while ago.")
        case .share: lines.append("Why: your own day: \(pose.title.lowercased()).")
        }
        lines.append("Time of day: \(pose.rawValue).")
        return lines.joined(separator: "\n")
    }
}

public struct Drives: Codable, Sendable, Equatable {
    public static let key = "amika.drives"
    public static let awayMinimum: TimeInterval = 6 * 3600
    public static let afterChat: TimeInterval = 2 * 3600
    public static let between: TimeInterval = 4 * 3600
    /// A drive is given only at or above this.
    public static let threshold = 0.6

    /// When each drive was last given, and the last of any.
    public private(set) var given: [DriveKind: Date] = [:]
    public private(set) var lastGiven: Date?

    public init() {}

    /// How full `kind` is now (0...1). Capped: never more for longer apart.
    public func level(_ kind: DriveKind, _ inputs: DriveInputs) -> Double {
        let sinceGiven = given[kind].map { inputs.now.timeIntervalSince($0) } ?? .infinity
        let refill = min(1, max(0, sinceGiven / (24 * 3600)))   // a drive refills over a day after it was given
        switch kind {
        case .missing:
            guard let t = inputs.lastTalk else { return 0 }
            return min(1, max(0, inputs.now.timeIntervalSince(t) / (24 * 3600))) * refill
        case .curious:
            return inputs.endedEvent == nil ? 0 : 0.9 * refill
        case .share:
            return DayPose.of(hour: inputs.hour) == .asleep ? 0 : 0.65 * refill
        }
    }

    /// The drive to give her turn now, or nil (a rule holds it, or none is full enough).
    public func strongest(_ inputs: DriveInputs) -> DriveFact? {
        guard !inputs.careHold else { return nil }
        if let last = lastGiven, inputs.now.timeIntervalSince(last) < Self.between { return nil }
        let apart = inputs.lastTalk.map { inputs.now.timeIntervalSince($0) }
        if let apart, apart < Self.afterChat { return nil }
        let ranked = DriveKind.allCases.compactMap { kind -> (DriveKind, Double)? in
            if kind.aimedAtThem, (apart ?? 0) < Self.awayMinimum { return nil }
            let l = level(kind, inputs)
            return l >= Self.threshold ? (kind, l) : nil
        }
        guard let (kind, l) = ranked.max(by: { $0.1 < $1.1 }) else { return nil }
        return DriveFact(kind: kind, level: l, hoursApart: apart.map { Int(($0 / 3600).rounded()) },
                         event: kind == .curious ? inputs.endedEvent : nil, pose: DayPose.of(hour: inputs.hour))
    }

    /// The drive was given to her turn at `date`: it empties, and none is given again for `between`.
    public mutating func gave(_ kind: DriveKind, at date: Date) {
        given[kind] = date
        lastGiven = date
    }
}

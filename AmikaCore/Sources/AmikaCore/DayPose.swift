import Foundation

// Her day (steal sweep #4, idea only: its source is AGPL, R-017). One table maps the local hour to what she is doing
// (waking, morning, midday, afternoon, evening, asleep) and the idle moves that suit it; BodyLife draws its next fidget
// at random from that pool (never the same one twice within BodyLife.variantRepeat), so she does not loop. MOTION_SPEC's
// pace stays: a move every 1-4 minutes, not the source's 8 s. The hour is injected (R-024: tests never read the clock).
// `title` is the one-line name a still surface (a widget, the Lock Screen) can show; everywhere owns those surfaces.
public enum DayPose: String, Sendable, CaseIterable, Codable {
    case waking, morning, midday, afternoon, evening, asleep

    /// What she is doing at `hour` (0...24, local).
    public static func of(hour: Double) -> DayPose {
        let h = hour.truncatingRemainder(dividingBy: 24)
        switch h {
        case 5..<7: return .waking
        case 7..<11: return .morning
        case 11..<14: return .midday
        case 14..<18: return .afternoon
        case 18..<23: return .evening
        default: return .asleep
        }
    }

    /// The idle moves she draws from at this time of day. Asleep: none (she dozes: heavier lids, a slower breath).
    public var fidgets: [BodyFidget] {
        switch self {
        case .waking: [.stretch, .hairTuck]
        case .morning: [.stretch, .lookAround, .hairTuck]
        case .midday: [.lookAround, .hairTuck]
        case .afternoon: [.handRub, .lookAround]
        case .evening: [.handRub, .hairTuck]
        case .asleep: []
        }
    }

    public var title: String {
        switch self {
        case .waking: "Waking up"
        case .morning: "Morning stretch"
        case .midday: "Looking around"
        case .afternoon: "Afternoon"
        case .evening: "Winding down"
        case .asleep: "Dozing"
        }
    }

    /// The pool BodyLife draws from: the hour's, else (no hour) the plain variants.
    public static func fidgets(hour: Double?) -> [BodyFidget] {
        hour.map { of(hour: $0).fidgets } ?? BodyFidget.variants
    }
}

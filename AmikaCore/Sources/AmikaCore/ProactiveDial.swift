import Foundation

// One dial for how forward she is (steal sweep #9, idea only, R-017; D-27809: the daily budget is the person's
// setting, default 4). Quiet, Balanced or Proactive sets the proactive gate's ONE budget (ProactiveGate.budget, which
// SpeaksFirstPlan's cap reads) and the gate's per-topic cooldown. There is no second budget: the dial is that setting.
// Whatever it says, nothing unprompted in a care episode or the check-in window after a flagged turn (R-2200: the gate
// and speaks-first hold that, not the dial), and the fixed check-in is never held by it. What the person switched on
// themselves (recaps, dates) stays outside the budget, as before.
public enum ProactiveDial: String, Codable, Sendable, Equatable, CaseIterable {
    case quiet, balanced, proactive

    public static let standard = ProactiveDial.balanced

    /// Her unprompted lines a local day (D-27809's range is 0 to 12).
    public var budget: Int {
        switch self {
        case .quiet: 2
        case .balanced: 4
        case .proactive: 8
        }
    }

    /// The same topic again no sooner than this.
    public var cooldown: TimeInterval {
        switch self {
        case .quiet: 8 * 3600
        case .balanced: 4 * 3600
        case .proactive: 2 * 3600
        }
    }

    public var title: String {
        switch self {
        case .quiet: "Quiet"
        case .balanced: "Balanced"
        case .proactive: "Proactive"
        }
    }

    /// Settings' line under the dial.
    public var detail: String {
        switch self {
        case .quiet: "She speaks first at most 2 times a day, and waits 8 hours before raising the same thing again."
        case .balanced: "She speaks first at most 4 times a day, and waits 4 hours before raising the same thing again."
        case .proactive: "She speaks first up to 8 times a day, and may come back to something after 2 hours."
        }
    }
}

public enum ProactiveDialDefault: ListeningSettingDefault { public static let value = ProactiveDial.standard }

extension ProactiveGate {
    /// The gate as the person's dial sets it (the app's one gate: PhoneProactive).
    public init(quiet: QuietHours, calendar: Calendar, dial: ProactiveDial) {
        self.init(quiet: quiet, calendar: calendar, budget: dial.budget, topicCooldown: dial.cooldown)
    }
}

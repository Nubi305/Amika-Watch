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

    /// Settings' line on the dial's cooldown (the count is ProactiveBudget.line: the person may move it, 0 to 12).
    public var waitLine: String {
        switch self {
        case .quiet: "She waits 8 hours before raising the same thing again."
        case .balanced: "She waits 4 hours before raising the same thing again."
        case .proactive: "She may come back to something after 2 hours."
        }
    }

    /// The preset in one line: its count and its cooldown.
    public var detail: String {
        switch self {
        case .quiet: "She speaks first at most 2 times a day, and waits 8 hours before raising the same thing again."
        case .balanced: "She speaks first at most 4 times a day, and waits 4 hours before raising the same thing again."
        case .proactive: "She speaks first up to 8 times a day, and may come back to something after 2 hours."
        }
    }
}

public enum ProactiveDialDefault: ListeningSettingDefault { public static let value = ProactiveDial.standard }

/// The daily budget as a number of its own (review-64, D-27809): the person sets any count from 0 to 12, default 4. A
/// dial's preset sets it to the preset's count; the dial keeps the cooldown. 0 means she never speaks first (the
/// fixed check-in after a flag is outside the budget and still comes).
public enum ProactiveBudget {
    public static let range = 0...12
    public static let standard = ProactiveDial.standard.budget

    /// `count` inside the range (a value saved by hand or by an older build can be anything).
    public static func clamped(_ count: Int) -> Int { min(max(count, range.lowerBound), range.upperBound) }

    /// Settings' line for a count. `mornings`: "Morning greeting" is on (off, no check-in is booked: she asks in her
    /// next reply instead, SpeaksFirstPlan.morningLine).
    public static func line(_ count: Int, mornings: Bool = true) -> String {
        switch clamped(count) {
        case 0: mornings ? "She never speaks first (a check-in after a hard moment still comes)." : "She never speaks first."
        case 1: "She speaks first at most once a day."
        case let n: "She speaks first at most \(n) times a day."
        }
    }
}

public enum ProactiveBudgetDefault: ListeningSettingDefault { public static let value = ProactiveBudget.standard }

extension ProactiveGate {
    /// The gate as the person's dial sets it: the dial's preset budget and cooldown.
    public init(quiet: QuietHours, calendar: Calendar, dial: ProactiveDial) {
        self.init(quiet: quiet, calendar: calendar, budget: dial.budget, topicCooldown: dial.cooldown)
    }

    /// The gate as the person's settings set it (the app's one gate: PhoneProactive): their budget, 0 to 12, and the
    /// dial's cooldown.
    public init(quiet: QuietHours, calendar: Calendar, settings: AmikaSettings) {
        self.init(quiet: quiet, calendar: calendar, budget: ProactiveBudget.clamped(settings.proactiveBudget),
                  topicCooldown: settings.proactiveDial.cooldown)
    }
}

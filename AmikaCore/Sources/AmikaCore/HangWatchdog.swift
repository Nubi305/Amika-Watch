import Foundation

// crash-shield step 5 (docs/briefs/crash-shield.md): the iPhone's main-thread watchdog, the decisions only. The app
// (PhoneHangWatch in AmikaPhone/Services/PhoneCrashShield.swift) pings the main queue from a thread of its own and feeds this how late
// main's answer is; this says what to record: a stall over 2 s is a breadcrumb, over 8 s a hang (with the subsystem
// that was running), each once per stall, and the stall's end. No clock in here: the app passes seconds (R-024).

public struct HangWatchdog: Sendable, Equatable {
    public static let stallAfter: Double = 2
    public static let hangAfter: Double = 8

    public enum Event: Sendable, Equatable {
        /// Main has not answered for this many seconds (crossed 2 s).
        case stall(seconds: Double)
        /// Crossed 8 s: a hang.
        case hang(seconds: Double)
        /// Main answered again after a stall that lasted at least this long.
        case ended(seconds: Double)
    }

    private var reportedStall = false
    private var reportedHang = false
    private var longest: Double = 0

    public init() {}

    /// `late`: seconds since main last answered. Returns what to record now, if anything.
    public mutating func observe(late: Double) -> Event? {
        if late >= Self.hangAfter, !reportedHang {
            reportedHang = true
            reportedStall = true
            longest = late
            return .hang(seconds: late)
        }
        if late >= Self.stallAfter, !reportedStall {
            reportedStall = true
            longest = late
            return .stall(seconds: late)
        }
        if late >= Self.stallAfter {
            longest = max(longest, late)
            return nil
        }
        guard reportedStall else { return nil }
        let lasted = longest
        reportedStall = false
        reportedHang = false
        longest = 0
        return .ended(seconds: lasted)
    }
}

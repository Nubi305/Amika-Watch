import Foundation

// Which of spec 19.4's states a screen is in (design piece, docs/DESIGN.md). Plain logic, so the rule "an error is
// never shown as an empty all-clear" is tested here rather than trusted to view code.

/// The main area of a list screen. A Banner for an error with items still on screen is drawn separately.
public enum ListScreenState: Equatable, Sendable {
    /// Nothing has arrived yet: skeleton rows. `slow` after the 10 s timeout (spec 19.4): add "Tap to retry".
    case loading(slow: Bool)
    /// Loading failed and nothing is cached: the error, never "All caught up".
    case error(String)
    /// A real, loaded, empty result: "All caught up".
    case empty
    /// Rows to show.
    case items

    /// Digest (iPhone and Watch). `hasDigest`: a digest (fresh or cached) has ever arrived.
    public static func digest(hasDigest: Bool, error: String?, visibleCount: Int, loadingTooLong: Bool = false)
        -> ListScreenState
    {
        if visibleCount > 0 { return .items }
        if let error, !error.isEmpty { return .error(error) }
        if !hasDigest { return .loading(slow: loadingTooLong) }
        return .empty
    }

    /// Watch Digest. The Watch model reports one status banner as text; only a problem (offline, failed) is the
    /// Digest's error. "Queued ..." or "Sent" while nothing has arrived is still loading.
    public static func watchDigest(hasDigest: Bool, banner: String?, visibleCount: Int) -> ListScreenState {
        let problem = banner.flatMap { text -> String? in
            switch BannerTone.of(text) {
            case .error, .warning: text
            case .info, .success: nil
            }
        }
        return digest(hasDigest: hasDigest, error: hasDigest ? nil : problem, visibleCount: visibleCount)
    }
}

/// How a one-line status banner looks, from its text (the Watch view model reports banners as plain strings).
public enum BannerTone: String, Sendable, Equatable {
    case success, info, warning, error

    public static func of(_ text: String) -> BannerTone {
        let t = text.lowercased()
        if t == "sent" || t.hasPrefix("sent ") || t.hasPrefix("connected") { return .success }
        if t.hasPrefix("marked done") || t.hasPrefix("opened on") { return .success }  // thread actions (WatchScreens.swift)
        if t.hasPrefix("not marked") || t.hasPrefix("not opened") { return .error }
        if t.hasPrefix("queued") { return .info }
        if t.hasPrefix("not sent") || t.hasPrefix("mic") || t.contains("not paired") || t.contains("error")
            || t.contains("failed")
        {
            return .error
        }
        return .warning  // offline, not connected, not reachable, sleeping
    }
}

/// The iPhone Home header's greeting by time of day.
public enum HomeGreeting {
    public static func text(hour: Int) -> String {
        switch hour {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        case 17..<22: "Good evening"
        default: "Hi, night owl"
        }
    }

    public static func text(for date: Date, calendar: Calendar = .current) -> String {
        text(hour: calendar.component(.hour, from: date))
    }
}

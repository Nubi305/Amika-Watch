// Runs on the macOS CI runner; not compiled in the Linux container.
import XCTest

/// iOS's own permission alert in front of Amika. On a fresh simulator Home's first launch asks for notifications (the
/// hourly's ask, once first-run is skipped), and the alert covers her: Compile 50960243483 had it over her eyes in every
/// screenshot, and the accessibility audit lost the app (-902 "Invalid target app"). An interruption monitor answers
/// only when a test touches the app, so a test that only looks at Home calls this after its launch.
/// Not @MainActor: the test methods that call it are nonisolated (as AuditRules).
enum SystemAlert {
    /// Answers the alert if it comes within `wait` seconds, and waits until it is gone (bounded at 600 s, R-97200).
    @discardableResult
    static func answer(wait: TimeInterval = 10) -> Bool {
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        guard alert.waitForExistence(timeout: wait) else { return false }
        let title = alert.label
        for label in ["Allow", "OK", "Don’t Allow", "Don't Allow"] where alert.buttons[label].exists {
            alert.buttons[label].tap()
            print("AUDIT-SYSTEM-ALERT answered '\(label)' on '\(title)'")
            return alert.waitForNonExistence(timeout: 600)
        }
        return false
    }
}

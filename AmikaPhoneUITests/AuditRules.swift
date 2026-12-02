// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// One rule set for every iPhone accessibility audit (LookUITests light, DesignUITests dark, LabUITests).
/// Every issue is printed with its element so the CI log says what to fix. Only two kinds are skipped, each logged
/// as AUDIT-IGNORED with its reason; everything else fails the test.
@MainActor
enum AuditRules {
    /// Lets late content (the Bridge error banner, the helpers' lines) finish appearing before Apple's audit
    /// samples colours: a row caught mid-fade measures as failed contrast.
    static func settle(_ app: XCUIApplication) {
        _ = app.wait(for: .runningForeground, timeout: 5)
        Thread.sleep(forTimeInterval: 2)
    }

    /// The handler for `performAccessibilityAudit`: true = ignored (logged), false = a failure (logged).
    static func handle(_ issue: XCUIAccessibilityAuditIssue, prefix: String, screen: String, tabBar: CGRect) -> Bool {
        let element = issue.element
        let frame = element?.frame ?? .zero
        let line = "[\(screen)] \(issue.compactDescription) | label='\(element?.label ?? "")' id='\(element?.identifier ?? "")' type=\(element?.elementType.rawValue ?? 0) frame=\(frame) | \(issue.detailedDescription)"
        // D-46: Apple's audit reports this on stock system text styles too (developer.apple.com/forums/thread/758261);
        // DynamicTypeUITests checks the real thing at the largest accessibility size instead.
        if issue.compactDescription.contains("partially unsupported") {
            print("AUDIT-IGNORED (partially unsupported, D-46) \(prefix) " + line)
            return true
        }
        // D-25: a row scrolled under the floating tab bar is measured against the bar's glass, not its own
        // background; it reads normally once scrolled into view.
        if issue.auditType == .contrast, !tabBar.isEmpty, frame.intersects(tabBar) {
            print("AUDIT-IGNORED (under the tab bar, D-25) \(prefix) " + line)
            return true
        }
        print("\(prefix) " + line)
        return false
    }
}

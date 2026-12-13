// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The Lite line's size on screen (LiteBanner, AmikaPhone/Views/SetupViews.swift). The lead's bar for the stacked
/// layout at the accessibility sizes: the line and its Download no taller than a third of the window. Also whether
/// the line's text frame holds what it draws: ContrastMeter's count of drawn text lines against the frame's height,
/// for the unnamed "Text clipped" on Pair at accessibilityXXXL (D-416). Evidence only; never fails.
enum LiteLineReport {
    static func log(_ app: XCUIApplication, screen: String) {
        let window = app.windows.firstMatch.exists ? app.windows.firstMatch.frame : app.frame
        guard let line = Reach.frame(of: app.staticTexts["liteBannerLine"].firstMatch) else {
            print("AUDIT-LITE-LINE [\(screen)] absent")
            return
        }
        let download = Reach.frame(of: app.buttons["liteBannerDownload"].firstMatch)
        let span = max(line.maxY, download?.maxY ?? line.maxY) - min(line.minY, download?.minY ?? line.minY)
        let share = window.height > 0 ? Int((100 * span / window.height).rounded()) : 0
        let drawn = AuditRules.measure(app.staticTexts["liteBannerLine"].firstMatch)
        let lines = drawn.map { "\($0.lines) text line(s) drawn, \(Int((line.height / CGFloat(max(1, $0.lines))).rounded())) pt each" }
            ?? "text lines not measured"
        print("AUDIT-LITE-LINE [\(screen)] window \(Int(window.height)) pt; line \(line); Download \(download.map { "\($0)" } ?? "absent"); "
              + "span \(Int(span.rounded())) pt = \(share)% of the window (bar 33%); \(lines)")
    }
}

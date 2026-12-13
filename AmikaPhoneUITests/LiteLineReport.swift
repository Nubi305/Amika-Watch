// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// The Lite line's size on screen (LiteBanner, AmikaPhone/Views/SetupViews.swift). The lead's bar for the stacked
/// layout at the accessibility sizes: the line and its Download no taller than a third of the window. Also whether
/// the line's text frame holds what it draws: ContrastMeter's count of drawn text lines against the frame's height,
/// for the unnamed "Text clipped" on Pair at accessibilityXXXL (D-416). Prints, and returns the span's share of the
/// window (nil when the line is absent) for a caller to assert on; never fails by itself.
enum LiteLineReport {
    /// The lead's ruling after Compile 49071874209: on Home at accessibilityXXXL the stacked line and its Download
    /// measured 308 pt of an 874 pt window (35.2%), accepted over the third first asked for. 35.5% (310 pt there)
    /// holds that with two points' slack, so a later change that makes it taller fails.
    static let homeShareAtXXXL: CGFloat = 0.355

    @discardableResult
    static func log(_ app: XCUIApplication, screen: String) -> CGFloat? {
        let window = app.windows.firstMatch.exists ? app.windows.firstMatch.frame : app.frame
        guard let line = Reach.frame(of: app.staticTexts["liteBannerLine"].firstMatch) else {
            print("AUDIT-LITE-LINE [\(screen)] absent")
            return nil
        }
        let download = Reach.frame(of: app.buttons["liteBannerDownload"].firstMatch)
        let span = max(line.maxY, download?.maxY ?? line.maxY) - min(line.minY, download?.minY ?? line.minY)
        let share = window.height > 0 ? Int((100 * span / window.height).rounded()) : 0
        let drawn = AuditRules.measure(app.staticTexts["liteBannerLine"].firstMatch)
        let lines = drawn.map { "\($0.lines) text line(s) drawn, \(Int((line.height / CGFloat(max(1, $0.lines))).rounded())) pt each" }
            ?? "text lines not measured"
        print("AUDIT-LITE-LINE [\(screen)] window \(Int(window.height)) pt; line \(line); Download \(download.map { "\($0)" } ?? "absent"); "
              + "span \(Int(span.rounded())) pt = \(share)% of the window (Home at XXXL: at most \(String(format: "%.1f", 100 * homeShareAtXXXL))%); \(lines)")
        return window.height > 0 ? span / window.height : nil
    }
}

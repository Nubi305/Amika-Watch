// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// store-ready step 3 (HIG 4): Settings > Privacy & Data has a Privacy Policy row, and it opens the project's
/// PRIVACY.md (AmikaCore PrivacyPolicy.url) in Safari. The simulator may have no network: Safari coming to the front
/// is what is checked, not the page's text.
final class PrivacyPolicyUITests: XCTestCase {
    func testPrivacyAndDataOpensThePrivacyPolicy() {
        let app = XCUIApplication()
        app.launch()
        SettingsNav.open(.privacy, in: app)
        let row = app.buttons["privacyPolicyLink"].firstMatch
        for _ in 0..<8 where !(row.exists && row.isHittable) { app.swipeUp() }
        XCTAssertTrue(row.waitForExistence(timeout: 600), "Privacy & Data has no Privacy Policy row")
        XCTAssertTrue(row.label.contains("Privacy Policy"), "the row reads '\(row.label)'")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-privacy-policy-row"
        shot.lifetime = .keepAlways
        add(shot)
        row.tap()
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 600), "the Privacy Policy row did not open Safari")
        app.activate()
    }
}

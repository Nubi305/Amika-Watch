// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// Always Listening (D-007): turning the Settings switch on the first time shows the one-time consent screen,
/// and "Not now" leaves it off.
final class ListeningUITests: XCTestCase {
    func testSwitchShowsConsentScreen() {
        let app = XCUIApplication()
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        let toggle = app.switches["alwaysListeningToggle"].firstMatch
        for _ in 0..<10 where !(toggle.exists && toggle.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "missing Always Listening switch")
        XCTAssertEqual(toggle.value as? String, "0")
        // The inner switch, not the label: tapping a Form row's label does not flip a SwiftUI Toggle.
        let inner = toggle.switches.firstMatch
        (inner.exists ? inner : toggle).tap()
        let consent = app.staticTexts["alwaysListeningConsent"].firstMatch
        if !consent.waitForExistence(timeout: 3) {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        }
        XCTAssertTrue(consent.waitForExistence(timeout: 5), "consent screen did not appear")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "phone-listening-consent"
        shot.lifetime = .keepAlways
        add(shot)
        app.buttons["consentNotNow"].firstMatch.tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "0", "switch must stay off without consent")
    }
}

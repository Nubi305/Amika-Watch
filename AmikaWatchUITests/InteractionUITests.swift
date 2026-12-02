// Runs on the macOS CI runner (.github/workflows/ci.yml); not compiled in the Linux container.
import XCTest

/// v1.5 Watch interaction (docs/V15_DESIGN.md section 7): Hold-to-Talk on Home, Quick Idea. Screenshots attached.
final class InteractionUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AmikaUITest"]  // skips the real mic and the iPhone link
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "watch-\(name)"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// #26: holding the Home talk area listens while the finger is down; letting go ends the turn.
    func testHoldingHomeTalkAreaShowsListeningWhilePressed() {
        let app = launch()
        let area = app.descendants(matching: .any)["holdToTalkArea"].firstMatch
        XCTAssertTrue(area.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Hold to talk"].exists, "idle hint for the default Hold-to-Talk mode")
        screenshot(app, "home-hold-to-talk")
        // press(forDuration:) returns after the finger is up, so the app records what it showed mid-press.
        area.press(forDuration: 1.2)
        let trace = app.staticTexts["holdTrace"]
        XCTAssertTrue(trace.waitForExistence(timeout: 3))
        XCTAssertEqual(trace.label, "held: Listening...")
        XCTAssertFalse(app.staticTexts["Listening..."].exists, "listening must stop when the finger is up")
        screenshot(app, "home-after-hold")
    }

    /// #17: the Quick Idea button is on Home and opens the idea screen.
    func testQuickIdeaButtonIsOnHome() {
        let app = launch()
        let button = app.buttons["quickIdeaButton"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
        XCTAssertTrue(app.descendants(matching: .any)["quickIdeaField"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["saveIdeaButton"].exists)
        screenshot(app, "quick-idea")
    }
}
